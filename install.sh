#!/usr/bin/env bash
# Preview by default. Never run pacman, sudo or the theme switcher here.
set -euo pipefail
cd "$(dirname "$0")"

die() { printf 'install.sh: %s\n' "$*" >&2; exit 1; }
usage() {
  echo "Usage: ./install.sh [--check | --yes] [--skip-build]"
  echo "  no arguments    preview file changes without touching your home"
  echo "  --check         check packages and the emoji catalogue, then exit"
  echo "  --yes           build the paste helper, back up conflicts and install"
  echo "  --skip-build    skip Rust, selections copy if no helper is installed"
}

mode=preview
build=true
for arg in "$@"; do
  case "$arg" in
    --yes|--check) [[ $mode == preview ]] || die 'pick either --check or --yes'; mode=$arg ;;
    --skip-build) build=false ;;
    -h|--help) usage; exit 0 ;;
    *) usage >&2; die "unknown option $arg" ;;
  esac
done

check() {
  local required=() p missing status
  command -v pacman >/dev/null || die "the package check needs Arch Linux"
  while read -r p; do
    case "$p" in
      hyprland) p='hyprland>=0.57' ;;
      quickshell) p='quickshell>=0.3' ;;
      rust) continue ;; # rustup and non-pacman toolchains work too
    esac
    required+=("$p")
  done < packages.txt
  status=0
  missing=$(pacman -T "${required[@]}") || status=$?
  if ((status)); then
    [[ -n $missing ]] || die "pacman -T failed ($status)"
    printf 'Missing or too old:\n%s\n' "$missing" >&2
    die 'review packages.txt, then run: xargs -a packages.txt sudo pacman -S --needed --'
  fi
  if $build; then
    if ! cargo --version || ! rustc --version; then
      die "install rust or select a stable Rust toolchain"
    fi
  fi
  python3 home/.config/quickshell/emoji-catalog.py >/dev/null ||
    die 'the GTK emoji catalogue needs gtk4 and python-gobject'
  echo 'Package and emoji catalogue checks passed.'
}
if [[ $mode == --check ]]; then check; exit 0; fi

[[ $mode != --yes || $EUID -ne 0 ]] || die 'run as your desktop user without sudo'
[[ $HOME == /* && $HOME != / && -d $HOME ]] || die 'expected an existing home directory'
# The snapshot embeds absolute paths in shell commands, Lua and QML strings.
[[ $HOME =~ ^/[[:alnum:]_./-]+$ ]] || die 'this snapshot needs a home path without spaces or shell characters'
command -v rsync >/dev/null || die 'needs rsync (sudo pacman -S rsync)'

# Prepare the exact files *before* touching any live config. Rewriting after
# rsync would make every repeat install back up the very same configuration.
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
tree="$tmp/home"
cp -a home "$tree"
if [[ $HOME != /home/sergio ]]; then
  grep -rlIZ -- /home/sergio "$tree" | xargs -0r sed -i "s#/home/sergio#$HOME#g"
fi

# First login needs a palette. Keep a previously selected bundled theme.
theme=Catppuccin
current=$(readlink -f "$HOME/.config/kitty/current-theme.conf" || :)
for dir in "$tree"/.config/theme-switcher/themes/*; do
  name=${dir##*/}
  if [[ $current == "$HOME/.config/theme-switcher/themes/$name/kitty.conf" ]]; then theme=$name; fi
done
mkdir -p "$tree/.config/hypr/themes.d"
printf '%s\n' "$theme" > "$tree/.config/theme-switcher/current-theme"
ln -s "$HOME/.config/theme-switcher/themes/$theme/kitty.conf" "$tree/.config/kitty/current-theme.conf"
ln -s "$HOME/.config/theme-switcher/themes/$theme/tmux.conf" "$tree/.config/tmux/current-theme.conf"
ln -s "$HOME/.config/theme-switcher/themes/$theme/hyprland.lua" "$tree/.config/hypr/themes.d/current-theme.lua"

# Replacing a directory symlink can hide an entire stow-managed tree.
while IFS= read -r -d '' dir; do
  dest="$HOME/${dir#"$tree"/}"
  if [[ -L $dest || ( -e $dest && ! -d $dest ) ]]; then
    die "won't replace a linked or non-directory path: $dest"
  fi
done < <(find "$tree" -mindepth 1 -type d -print0)
mode_only=()
while IFS= read -r -d '' file; do
  dest="$HOME/${file#"$tree"/}"
  [[ ! -d $dest || -L $dest ]] || die "won't replace a directory with a file: $dest"
  # rsync --executability silently fixes mode-only differences in place,
  # without a backup or itemized change. Include these in both plans.
  if [[ ! -L $file && ! -L $dest && -f $dest &&
        ( ( -x $file && ! -x $dest ) || ( ! -x $file && -x $dest ) ) ]] &&
      [[ $(sha256sum < "$file") == "$(sha256sum < "$dest")" ]]; then
    mode_only+=("${file#"$tree"/}")
  fi
done < <(find "$tree" -mindepth 1 ! -type d -print0)
[[ ! -L "$HOME/.dotfiles-backup" ]] || die "backup directory is a symbolic link"

# -a would copy the checkout's directory permissions to HOME and .config.
# Compare content, keep destination modes and preserve executable scripts.
sync=(rsync -rlc --executability --itemize-changes)
if [[ $mode == preview ]]; then
  echo "Dry run. Changes under $HOME (theme $theme):"
  for rel in "${mode_only[@]}"; do echo "Executable flag: $rel"; done
  "${sync[@]}" --dry-run "$tree/" "$HOME/"
  if $build; then echo 'Will also build and install .local/bin/emoji-insert (Cargo may download crates).'; fi
  opts=
  if ! $build; then opts=" --skip-build"; fi
  echo "Review the list. Run ./install.sh --check$opts, then ./install.sh --yes$opts to install."
  exit 0
fi

if $build; then
  command -v cargo >/dev/null || die 'install rust, or use --yes --skip-build for copy only'
  cargo build --locked --release --manifest-path tools/emoji-insert/Cargo.toml \
    --target-dir "$tmp/build" || die 'build failed before copying. Retry or use --yes --skip-build'
  install -m755 "$tmp/build/release/emoji-insert" "$tree/.local/bin/emoji-insert"
fi

backup="$HOME/.dotfiles-backup"
[[ -d $backup ]] || mkdir -m700 "$backup"
bk=$(mktemp -d "$backup/$(date +%Y%m%d-%H%M%S)-XXXXXX")
# Keep a receipt even on a clean install so rollback can move *new* files
# out of the way too. %n is relative and has a trailing slash for directories.
for rel in "${mode_only[@]}"; do
  mkdir -p "$bk/${rel%/*}"
  cp -a "$HOME/$rel" "$bk/$rel"
  echo "$rel" | tee -a "$bk/.files"
done
"${sync[@]}" --backup --backup-dir="$bk" --out-format='%n' "$tree/" "$HOME/" | tee -a "$bk/.files"
if [[ -s $bk/.files ]]; then
  echo "Backup for this installation: $bk"
  echo "Preview rollback: ./restore.py $bk"
else
  rm -- "$bk/.files"
  rmdir "$bk"
  echo 'Already up to date.'
fi
if command -v fc-cache >/dev/null; then fc-cache "$HOME/.local/share/fonts/hyperion"; fi
echo "Installed ($theme). Log into Hyprland. Super+R opens the launcher, Super+. opens emojis."
echo 'Personal settings go in ~/.config/hypr/local.lua (see examples/local.lua).'
