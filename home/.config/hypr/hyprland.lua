-- Theme palette, symlinked per theme by switch-theme.sh. pcall guards a
-- fresh clone (no theme applied yet): dofile would hard-error and abort the
-- whole config; falling back to {} keeps Hyprland defaults (borderSize has
-- an `or` below, nil borders = Hyprland defaults).
local ok, theme = pcall(dofile, os.getenv("HOME") .. "/.config/hypr/themes.d/current-theme.lua")
if not ok then theme = {} end

-- Unspecified outputs use Hyprland's preferred mode and automatic layout.
-- The optional local file is never installed or overwritten by install.sh.
local localPath = os.getenv("HOME") .. "/.config/hypr/local.lua"
local settings = {}
local file = io.open(localPath, "r")
if file then
    file:close()
    local loaded, result = pcall(dofile, localPath)
    if not loaded then
        print("Could not load " .. localPath .. ": " .. tostring(result))
    elseif type(result) == "table" then
        settings = result
    end
end

-- Respect XKB settings from the session or localectl. A console keymap is
-- only a fallback when its name matches a real XKB layout.
local function keyboardLayout()
    local layout = os.getenv("XKB_DEFAULT_LAYOUT")
    if layout and layout ~= "" then return layout end
    local x11 = io.open("/etc/X11/xorg.conf.d/00-keyboard.conf")
    if x11 then
        local xkb = x11:read("*a"):match('Option%s+"XkbLayout"%s+"([^"]+)"')
        x11:close()
        if xkb then return xkb end
    end
    local console = io.open("/etc/vconsole.conf")
    if console then
        local data = "\n" .. console:read("*a")
        console:close()
        local xkb = data:match('\nXKBLAYOUT="?([%a,]+)')
        if xkb then return xkb end
        local keymap = data:match('\nKEYMAP="?([%w_%-]+)')
        if keymap == "uk" then return "gb" end
        if keymap == "la-latin1" then return "latam" end
        local symbols = keymap and io.open("/usr/share/X11/xkb/symbols/" .. keymap)
        if symbols then symbols:close(); return keymap end
    end
    return (os.getenv("LANG") or ""):match("^es_ES") and "es" or "us"
end
hl.env("XCURSOR_SIZE", "24")
hl.env("QS_ICON_THEME", "Papirus-Dark")

hl.config({
    input = {
        kb_layout = settings.layout or keyboardLayout(),
        kb_variant = settings.variant or os.getenv("XKB_DEFAULT_VARIANT") or "",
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
    misc = {
        disable_splash_rendering = true,
        disable_hyprland_logo = true,
        -- Middle click (wheel button) no longer pastes the primary selection.
        -- Middle click itself still works (open link in new tab, close tab...).
        middle_click_paste = false,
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
hl.bind(mainMod .. " + P", hl.dsp.window.pseudo())
hl.bind(mainMod .. " + J", hl.dsp.layout("togglesplit"))
hl.bind(mainMod .. " + A", hl.dsp.window.fullscreen())

hl.bind(mainMod .. " + left", hl.dsp.focus({ direction = "left" }))
hl.bind(mainMod .. " + right", hl.dsp.focus({ direction = "right" }))
hl.bind(mainMod .. " + up", hl.dsp.focus({ direction = "up" }))
hl.bind(mainMod .. " + down", hl.dsp.focus({ direction = "down" }))

-- A common set of workspaces on any number of screens.
for workspace = 1, 10 do
    local key = workspace % 10
    hl.bind(mainMod .. " + " .. key, hl.dsp.focus({ workspace = workspace }))
    hl.bind(mainMod .. " + SHIFT + " .. key, hl.dsp.window.move({ workspace = workspace }))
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
local browser = settings.browser
if not browser then
    local firefox = io.open("/usr/bin/firefox")
    if firefox then firefox:close(); browser = "firefox" end
end
if browser then hl.bind(mainMod .. " + B", hl.dsp.exec_cmd("/home/sergio/.local/bin/launch-here " .. browser)) end

hl.bind("XF86AudioRaiseVolume", hl.dsp.exec_cmd("qs ipc call osd volume up"), { repeating = true })
hl.bind("XF86AudioLowerVolume", hl.dsp.exec_cmd("qs ipc call osd volume down"), { repeating = true })
hl.bind("XF86AudioMute", hl.dsp.exec_cmd("qs ipc call osd volume mute"), { repeating = true })
hl.bind("XF86AudioPrev", hl.dsp.exec_cmd("playerctl previous"))
hl.bind("XF86AudioNext", hl.dsp.exec_cmd("playerctl next"))
hl.bind("XF86AudioPlay", hl.dsp.exec_cmd("playerctl play-pause"))
hl.bind("XF86MonBrightnessUp", hl.dsp.exec_cmd("qs ipc call osd brightness up"), { repeating = true })
hl.bind("XF86MonBrightnessDown", hl.dsp.exec_cmd("qs ipc call osd brightness down"), { repeating = true })

hl.on("hyprland.start", function()
    hl.exec_cmd("sh -c '/home/sergio/.config/quickshell/build-shaders.sh; exec quickshell --no-duplicate --path /home/sergio/.config/quickshell'")
    hl.exec_cmd("quickshell --no-duplicate --path /home/sergio/.config/quickshell-idle")
    hl.exec_cmd("/usr/lib/polkit-kde-authentication-agent-1")
    hl.exec_cmd("awww-daemon")
    hl.exec_cmd("wl-paste --type text --watch /home/sergio/.local/bin/cliphist-store-text")
    hl.exec_cmd("wl-paste --type image --watch cliphist store")
    -- Keep the clipboard after the source app exits (Windows-like)
    hl.exec_cmd("wl-clip-persist --clipboard regular --selection-size-limit 67108864")
    hl.exec_cmd("/home/sergio/.local/bin/wallpaper-restore")
end)

hl.on("monitor.added", function()
    hl.exec_cmd("/home/sergio/.local/bin/wallpaper-restore")
end)

-- Tiled clients can echo Hyprland's maximized protocol state back as a
-- maximize request. Keep maximization under compositor keybind control.
hl.window_rule({
    name = "tiled-client-maximize",
    match = { float = false },
    suppress_event = "maximize",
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
