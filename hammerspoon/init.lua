-- Hammerspoon SIDECAR — AeroSpace owns tiling, virtual workspaces, focus,
-- move, and launchers (see ../aerospace/aerospace.toml). This file keeps
-- only what AeroSpace cannot do:
--   ⌘Return  scratch terminal (minimize/unminimize a remembered window)
--   ⌘+scroll cycle AeroSpace workspaces (AeroSpace has no wheel binds)
--   ⌘F       Spotlight, ⌘Esc lock, ⌘⇧M shutdown
--   focus-follows-mouse (Hyprland input.follow_mouse=1)
-- Target: Hammerspoon 1.1.1 on macOS 26. Reload: menu bar icon → Reload.
require("hs.ipc") -- enables the `hs` CLI for diagnostics (hs -c '...')

local ALACRITTY = "/Applications/Alacritty.app/Contents/MacOS/alacritty"
local mod = { "cmd" } -- SUPER == Command
local ANIM = 0.15
local FFM_ENABLED = true -- focus follows mouse (Hyprland input.follow_mouse=1)
local FFM_DELAY = 0 -- dwell (s) before hovering focuses a window; 0 = Hyprland-exact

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

local function frameContains(f, p)
	return p.x >= f.x and p.x < f.x + f.w and p.y >= f.y and p.y < f.y + f.h
end

-- Windows that must never be focused by FFM (notifications, Spotlight).
local SYSTEM_APPS = {
	["Notification Center"] = true,
	["UserNotificationCenter"] = true,
	["Spotlight"] = true,
}
local appNameCache = {} -- window id -> app name (a window's app never changes)

-- ---------------------------------------------------------------------------
-- System binds
-- ---------------------------------------------------------------------------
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

-- ---------------------------------------------------------------------------
-- Scratch terminal (Hyprland SUPER+Return, special:term): a dedicated
-- Alacritty window, minimized/unminimized on toggle. ⌘⇧U still makes a
-- fresh window; this one remembers its window id across toggles.
-- ---------------------------------------------------------------------------
local function launch(name)
	hs.application.launchOrFocus(name)
end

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
	local app = hs.application.find("Alacritty")
	if app then
		for _, ww in ipairs(app:allWindows()) do
			before[ww:id()] = true
		end
		pcall(hs.execute, ALACRITTY .. " msg create-window")
	else
		launch("Alacritty")
	end
	hs.timer.doAfter(app and 0.7 or 1.2, function()
		local a = hs.application.find("Alacritty")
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

-- ---------------------------------------------------------------------------
-- ⌘+scroll through AeroSpace workspaces (Hyprland SUPER+mouse_up/down).
-- Positive delta = scroll up = previous, negative = next. AeroSpace has no
-- wheel binds, so this calls the CLI with an explicit 1..10 list (--stdin
-- avoids its alphabetical 1,10,2,... order).
-- ---------------------------------------------------------------------------
local lastWheel = 0
local wheelTap = hs.eventtap.new({ hs.eventtap.event.types.scrollWheelEvent }, function(event)
	if not event:getFlags().cmd then
		return false
	end
	local delta = event:getProperty(hs.eventtap.event.properties["scrollWheelEventDeltaAxis1"])
	local now = hs.timer.secondsSinceEpoch()
	if delta ~= 0 and now - lastWheel >= 0.3 then
		lastWheel = now
		local dir = (delta > 0 and "prev" or "next")
		hs.execute("printf '1\\n2\\n3\\n4\\n5\\n6\\n7\\n8\\n9\\n10\\n' | aerospace workspace --stdin --wrap-around " .. dir)
	end
	return true -- consume while ⌘ is held so the app under it doesn't scroll
end)
wheelTap:start()

-- ---------------------------------------------------------------------------
-- Focus follows mouse (Hyprland input.follow_mouse=1): hovering a window
-- focuses AND raises it, so ⌘ shortcuts / typing go to the window under
-- the cursor with no click. macOS has no native equivalent and only the
-- frontmost app gets ⌘ keys, so focus-only (becomeMain / AXMain) would
-- break ⌘F etc. -- w:focus() is becomeMain + bring-to-front, which is
-- also what picks the right window when one app has several open.
-- Boundary-crossing only: movement inside a window never refocuses it,
-- so ⌘h/j/k/l focus survives a parked cursor until the cursor leaves
-- and re-enters. The 3px gap is a dead zone: hovering it changes nothing.
-- ---------------------------------------------------------------------------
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

	local function appName(w)
		local name = appNameCache[w:id()]
		if name == nil then
			local a = w.application and w:application()
			name = a and a:name() or false
			appNameCache[w:id()] = name
		end
		return name
	end

	local function isFocusable(w)
		if not w or w:id() == 0 then return false end -- desktop background
		local name = appName(w)
		if name and SYSTEM_APPS[name] then return false end
		return w:isStandard() and w:isVisible() and not w:isMinimized()
	end

	local function focusUnderCursor()
		ffm.debug.checks = ffm.debug.checks + 1
		if ffm.dragging or ffm.cmdHeld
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