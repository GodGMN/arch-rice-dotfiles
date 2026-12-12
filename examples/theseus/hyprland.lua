-- Theme palette, symlinked per theme by switch-theme.sh. pcall guards a
-- fresh clone (no theme applied yet): dofile would hard-error and abort the
-- whole config; falling back to {} keeps Hyprland defaults (borderSize has
-- an `or` below, nil borders = Hyprland defaults).
local ok, theme = pcall(dofile, os.getenv("HOME") .. "/.config/hypr/themes.d/current-theme.lua")
if not ok then theme = {} end

hl.monitor({ output = "eDP-1", mode = "1920x1080", position = "1080x1440", scale = 1 })
hl.monitor({ output = "desc:BNQ ZOWIE XL LCD <serial>", mode = "1920x1080@60", position = "0x0", scale = 1, transform = 3 })
hl.monitor({ output = "desc:WAM OZDSP27IPS", mode = "2560x1440@59.95", position = "1080x0", scale = 1 })

-- Per-machine bits: theseus is the desktop (RTX 4070, nvidia-open).
local hostFile = io.open("/etc/hostname")
local host = hostFile and hostFile:read("*l") or ""
if hostFile then hostFile:close() end
if host == "theseus" then
    -- Layout: BenQ portrait left, Ozone 27" 1440p centre (scaled 1.25 so it
    -- matches the 24" 1080p screens physically; logical width 2048), Acer top
    -- right, 4th screen (HDMI) bottom right.
    hl.monitor({ output = "desc:BNQ ZOWIE XL LCD <serial>", mode = "1920x1080@144", position = "0x108", scale = 1, transform = 3 })
    -- vrr = 2: FreeSync/G-Sync only while a window is fullscreen (games). The
    -- Ozone is the only VRR-capable screen (DRM vrr_capable=1). See displays.md.
    hl.monitor({ output = "desc:WAM OZDSP27IPS", mode = "2560x1440@144", position = "1080x696", scale = 1.25, vrr = 2 })
    hl.monitor({ output = "desc:Acer Technologies EK240Y <serial>", mode = "1920x1080@75", position = "3128x0", scale = 1 })
    hl.monitor({ output = "HDMI-A-1", mode = "1024x768@85", position = "3128x1080", scale = 1 })
    hl.env("LIBVA_DRIVER_NAME", "nvidia")
    hl.env("__GLX_VENDOR_LIBRARY_NAME", "nvidia")
    hl.env("NVD_BACKEND", "direct")
    hl.env("ELECTRON_OZONE_PLATFORM_HINT", "auto")
else
    hl.env("GDK_SCALE", "1.5")
end
hl.env("XCURSOR_SIZE", "24")
hl.env("WLR_NO_HARDWARE_CURSORS", "1")
hl.env("QT_QPA_PLATFORMTHEME", "qt5ct")
-- Quickshell is Qt6 and there is no qt6ct: without this it sees only hicolor
-- icons (notification icons, launcher). Match the GTK theme.
hl.env("QS_ICON_THEME", "Papirus-Dark")
-- Japanese input (fcitx5 + Mozc). On Wayland, GTK talks to fcitx5 over the
-- text-input protocol on its own, so GTK_IM_MODULE is deliberately NOT set --
-- setting it forces the legacy im-module path and fcitx5 warns about it.
-- XMODIFIERS still matters: XWayland/X11 apps have no text-input protocol.
hl.env("QT_IM_MODULE", "fcitx")
hl.env("XMODIFIERS", "@im=fcitx")
-- Xwayland sends XTEST input (Steam Input desktop mouse/keyboard, xdotool) to
-- this EIS socket instead of keeping it inside X11; xtest-eis.service replays
-- it via uinput. Only read when Xwayland starts (= Hyprland start). If the
-- service is down, Xwayland falls back to plain XTEST.
hl.env("LIBEI_SOCKET", "xtest-eis-0")

