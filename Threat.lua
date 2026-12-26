-- Reads threat only when the game says it changed. No polling.
local _, ns = ...

local plates = {}   -- unit token -> record
local badges = {}   -- nameplate frame -> badge (reused)
local dirty = {}
local members = {}  -- group members except the player
local stanceActive = true
ns.plates = plates

local function RebuildMembers()
	wipe(members)
	local raid = IsInRaid()
	local count = raid and GetNumGroupMembers() or GetNumSubgroupMembers()
	for i = 1, count do
		local unit = (raid and "raid" or "party") .. i
		if UnitExists(unit) and not (raid and UnitIsUnit(unit, "player")) then
			local _, class = UnitClass(unit)
			local role = UnitGroupRolesAssigned and UnitGroupRolesAssigned(unit)
			local tank = role == "TANK"
			if not tank and raid and GetPartyAssignment then tank = GetPartyAssignment("MAINTANK", unit) and true or false end
			members[#members + 1] = {
				unit = unit, pet = (raid and "raidpet" or "partypet") .. i,
				name = UnitName(unit), class = class, tank = tank,
			}
		end
	end
end

-- Returns state, percent, holder. While you hold the mob, percent is your grip:
-- 100 = nobody near, 0 = someone is about to take it. Otherwise it is how close
-- you are to taking it back.
local function Evaluate(unit)
	local tanking, status, scaled = UnitDetailedThreatSituation("player", unit)
	if ns.IsSecret(tanking) or ns.IsSecret(status) then return "HIDDEN", scaled, nil, tanking end

	-- Healing or dealing damage: just your own threat, from 0 to 100 (100 = the mob comes to you).
	if not ns.tank then
		if not tanking and not status then return nil end
		local mine = scaled ~= nil and not ns.IsSecret(scaled) and math.floor(scaled + 0.5) or nil
		if tanking then return "ONME", mine end
		return (mine or 0) >= 100 - ns.db.warnAt and "NEAR" or "CALM", mine
	end

	if tanking then
		local chaser, readable = 0, not ns.IsSecret(scaled)
		if readable then
			for i = 1, #members do
				local _, _, theirs = UnitDetailedThreatSituation(members[i].unit, unit)
				if ns.IsSecret(theirs) then readable = false break end
				if theirs and theirs > chaser then chaser = theirs end
			end
		end
		if readable then
			local grip = math.floor(math.max(0, math.min(100, 100 - chaser)) + 0.5)
			return (status == 2 or grip <= ns.db.warnAt) and "SLIP" or "HELD", grip
		end
		-- Numbers hidden, state visible: colour from the game's own lead rating.
		local lead = UnitThreatLeadSituation and UnitThreatLeadSituation("player", unit)
		if ns.IsSecret(lead) then lead = 0 end
		return (status == 2 or (lead or 0) >= 2) and "SLIP" or "HELD", nil
	end

	local pct
	if scaled ~= nil and not ns.IsSecret(scaled) then pct = math.floor(scaled + 0.5) end
	for i = 1, #members do
		local m = members[i]
		local theirs = UnitThreatSituation(m.unit, unit)
		if ns.IsSecret(theirs) then break end
		if theirs and theirs >= 2 then return m.tank and "ALLY" or "LOOSE", pct or 0, m end
		theirs = UnitExists(m.pet) and UnitThreatSituation(m.pet, unit) or nil
		if not ns.IsSecret(theirs) and theirs and theirs >= 2 then
			return "LOOSE", pct or 0, { name = UnitName(m.pet), class = m.class }
		end
	end
	if status then return "IDLE", pct or 0 end
	return nil
end
ns.Evaluate = Evaluate

local function Wanted()
	local db = ns.db
	if db.onlyGroup and not IsInGroup() then return false end
	if db.onlyFury and not stanceActive then return false end
	return true
end

-- Filters that hide a badge without changing what is being tracked.
local function Shown(rec, state)
	local db = ns.db
	if db.onlyRisk and (state == "HELD" or state == "ALLY" or state == "IDLE" or state == "CALM") then return false end
	if db.onlyTarget and rec.plate ~= C_NamePlate.GetNamePlateForUnit("target") then return false end
	return true
