-- Hammerspoon config mirroring the SUPER (⌘) binds from hypr/hyprland.lua.
-- Target: Hammerspoon 1.1.1 on macOS 26 (spaces are integer IDs, no
-- :visibleFrame, no window :level). Reload: menu bar icon → Reload.
-- Not a WM: no borders, no master layout, no always-on-top
-- (float = excluded from the tiler).
-- Left-hand / system letters (qwert, zxcvb, a/s/d) are intentionally not
-- ported — ⌘ is the macOS app modifier, so they would steal editing keys.
require("hs.ipc") -- enables the `hs` CLI for diagnostics (hs -c '...')
-- per-machine
local apps = {
	terminal = "Alacritty",
	fileManager = "Finder", -- hyprland uses strata (Linux-only)
	browser = "Zen",
	obsidian = "Obsidian",
}
local ALACRITTY = "/Applications/Alacritty.app/Contents/MacOS/alacritty"
local mod = { "cmd" } -- SUPER == Command
local GAP = 3
local ANIM = 0.15
local MENUBAR = 25 -- top inset; bump for a taller menu bar
local FFM_ENABLED = true -- focus follows mouse (Hyprland input.follow_mouse=1)
local FFM_DELAY = 0 -- dwell (s) before hovering focuses a window; 0 = Hyprland-exact, focus on first move across a boundary

hs.window.animationDuration = ANIM

-- hs.mouse.absolutePosition flips between a callable table and a plain
-- function across loads; normalize reads through this helper.
local function mousePos()
	local p = hs.mouse.absolutePosition
	if type(p) == "function" then
		return p()
	end
	return p
end