hl.config({
    xwayland = {
        force_zero_scaling = true,
    },
    input = {
        kb_layout = "es",
        kb_variant = "",
        kb_model = "",
        kb_options = "",
        kb_rules = "",
        follow_mouse = 1,
        accel_profile = "flat",
        sensitivity = 0,
        -- Global autoscroll: hold the wheel button and move the mouse to scroll
        -- in any app (libinput button scrolling, 274 = BTN_MIDDLE). A quick
        -- middle click without moving still goes through as a normal click.
        scroll_method = "on_button_down",
        scroll_button = 274,
        touchpad = {
            natural_scroll = true,
        },
    },
    general = {
        gaps_in = 5,
        gaps_out = 10,
        border_size = theme.borderSize or 2,
        col = {
            active_border = theme.activeBorder,
            inactive_border = theme.inactiveBorder,
        },
        layout = "dwindle",
    },
    decoration = {
        rounding = 10,
        active_opacity = 1,
        -- Opaque: at 0.96 every unfocused window was blurred through on every
        -- repaint, on three monitors, which an integrated GPU could not keep up with.
        inactive_opacity = 1,
        blur = {
            enabled = true,
            size = 6,
            passes = 2,
            new_optimizations = true,
            ignore_opacity = true,
            noise = 0.012,
            contrast = 0.9,
            brightness = 0.82,
            vibrancy = 0.15,
        },
        -- No glow. A fully opaque accent-coloured shadow around every window
        -- fought the shell's own surface; the active border alone is enough
        -- to say which window has focus.
        shadow = {
            enabled = false,
        },
    },
    animations = {
        enabled = true,
    },
    dwindle = {
        preserve_split = true,
        force_split = 0,
    },
    ecosystem = {
        no_update_news = true,
    },
    cursor = {
        no_hardware_cursors = true,
    },
    misc = {
        disable_splash_rendering = true,
        disable_hyprland_logo = true,
        -- Middle click (wheel button) no longer pastes the primary selection.
        -- Middle click itself still works (open link in new tab, close tab...).
        middle_click_paste = false,
    },
    -- Fullscreen video (YouTube, X...) made the Ozone (DP-3) do a full modeset:
    -- black flash + the monitor's "resolution changed" OSD. Hyprland was
    -- changing connector properties for the fullscreen surface (content-type
    -- "video" infoframe, auto-HDR), which nvidia applies with a modeset.
    -- All monitors here are SDR.
    render = {
        send_content_type = false,
        cm_auto_hdr = 0,
    },
})

hl.curve("snappy", { type = "bezier", points = { { 0.4, 0 }, { 0.2, 1 } } })
hl.curve("wobbly", { type = "bezier", points = { { 0.68, -0.55 }, { 0.265, 1.55 } } })
hl.curve("ghostly", { type = "bezier", points = { { 0.77, 0 }, { 0.175, 1 } } })
hl.curve("teleport", { type = "bezier", points = { { 0.25, 0.46 }, { 0.45, 0.94 } } })

hl.animation({ leaf = "windows", enabled = true, speed = 3, bezier = "snappy" })
hl.animation({ leaf = "windowsOut", enabled = true, speed = 3, bezier = "ghostly", style = "slide" })
hl.animation({ leaf = "windowsMove", enabled = true, speed = 3, bezier = "snappy" })
hl.animation({ leaf = "border", enabled = true, speed = 8, bezier = "snappy" })
hl.animation({ leaf = "borderangle", enabled = true, speed = 25, bezier = "wobbly", style = "loop" })
hl.animation({ leaf = "fade", enabled = true, speed = 4, bezier = "ghostly" })
hl.animation({ leaf = "fadeSwitch", enabled = true, speed = 3, bezier = "snappy" })
hl.animation({ leaf = "fadeOut", enabled = true, speed = 2, bezier = "teleport" })
hl.animation({ leaf = "fadeIn", enabled = true, speed = 2, bezier = "snappy" })
hl.animation({ leaf = "workspaces", enabled = true, speed = 3, bezier = "teleport", style = "fade" })

local mainMod = "SUPER"
local tilingRecovery = dofile(os.getenv("HOME") .. "/.config/hypr/tiling-recovery.lua")
tilingRecovery.install()
-- Apps started via launch-here open on the workspace they were launched from.
local launchOrigin = dofile(os.getenv("HOME") .. "/.config/hypr/launch-origin.lua")
launchOrigin.install()

