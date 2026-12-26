-- Knows which taunt your class has and when it is back. Timed from your own casts, so it works in combat.
local _, ns = ...

-- Single-target taunts of WoW Forever: [spell] = base cooldown. Talents that shorten it are learned from the game.
-- Judgement taunts while Seal of Fury is up. The other classes have no taunt of their own.
local TAUNTS = {
	WARRIOR = { { id = 355, duration = 8 } },                                       -- Taunt
	DRUID = { { id = 6795, duration = 8 } },                                        -- Growl
	PALADIN = { { id = 20271, duration = 10 }, { id = 1310994, duration = 60 } },   -- Judgement, Swift Judgement
}
local mine = {}

local function Known(s)
	if C_SpellBook and C_SpellBook.IsSpellKnown then return C_SpellBook.IsSpellKnown(s.id) and true or false end
	return s == mine[1]
end

-- The taunt that is ready, or the one that comes back first.
local function Best()
	local now, best, left = GetTime(), nil, nil
	for i = 1, #mine do
		local s = mine[i]
		if s.known then
			local rest = math.max(0, s.start + s.duration - now)
			if not best or rest < left then best, left = s, rest end
		end
	end
	return best, left
end

function ns.TauntName() return mine[1] and C_Spell.GetSpellName(mine[1].id) end

function ns.PaintTaunt(frame, sample)
	if not ns.db.showTaunt or not (mine[1] or sample) then frame:Hide() return end
	local s, left = Best()
	if not s and not sample then frame:Hide() return end
	local ready = sample or left <= 0
	frame.icon:SetDesaturated(not ready)
	frame.icon:SetAlpha(ready and 1 or 0.7)
	if ready then frame.cooldown:Clear() else frame.cooldown:SetCooldown(s.start, s.duration) end
	frame:Show()
end

local function Repaint()
	for _, rec in pairs(ns.plates) do
		if rec.badge.state == "LOOSE" then ns.PaintTaunt(rec.badge.taunt) end
	end
end
ns.RepaintTaunts = Repaint

local function Learn()
	for i = 1, #mine do mine[i].known = Known(mine[i]) end
end

table.insert(ns.starters, function()
	local _, class = UnitClass("player")
	mine = TAUNTS[class] or mine
	if not mine[1] then return end
	for i = 1, #mine do mine[i].start = -1000 end
	Learn()
	local learn = ns.Debounce(0.5, "taunts", Learn)
	ns.On("PLAYER_ENTERING_WORLD", learn)
	ns.On("PLAYER_LEVEL_UP", learn)
	ns.On("PLAYER_TALENT_UPDATE", learn)
	ns.On("TRAIT_CONFIG_UPDATED", learn)
	ns.On("UNIT_SPELLCAST_SUCCEEDED", function(unit, _, id)
		if ns.IsSecret(unit) or unit ~= "player" or ns.IsSecret(id) then return end
		local s
		for i = 1, #mine do if mine[i].id == id then s = mine[i] end end
		if not s then return end
		s.start, s.known = GetTime(), true
		C_Timer.After(0.1, function()
			ns.Safe("taunt", function()
				-- Talents shorten it: learn the real cooldown whenever the game shows it.
				local info = C_Spell.GetSpellCooldown(id)
				local d = info and info.duration
				if d and not ns.IsSecret(d) and d > 1.6 then s.duration = d end
				Repaint()
				C_Timer.After(math.max(0, s.start + s.duration - GetTime()), function() ns.Safe("taunt", Repaint) end)
			end)
		end)
	end)
end)