-- Diagnostics for launch relocation (see Launch-on-current-Space below).
-- Defined here, before dragWindowToSpace: a local defined later in the
-- file is not in scope inside earlier functions.
_relocDebug = _relocDebug or {}
local function relocLog(msg)
	_relocDebug[#_relocDebug + 1] = string.format("%.3f %s", hs.timer.secondsSinceEpoch(), msg)
	if #_relocDebug > 200 then
		table.remove(_relocDebug, 1)
	end
end

-- launchers. Search is ⌘F (Hyprland SUPER+f -> fuzzel); ⌘Space is
-- swallowed below so Spotlight only opens via ⌘F. Native and untouched:
-- ⌘⇧4 screenshot, Ctrl+Cmd+F fullscreen, ⌘M minimize.
-- Left-hand (qwert/zxcvb) and system (a/s/d) letters are deliberately NOT
-- ported: on macOS ⌘ is the app modifier, so they would steal
-- quit/undo/copy/paste/save/find. Numbers (Lower layer) cover workspaces.
local function launch(name)
	hs.application.launchOrFocus(name)
end
local function newTerminal()
	local cmd = ALACRITTY .. " msg create-window"
	if hs.application.find(apps.terminal) then
		pcall(hs.execute, cmd)
	else
		launch(apps.terminal)
	end
end
hs.hotkey.bind({ "cmd", "shift" }, "y", function() -- close focused window
	local w = hs.window.focusedWindow()
	if w then w:close() end
end)
hs.hotkey.bind({ "cmd", "shift" }, "u", newTerminal)
hs.hotkey.bind({ "cmd", "shift" }, "i", function() launch(apps.browser) end)
hs.hotkey.bind({ "cmd", "shift" }, "o", function() launch(apps.fileManager) end)
hs.hotkey.bind({ "cmd", "shift" }, "p", function() launch(apps.obsidian) end)
hs.hotkey.bind(mod, "f", function() -- app search, Hyprland SUPER+f: synthetic
	-- ⌘Space gives Spotlight's native open/close toggle. ⌘Space itself is
	-- remapped to ⌘F at the system level (symbolic hotkey 64), so this
	-- bind is the fallback until the next login.
	hs.eventtap.keyStroke({ "cmd" }, "space")
end)
hs.hotkey.bind(mod, "escape", function() -- lock (Hyprland SUPER+Escape)
	hs.caffeinate.lockScreen()
end)
hs.hotkey.bind({ "cmd", "shift" }, "m", function() -- shut down
	hs.osascript.applescript('tell application "System Events" to shut down')
end)

-- tiler: N managed windows = N equal columns (1 window = full, i.e.
-- hyprland's fullscreen_on_one_column); floating windows stay put
local floating = {} -- window ids excluded from tiling
local SYSTEM_APPS = { -- windows that must never be tiled
	["Notification Center"] = true, -- macOS/iPhone notification banners
	["UserNotificationCenter"] = true, -- older name for the same
	["Spotlight"] = true, -- macOS ⌘Space search bar
}

local appNameCache = {} -- window id -> app name (a window's app never changes)
local function isManaged(w)
	local name = appNameCache[w:id()]
	if name == nil then
		local a = w.application and w:application()
		name = a and a:name() or false
		appNameCache[w:id()] = name
	end
	if name and SYSTEM_APPS[name] then
		return false
	end
	return w:isStandard() -- exclude app popovers (Control Center, brightness/volume/battery, WiFi)
		and w:isVisible() and not w:isMinimized() and not floating[w:id()]
		and w:id() ~= 0 -- skip the desktop background window
end

local managedFilter = hs.window.filter.new(function(w)
	return w ~= nil and isManaged(w)
end)
-- managed windows on the CURRENT space of each display (the filter also
-- sees windows on other spaces; windowSpaces tells us where they really are).
-- Cached for 0.1s: windowSpaces() is an AX call, and scheduleTile + tileNow
-- + candidates would otherwise re-query every window three times per event.
local winCacheT, winCacheWins = 0, nil
local function managedWindows()
	local now = hs.timer.secondsSinceEpoch()
	if winCacheWins and now - winCacheT < 0.1 then
		return winCacheWins
	end
	local here = {}
	for _, sid in pairs(hs.spaces.activeSpaces() or {}) do
		here[sid] = true
	end
	local out = {}
	for _, w in ipairs(managedFilter:getWindows()) do
		local ws = hs.spaces.windowSpaces(w:id())
		local onCur = #ws == 0 -- unknown space membership: keep current behavior
		for _, sid in ipairs(ws) do
			if here[sid] then
				onCur = true
				break
			end
		end
		if onCur then
			out[#out + 1] = w
		end
	end
	winCacheT, winCacheWins = now, out
	return out
end

local function center(w)
	local f = w:frame()
	return { x = f.x + f.w / 2, y = f.y + f.h / 2 }
end

local function frameContains(f, p)
	return p.x >= f.x and p.x < f.x + f.w and p.y >= f.y and p.y < f.y + f.h
end

local function screenOfPoint(p)
	for _, s in ipairs(hs.screen.allScreens()) do
		if frameContains(s:frame(), p) then
			return s
		end
	end
	return hs.screen.primaryScreen()
end

local function screenOf(w)
	return screenOfPoint(center(w))
end

local function setKey(wins)
	local ids = {}
	for _, w in ipairs(wins) do
		ids[#ids + 1] = tostring(w:id())
	end
	table.sort(ids)
	return table.concat(ids, ",")
end

local function tileRect(screen)
	local f = screen:frame()
	return { x = f.x, y = f.y + MENUBAR, w = f.w, h = f.h - MENUBAR }
end

local function targetFrames(screen, n)
	local f = tileRect(screen)
	if n == 1 then
		return { f }
	end
	local colw = (f.w - (n - 1) * GAP) / n
	local frames = {}
	for i = 1, n do
		frames[i] = { x = f.x + (i - 1) * (colw + GAP), y = f.y, w = colw, h = f.h }
	end
	return frames
end

local function frameSettled(a, b)
	return math.abs(a.x - b.x) <= 1 and math.abs(a.y - b.y) <= 1
		and math.abs(a.w - b.w) <= 1 and math.abs(a.h - b.h) <= 1
end

local function tileNow()
	local groups = {}
	for _, w in ipairs(managedWindows()) do
		-- one frame() per window: derive the screen from it, sort by it,
		-- and reuse it for the settled check instead of re-querying AX
		local f = w:frame()
		local s = screenOfPoint({ x = f.x + f.w / 2, y = f.y + f.h / 2 })
		-- key by screen id: screen userdata is not identity-stable
		local g = groups[s:id()] or { screen = s, wins = {} }
		groups[s:id()] = g
		g.wins[#g.wins + 1] = { w = w, f = f }
	end
	for _, g in pairs(groups) do
		table.sort(g.wins, function(a, b) return a.f.x < b.f.x end)
		local frames = targetFrames(g.screen, #g.wins)
		for i, e in ipairs(g.wins) do
			if not frameSettled(e.f, frames[i]) then
				e.w:move(frames[i])
			end
		end
	end
end

-- re-tile only when the managed SET changes; the 0.5s poll covers
-- windowCreated events the filter drops for windows invisible at birth.
-- Trailing debounce: a burst of events resets the timer, so the tile runs
-- 0.1s after the LAST event (not mid-animation after the first), and
-- lastSet advances on success only, so a failed tile retries next tick.
local lastSet, tilingPaused = nil, false
local tileTimer = nil
local function scheduleTile()
	if tilingPaused then
		return
	end
	if tileTimer then
		tileTimer:stop()
	end
	tileTimer = hs.timer.doAfter(0.1, function()
		tileTimer = nil
		local k = setKey(managedWindows())
		if k ~= lastSet and pcall(tileNow) then
			lastSet = k
		end
	end)
end

for _, e in ipairs({ "windowCreated", "windowDestroyed", "windowMinimized", "windowUnminimized", "windowMoved" }) do
	managedFilter:subscribe(hs.window.filter[e], scheduleTile)
end
hs.timer.doEvery(0.5, scheduleTile)
hs.screen.watcher.new(scheduleTile)
hs.timer.doAfter(0.5, scheduleTile) -- tile what's already open on load/reload
hs.hotkey.bind({ "cmd", "ctrl" }, "R", tileNow) -- force re-tile

-- focus & move: vim keys, wraps horizontally (hyprland: SUPER+hjkl / +SHIFT)
local function overlap(a, b)
	local x = math.min(a.x + a.w, b.x + b.w) - math.max(a.x, b.x)
	local y = math.min(a.y + a.h, b.y + b.h) - math.max(a.y, b.y)
	return math.max(0, x), math.max(0, y)
end

-- candidates on the same screen as c, each with its frame captured once
-- (frame() is an AX call; pick/edgeWrap reuse it instead of re-querying)
local function candidates(c)
	local cf = c:frame()
	local cs = screenOfPoint({ x = cf.x + cf.w / 2, y = cf.y + cf.h / 2 })
	local out = {}
	for _, w in ipairs(managedWindows()) do
		if w:id() ~= c:id() then
			local f = w:frame()
			if screenOfPoint({ x = f.x + f.w / 2, y = f.y + f.h / 2 }):id() == cs:id() then
				out[#out + 1] = { w = w, f = f }
			end
		end
	end
	return out, cf
end

-- best window strictly in the dx/dy direction; score = distance minus overlap
local function pick(cands, cf, dx, dy)
	local best, bestScore
	for _, e in ipairs(cands) do
		local f = e.f
		local ok = (dx > 0 and f.x >= cf.x + cf.w - 2)
			or (dx < 0 and f.x + f.w <= cf.x + 2)
			or (dy > 0 and f.y >= cf.y + cf.h - 2)
			or (dy < 0 and f.y + f.h <= cf.y + 2)
		if ok then
			local ox, oy = overlap(f, cf)
			local dist = (dx ~= 0) and math.abs(f.x - cf.x) or math.abs(f.y - cf.y)
			local score = dist - (dx ~= 0 and oy or ox)
			if not best or score < bestScore then
				best, bestScore = e.w, score
			end
		end
	end
	return best
end

-- nothing in that direction: wrap to the outermost column/row
local function edgeWrap(cands, dx, dy)
	local best, bestF
	for _, e in ipairs(cands) do
		if not best then
			best, bestF = e.w, e.f
		elseif dx > 0 then
			if e.f.x < bestF.x then best, bestF = e.w, e.f end
		elseif dx < 0 then
			if e.f.x > bestF.x then best, bestF = e.w, e.f end
		elseif dy > 0 then
			if e.f.y > bestF.y then best, bestF = e.w, e.f end
		else
			if e.f.y < bestF.y then best, bestF = e.w, e.f end
		end
	end
	return best
end

local function focusIn(dx, dy)
	local c = hs.window.focusedWindow()
	if not c then
		return
	end
	local cands, cf = candidates(c)
	local t = pick(cands, cf, dx, dy) or (dx ~= 0 and edgeWrap(cands, dx, dy))
	if t then
		t:focus()
	end
end

local function moveIn(dx, dy) -- swap frames with the target
	local c = hs.window.focusedWindow()
	if not c then
		return
	end
	local cands, cf = candidates(c)
	local t = pick(cands, cf, dx, dy)
	if t then
		c:move(t:frame())
		t:move(cf)
	end
end

local DIRS = { h = { -1, 0 }, l = { 1, 0 }, k = { 0, -1 }, j = { 0, 1 } }
for key, d in pairs(DIRS) do
	hs.hotkey.bind(mod, key, function() focusIn(d[1], d[2]) end)
	hs.hotkey.bind({ "cmd", "shift" }, key, function() moveIn(d[1], d[2]) end)
end

-- scrolling-layout stand-ins: no view to scroll in an equal-column tiler,
-- so ,/. move focus prev/next column and [ ] move the focused window one
-- slot left/right in tile order (Hyprland SUPER+,/. and SUPER+[ ]).
hs.hotkey.bind(mod, ",", function() focusIn(-1, 0) end)
hs.hotkey.bind(mod, ".", function() focusIn(1, 0) end)
hs.hotkey.bind(mod, "[", function() moveIn(-1, 0) end)
hs.hotkey.bind(mod, "]", function() moveIn(1, 0) end)

-- cycle column widths (Hyprland SUPER+R / SUPER+SHIFT+R, 0.333/0.5/0.667/1.0).
-- Only meaningful with 2 windows on the focused screen: the focused window
-- takes the preset fraction, the other takes the remainder. Any later
-- set change re-tiles back to equal columns.
local widthPresets = { 0.333, 0.5, 0.667, 1.0 }
local widthIdx = 2
local function cycleWidth(dir)
	local c = hs.window.focusedWindow()
	if not c then
		return
	end
	local wins = {}
	for _, w in ipairs(managedWindows()) do
		if screenOf(w):id() == screenOf(c):id() then
			wins[#wins + 1] = w
		end
	end
	table.sort(wins, function(a, b) return a:frame().x < b:frame().x end)
	if #wins ~= 2 then
		return
	end
	widthIdx = ((widthIdx - 1 + dir) % #widthPresets) + 1
	local f = tileRect(screenOf(c))
	local focusedW = (f.w - GAP) * widthPresets[widthIdx]
	local leftW = wins[1]:id() == c:id() and focusedW or (f.w - GAP - focusedW)
	wins[1]:move({ x = f.x, y = f.y, w = leftW, h = f.h })
	wins[2]:move({ x = f.x + leftW + GAP, y = f.y, w = f.w - GAP - leftW, h = f.h })
end
hs.hotkey.bind(mod, "r", function() cycleWidth(1) end)
hs.hotkey.bind({ "cmd", "shift" }, "r", function() cycleWidth(-1) end)

-- move focused window to the other monitor (hyprland: SUPER+ALT+h/l)
local function screenInDirection(current, dir)
	local cf = current:frame()
	local best, bestDist
	for _, s in ipairs(hs.screen.allScreens()) do
		if s:id() ~= current:id() then
			local f = s:frame()
			-- 100pt tolerance so near-vertical arrangements still resolve
			local d = (dir > 0) and (f.x - (cf.x + cf.w)) or (cf.x - (f.x + f.w))
			if d > -100 and (not best or d < bestDist) then
				best, bestDist = s, d
			end
		end
	end
	return best
end

local function moveScreen(dir)
	local c = hs.window.focusedWindow()
	if not c then
		return
	end
	local t = screenInDirection(screenOf(c), dir)
	if t then
		c:move(tileRect(t))
		tileNow()
	end
end
hs.hotkey.bind({ "cmd", "alt" }, "h", function() moveScreen(-1) end)
hs.hotkey.bind({ "cmd", "alt" }, "l", function() moveScreen(1) end)

-- scratch terminal (Hyprland SUPER+Return, special:term): a dedicated
-- Alacritty window, minimized/unminimized on toggle. ⌘⇧U still makes a
-- fresh window; this one remembers its window id across toggles.
local scratchId = nil
local function scratchWindow()
	if not scratchId then
		return nil
	end
	local ok, w = pcall(hs.window.get, scratchId)
	if not ok or not w then
		scratchId = nil
		return nil
	end
	return w
end
hs.hotkey.bind(mod, "return", function()
	local w = scratchWindow()
	if w then
		local fw = hs.window.focusedWindow()
		if w:isMinimized() then
			w:unminimize()
			w:focus()
		elseif fw and fw:id() == w:id() then
			w:minimize()
		else
			w:focus()
		end
		return
	end
	local before = {}
	local app = hs.application.find(apps.terminal)
	if app then
		for _, ww in ipairs(app:allWindows()) do
			before[ww:id()] = true
		end
		pcall(hs.execute, ALACRITTY .. " msg create-window")
	else
		launch(apps.terminal)
	end
	hs.timer.doAfter(app and 0.7 or 1.2, function()
		local a = hs.application.find(apps.terminal)
		if a then
			for _, ww in ipairs(a:allWindows()) do
				if not before[ww:id()] then
					scratchId = ww:id()
					ww:focus()
					break
				end
			end
		end
	end)
end)

-- toggle tiling for the focused window (kept Mac-only as ⌘⇧V; Hyprland's
-- SUPER+d is not ported — ⌘d is left alone)
hs.hotkey.bind({ "cmd", "shift" }, "V", function()
	local w = hs.window.focusedWindow()
	if not w then
		return
	end
	if floating[w:id()] then
		floating[w:id()] = nil
	else
		floating[w:id()] = true
	end
	scheduleTile()
end)

-- workspaces: the Nth *user* space per display (macOS "Displays have
-- separate Spaces"). Cmd+N jumps; Cmd+Shift+N sends the focused window.
local function userSpacesForScreen(s)
	local all = hs.spaces.allSpaces()
	local ids = all and all[s:getUUID()] or nil
	local user = {}
	for _, id in ipairs(ids or {}) do
		if hs.spaces.spaceType(id) == "user" then
			user[#user + 1] = id
		end
	end
	return user
end

local function screenUserSpaces()
	local c = hs.window.focusedWindow()
	local s = c and screenOf(c) or hs.screen.primaryScreen()
	return userSpacesForScreen(s)
end

-- moveWindowToSpace is broken on macOS 15/26 (Hammerspoon #3698), so
-- simulate it: grab the title bar and drag to the screen edge — macOS
-- switches space with the window. One edge drag per space; needs the
-- Input Monitoring permission for Hammerspoon. `w` must be visible on
-- its screen's active space (callers gotoSpace() first when it is not).
-- Returns false when there is nothing to do.
local function dragWindowToSpace(w, targetIdx, onDone, fromIdx)
	local screen = w:screen() or hs.screen.primaryScreen()
	local sps = userSpacesForScreen(screen)
	local from, target = fromIdx, nil
	if not from then
		local cur = hs.spaces.activeSpaceOnScreen(screen)
		for i, id in ipairs(sps) do
			if id == cur then from = i end
		end
	end
	for i, id in ipairs(sps) do
		if i == targetIdx then target = id end
	end
	if not from or not target or from == targetIdx then
		relocLog(string.format("dragWindowToSpace bail id=%s from=%s target=%s targetIdx=%s sps=%s", tostring(w:id()), tostring(from), tostring(target), tostring(targetIdx), hs.inspect(sps)))
		return false
	end
	local dir = targetIdx > from and 1 or -1
	local sf = screen:fullFrame()
	relocLog(string.format("dragWindowToSpace id=%s from=%s targetIdx=%s dir=%s frame=%s fullFrame=%s", tostring(w:id()), tostring(from), tostring(targetIdx), tostring(dir), hs.inspect(w:frame()), hs.inspect(sf)))
	local mt = hs.eventtap.event.types
	tilingPaused = true
	local function hop(remaining)
		if remaining == 0 then
			tilingPaused = false
			if onDone then
				onDone()
			else
				hs.timer.doAfter(0.5, scheduleTile)
			end
			return
		end
		local f = w:frame()
		local pt0 = hs.geometry.point(f.x + f.w / 2, f.y + 12)
		local edge = dir > 0 and (sf.x + sf.w - 8) or (sf.x + 8)
		local n = 6
		local function step(i)
			if i > n then
				hs.timer.doAfter(2.0, function() -- edge hold: native switch happens here
					local p = mousePos()
					hs.eventtap.event.newMouseEvent(mt["leftMouseUp"], p):post()
					hs.timer.doAfter(0.6, function() hop(remaining - 1) end)
				end)
				return
			end
			local x = pt0.x + (edge - pt0.x) * (i / n)
			local p = hs.geometry.point(x, pt0.y)
			hs.mouse.setAbsolutePosition(p)
			hs.eventtap.event.newMouseEvent(mt["leftMouseDragged"], p):post()
			hs.timer.doAfter(0.15, function() step(i + 1) end)
		end
		hs.mouse.setAbsolutePosition(pt0)
		hs.eventtap.event.newMouseEvent(mt["leftMouseDown"], pt0):post()
		hs.timer.doAfter(0.25, function() step(1) end)
	end
	hop(math.abs(targetIdx - from))
	return true
end

local function sendToSpace(targetIdx)
	local w = hs.window.focusedWindow()
	if w then
		dragWindowToSpace(w, targetIdx)
	end
end

local function gotoSpaceIdx(n)
	local sps = screenUserSpaces()
	if sps[n] then
		hs.spaces.gotoSpace(sps[n])
		hs.timer.doAfter(1.2, scheduleTile) -- Mission Control click lands late
	end
end

local function currentSpaceIdx()
	local cur = hs.spaces.activeSpaceOnScreen()
	for i, id in ipairs(screenUserSpaces()) do
		if id == cur then
			return i
		end
	end
	return nil
end

-- Launch-on-current-Space: macOS assigns a freshly launched app's windows
-- to the Space it last used (Zen/Firefox restore to Desktop 1), not the
-- Space the user launched from, and Finder/Spotlight give Hammerspoon no
-- pre-launch hook to change that. So react instead: on `launching`,
-- snapshot the active Space per display and every window ID on every
-- user Space; poll briefly for window IDs that appear on a Space other
-- than the one active at launch, then carry them back by dragging the
-- window's thumbnail onto the launch Space's thumbnail in Mission
-- Control (gotoSpace first — off-Space windows are invisible to
-- Accessibility until their Space is active; the title-bar edge drag
-- does not switch Spaces on macOS 26 here). Applies to any app,
-- any display, and multiple restored windows; then the tiler runs on
-- the launch Space. Only fresh launches are corrected: activating an
-- already-running app is left alone.
local LAUNCH_POLL_TIMEOUT, LAUNCH_POLL_INTERVAL = 10, 0.3
-- Apps that should never be relocated, by name (e.g. an app you want to
-- stay on the Space it last used). Add entries here; everything else is
-- treated the same: fresh launches belong on the Space that was active
-- when they were launched, on whatever display that Space is on.
local LAUNCH_EXCLUDE = {}
local pendingLaunch, launchPollTimer, relocating = nil, nil, false


local function snapshotWindowIds()
	local snap = {}
	for _, ids in pairs(hs.spaces.allSpaces() or {}) do
		for _, sid in ipairs(ids) do
			if hs.spaces.spaceType(sid) == "user" then
				local set = {}
				local ok, wins = pcall(hs.spaces.windowsForSpace, sid)
				if ok and wins then
					for _, id in ipairs(wins) do
						set[id] = true
					end
				end
				snap[sid] = set
			end
		end
	end
	return snap
end

local function findMisplaced(pending)
	local found = {}
	for uuid, ids in pairs(hs.spaces.allSpaces() or {}) do
		local origin = pending.origin[uuid]
		if origin then
			for _, sid in ipairs(ids) do
				if sid ~= origin and hs.spaces.spaceType(sid) == "user" then
					local ok, wins = pcall(hs.spaces.windowsForSpace, sid)
					if ok and wins then
						for _, id in ipairs(wins) do
							if not (pending.before[sid] and pending.before[sid][id]) then
								found[#found + 1] = { id = id, uuid = uuid, to = origin, app = pending.appName }
							end
						end
					end
				end
			end
		end
	end
	return found
end

local function screenForUuid(uuid)
	for _, s in ipairs(hs.screen.allScreens()) do
		if s:getUUID() == uuid then
			return s
		end
	end
	return nil
end

-- Mission Control thumbnail drag (after Drag.spoon / Hammerspoon #3698):
-- the only window-to-Space move that works on macOS 15/26 here — the
-- title-bar edge drag and hold+gotoSpace both fail to switch Spaces.
-- `w` must be on its display's active Space. Opens Mission Control,
-- drags the window's thumbnail onto the target Space's thumbnail, then
-- clicks the thumbnail so the user lands on the target Space.
local function mcDisplayGroups()
	local dock = hs.application.applicationsForBundleID("com.apple.dock")[1]
	if not dock then
		return nil
	end
	for _, k in ipairs(hs.axuielement.applicationElement(dock)) do
		if k.AXIdentifier == "mc" then
			local groups = {}
			for _, d in ipairs(k) do
				if d.AXIdentifier == "mc.display" then
					groups[#groups + 1] = d
				end
			end
			return groups
		end
	end
	return nil
end

local function mcWindows()
	local groups = mcDisplayGroups()
	if not groups then
		return nil
	end
	local out = {}
	for _, g in ipairs(groups) do
		for _, el in ipairs(g) do
			if el.AXIdentifier == "mc.windows" then
				for _, win in ipairs(el) do
					out[#out + 1] = win
				end
			end
		end
	end
	return out
end

local function mcSpacesForDisplay(uuid)
	local groups = mcDisplayGroups()
	if not groups then
		return nil
	end
	-- mc.display groups are in screen order; pick the one whose index
	-- matches the display's position in allScreens().
	local want = 0
	for i, s in ipairs(hs.screen.allScreens()) do
		if s:getUUID() == uuid then
			want = i
		end
	end
	local group = groups[want]
	if not group then
		return nil
	end
	for _, el in ipairs(group) do
		if el.AXIdentifier == "mc.spaces" then
			for _, child in ipairs(el) do
				if child.AXIdentifier == "mc.spaces.list" then
					local out = {}
					for _, sp in ipairs(child) do
						out[#out + 1] = sp
					end
					return out
				end
			end
		end
	end
	return nil
end

local function moveWindowViaMissionControl(w, targetSpaceId, uuid, done)
	local function mouseMove(p)
		hs.eventtap.event.newMouseEvent(hs.eventtap.event.types.mouseMoved, p):post()
	end
	local function mouseDown(p)
		hs.eventtap.event.newMouseEvent(hs.eventtap.event.types.leftMouseDown, p):post()
	end
	local function mouseUp(p)
		hs.eventtap.event.newMouseEvent(hs.eventtap.event.types.leftMouseUp, p):post()
	end
	hs.spaces.openMissionControl()
	mouseMove({ x = 10, y = 10 }) -- expand the Spaces bar
	hs.timer.doAfter(0.5, function()
		local wins = mcWindows()
		if not wins then
			relocLog("  mc: no window list")
			done()
			return
		end
		local title = w:title()
		if not title or #title == 0 then
			title = w:application() and w:application():name()
		end
		local startPos = nil
		while title and #title > 0 and not startPos do
			for _, win in ipairs(wins) do
				if win.AXTitle and win.AXTitle:find(title, 1, true) then
					startPos = hs.geometry(win.AXFrame).center
					break
				end
			end
			if not startPos then
				local sep = title:find("%s+%S*$") or #title
				title = title:sub(1, sep - 1)
			end
		end
		if not startPos then
			relocLog("  mc: no thumbnail for window")
			done()
			return
		end
		local spaces = mcSpacesForDisplay(uuid)
		local idx = nil
		for i, sid in ipairs((hs.spaces.allSpaces() or {})[uuid] or {}) do
			if sid == targetSpaceId then
				idx = i
			end
		end
		if not spaces or not idx or not spaces[idx] then
			relocLog("  mc: no target thumbnail")
			done()
			return
		end
		local endPos = hs.geometry(spaces[idx].AXFrame).center
		relocLog(string.format("  mc: drag %s -> space idx %d", hs.inspect(startPos), idx))
		mouseMove(startPos)
		mouseDown(startPos)
		hs.timer.doAfter(0.3, function()
			hs.eventtap.event.newMouseEvent(hs.eventtap.event.types.leftMouseDragged, endPos):post()
			hs.timer.doAfter(0.3, function()
				mouseUp(endPos)
				hs.timer.doAfter(0.5, function()
					mouseDown(endPos) -- click target thumbnail: land on it
					mouseUp(endPos)
					hs.timer.doAfter(0.6, done)
				end)
			end)
		end)
	end)
end

local function relocateOne(cand, done)
	local ok, ws = pcall(hs.spaces.windowSpaces, cand.id)
	if not ok or not ws or #ws == 0 then
		done()
		return
	end
	for _, sid in ipairs(ws) do
		if sid == cand.to then
			done() -- already (or also, if sticky) on the target space
			return
		end
	end
	local screen = screenForUuid(cand.uuid) or hs.screen.primaryScreen()
	-- Only gotoSpace when not already on the window's Space: repeated
	-- Mission Control clicks land on the wrong thumbnail. The window
	-- is only visible to Accessibility once its Space is active.
	local wait = 0.3
	if hs.spaces.activeSpaceOnScreen(screen) ~= ws[1] then
		hs.spaces.gotoSpace(ws[1])
		relocLog(string.format("relocateOne id=%d ws=%s gotoSpace(%s)", cand.id, hs.inspect(ws), tostring(ws[1])))
		wait = 1.2
	end
	hs.timer.doAfter(wait, function()
		local ok2, w = pcall(hs.window.get, cand.id)
		relocLog(string.format("  get id=%d ok=%s w=%s active=%s", cand.id, tostring(ok2), tostring(w), hs.inspect(hs.spaces.activeSpaces())))
		if not ok2 or not w or not w:isStandard() or not w:isVisible() or w:isMinimized() then
			done() -- not a real window (overlay/tooltip from windowsForSpace)
			return
		end
		-- windowsForSpace diffs also flag pre-existing system windows
		-- (the snapshot of a non-active Space is partial); only move
		-- windows belonging to the app that was just launched.
		local app = w:application() and w:application():name()
		relocLog(string.format("  app check id=%d app=%s want=%s", cand.id, tostring(app), tostring(cand.app)))
		if app ~= cand.app then
			done()
			return
		end
		w:focus()
		relocLog(string.format("  mc-drag id=%d to=%s", cand.id, tostring(cand.to)))
		moveWindowViaMissionControl(w, cand.to, cand.uuid, done)
	end)
end
local function relocateNext(i, found, doneAll)
	if i > #found then
		doneAll()
		return
	end
	relocateOne(found[i], function()
		relocateNext(i + 1, found, doneAll)
	end)
end

local function pollPendingLaunch()
	if not pendingLaunch then
		return
	end
	if relocating then
		launchPollTimer = hs.timer.doAfter(LAUNCH_POLL_INTERVAL, pollPendingLaunch)
		return
	end
	if hs.timer.secondsSinceEpoch() - pendingLaunch.started > LAUNCH_POLL_TIMEOUT then
		pendingLaunch = nil
		return
	end
	local found = findMisplaced(pendingLaunch)
	if #found == 0 then
		launchPollTimer = hs.timer.doAfter(LAUNCH_POLL_INTERVAL, pollPendingLaunch)
		return
	end
	pendingLaunch = nil
	relocating = true
	relocLog(string.format("poll found %s", hs.inspect(found)))
	relocateNext(1, found, function()
		relocating = false
		scheduleTile()
	end)
end

-- Retained in a global: an unreferenced watcher gets garbage-collected
-- and silently stops delivering events (it fired a few times after
-- reload, then went quiet). Stop the previous load's watcher first so
-- reloads don't stack registrations.
if _launchWatcher then
	pcall(function() _launchWatcher:stop() end)
end
_launchWatcher = hs.application.watcher.new(function(name, event)
	if event ~= hs.application.watcher.launching or not name then
		return
	end
	if name == "Hammerspoon" or SYSTEM_APPS[name] or LAUNCH_EXCLUDE[name] then
		return
	end
	local origin = hs.spaces.activeSpaces()
	if not origin then
		relocLog("launching " .. tostring(name) .. " origin=nil")
		return
	end
	relocLog(string.format("launching %s origin=%s", name, hs.inspect(origin)))
	if launchPollTimer then
		launchPollTimer:stop()
	end
	pendingLaunch = {
		started = hs.timer.secondsSinceEpoch(),
		appName = name,
		origin = origin,
		before = snapshotWindowIds(),
	}
	launchPollTimer = hs.timer.doAfter(0.4, pollPendingLaunch)
end)
_launchWatcher:start()
_launchWatcherOk = true

for i = 1, 10 do
	local key, n = tostring(i % 10), i
	hs.hotkey.bind(mod, key, function() gotoSpaceIdx(n) end)
	hs.hotkey.bind({ "cmd", "shift" }, key, function()
		local c = hs.window.focusedWindow()
		if c then sendToSpace(n) end
	end)
end

-- scroll through workspaces with ⌘ held (Hyprland SUPER+mouse_up/down).
-- Positive delta = scroll up = previous space, negative = next; flip the
-- two if a trackpad's natural scrolling reports the opposite sign.
local lastWheel = 0
local wheelTap = hs.eventtap.new({ hs.eventtap.event.types.scrollWheelEvent }, function(event)
	if not event:getFlags().cmd then
		return false
	end
	local delta = event:getProperty(hs.eventtap.event.properties["scrollWheelEventDeltaAxis1"])
	local now = hs.timer.secondsSinceEpoch()
	if delta ~= 0 and now - lastWheel >= 0.3 then
		lastWheel = now
		local idx = currentSpaceIdx()
		if idx then
			gotoSpaceIdx(idx + (delta > 0 and -1 or 1))
		end
	end
	return true -- consume while ⌘ is held so the app under it doesn't scroll
end)
wheelTap:start()

-- focus follows mouse (Hyprland input.follow_mouse=1): hovering a window
-- focuses AND raises it, so ⌘ shortcuts / typing go to the window under
-- the cursor with no click. macOS has no native equivalent and only the
-- frontmost app gets ⌘ keys, so focus-only (becomeMain / AXMain) would
-- break ⌘F etc. -- w:focus() is becomeMain + bring-to-front, which is
-- also what picks the right window when one app has several open.
-- Boundary-crossing only: movement inside a window never refocuses it,
-- so ⌘h/j/k/l focus survives a parked cursor until the cursor leaves
-- and re-enters. The 3px GAP is a dead zone: hovering it changes nothing.
if FFM_ENABLED then
	local ffm = { id = nil, frame = nil, timer = nil, dragTimer = nil, dragging = false, cmdHeld = false, cmdGateUntil = 0,
		debug = { moves = 0, checks = 0, hits = 0, focuses = 0, guard = 0, modal = 0 } }
	_ffmDebug = ffm.debug -- inspectable via `hs -c 'print(hs.inspect(_ffmDebug))'`

	local MODAL = { AXDialog = true, AXSystemDialog = true, AXSheet = true, AXSavePanel = true, AXPopover = true }
	local function isModal(w)
		if not w then return false end
		local okR, role = pcall(w.role, w)
		local okS, sub = pcall(w.subrole, w)
		return (okR and MODAL[role]) or (okS and MODAL[sub])
	end

	local function appName(w) -- same id -> app-name cache as isManaged
		local name = appNameCache[w:id()]
		if name == nil then
			local a = w.application and w:application()
			name = a and a:name() or false
			appNameCache[w:id()] = name
		end
		return name
	end

	local function isFocusable(w) -- like isManaged, but floating windows count
		if not w or w:id() == 0 then return false end -- desktop background
		local name = appName(w)
		if name and SYSTEM_APPS[name] then return false end
		return w:isStandard() and w:isVisible() and not w:isMinimized()
	end

	local function focusUnderCursor()
		ffm.debug.checks = ffm.debug.checks + 1
		if tilingPaused or relocating or ffm.dragging or ffm.cmdHeld
			or hs.timer.secondsSinceEpoch() < ffm.cmdGateUntil then
			ffm.debug.guard = ffm.debug.guard + 1
			return
		end
		local cur = hs.window.focusedWindow()
		if isModal(cur) then
			ffm.debug.modal = ffm.debug.modal + 1
			return
		end
		local p = mousePos()
		-- still inside the last hovered window: boundary not crossed
		if ffm.frame and frameContains(ffm.frame, p) then return end
		-- orderedWindows() is front-to-back and on-screen only, so the
		-- first hit is the topmost window under the cursor on any display.
		for _, w in ipairs(hs.window.orderedWindows()) do
			if isFocusable(w) then
				local ok, f = pcall(w.frame, w)
				if ok and f and frameContains(f, p) then
					ffm.id, ffm.frame = w:id(), f
					ffm.debug.hits = ffm.debug.hits + 1
					if not cur or cur:id() ~= w:id() then
						pcall(w.focus, w)
						ffm.debug.focuses = ffm.debug.focuses + 1
					end
					return
				end
			end
		end
		-- gap / desktop / menu bar: clear, so re-entering a window refocuses
		ffm.id, ffm.frame = nil, nil
	end

	local mouseTap = hs.eventtap.new({ hs.eventtap.event.types.mouseMoved }, function()
		ffm.debug.moves = ffm.debug.moves + 1
		if FFM_DELAY <= 0 then
			-- synchronous: focus on the first move across a boundary, no
			-- dwell. The cached-frame fast path in focusUnderCursor keeps
			-- movement inside a window cheap.
			focusUnderCursor()
		else
			-- trailing debounce: a burst of moves resets the timer, so focus
			-- only changes once the cursor has rested FFM_DELAY on a window
			if ffm.timer then ffm.timer:stop() end
			ffm.timer = hs.timer.doAfter(FFM_DELAY, function()
				ffm.timer = nil
				focusUnderCursor()
			end)
		end
		return false -- pass through
	end)
	mouseTap:start()

	local dragTap = hs.eventtap.new({
		hs.eventtap.event.types.leftMouseDragged,
		hs.eventtap.event.types.rightMouseDragged,
	}, function()
		ffm.dragging = true
		if ffm.dragTimer then ffm.dragTimer:stop() end
		ffm.dragTimer = hs.timer.doAfter(0.5, function()
			ffm.dragging, ffm.dragTimer = false, nil
		end)
		return false
	end)
	dragTap:start()

	local cmdTap = hs.eventtap.new({ hs.eventtap.event.types.flagsChanged }, function(event)
		local cmdNow = event:getFlags().cmd or false
		if cmdNow then
			ffm.cmdHeld = true
		elseif ffm.cmdHeld then
			-- grace period after ⌘ release: don't steal focus from the
			-- app the ⌘ chord (⌘-scroll, menu bar) was aimed at
			ffm.cmdHeld = false
			ffm.cmdGateUntil = hs.timer.secondsSinceEpoch() + 0.5
		end
		return false
	end)
	cmdTap:start()

	-- cached hover frame goes stale when windows move or focus changes
	local ffmFilter = hs.window.filter.new(true) -- allow every window
	for _, e in ipairs({ "windowMoved", "windowFocused", "windowDestroyed", "windowMinimized" }) do
		ffmFilter:subscribe(hs.window.filter[e], function()
			ffm.id, ffm.frame = nil, nil
		end)
	end
	-- keep references: eventtaps/filters declared only as block-locals get
	-- garbage-collected when the `if` exits, silently stopping the taps
	_ffmTaps = { mouse = mouseTap, drag = dragTap, cmd = cmdTap, filter = ffmFilter }
end