hl.bind(mainMod .. " + Q", hl.dsp.exec_cmd("/home/sergio/.local/bin/launch-here kitty"))
hl.bind(mainMod .. " + C", hl.dsp.window.close())
hl.bind(mainMod .. " + M", hl.dsp.exec_cmd("qs ipc call shell session"))
hl.bind(mainMod .. " + E", hl.dsp.exec_cmd("/home/sergio/.local/bin/launch-here thunar"))
hl.bind(mainMod .. " + F", hl.dsp.window.float({ action = "toggle" }))
hl.bind(mainMod .. " + R", hl.dsp.exec_cmd("qs ipc call shell launcher"))
-- Windows/PowerToys habit: Alt+Space opens the launcher straight into calculator mode.
hl.bind("ALT + SPACE", hl.dsp.exec_cmd("qs ipc call shell calculator"))
hl.bind(mainMod .. " + CTRL + R", function() tilingRecovery.manual() end)
hl.bind(mainMod .. " + V", hl.dsp.exec_cmd("qs ipc call shell clipboard"))
-- Remember the target before the picker takes keyboard focus. Coordinates
-- are logical, relative to the output, including at fractional scales.
hl.bind(mainMod .. " + period", function()
    local p, m, w = hl.get_cursor_pos(), hl.get_active_monitor(), hl.get_active_window()
    local x = p and m and math.floor(p.x - m.x) or -1
    local y = p and m and math.floor(p.y - m.y) or -1
    hl.exec_cmd(("qs ipc call shell emojiAt %d %d %s"):format(x, y, w and w.address or "none"))
end)
hl.bind(mainMod .. " + N", hl.dsp.exec_cmd("qs ipc call shell notifications"))
-- Thunderbird lives hidden on special:mail (see rule "thunderbird-main").
hl.bind(mainMod .. " + SHIFT + M", hl.dsp.exec_cmd("/home/sergio/.local/bin/mail-toggle"))
hl.bind(mainMod .. " + P", hl.dsp.window.pseudo())
hl.bind(mainMod .. " + J", hl.dsp.layout("togglesplit"))
hl.bind(mainMod .. " + A", hl.dsp.window.fullscreen())

hl.bind(mainMod .. " + left", hl.dsp.focus({ direction = "left" }))
hl.bind(mainMod .. " + right", hl.dsp.focus({ direction = "right" }))
hl.bind(mainMod .. " + up", hl.dsp.focus({ direction = "up" }))
hl.bind(mainMod .. " + down", hl.dsp.focus({ direction = "down" }))

-- Scoped workspaces: each monitor owns a range of 10, addressed by last
-- digit. WAM (main) 1-10, BNQ (vertical) 11-20, eDP-1 (laptop) 21-30,
-- Acer (desktop, top right) 31-40, Dell HDMI (desktop, bottom right) 41-50.
-- Bindings to a disconnected monitor are ignored by Hyprland, and the
-- helper falls back to base 0 for unknown monitors, so single-screen
-- setups (laptop-only) keep working with no special-casing.
for workspace = 1, 10 do
    hl.workspace_rule({ workspace = tostring(workspace), monitor = "desc:WAM OZDSP27IPS" })
end
for workspace = 11, 20 do
    hl.workspace_rule({ workspace = tostring(workspace), monitor = "desc:BNQ ZOWIE XL LCD <serial>" })
end
for workspace = 21, 30 do
    hl.workspace_rule({ workspace = tostring(workspace), monitor = "eDP-1" })
end
hl.workspace_rule({ workspace = "1", monitor = "desc:WAM OZDSP27IPS", default = true })
hl.workspace_rule({ workspace = "11", monitor = "desc:BNQ ZOWIE XL LCD <serial>", default = true })
for workspace = 31, 40 do
    hl.workspace_rule({ workspace = tostring(workspace), monitor = "desc:Acer Technologies EK240Y <serial>" })
