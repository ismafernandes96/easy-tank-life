-- Easy Tank Life: core, saved settings and event hub.
local ADDON, ns = ...
_G.EasyTankLife = ns

ns.VERSION = "0.5.0"
ns.MEDIA = "Interface\\AddOns\\EasyTankLife\\Media\\"

ns.defaults = {
	enabled = true,
	role = "auto", -- auto (reads the talents), tank, other
	-- look
	theme = "", styleBefore = "", retailLevel = false, place = "above",
	scale = 1, textSize = 0, opacity = 1, offsetX = 0, offsetY = 0,
	looks = {}, -- the badge settings of the themes not in use
	showIcon = false, showPercent = true, showHolder = true,
	-- aggro
	warnAt = 25, showTaunt = true, onlyRisk = false, onlyTarget = false, skipMinor = false,
	palette = "normal",
	colors = { HELD = { 0.42, 0.90, 0.46 }, SLIP = { 1, 0.80, 0.25 }, LOOSE = { 1, 0.33, 0.27 }, ALLY = { 0.45, 0.72, 1 } },
	-- warnings
	toast = true, warnSlip = false, counter = false, sound = "Chime", volume = 40, delay = 0.35,
	toastScale = 1, toastTime = 2, glow = 0.75, toastX = 0, toastY = 170, counterX = 0, counterY = 130,
	-- Tab and rules
	smartTab = true, mouseFirst = true, onlyFury = false, onlyGroup = false,
	language = "auto", windowScale = 1.4,
	-- button on screen
	button = true, dock = false, buttonSize = 32, buttonX = 0, buttonY = 0,
}

function ns.Copy(value)
	if type(value) ~= "table" then return value end
	local t = {}
	for k, v in pairs(value) do t[k] = ns.Copy(v) end
	return t
end

function ns.IsSecret(v)
	return issecretvalue ~= nil and issecretvalue(v) or false
end

-- Everything that runs by itself goes through Safe: an error is logged, never spammed.
function ns.Safe(where, fn, ...)
	local ok, err = pcall(fn, ...)
	if ok or not ns.db then return ok end
	local log = ns.db.errors
	local text = where .. ": " .. (ns.IsSecret(err) and "secret error" or tostring(err))
	if log[text] then
		log[text] = log[text] + 1
	elseif (ns.errorCount or 0) < 30 then
		ns.errorCount = (ns.errorCount or 0) + 1
		log[text] = 1
	end
	return false
end

local handlers = {}
local hub = CreateFrame("Frame")
hub:SetScript("OnEvent", function(_, event, ...)
	local list = handlers[event]
	for i = 1, #list do ns.Safe(event, list[i], ...) end
end)

function ns.On(event, fn)
	if not handlers[event] then
		if not pcall(hub.RegisterEvent, hub, event) then return end
		handlers[event] = {}
	end
	table.insert(handlers[event], fn)
end

-- Joins repeated requests into a single run.
function ns.Debounce(delay, where, fn)
	local waiting = false
	return function()
		if waiting then return end
		waiting = true
		C_Timer.After(delay, function()
			waiting = false
			ns.Safe(where, fn)
		end)
	end
end

function ns.Print(text)
	print("|cffe8c35aEasy Tank Life|r: " .. text)
end

function ns.ApplyDefaults(db)
	for key, value in pairs(ns.defaults) do
		if type(db[key]) ~= type(value) then db[key] = ns.Copy(value) end
	end
	db.errors = {}
	db.diag = db.diag or {}
	return db
end

ns.On("ADDON_LOADED", function(name)
	if name ~= ADDON then return end
	EasyTankLifeDB = ns.ApplyDefaults(type(EasyTankLifeDB) == "table" and EasyTankLifeDB or {})
	ns.db = EasyTankLifeDB
	ns.db.diag.version = ns.VERSION
	ns.SetLanguage(ns.db.language)
	for _, start in ipairs(ns.starters) do ns.Safe("start", start) end
end)
ns.starters = {}

SLASH_EASYTANKLIFE1, SLASH_EASYTANKLIFE2 = "/easytanklife", "/etl"
SlashCmdList.EASYTANKLIFE = function(msg)
	msg = strtrim(msg or ""):lower()
	if msg == "test" then
		ns.TestWarning()
	elseif msg == "on" or msg == "off" then
		ns.SetEnabled(msg == "on")
	elseif msg == "report" then
		ns.Report()
	else
		ns.ToggleOptions()
	end
end

function EasyTankLife_OnCompartmentClick() ns.ToggleOptions() end

function ns.Report()
	local d = ns.db.diag
	ns.Print("v" .. ns.VERSION)
	ns.Print(("Threat: readable %d, hidden %d"):format(d.readable or 0, d.hidden or 0))
	ns.Print(("Role: %s (%s)"):format(ns.tank and "tank" or "not tank", d.talents or "talents not read"))
	ns.Print("Smart Tab: " .. (d.smartTab or "not checked (join a group)"))
	local n = 0
	for text, count in pairs(ns.db.errors) do n = n + 1; ns.Print("error x" .. count .. " " .. text) end
	if n == 0 then ns.Print("No errors.") end
end
