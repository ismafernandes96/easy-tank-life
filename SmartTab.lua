-- Smart Tab. In a group, during combat, your own Tab press first looks for a mob
-- that is attacking an ally (under your mouse, or targeted by a group member).
-- If there is none, it is the normal Tab. Nothing is ever targeted without a key press.
local _, ns = ...

local SMART = [[
	local pick, mark
	local last = self:GetAttribute("etl-last") or 0
	if PlayerInCombat() and not UnitPlayerOrPetInParty("player") and not UnitPlayerOrPetInRaid("player") then
		if last ~= -1 and self:GetAttribute("etl-mouse") and UnitExists("mouseover") and PlayerCanAttack("mouseover") and not UnitIsDead("mouseover")
			and (UnitPlayerOrPetInParty("mouseovertarget") or UnitPlayerOrPetInRaid("mouseovertarget")) then
			pick, mark = "mouseover", -1
		else
			local prefix, count = self:GetAttribute("etl-prefix"), self:GetAttribute("etl-count") or 0
			local from = last > 0 and last or 0
			for i = 1, count do
				local index = (from + i - 1) % count + 1
				local mob = prefix .. index .. "target"
				if index ~= last and UnitExists(mob) and PlayerCanAttack(mob) and not UnitIsDead(mob)
					and (UnitPlayerOrPetInParty(mob .. "target") or UnitPlayerOrPetInRaid(mob .. "target")) then
					pick, mark = mob, index
					break
				end
			end
		end
	end
	self:SetAttribute("etl-last", mark or 0)
	if pick then
		self:SetAttribute("type", "target")
		self:SetAttribute("unit", pick)
	else
		self:SetAttribute("type", "macro")
		self:SetAttribute("unit", nil)
	end
]]

-- Rescue key: walks through what each ally is fighting, with no filter.
local RESCUE = [[
	local pick, mark
	local last = self:GetAttribute("etl-last") or 0
	local prefix, count = self:GetAttribute("etl-prefix"), self:GetAttribute("etl-count") or 0
	for i = 1, count do
		local index = (last + i - 1) % count + 1
		local mob = prefix .. index .. "target"
		if UnitExists(mob) and PlayerCanAttack(mob) and not UnitIsDead(mob) then
			pick, mark = mob, index
			break
		end
	end
	self:SetAttribute("etl-last", mark or 0)
	if pick then
		self:SetAttribute("type", "target")
		self:SetAttribute("unit", pick)
	else
		self:SetAttribute("type", "macro")
		self:SetAttribute("unit", nil)
	end
]]
ns.snippets = { smart = SMART, rescue = RESCUE }

local header, tab, rescue, applied, pending

local function MakeButton(name, snippet)
	local b = CreateFrame("Button", name, UIParent, "SecureActionButtonTemplate")
	b:RegisterForClicks("AnyDown")
	b:SetAttribute("useOnKeyDown", true)
	b:SetAttribute("type", "macro")
	b:SetAttribute("macrotext", "/targetenemy")
	b:SetAttribute("etl-prefix", "party")
	b:SetAttribute("etl-count", 0)
	SecureHandlerWrapScript(b, "OnClick", header, snippet)
	return b
end

function ns.UpdateSmartTab()
	if InCombatLockdown() then pending = true return end
	pending = false
	local raid, group = IsInRaid(), IsInGroup()
	local prefix = raid and "raid" or "party"
	local count = group and (raid and GetNumGroupMembers() or GetNumSubgroupMembers()) or 0
	for _, b in ipairs({ tab, rescue }) do
		b:SetAttribute("etl-prefix", prefix)
		b:SetAttribute("etl-count", count)
		b:SetAttribute("etl-last", 0)
		b:SetAttribute("etl-mouse", ns.db.mouseFirst)
	end

	if group then
		-- If the game counts you as "in your own party", the filter cannot tell you
		-- from an ally, and Tab stays exactly as the game made it.
		local self1, self2 = UnitPlayerOrPetInParty("player"), UnitPlayerOrPetInRaid("player")
		ns.smartWorks = not (self1 or self2)
		ns.db.diag.smartTab = ns.smartWorks and "available" or "limited by the game: use the Rescue key"
	end

	local keys = {}
	if group and ns.db.enabled and ns.tank and ns.db.smartTab and ns.smartWorks then keys = { GetBindingKey("TARGETNEARESTENEMY") } end
	local signature = table.concat(keys, " ")
	if signature == applied then return end
	applied = signature
	ClearOverrideBindings(header)
	for _, key in ipairs(keys) do SetOverrideBindingClick(header, false, key, "EasyTankLifeTab", "LeftButton") end
end

local RESCUE_BINDING = "CLICK EasyTankLifeRescue:LeftButton"
function ns.RescueKey() return GetBindingKey(RESCUE_BINDING) end
function ns.SetRescueKey(key)
	if InCombatLockdown() then return end
	local old = GetBindingKey(RESCUE_BINDING)
	if old then SetBinding(old) end
	if key then SetBindingClick(key, "EasyTankLifeRescue", "LeftButton") end
	SaveBindings(GetCurrentBindingSet())
end

table.insert(ns.starters, function()
	header = CreateFrame("Frame", "EasyTankLifeHeader", UIParent, "SecureHandlerBaseTemplate")
	tab = MakeButton("EasyTankLifeTab", SMART)
	rescue = MakeButton("EasyTankLifeRescue", RESCUE)
	local update = ns.Debounce(0.3, "smarttab", ns.UpdateSmartTab)
	ns.On("GROUP_ROSTER_UPDATE", update)
	ns.On("PLAYER_ENTERING_WORLD", update)
	ns.On("UPDATE_BINDINGS", update)
	ns.On("PLAYER_REGEN_ENABLED", function() if pending then update() end end)
end)