end
for workspace = 41, 50 do
    hl.workspace_rule({ workspace = tostring(workspace), monitor = "desc:Dell Inc. DELL  E771p <serial>" })
end
hl.workspace_rule({ workspace = "21", monitor = "eDP-1", default = true })
hl.workspace_rule({ workspace = "31", monitor = "desc:Acer Technologies EK240Y <serial>", default = true })
hl.workspace_rule({ workspace = "41", monitor = "desc:Dell Inc. DELL  E771p <serial>", default = true })

for digit = 1, 10 do
    local key = digit % 10
    hl.bind(mainMod .. " + " .. key, hl.dsp.exec_cmd("/home/sergio/.local/bin/hypr-scoped-workspace focus " .. key))
    hl.bind(mainMod .. " + SHIFT + " .. key, hl.dsp.exec_cmd("/home/sergio/.local/bin/hypr-scoped-workspace move " .. key))
end

hl.bind(mainMod .. " + mouse_down", hl.dsp.focus({ workspace = "e+1" }))
hl.bind(mainMod .. " + mouse_up", hl.dsp.focus({ workspace = "e-1" }))
hl.bind(mainMod .. " + SHIFT + Q", hl.dsp.workspace.move({ monitor = "left" }))
hl.bind(mainMod .. " + SHIFT + E", hl.dsp.workspace.move({ monitor = "right" }))
hl.bind(mainMod .. " + mouse:272", hl.dsp.window.drag(), { mouse = true })
hl.bind(mainMod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true })
-- Enquadre (select/annotate/copy) where installed; grim+slurp fallback elsewhere.
hl.bind(mainMod .. " + SHIFT + S", hl.dsp.exec_cmd("sh -c '[ -x /home/sergio/.local/bin/enquadre ] && exec /home/sergio/.local/bin/enquadre --capture || exec /home/sergio/.local/bin/screenshot-area'"))
hl.bind(mainMod .. " + T", hl.dsp.exec_cmd("qs ipc call shell themePicker"))
hl.bind(mainMod .. " + I", hl.dsp.exec_cmd("hyprpicker -a"))
hl.bind(mainMod .. " + L", hl.dsp.exec_cmd("quickshell --daemonize --no-duplicate --path /home/sergio/.config/quickshell-lock"))
hl.bind(mainMod .. " + B", hl.dsp.exec_cmd("/home/sergio/.local/bin/launch-here firefox"))

hl.bind("XF86AudioRaiseVolume", hl.dsp.exec_cmd("qs ipc call osd volume up"), { repeating = true })
hl.bind("XF86AudioLowerVolume", hl.dsp.exec_cmd("qs ipc call osd volume down"), { repeating = true })
hl.bind("XF86AudioMute", hl.dsp.exec_cmd("qs ipc call osd volume mute"), { repeating = true })
hl.bind("XF86AudioPrev", hl.dsp.exec_cmd("playerctl previous"))
hl.bind("XF86AudioNext", hl.dsp.exec_cmd("playerctl next"))
hl.bind("XF86AudioPlay", hl.dsp.exec_cmd("playerctl play-pause"))
hl.bind("XF86MonBrightnessUp", hl.dsp.exec_cmd("qs ipc call osd brightness up"), { repeating = true })
hl.bind("XF86MonBrightnessDown", hl.dsp.exec_cmd("qs ipc call osd brightness down"), { repeating = true })

-- SUPER+SPACE toggles between Spanish keyboard and Japanese (Mozc); the
-- toggle script reports the resulting layout to the Quickshell OSD.
hl.bind(mainMod .. " + space", hl.dsp.exec_cmd("/home/sergio/.local/bin/keyboard-toggle"))

-- Hex (dictation). Hex registers its shortcuts through the global-shortcuts
-- portal, but Hyprland only fires a portal shortcut that the config binds to
-- `global`. The ids carry the key Hex was set to (see `hyprctl
-- globalshortcuts`); if you change a shortcut in Hex, update it here too.
-- Hold-to-talk works: `global` passes both the press and the release.
hl.bind("CTRL + space", hl.dsp.global("anomaly.hex:dictation-CTRL-space"))
hl.bind("CTRL + ALT + V", hl.dsp.global("anomaly.hex:paste-last-CTRL-ALT-v"))
hl.bind("F9", hl.dsp.global("anomaly.hex:capture-F9"))

