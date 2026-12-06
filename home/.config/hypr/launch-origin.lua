-- launch-origin: windows of a program started with ~/.local/bin/launch-here
-- open on the workspace it was launched from, not the one active when the
-- window finally appears (e.g. Steam: loading widget, then the main window).
--
-- On window.open: walk the window's pid up its parent chain looking for a
-- launch-here record (<= TTL seconds old). If found:
--   * if another window of the same launch is still open, follow it to its
--     current workspace (you may have moved it on purpose);
--   * otherwise use the workspace recorded at launch.
-- The window is only moved when it landed on the active workspace (= default
-- placement). Windows that a rule sent elsewhere (Discord -> 11,
-- Thunderbird -> special:mail, ...) and special workspaces are left alone.

local TTL = 90
local DIR = (os.getenv("XDG_RUNTIME_DIR") or "/run/user/1000") .. "/launch-here"

-- root pid -> list of window addresses opened by that launch (in memory only)
local launched = {}

local function readFile(path)
    local f = io.open(path, "r")
    if not f then return nil end
    local s = f:read("*a")
    f:close()
    return s
end

local function parentOf(pid)
    local stat = readFile("/proc/" .. pid .. "/stat")
    if not stat then return nil end
    -- comm may contain spaces/parens: ppid is the 2nd field after the last ')'
    return tonumber(stat:match(".*%)%s+%S+%s+(%d+)"))
end

-- Returns root pid and recorded workspace id of the launch owning `pid`.
local function findLaunch(pid)
    local now = os.time()
    for _ = 1, 64 do
        if not pid or pid <= 1 then return nil end
        local path = DIR .. "/" .. pid
        local rec = readFile(path)
        if rec then
            local ws, t = rec:match("^(%d+)%s+(%d+)")
            ws, t = tonumber(ws), tonumber(t)
            if ws and t and now - t <= TTL then return pid, ws end
            os.remove(path) -- expired or garbage (pid may have been reused)
            launched[pid] = nil
            return nil
        end
        pid = parentOf(pid)
    end
    return nil
end

-- Current workspace of a still-open sibling window of this launch, if any.
local function siblingWorkspace(root, self)
    local addrs = launched[root]
    if not addrs then return nil end
    local open = {}
    for _, w in ipairs(hl.get_windows()) do open[w.address] = w end
    for i = #addrs, 1, -1 do
        local w = open[addrs[i]]
        if w and w.address ~= self and w.workspace and not w.workspace.special then
            return w.workspace.id
        end
    end
    return nil
end

local function place(window)
    if not window or not window.pid or window.pid <= 1 then return end
    local root, origin = findLaunch(window.pid)
    if not root then return end

    local target = siblingWorkspace(root, window.address) or origin
    launched[root] = launched[root] or {}
    table.insert(launched[root], window.address)

    local ws = window.workspace
    local active = hl.get_active_workspace()
    if not ws or ws.special or not active or ws.id ~= active.id then return end
    if not target or target == ws.id then return end

    hl.dispatch(hl.dsp.window.move({ workspace = tostring(target), window = window, follow = false }))
end

local function install()
    hl.on("window.open", function(window)
        -- Never let a bug here break window mapping.
        local ok, err = pcall(place, window)
        if not ok then
            hl.exec_cmd("logger -t launch-origin '" .. tostring(err):gsub("'", "") .. "'")
        end
    end)
end

return { install = install, find = findLaunch }