end

local function Confirm(rec, token)
	if rec.token ~= token or rec.state ~= "LOOSE" or rec.warned or not ns.plates[rec.unit] then return end
	rec.warned = true
	ns.Warn(rec.unit, rec.holder)
end

local function Refresh(unit)
	local rec = plates[unit]
	if not rec then return end
	local state, pct, holder, tanking
	if Wanted() and not (rec.minor and ns.db.skipMinor) then state, pct, holder, tanking = Evaluate(unit) end
	local d = ns.db.diag
	if state == "HIDDEN" then d.hidden = (d.hidden or 0) + 1 elseif state then d.readable = (d.readable or 0) + 1 end

	if not state or not Shown(rec, state) then
		rec.badge:Clear()
	elseif state == "HIDDEN" then
		rec.badge:SetHidden(tanking, pct)
	else
		local out = state == "LOOSE" or state == "ALLY"
		rec.badge:Set(state, pct, out and holder and holder.name or nil, holder and holder.class)
	end

	if state ~= rec.state then
		rec.state = state
		rec.token = (rec.token or 0) + 1
		if state == "LOOSE" then
			-- Wait a moment: aggro often bounces for an instant after a taunt.
			local token = rec.token
			C_Timer.After(ns.db.delay, function() ns.Safe("confirm", Confirm, rec, token) end)
		else
			if state == "SLIP" and ns.db.warnSlip then ns.WarnSlip(rec.unit) end
			rec.warned = false
		end
	end
	rec.holder = holder
	if ns.db.counter then ns.QueueCounter() end
end

local worker = CreateFrame("Frame")
worker:Hide()
worker.wait = 0
worker:SetScript("OnUpdate", function(self, elapsed)
	self.wait = self.wait - elapsed
	if self.wait > 0 then return end
	self.wait = #members > 4 and 0.25 or 0.1
	self:Hide()
	for unit in pairs(dirty) do
		dirty[unit] = nil
		ns.Safe("refresh", Refresh, unit)
	end
end)

local function Mark(unit)
	if ns.IsSecret(unit) or not unit or not plates[unit] then return end
	dirty[unit] = true
	worker:Show()
end

function ns.RefreshSkins()
	for _, rec in pairs(plates) do
		ns.ApplySkin(rec.plate, rec.uf)
	end
end

function ns.RefreshAll(relayout)
	for unit, rec in pairs(plates) do
		if relayout then rec.badge:Layout(rec.anchor, rec.uf and rec.uf.PlayerLevelDiffFrame) end
		Mark(unit)
	end
end

local function Added(unit)
	if not ns.db.enabled or plates[unit] then return end
	if not UnitCanAttack("player", unit) then return end
	local plate = C_NamePlate.GetNamePlateForUnit(unit)
	if not plate then return end
	local uf = plate.UnitFrame
	local anchor = uf and uf.HealthBarsContainer or plate
	local badge = badges[plate]
	if not badge then
		badge = ns.CreateBadge(plate)
		badges[plate] = badge
	end
	badge:Layout(anchor, uf and uf.PlayerLevelDiffFrame)
	ns.ApplySkin(plate, uf)
	local class = UnitClassification(unit)
	plates[unit] = { minor = not ns.IsSecret(class) and (class == "minus" or class == "trivial"), unit = unit, badge = badge, anchor = anchor, plate = plate, uf = uf }
	Mark(unit)
end

local function Removed(unit)
	local rec = plates[unit]
	if not rec then return end
	rec.badge:Clear()
	ns.RemoveSkin(rec.uf)
	rec.token = (rec.token or 0) + 1
	plates[unit], dirty[unit] = nil, nil
	if ns.db.counter then ns.QueueCounter() end
end

-- Tank or not, read from the talents: the tree with most points decides. Only looked at when they change.
-- The numbers are the game's own skill lines; the order of the trees is the way back if they differ.
local TANK_TREES = { PALADIN = { 267, 2 }, WARRIOR = { 257, 3 }, DRUID = { 134, 2 } }