hl.on("hyprland.start", function()
    hl.exec_cmd("sh -c '/home/sergio/.config/quickshell/build-shaders.sh; exec env LANG=en_US.UTF-8 quickshell --no-duplicate --path /home/sergio/.config/quickshell'")
    hl.exec_cmd("env LANG=en_US.UTF-8 quickshell --no-duplicate --path /home/sergio/.config/quickshell-idle")
    hl.exec_cmd("/usr/lib/polkit-kde-authentication-agent-1")
    hl.exec_cmd("awww-daemon")
    hl.exec_cmd("sh -c '[ -x /home/sergio/.local/bin/enquadre ] && exec /home/sergio/.local/bin/enquadre'")
    hl.exec_cmd("syncthing --no-browser")
    hl.exec_cmd("wl-paste --type text --watch /home/sergio/.local/bin/cliphist-store-text")
    hl.exec_cmd("wl-paste --type image --watch cliphist store")
    -- Keep the clipboard after the source app exits (Windows-like)
    hl.exec_cmd("wl-clip-persist --clipboard regular --selection-size-limit 67108864")
    hl.exec_cmd("fcitx5 -d --replace")
    -- Discord starts on the left portrait monitor (see rule "discord-left").
    hl.exec_cmd("discord --enable-blink-features=MiddleClickAutoscroll")  -- autoscroll
    -- awww only paints outputs that are connected when it is told to. A theme
    -- switch covers every active output, but monitors plugged in later (or
    -- not ready yet at daemon start) stay black -- which is how DP-3/DP-4
    -- ended up blank. Restore the cached per-output wallpapers once the
    -- daemon is up; monitor.added below covers hotplugs after that.
    -- wallpaper-restore falls back to re-applying the current theme when the
    -- cache is empty or stale, which otherwise left the screen black.
    hl.exec_cmd("/home/sergio/.local/bin/wallpaper-restore")
    -- XWayland primary = Ozone 1440p, so Wine/Proton games default to it.
    hl.exec_cmd("/home/sergio/.local/bin/xwayland-primary")
end)

-- A newly connected monitor gets whatever it last showed (usually black),
-- so repaint it from the daemon's per-output cache. Unknown-output errors
-- are aww's normal "nothing to do" answer, not a failure.
hl.on("monitor.added", function()
    hl.exec_cmd("awww restore")
    hl.exec_cmd("/home/sergio/.local/bin/xwayland-primary")
end)

-- World of Warcraft (Battle.net shortcut in Steam, appid 3366471232):
-- always fullscreen on the Ozone.
hl.window_rule({
    name = "wow-fullscreen",
    match = { class = "^steam_app_3366471232$", title = "^World of Warcraft$" },
    monitor = "desc:WAM OZDSP27IPS",
    fullscreen = true,
})

-- Tiled clients can echo Hyprland's maximized protocol state back as a
-- maximize request. Keep maximization under compositor keybind control.
hl.window_rule({
    name = "tiled-client-maximize",
    match = { float = false },
    suppress_event = "maximize",
})

-- Discord always on workspace 11, which lives on the left portrait monitor.
hl.window_rule({
    name = "discord-left",
    match = { class = "^discord$" },
    workspace = "11 silent",
})

-- Steam's toasts are XWayland windows with absolute coordinates, so they
-- land at x=0 (the BenQ). Pin them to the bottom-right of the main screen,
-- clear of the Quickshell frame (12 px border + rounded inner corner, drawn on
-- a layer above windows): 32 px = 12 border + 20 gap.
hl.window_rule({
    name = "steam-toasts",
    match = { class = "^steam$", title = "^notificationtoasts_.*" },
    float = true,
    no_initial_focus = true,
    monitor = "desc:WAM OZDSP27IPS",
    move = "monitor_w-window_w-32 monitor_h-window_h-32",
})

hl.window_rule({
    name = "file-upload",
    match = { title = "File Upload" },
    float = true,
    size = "600 600",
    center = true,
})

