# For the AI agent helping someone install this desktop

You are helping a person put this Hyprland + Quickshell desktop on **their**
Arch Linux machine. The full guide (Spanish) is https://arch.perrocarril.com:
read it first, especially «Paquetes», «Archivos y qué adaptar», «Hyprland» and
«El estilo». Talk to the person in their language. This repo is a
snapshot of the owner's desktop ("theseus"), refreshed now and then (last:
12 Dec 2026); adapt it rather than tracking it.

Ground rules: ask before every `sudo` command and before anything that
overwrites their config; never delete their files; `install.sh` backs up
whatever it replaces into `~/.dotfiles-backup/<date>/`.

## Steps

1. **Look at their machine first.** `cat /etc/os-release`, `hyprctl version`
   (Hyprland must be ≥ 0.57: the config is Lua), `pacman -Q quickshell`
   (≥ 0.3), `hyprctl monitors all` (or `wlr-randr`), CPU and GPU
   (`lscpu`, `lspci | grep -iE 'vga|3d'`), laptop or desktop
   (`ls /sys/class/power_supply`), keyboard layout (`localectl`). Note what
   they already have in `~/.config/hypr`, `~/.config/quickshell`,
   `~/.config/nvim`, `~/.config/fcitx5`, `~/.tmux.conf`.
2. **Packages.** Install the list in the guide's «Paquetes» section with
   `pacman -S --needed` (show it, ask, then run). `awww` and some optional
   ones may be AUR: use their AUR helper if they have one.
3. **Dry run, then install.** `./install.sh` lists what it would write; go
   over it with them, then `./install.sh --yes`. It rewrites `/home/sergio`
   to their `$HOME` in the copied files and runs `fc-cache`.
4. **Adapt `~/.config/hypr/hyprland.lua`:**
   - Monitors: the top `hl.monitor(...)` lines and the whole
     `if host == "theseus" ... else ... end` block are the owner's (serials
     replaced by `<serial>`). Replace them with their monitors from step 1.
     The `else` branch sets `GDK_SCALE=1.5` for any other host: drop it unless
     they want it. Keep the four NVIDIA `hl.env` lines (inside that block)
     only if they have an NVIDIA GPU.
   - Workspace rules per monitor (the `hl.workspace_rule` lines that name
     `desc:` monitors) and the monitor table at the top of
     `~/.local/bin/hypr-scoped-workspace`: rewrite for their monitors, or
     simplify to plain workspaces 1-10.
   - `kb_layout = "es"`: their layout; `~/.local/bin/keyboard-toggle` also
     hard-codes `keyboard-es`. No Japanese input? remove
     `QT_IM_MODULE`/`XMODIFIERS`, the fcitx5 autostart and the Super+Space
     bind.
   - `LIBEI_SOCKET` (`xtest-eis-0`): owner-only service, remove the line.
   - Owner-only autostart and binds, remove: discord, syncthing, enquadre,
     xwayland-primary, mail-toggle (Super+Shift+M) and the Thunderbird
     `special:mail` rules, dictation (F9, Ctrl+Space), Ctrl+Alt+V, and the
     window rules for Discord, WoW, Steam and Cutout Cam. Keep both
     `wl-paste --watch` lines and `wl-clip-persist`.
5. **Quickshell parts tied to the owner's setup** (all fail gracefully; offer
   to remove or adapt):
   - `Hyperion.qml` (AI usage + calendar) points to a placeholder
     `hyperion.local:3010`; without that server those panels say
     "unreachable". The guide's «Token usage y calendario» has the API
     contract if they want to build one.
   - The robot (local model) button in `Bar.qml` drives owner systemd units.
   - The mail icon in the bar (Thunderbird + `mail-toggle`), and the Cutout
     Cam and Dictation tiles in `SettingsPanel.qml`.
   - `SystemPanel.qml` reads the CPU name and temperature itself (`k10temp`
     or `coretemp`). Its second tile is the GPU (labelled "RTX 4070", read
     via `nvidia-smi`) on a machine without a battery, or the battery on a
     laptop: adapt the GPU tile for Intel/AMD GPUs.
   - The network panel lists Wi-Fi networks only where there is a Wi-Fi
     card; otherwise it shows Ethernet, VPN and Bluetooth.
   - On a laptop: `ShellState.qml` applies a battery power policy (power
     profile per AC/battery via `busctl`, dims the screen at ≤15 %), with a
     power-profile row in the System panel. Tell them; remove it if they
     don't want it.
   - The cube button (Contention Box) only shows where the owner's
     `torboxd.service` exists; elsewhere it stays hidden.
6. **Apply a theme**: `~/.config/theme-switcher/switch-theme.sh Catppuccin`.
   Tell them first what it touches, all inside their `$HOME` unless noted:
   links the kitty/hypr/tmux theme files; sets GTK theme, icons and
   colour scheme (`gsettings`, `~/.config/gtk-*/settings.ini`); sets the
   wallpaper with `awww`; re-tints the running shell and kitty; writes
   `~/.config/theme-switcher/sddm/live/` for the login screen; overwrites
   `~/.config/fcitx5/conf/classicui.conf` if fcitx5 is installed; writes
   Vencord's QuickCSS if `~/.config/Vencord` exists; writes Brave/Helium
   colour policy only if `/etc/brave/policies/managed` is writable (optional).
   For tmux, add to `~/.tmux.conf`:
   `source-file -q ~/.config/tmux/current-theme.conf` and
   `source-file -q ~/.config/tmux/theme.conf`.
   The SDDM login theme needs root once:
   `sudo ~/.config/theme-switcher/setup-sddm.sh`. Ask first and explain that
   it installs `/usr/share/sddm/themes/hyperion-sddm/` (its `theme.conf` is a
   link into their home so later switches need no root), copies the two
   fonts to `/usr/local/share/fonts/hyperion`, gives the `sddm` user
   traverse permission on their home (`setfacl u:sddm:x`, or `chmod o+x`
   without acl) and sets `Current=hyperion-sddm` in `/etc/sddm.conf`.
7. **Start it.** Log out and into Hyprland (or `hyprctl reload` and `qs` if
   already in it). Do not start dunst or mako: Quickshell is the
   notification server.
8. **Verify** with them: bar visible, Super+R opens the launcher, Alt+Space
   the calculator, Super+V clipboard history, Super+T the theme carousel and
   switching re-tints everything. If Quickshell misbehaves, run `qs` in a
   terminal and read the errors (usually a missing Qt6 module package).

**Trying it before logging in.** `~/.local/bin/hypr-nested-test` runs the
whole desktop in a window inside the session you are in, in its own systemd
scope and D-Bus session; `systemctl --user stop hypr-nested.scope` ends it.
Don't start `Hyprland` straight from another session's terminal to test:
Hyprland imports its DISPLAY, WAYLAND_DISPLAY, PATH and XDG_DATA_DIRS into
the host session's systemd/D-Bus activation environment.

Undo: copy the files back from `~/.dotfiles-backup/<date>/` into `$HOME`.
