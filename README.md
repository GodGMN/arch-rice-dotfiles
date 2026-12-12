# Nuestro Arch: dotfiles del escritorio

Instantánea (actualizada el 12 de diciembre de 2026; la primera es del 6) del
escritorio de **theseus**: Hyprland con config en Lua y un shell entero en
Quickshell (barra, launcher, paneles, notificaciones, OSD, bloqueo), con un
cambiador de temas que lo re-tiñe todo a la vez. Se refresca de vez en cuando,
pero es una foto: te lo montas y lo haces tuyo.

**La guía está en https://arch.perrocarril.com**: qué es cada cosa, qué
adaptar y las reglas del estilo.

## Rápido

```sh
git clone https://github.com/GodGMN/arch-rice-dotfiles && cd arch-rice-dotfiles
# 1. paquetes: la sección «Paquetes» de la guía
./install.sh            # simulacro: enseña qué escribiría
./install.sh --yes      # copia a tu $HOME, con backup de lo que reemplace
# 2. adapta ~/.config/hypr/hyprland.lua: monitores, teclado, autostart
~/.config/theme-switcher/switch-theme.sh Catppuccin
```

O pásale la guía y este repo a tu agente (Claude Code, Codex…): con
[AGENTS.md](AGENTS.md) lo monta contigo.

## Qué hay

`home/` es un espejo de `$HOME`:

| Ruta | Qué |
| --- | --- |
| `.config/hypr/` | `hyprland.lua`, `tiling-recovery.lua`, `launch-origin.lua` |
| `.config/quickshell/` | el shell |
| `.config/quickshell-lock/`, `quickshell-idle/` | bloqueo e inactividad |
| `.config/theme-switcher/` | 7 temas, `switch-theme.sh`, el tema de SDDM |
| `.config/kitty/kitty.conf`, `.config/tmux/theme.conf` | terminal |
| `.local/bin/` | los scripts que usan los binds y el cambio de tema |
| `.local/share/fonts/hyperion/` | Hanken Grotesk e IBM Plex Mono (OFL, ver `home/.local/share/fonts/hyperion/OFL.txt`) |
| `Pictures/wallpapers/` | wallpaper y arte del launcher de cada tema |

Está hecho para una torre con CPU Ryzen y GPU NVIDIA y un monitor por
escritorio virtual. Lo que es nuestro y no te va a funcionar tal cual (el
servidor Hyperion de uso de IA y calendario, el modelo local, el correo, el
dictado, Cutout Cam) falla sin romper nada; la guía y AGENTS.md dicen qué
quitar.