-- true, false, or nil when the talents cannot be read.
local function TanksByTalents()
	local _, class = UnitClass("player")
	local tree = TANK_TREES[class]
	if not tree then return false, "no tank tree" end
	local info = C_SpecializationInfo
	local config = info and info.GetCombatConfigIDForSpecGroup and info.GetActiveSpecGroup
		and info.GetCombatConfigIDForSpecGroup(info.GetActiveSpecGroup())
	if not config and C_ClassTalents and C_ClassTalents.GetActiveConfigID then config = C_ClassTalents.GetActiveConfigID() end
	local traits = config and C_Traits.GetConfigInfo(config)
	local treeID = traits and traits.treeIDs and traits.treeIDs[1]
	if not treeID then return nil end
	local shown, ids, spent = C_Traits.GetGroupDisplayInfoByTreeID(treeID), {}, {}
	if #shown == 0 then return nil end
	for i, d in ipairs(shown) do ids[i] = d.groupID end
	for _, g in ipairs(C_Traits.GetGroupCurrencyInfo(config, ids)) do
		spent[g.traitNodeGroupID] = g.currencyInfos[1] and g.currencyInfos[1].spent or 0
	end
	local best, most, byLine, text = nil, 0, false, {}
	for i, d in ipairs(shown) do
		local points = spent[d.groupID] or 0
		text[i] = d.displayName .. " " .. points
		if d.skillLineID == tree[1] then byLine = true end
		if points > most then best, most = i, points end
	end
	local tank = false
	if not best and class == "DRUID" then
		tank = true -- no points yet: the bear form alone tells
	elseif best then
		if byLine then tank = shown[best].skillLineID == tree[1] else tank = best == tree[2] end
	end
	return tank, table.concat(text, ", ")
end

-- The tank stance of each class. The first one gives the name shown in the options.
-- Righteous Fury is a buff, only readable out of combat; stances and forms can be read at any time.
local STANCES = { PALADIN = { 25780, buff = true }, WARRIOR = { 71 }, DRUID = { 5487, 9634 } }

local function InStance(stance)
	local index = GetShapeshiftForm and GetShapeshiftForm() or 0
	if ns.IsSecret(index) then return nil end
	if index == 0 then return false end
	local _, _, _, id = GetShapeshiftFormInfo(index)
	if ns.IsSecret(id) then return nil end
	for i = 1, #stance do if stance[i] == id then return true end end
	return false
end

local function MyStance()
	local name, class = UnitClass("player")
	return STANCES[class], name, class
end

-- "Righteous Fury", "Paladin". Nothing for the classes without a tank stance.
function ns.StanceName()
	local stance, name = MyStance()
	if stance then return C_Spell.GetSpellName(stance[1]), name end
end

ns.tank = true
local byTalents   -- kept between checks: the talents are only read when they change
local function Automatic()
	-- The role you took in the group speaks louder than the talents, for any class.
	local role = IsInGroup() and UnitGroupRolesAssigned and UnitGroupRolesAssigned("player")
	if not ns.IsSecret(role) and role == "TANK" then return true end
	if byTalents == false then return false end
	local stance, _, class = MyStance()
	-- Feral is bear and cat in one tree: the form tells them apart.
	if class == "DRUID" then
		local bear = InStance(stance)
		if bear == nil then return ns.tank end
		return bear
	end
	return byTalents
end

function ns.CheckRole()
	local tank = ns.db.role ~= "other"
	if ns.db.role == "auto" then
		local ok, found = pcall(Automatic)
		if ok and found ~= nil then tank = found end
	end
	if tank == ns.tank then return end
	ns.tank = tank
	if not tank then ns.HideToast() end
	for _, rec in pairs(plates) do rec.badge.state = nil end
	ns.RefreshAll()
	ns.UpdateSmartTab()
	ns.QueueCounter()
	if ns.RefreshOptions then ns.RefreshOptions() end
end

