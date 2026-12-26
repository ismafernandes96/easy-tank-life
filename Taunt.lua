-- Remembers when your taunt is back. Timed from your own casts, so it works in combat.
local _, ns = ...

local JUDGEMENT, SWIFT = 20271, 1310994
local spells = {
	[JUDGEMENT] = { id = JUDGEMENT, start = -1000, duration = 10 },
	[SWIFT] = { id = SWIFT, start = -1000, duration = 10 },
}
local paladin

local function Known(id)
	if C_SpellBook and C_SpellBook.IsSpellKnown then return C_SpellBook.IsSpellKnown(id) end
	return id == JUDGEMENT
end

-- The taunt that is ready, or the one that comes back first.
local function Best()
	local now, best, left = GetTime(), nil, nil
	for _, id in ipairs({ JUDGEMENT, SWIFT }) do
		local s = spells[id]
		if s.known then
			local rest = math.max(0, s.start + s.duration - now)
			if not best or rest < left then best, left = s, rest end
		end
	end
	return best, left
end

function ns.PaintTaunt(frame, sample)
	if not ns.db.showTaunt or not (paladin or sample) then frame:Hide() return end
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
	for id, s in pairs(spells) do s.known = Known(id) and true or false end
end

table.insert(ns.starters, function()
	local _, class = UnitClass("player")
	paladin = class == "PALADIN"
	if not paladin then return end
	Learn()
	local learn = ns.Debounce(0.5, "taunts", Learn)
	ns.On("PLAYER_ENTERING_WORLD", learn)
	ns.On("PLAYER_TALENT_UPDATE", learn)
	ns.On("TRAIT_CONFIG_UPDATED", learn)
	ns.On("UNIT_SPELLCAST_SUCCEEDED", function(unit, _, id)
		if ns.IsSecret(unit) or unit ~= "player" or ns.IsSecret(id) then return end
		local s = spells[id]
		if not s then return end
		s.start = GetTime()
		C_Timer.After(0.1, function()
			ns.Safe("taunt", function()
				-- Talents shorten it: learn the real cooldown whenever the game shows it.
				local info = C_Spell.GetSpellCooldown(id)
				local d = info and info.duration
				if d and not ns.IsSecret(d) and d > 1.6 then s.duration = d end
				Repaint()
				C_Timer.After(s.duration, function() ns.Safe("taunt", Repaint) end)
			end)
		end)
	end)
end)
