# Helping someone install the desktop

Speak the user's language. Read [README.md](README.md) and the
[guide](https://arch.gimeno.dev/) first. This is a snapshot for an existing
Arch Linux system. Use the same path a human can follow. An agent is optional.

Ask before running sudo or replacing the user's configuration. Explain the
changes, never delete personal files and don't replace their network stack,
display manager or audio server without their explicit choice.

1. Check Arch, the user's existing configuration and any symlink manager.
   Check the installed Hyprland and Quickshell versions, monitor layout and
   XKB settings. On a working desktop, prefer a separate user or a VM for a
   first trial. The native session can reload files while they are being copied.
2. Review `packages.txt` with the user. On an up-to-date system the command is
   `xargs -a packages.txt sudo pacman -S --needed --`. This uses official
   repositories. Keep an existing working Rust toolchain. With no Rust,
   omit it from the list and pass `--skip-build` at each step. The picker will
   copy when the native helper is absent. NetworkManager and Bluetooth service
   activation depend on the machine. Only set up SDDM if requested.
3. Run `./install.sh --check`, then `./install.sh`. Review the dry run.
   `./install.sh --yes` builds the paste helper using the locked Cargo graph
   before changing the desktop, installs files as the user, and prints the
   backup path. Give the user that path. The installer skips linked directory
   trees by stopping before it writes anything. Respect the user's dotfile
   manager. Keep the matching layout of the existing tree.
4. The default profile follows the connected monitors, reads the keyboard
   layout from the session or system and uses workspaces 1–10. Only put
   personal overrides in `~/.config/hypr/local.lua`. See `examples/local.lua`.
   `examples/theseus/` is for reference only. Avoid its owner-specific apps,
   monitor IDs, input method and service bindings on another machine.
5. The initial theme links and wallpaper are automatic. Don't run the full
   switcher on the user's behalf without discussing its effects on GTK, kitty,
   tmux, fcitx5, Vencord, the generated greeter files and any writable browser
   policies. The greeter theme uses `setup-sddm.sh` separately with sudo and
   changes ACLs, system files and the SDDM theme. It isn't required.
6. Start a new Hyprland login. Avoid launching Hyprland directly inside a
   running graphical session. For an optional nested test use
   `~/.local/bin/hypr-nested-test` and `systemctl --user stop hypr-nested.scope`.
   A nested compositor still shares the user's home. Use a disposable VM
   to test installation, locking or theme changes. Start no other notification
   daemon alongside Quickshell.
7. Check `hyprctl configerrors`, `qs list` and `qs log -t 50`. Verify the bar,
   wallpaper, Super+R, Super+V, Alt+Space, Super+T and Super+period. In a
   disposable text field test a multi-code-point emoji, clipboard recovery,
   right-click copy and the local ranking. Optional integrations stay hidden
   unless installed. Only configure `HYPERION_HOST` if the user has a backend.
8. To undo, leave the session and preview `./restore.py <backup-directory>`
   using the actual backup path. Confirm the plan before adding `--yes`.
   Restore the latest install first. Current files are moved aside, including
   edits. Packages, services and preferences changed outside the installer
   are separate.

When maintaining this snapshot, keep the guide's English and Spanish pages
in sync with the README and test the manual path in a clean Arch environment.
Run `tests/install.sh` as a regular user. Keep private data, binaries, histories
and machine-specific paths out of the public tree.