local function ReadTalents()
	local ok, found, text = pcall(TanksByTalents)
	ns.db.diag.talents = ok and text or "not readable"
	byTalents = nil
	if ok then byTalents = found end
	ns.CheckRole()
end

-- Buff changes are only listened to for a Paladin, and only while the rule is on.
local furyWatch = CreateFrame("Frame")
local furySoon
local function CheckStance()
	local on, stance = ns.db.onlyFury and ns.db.enabled, MyStance()
	if on and stance and stance.buff then pcall(furyWatch.RegisterUnitEvent, furyWatch, "UNIT_AURA", "player") else furyWatch:UnregisterAllEvents() end
	if not on or not stance then return end
	local now
	if stance.buff then
		if InCombatLockdown() then return end
		local name = C_Spell.GetSpellName(stance[1])
		now = (name and C_UnitAuras.GetAuraDataBySpellName and C_UnitAuras.GetAuraDataBySpellName("player", name, "HELPFUL")) ~= nil
	else
		now = InStance(stance)
	end
	if now ~= nil and now ~= stanceActive then stanceActive = now; ns.RefreshAll() end
end
ns.CheckStance = CheckStance

-- On: picks up the nameplates already on screen. Off: gives every one of them back to the game.
function ns.ApplyEnabled()
	if ns.db.enabled then
		for i = 1, 40 do
			local unit = "nameplate" .. i
			if UnitExists(unit) then ns.Safe("plate", Added, unit) end
		end
	else
		for unit in pairs(plates) do ns.Safe("plate", Removed, unit) end
	end
	CheckStance()
	ns.UpdateSmartTab()
	ns.QueueCounter()
end

function ns.SetEnabled(on)
	ns.db.enabled = on and true or false
	if not on then ns.HideToast() end
	ns.ApplyStyle()
	ns.ApplyEnabled()
	ns.UpdateButton()
	if ns.RefreshOptions then ns.RefreshOptions() end
end

table.insert(ns.starters, function()
	ns.On("NAME_PLATE_UNIT_ADDED", Added)
	ns.On("NAME_PLATE_UNIT_REMOVED", Removed)
	ns.On("UNIT_THREAT_LIST_UPDATE", Mark)
	ns.On("PLAYER_TARGET_CHANGED", function() ns.MarkTarget(); if ns.db.onlyTarget then ns.RefreshAll() end end)
	local roster = ns.Debounce(0.3, "roster", function() RebuildMembers(); ns.RefreshAll() end)
	ns.On("GROUP_ROSTER_UPDATE", roster)
	ns.On("PLAYER_ROLES_ASSIGNED", roster)
	ns.On("UNIT_PET", function() if #members > 0 then ns.RefreshAll() end end)
	ns.On("PLAYER_ENTERING_WORLD", function() roster(); CheckStance() end)
	ns.On("PLAYER_REGEN_ENABLED", function() ns.RefreshAll(); CheckStance() end)
	local role = ns.Debounce(0.5, "role", ReadTalents)
	for _, event in ipairs({ "PLAYER_ENTERING_WORLD", "PLAYER_TALENT_UPDATE", "ACTIVE_TALENT_GROUP_CHANGED", "TRAIT_CONFIG_UPDATED", "ACTIVE_COMBAT_CONFIG_CHANGED" }) do
		ns.On(event, role)
	end
	ns.On("PLAYER_ROLES_ASSIGNED", ns.Debounce(0.3, "group role", ns.CheckRole))
	ns.On("GROUP_ROSTER_UPDATE", ns.Debounce(0.3, "group role", ns.CheckRole))
	local stance = MyStance()
	if stance and not stance.buff then
		ns.On("UPDATE_SHAPESHIFT_FORM", ns.Debounce(0.1, "stance", function() CheckStance(); ns.CheckRole() end))
	end
	furySoon = ns.Debounce(0.5, "fury", CheckStance)
	furyWatch:SetScript("OnEvent", function() if not InCombatLockdown() then furySoon() end end)
	RebuildMembers()
end)
ns.RebuildMembers = RebuildMembers
