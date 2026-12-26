-- The three looks.
--   forever:  Blizzard's own WoW Forever nameplate, never touched. Only the badge is ours.
--   retail:   the current Retail nameplate: thin grey line, name inside, no level box.
--   easytank: our own, in gold.
-- Texture pairs are 64 px drawn at 1/4 size, so 4 px = 1 unit and every line
-- lands exactly on the edge of its box.
local _, ns = ...

local GOLD = { 0.79, 0.62, 0.27 }
local GREY = { 0.53, 0.51, 0.49 }
ns.GOLD = GOLD

ns.THEMES = {
	forever = {
		style = 1, barHeight = 13, nameInside = false, overLevel = true,
		-- Blizzard's level box art has this much empty space around it.
		padX = 3, padY = 1.25,
		badge = { art = "Metal", slice = 0.25, back = { 0.045, 0.04, 0.04, 0.96 }, line = { 0.72, 0.68, 0.64 }, tint = 0.6 },
		height = 15.5, icon = 9, pad = 5, font = 9, gap = 3.5, minWidth = 28,
	},
	retail = {
		style = 0, barHeight = 20, nameInside = true, defaultIcon = true, wide = true,
		dress = { art = "Retail", bar = "RetailBar", out = 2, back = { 0.03, 0.03, 0.03, 0.88 }, line = GREY, target = { 1, 1, 1 } },
		badge = { art = "RetailTab", slice = 0.25, back = { 0.03, 0.03, 0.03, 0.92 }, line = GREY, tint = 0.85 },
		height = 15, icon = 9, pad = 6, font = 10, gap = 0.5, minWidth = 30,
	},
	easytank = {
		style = 0, barHeight = 20, nameInside = true, defaultIcon = true,
		dress = { art = "Gold", bar = "Bar", out = 2, back = { 0.05, 0.04, 0.035, 0.94 }, line = GOLD, target = { 1, 0.90, 0.58 } },
		badge = { art = "GoldTab", slice = 0.25, back = { 0.13, 0.105, 0.08, 0.97 }, line = GOLD, tint = 1 },
		height = 15, icon = 9, pad = 6, font = 10, gap = 0.5, minWidth = 30,
	},
}
for name, theme in pairs(ns.THEMES) do theme.name = name end
ns.THEME_ORDER = { "forever", "retail", "easytank" }

ns.PLACES = { "above", "left", "side", "below" }
ns.PALETTES = {
	normal = {
		HELD = { 0.42, 0.90, 0.46 }, SLIP = { 1.00, 0.80, 0.25 }, LOOSE = { 1.00, 0.33, 0.27 }, ALLY = { 0.45, 0.72, 1.00 },
	},
	-- Okabe-Ito based: told apart with any common form of colour blindness.
	safe = {
		HELD = { 0.34, 0.71, 0.91 }, SLIP = { 0.94, 0.89, 0.26 }, LOOSE = { 0.96, 0.45, 0.05 }, ALLY = { 0.80, 0.55, 0.72 },
	},
}

function ns.UpdatePalette()
	local db = ns.db
	ns.COLORS = db and db.palette == "custom" and db.colors or db and ns.PALETTES[db.palette] or ns.PALETTES.normal
	ns.held, ns.loose = nil, nil
end
-- While you are not the tank the same colours mean danger to you.
local ALIAS = { CALM = "HELD", NEAR = "SLIP", ONME = "LOOSE" }
function ns.Color(state) return ns.COLORS[ALIAS[state] or state] or { 0.70, 0.68, 0.62 } end
ns.UpdatePalette()

function ns.Theme() return ns.THEMES[ns.db.theme] or ns.THEMES.forever end

-- Badge settings that belong to one theme: a spot that fits one bar can hang off another.
-- The theme in use keeps them in the main table; the others wait in "looks".
local LOOK = { "place", "scale", "textSize", "offsetX", "offsetY", "showIcon" }
local function Fresh(theme)
	local look = {}
	for _, key in ipairs(LOOK) do look[key] = ns.defaults[key] end
	look.showIcon = theme.defaultIcon or false
	return look
end
function ns.Look(theme)
	if theme == ns.Theme() then return ns.db end
	local look = ns.db.looks[theme.name]
	if not look then look = Fresh(theme); ns.db.looks[theme.name] = look end
	return look
end

-- How far the badge may slide sideways. The end of the range is always the edge of the bar.
function ns.SlideRange(theme, look)
	if look.place == "left" then return 0, 100 end
	if look.place == "side" then return 0, 60 end
	local levelBox = theme.dress and look.place == "above" and (not theme.wide or ns.db.retailLevel)
	return -100, levelBox and 33 or 0
end
function ns.FixSlide(theme, look)
	local low, high = ns.SlideRange(theme, look)
	look.offsetX = math.max(low, math.min(high, look.offsetX))
end

-- The game's own nameplate style setting. Switched off, it goes back to what it was before Easy Tank Life.
function ns.ApplyStyle()
	ns.themePending = InCombatLockdown()
	if ns.themePending then return end
	local now = C_CVar.GetCVar("nameplateStyle")
	local style = ns.db.enabled and tostring(ns.Theme().style) or ns.db.styleBefore
	if style == "" or now == style then return end
	if ns.db.enabled and ns.db.styleBefore == "" then ns.db.styleBefore = now or "" end
	C_CVar.SetCVar("nameplateStyle", style)
end

-- Only runs when you pick a theme.
function ns.PickTheme(name)
	if name ~= ns.db.theme then
		local old, new = {}, ns.Look(ns.THEMES[name])
		for _, key in ipairs(LOOK) do old[key] = ns.db[key] end
		ns.db.looks[ns.Theme().name] = old
		ns.db.theme = name
		for _, key in ipairs(LOOK) do ns.db[key] = new[key] end
		ns.db.looks[name] = nil
	end
	ns.ApplyStyle()
	ns.RefreshSkins()
	ns.RefreshAll(true)
end

table.insert(ns.starters, function()
	ns.UpdatePalette()
	-- First run: match the layout already in use instead of changing it.
	if ns.db.theme == "" then
		ns.db.theme = C_CVar.GetCVar("nameplateStyle") == "0" and "retail" or "forever"
		ns.db.showIcon = ns.Theme().defaultIcon or false
	end
	-- Before 0.4.4 one position was shared by all themes. A slide past the bar only fits over the Easy Tank level box.
	if not next(ns.db.looks) and ns.db.offsetX > 0 and ns.db.place == "above" and ns.db.theme ~= "easytank" then
		local gold = Fresh(ns.THEMES.easytank)
		gold.offsetX, gold.offsetY, gold.scale, gold.textSize = ns.db.offsetX, ns.db.offsetY, ns.db.scale, ns.db.textSize
		ns.FixSlide(ns.THEMES.easytank, gold)
		ns.db.looks.easytank = gold
	end
	ns.FixSlide(ns.Theme(), ns.db)
	ns.On("PLAYER_REGEN_ENABLED", function()
		if ns.themePending then ns.ApplyStyle(); ns.RefreshSkins(); ns.RefreshAll(true) end
	end)
end)
