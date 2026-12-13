# Nuestro Arch · Hyprland y Quickshell

Un escritorio para **Arch Linux ya instalado y al día**. Incluye la barra,
el launcher, el selector de emojis, el bloqueo y siete temas. Puedes probar
la [demo y la guía de instalación](https://arch.gimeno.dev/?lang=es) en el
navegador. También hay [guía en inglés](https://arch.gimeno.dev/?lang=en).

La configuración inicial usa las pantallas que detecte Hyprland y diez
espacios compartidos. El ejemplo de la torre está en [examples/theseus/](examples/theseus/).
Los servicios personales quedan fuera del arranque. Puedes instalarlo sin un agente.

## Instalar

Necesitas Hyprland 0.57 o posterior y Quickshell 0.3 o posterior.
Si ya tienes un escritorio personalizado, prueba primero con otro usuario
o en una máquina virtual. Cierra la sesión gráfica antes de cambiar una
configuración en uso. Puedes instalar desde una TTY con tu usuario habitual.

**1. Descarga y revisa los paquetes** de los repositorios de Arch.

```sh
sudo pacman -S --needed git
git clone https://github.com/GodGMN/arch-rice-dotfiles
cd arch-rice-dotfiles
cat packages.txt
```

La lista incluye PipeWire con WirePlumber y el cliente de NetworkManager.
Revisa lo que te propone pacman si ya usas otro servidor de audio.
El instalador no activa servicios. Conserva tu gestor de red e inicio de sesión.
Las funciones de Wi-Fi del panel requieren NetworkManager en ejecución.

**2. Instala las dependencias y comprueba la configuración**.

```sh
xargs -a packages.txt sudo pacman -S --needed --
./install.sh --check
./install.sh
```

El último comando muestra los cambios previstos. Revisa sobre todo
`~/.config/hypr`, `~/.config/quickshell`, `~/.config/kitty` y
`~/Pictures/wallpapers`. Si alguna carpeta de destino es un enlace,
la instalación se detiene antes de copiar. Integra los archivos en tu gestor
de dotfiles o usa un usuario de prueba.

**3. Si te encaja el plan**, ejecuta el instalador sin sudo.

```sh
./install.sh --yes
```

Cargo descarga las dependencias fijadas en `tools/emoji-insert/Cargo.lock`
y compila el asistente de pegado antes de copiar. Se adaptan las rutas a
tu carpeta personal y se crea una copia de lo que se reemplace en
`~/.dotfiles-backup/`. Guarda la ruta que imprime el instalador.
El primer tema es Catppuccin. Volver a instalar conserva el tema elegido.

Si prefieres prescindir de Rust, omite `rust` de la lista y añade
`--skip-build` a las tres llamadas a `install.sh`. En ausencia del ejecutable
`~/.local/bin/emoji-insert`, el selector copia al portapapeles. Si usas
rustup, comprueba que `cargo --version` y `rustc --version` funcionen.

**4. Inicia sesión en Hyprland** desde tu gestor de sesiones o ejecuta
`start-hyprland` desde una TTY. Si empiezas sin gestor y quieres SDDM,
puedes instalar `sddm` y ejecutar `sudo systemctl enable sddm` antes de reiniciar.
El tema de SDDM y el selector de GRUB son opcionales y tienen su propio
[procedimiento](https://arch.gimeno.dev/?lang=es#login).
Evita iniciar Dunst o Mako junto a Quickshell.

| Atajo | Acción |
| --- | --- |
| Super + Q | Terminal Kitty |
| Super + R | Launcher de aplicaciones |
| Super + . | Emojis con búsqueda en español e inglés |
| Super + V | Historial del portapapeles |
| Alt + Espacio | Calculadora |
| Super + T | Cambiar tema |
| Super + L | Bloquear la sesión |
| Super + M | Menú de sesión |

**Emojis.** Busca con o sin tildes, usa las flechas y pulsa Enter o haz clic
para insertar. Clic derecho o Ctrl + Enter copia. El selector recuerda tus
favoritos y el tono de piel localmente. El pegado usa Ctrl + V o Ctrl + Mayús + V
según la aplicación y recupera el portapapeles anterior si no hay una copia
más reciente. El emoji puede quedar en el historial de Super + V.
Si una aplicación usa otro atajo, copia y pega a mano.

## Ajustes personales

Edita `~/.config/hypr/local.lua` siguiendo [examples/local.lua](examples/local.lua).
El instalador deja ese archivo intacto. Para forzar el teclado español basta
con `return { layout = "es" }`. Comprueba los cambios con `hyprctl configerrors`.
Firefox es opcional. Si prefieres otro navegador, define `browser` en ese archivo.

El cambio de tema con Super + T también ajusta GTK, kitty, tmux y, cuando se
usan, fcitx5, Vencord y las políticas de navegador con permiso de escritura.
La instalación inicial solo prepara los enlaces de la paleta. El calendario
funciona sin servidor. Los eventos, el tiempo y el consumo de IA requieren
un backend propio y `HYPERION_HOST`.

## Actualizar o volver atrás

Es una instantánea del 13 de diciembre de 2026. Si ya adaptaste una versión
anterior, revisa el simulacro antes de instalar de nuevo. `--yes` sustituye
los archivos que figuren en el plan, incluido `hyprland.lua`. Guarda tus
reglas en `local.lua`. Después, cierra la sesión y vuelve a entrar para que
Quickshell descubra los nuevos componentes.

Para deshacer una instalación, sal de la sesión gráfica y usa la ruta de
la copia que imprimió el script. Revisa primero el simulacro. Si hay varias
instalaciones, empieza por la más reciente.

```sh
./restore.py ~/.dotfiles-backup/ID
./restore.py ~/.dotfiles-backup/ID --yes
```

La restauración recupera los archivos originales y mueve la versión actual,
incluidas tus ediciones, a `~/.dotfiles-backup/saved-…`. Deja instalados los
paquetes y conserva los cambios que hayas hecho aparte, como los ajustes
de GTK, el historial y la configuración de SDDM. Las copias anteriores a
este instalador se restauran a mano.

En caso de problemas, comprueba `hyprctl configerrors`, `qs list` y `qs log -t 50`.
Para informar de un fallo, incluye la versión de Arch, los paquetes afectados,
el paso exacto y el error sin datos privados en
[Issues](https://github.com/GodGMN/arch-rice-dotfiles/issues).

Las fuentes Hanken Grotesk e IBM Plex Mono incluyen su [licencia OFL](home/.local/share/fonts/hyperion/OFL.txt).