-- Keep at 1.0. Hyprland's opacity dims the WHOLE window, glyphs included,
-- which washes text out. Translucency lives in kitty instead
-- (background_opacity + transparent_background_colors in kitty.conf): only
-- the background goes translucent and the glyphs stay opaque. Hyprland's blur
-- still shows behind kitty's alpha, so the look is the same without the wash.
hl.window_rule({
    name = "kitty-opacity",
    match = { class = "kitty" },
    opacity = "1.0 1.0",
})

hl.window_rule({
    name = "thunar-opacity",
    match = { class = "thunar" },
    opacity = "0.95 0.95",
})

-- Centro de control: ventana flotante centrada.
hl.window_rule({
    name = "control-center",
    match = { class = "^control-center$" },
    float = true,
    size = "1180 780",
    center = true,
})

hl.window_rule({
    name = "calculadora",
    match = { title = "Calculadora" },
    float = true,
    size = "400 700",
})

hl.window_rule({
    name = "control-volumen",
    match = { title = "Control de volumen" },
    float = true,
    size = "750 400",
    move = "1100 60",
})

-- Anything fullscreen (a game, a video) keeps the screens on and the session
-- unlocked: Hyprland holds an idle inhibitor while the window is fullscreen,
-- and quickshell-idle's IdleMonitors respect inhibitors. Needed because gamepad
-- input never reaches the compositor and Proton/XWayland games' screensaver
-- inhibit requests go nowhere.
hl.window_rule({
    name = "fullscreen-idle-inhibit",
    match = { class = ".*" },
    idle_inhibit = "fullscreen",
})

-- Browsers never get VRR. With vrr = 2 on the Ozone, fullscreen video (24/30
-- fps) dropped the IPS panel into low-refresh FreeSync and it flickered at the
-- edges. Games keep VRR.
hl.window_rule({
    name = "browser-no-vrr",
    match = { class = "^(helium|chromium|brave-browser|firefox|zen)$" },
    no_vrr = true,
})

hl.window_rule({
    name = "file-operation-progress",
    match = { title = "Progreso de las operaciones de archivo" },
    float = true,
})

hl.window_rule({
    name = "wants-to-open",
    match = { title = ".*wants to open.*" },
    float = true,
    move = "50 75",
})

hl.window_rule({
    name = "wants-to-save",
    match = { title = ".*wants to save.*" },
    float = true,
    move = "50 75",
})

-- Cutout Cam's control panel: a Helium app window
-- (`helium-browser --app=http://127.0.0.1:8710/`) parked on special:cutoutcam, so
-- the owner's cutout-cam-panel script (not included) shows and hides it.
hl.window_rule({
    name = "cutout-cam-panel",
    match = { class = ".*-127\\.0\\.0\\.1__.*" },
    float = true,
    size = "1240 900",
    center = true,
    workspace = "special:cutoutcam silent",
})

-- Thunderbird's main window maps out of sight on special:mail (never shown as
-- an overlay): the background instance (thunderbird-daemon.service) keeps
-- notifications flowing without a window on screen. ~/.local/bin/mail-toggle
-- (Super+Shift+M, the bar's mail icon, the app launcher) moves it onto the
-- current workspace as a normal tiled window and parks it back. Matched on the
-- initial title so compose/address-book windows open normally.
hl.window_rule({
    name = "thunderbird-main",
    match = { initial_class = "^org\\.mozilla\\.Thunderbird$", initial_title = "^Mozilla Thunderbird$" },
    workspace = "special:mail silent",
})

-- Hyperion shell surfaces: translucent panes lit by whatever is behind them.
for _, namespace in ipairs({
    "hyperion-bar",
    "hyperion-launcher",
    "hyperion-popover",
    "hyperion-osd",
    "hyperion-toast",
}) do
    hl.layer_rule({
        name = "blur-" .. namespace,
        match = { namespace = namespace },
        blur = true,
        -- Only the cards themselves frost; the transparent dismiss layer
        -- behind a popover must stay clear.
        ignore_alpha = 0.5,
    })
end
