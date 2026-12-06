-- Hyprland 0.56.x can occasionally map a dwindle tile over an existing one.
-- Check goal geometry after mapping, then remove/reinsert the overlapping tile.
-- Floating windows, groups, special workspaces and true fullscreen are
-- intentional overlaps. A second tile should instead exit maximization.
local function notify(message)
    -- Messages are fixed strings owned by this module.
    hl.exec_cmd("notify-send -a 'Hyprland recovery' 'Tiling recovery' '" .. message .. "'")
end

local function retile(window)
    -- Unlike a config reload, this changes the dwindle tree itself, just as
    -- opening/closing another tile does. Explicit actions ensure it ends tiled.
    local floated = hl.dispatch(hl.dsp.window.float({ window = window, action = "enable" }))
    if not floated.ok then
        notify("Hyprland could not remove the window from the tiled layout.")
        return false
    end
    local tiled = hl.dispatch(hl.dsp.window.float({ window = window, action = "disable" }))
    if not tiled.ok or window.floating then
        notify("Hyprland could not re-tile the window. Use Super+F to restore tiling.")
        return false
    end
    return true
end

local function preventMaximizedTakeover(window)
    if not window or not window.mapped or window.floating or window.hidden or window.group then
        return false
    end
    local workspace = window.workspace
    if not workspace or workspace.special or workspace.tiled_layout ~= "dwindle" then
        return false
    end
    local fullscreen = workspace.fullscreen_window
    -- Mode 1 is maximized; mode 2 is true fullscreen (e.g. a game or video).
    if not fullscreen or fullscreen.fullscreen ~= 1 then return false end

    local count = 0
    for _, tile in ipairs(hl.get_windows({ workspace = workspace, floating = false, mapped = true })) do
        if not tile.hidden and not tile.group then count = count + 1 end
    end
    if count < 2 then return false end

    local result = hl.dispatch(hl.dsp.window.fullscreen_state({
        window = fullscreen, internal = 0, client = 0, action = "set"
    }))
    return result.ok
end

local function repairOverlappingTiles()
    local tiles = {}
    for _, window in ipairs(hl.get_windows({ floating = false, mapped = true })) do
        local workspace = window.workspace
        if workspace and workspace.active and not workspace.special
            and workspace.tiled_layout == "dwindle" and not workspace.has_fullscreen
            and not window.hidden and not window.group and window.fullscreen == 0 then
            for _, other in ipairs(tiles) do
                if other.workspace.id == workspace.id then
                    local a, b = window.at, other.at
                    local sa, sb = window.size, other.size
                    local overlapX = math.min(a.x + sa.x, b.x + sb.x) - math.max(a.x, b.x)
                    local overlapY = math.min(a.y + sa.y, b.y + sb.y) - math.max(a.y, b.y)
                    if overlapX > 2 and overlapY > 2 then
                        if not retile(window) then return false end
                        notify("Reinserted the overlapping window into the tiled layout.")
                        return true
                    end
                end
            end
            tiles[#tiles + 1] = window
        end
    end
    return false
end

local function manualRecovery(window)
    window = window or hl.get_active_window()
    if not window or not window.workspace then
        notify("No focused window to repair.")
        return false
    end
    local workspace = window.workspace
    if window.floating or window.group or workspace.special or workspace.tiled_layout ~= "dwindle" then
        notify("Focus an ungrouped tiled window on a normal dwindle workspace.")
        return false
    end
    if workspace.has_fullscreen then
        local fullscreen = workspace.fullscreen_window
        if not fullscreen then
            notify("Hyprland reports fullscreen but could not identify its window.")
            return false
        end
        local cleared = hl.dispatch(hl.dsp.window.fullscreen_state({
            window = fullscreen, internal = 0, client = 0, action = "set"
        }))
        if not cleared.ok then
            notify("Hyprland could not clear fullscreen on this workspace.")
            return false
        end
    end
    if not retile(window) then return false end
    notify("Reinserted the focused window into the tiled layout.")
    return true
end

local function install()
    hl.on("window.open", function(window)
        -- This runs at the end of mapping, before the next rendered frame.
        preventMaximizedTakeover(window)
        hl.timer(function()
            -- Also catch a late client maximization request during startup.
            preventMaximizedTakeover(window)
            repairOverlappingTiles()
        end, { timeout = 500, type = "oneshot" })
    end)
end

return {
    check = repairOverlappingTiles,
    prevent = preventMaximizedTakeover,
    manual = manualRecovery,
    install = install
}
