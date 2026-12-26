-- Options window: six pages and a live preview. Built only when first opened.
local _, ns = ...

local W, H, SIDE = 798, 520, 186
local CONTENT = W - SIDE - 40
local GOLD = ns.GOLD
local window
local texts, refreshers, samples, cards, pages, tabs = {}, {}, {}, {}, {}, {}

local function Text(parent, key, font, width)
	local fs = parent:CreateFontString(nil, "OVERLAY", font or "GameFontHighlight")
	fs:SetJustifyH("LEFT")
	if width then fs:SetWidth(width) end
	if key then texts[#texts + 1] = { fs, key } end
	return fs
end

local function Panel(parent, r, g, b, a, slice)
	local fill = parent:CreateTexture(nil, "BACKGROUND")
	ns.Slice(fill, "PanelFill", 16)
	fill:SetScale(slice or 0.6)
	fill:SetAllPoints()
	fill:SetVertexColor(r, g, b, a)
	local border = parent:CreateTexture(nil, "BORDER")
	ns.Slice(border, "PanelBorder", 16)
	border:SetScale(slice or 0.6)
	border:SetAllPoints()
	return border, fill
end

local function Icon(parent, file, size)
	local t = parent:CreateTexture(nil, "ARTWORK")
	t:SetTexture(ns.MEDIA .. file)
	t:SetSize(size, size)
	return t
end

local Refresh
local function Changed() ns.RefreshAll(true); Refresh() end

---------------------------------------------------------------------------
-- Controls
---------------------------------------------------------------------------
local function Slider(parent, x, y, width, key, option, low, high, step, format, after, range)
	local label = Text(parent, key, "GameFontHighlight", width - 48)
	label:SetPoint("TOPLEFT", x, y)
	label:SetWordWrap(false)
	local value = Text(parent, nil, "GameFontNormal", 46)
	value:SetJustifyH("RIGHT")
	value:SetPoint("TOPRIGHT", parent, "TOPLEFT", x + width, y)
	local s = CreateFrame("Slider", nil, parent)
	s:SetOrientation("HORIZONTAL")
	s:SetSize(width, 20)
	s:SetPoint("TOPLEFT", x, y - 18)
	local track = s:CreateTexture(nil, "BACKGROUND")
	track:SetColorTexture(0.27, 0.22, 0.14, 1)
	track:SetPoint("LEFT", 2, 0); track:SetPoint("RIGHT", -2, 0); track:SetHeight(4)
	s:SetThumbTexture(ns.MEDIA .. "Knob")
	local knob = s:GetThumbTexture()
	knob:SetSize(18, 18)
	local lit = s:CreateTexture(nil, "BORDER")
	lit:SetColorTexture(0.86, 0.66, 0.28, 1)
	lit:SetPoint("LEFT", track, "LEFT"); lit:SetPoint("RIGHT", knob, "CENTER"); lit:SetHeight(4)
	s:SetMinMaxValues(low, high)
	s:SetValueStep(step)
	s:SetObeyStepOnDrag(true)
	s:EnableMouseWheel(true)
	s:SetScript("OnMouseWheel", function(self, d) self:SetValue(self:GetValue() + d * step) end)
	s:SetScript("OnValueChanged", function(_, v)
		v = math.floor(v / step + 0.5) * step
		value:SetText(format(v))
		if math.abs(ns.db[option] - v) < 0.001 then return end
		ns.db[option] = v
		if after then after() else ns.RefreshAll(true); ns.RefreshSamples() end
	end)
	refreshers[#refreshers + 1] = function()
		if range then
			local wanted = ns.db[option]
			s:SetMinMaxValues(range())
			ns.db[option] = wanted -- moving the ends can nudge the value
		end
		s:SetValue(ns.db[option])
		value:SetText(format(ns.db[option]))
	end
	return s
end

-- The little on/off piece: returns the track and a function that paints its state.
local function Toggle(parent)
	local track = CreateFrame("Frame", nil, parent)
	track:SetSize(36, 18)
	local rim, fill = Panel(track, 1, 1, 1, 1, 0.55)
	local knob = track:CreateTexture(nil, "ARTWORK")
	knob:SetTexture(ns.MEDIA .. "Knob")
	knob:SetSize(14, 14)
	return track, function(on)
		knob:ClearAllPoints()
		knob:SetPoint("CENTER", track, on and "RIGHT" or "LEFT", on and -9 or 9, 0)
		knob:SetAlpha(on and 1 or 0.55)
		if on then fill:SetVertexColor(0.62, 0.45, 0.14) else fill:SetVertexColor(0.07, 0.06, 0.05) end
		rim:SetVertexColor(on and 1 or 0.42, on and 0.82 or 0.35, on and 0.42 or 0.24)
	end
end

-- Half-width cell: title, one line of help and an on/off switch.
local HALF = (CONTENT - 10) / 2
local function Switch(parent, cell, key, option, after, help)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(HALF, 42)
	b:SetPoint("TOPLEFT", (cell - 1) % 2 * (HALF + 10), -math.floor((cell - 1) / 2) * 48)
	local border = Panel(b, 0.135, 0.11, 0.085, 1)
	border:SetVertexColor(0.30, 0.24, 0.14)
	local title = Text(b, key, "GameFontNormal", HALF - 72)
	title:SetPoint("TOPLEFT", 12, -7)
	title:SetWordWrap(false)
	local tip = Text(b, not help and key .. "_TIP" or nil, "GameFontHighlightSmall", HALF - 72)
	tip:SetPoint("TOPLEFT", 12, -23)
	tip:SetWordWrap(false)
	tip:SetAlpha(0.75)
	local track, paint = Toggle(b)
	track:SetPoint("RIGHT", -12, 0)
	b:SetScript("OnEnter", function() border:SetVertexColor(unpack(GOLD)) end)
	b:SetScript("OnLeave", function() border:SetVertexColor(0.30, 0.24, 0.14) end)
	b:SetScript("OnClick", function()
		ns.db[option] = not ns.db[option]
		if after then after() end
		Changed()
	end)
	refreshers[#refreshers + 1] = function()
		paint(ns.db[option])
		if help then tip:SetText(help()) end
	end
	b.title = title
	return b
end

local function Button(parent, width, key, click)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(width, 28)
	local border, fill = Panel(b, 0.24, 0.18, 0.1, 1)
	b.border, b.fill = border, fill
	border:SetVertexColor(unpack(GOLD))
	b.label = Text(b, key, "GameFontNormal")
	b.label:SetPoint("CENTER")
	b:SetScript("OnEnter", function() fill:SetVertexColor(0.36, 0.27, 0.13) end)
	b:SetScript("OnLeave", function() if b.Paint then b.Paint() else fill:SetVertexColor(0.24, 0.18, 0.1) end end)
	b:SetScript("OnClick", click)
	return b
end

-- A row of choices; exactly one is lit.
local function Choice(parent, x, y, width, choices, name, option, after)
	local gap, n = 6, #choices
	local each = (width - gap * (n - 1)) / n
	for i, value in ipairs(choices) do
		local b = Button(parent, each, nil, function()
			ns.db[option] = value
			if after then after(value) end
			Changed()
		end)
		b:SetPoint("TOPLEFT", x + (i - 1) * (each + gap), y)
		b.label:SetWidth(each - 10)
		b.label:SetJustifyH("CENTER")
		b.label:SetWordWrap(false)
		b.Paint = function()
			local on = ns.db[option] == value
			b.label:SetText(name(value))
			b.border:SetVertexColor(on and 1 or 0.30, on and 0.82 or 0.24, on and 0.42 or 0.14)
			b.fill:SetVertexColor(on and 0.36 or 0.12, on and 0.27 or 0.1, on and 0.13 or 0.075)
		end
		refreshers[#refreshers + 1] = b.Paint
	end
end

local function Caption(parent, key, x, y)
	local t = Text(parent, key, "GameFontHighlight")
	t:SetPoint("TOPLEFT", x, y)
	return t
end

---------------------------------------------------------------------------
-- Sample nameplate, drawn with the same parts the game uses
---------------------------------------------------------------------------
local function CreateSample(parent, width, nameSize)
	local s = CreateFrame("Frame", nil, parent)
	s:SetSize(width, 20)
	-- forever: the game's own art
	s.back = s:CreateTexture(nil, "BACKGROUND")
	s.back:SetAtlas("UI-HUD-CoolDownManager-Bar-BG")
	s.back:SetPoint("TOPLEFT", -2, 3)
	s.back:SetPoint("BOTTOMRIGHT", 6, -6)
	s.life = s:CreateTexture(nil, "ARTWORK")
	s.life:SetPoint("TOPLEFT"); s.life:SetPoint("BOTTOMLEFT")
	-- retail and easytank: ours
	s.gold = ns.CreateBarFrame(s)
	s.gold:Behind(s)
	s.gold:SetFrameLevel(s:GetFrameLevel())
	s.gold.top:SetFrameLevel(s:GetFrameLevel() + 3)
	s.level = CreateFrame("Frame", nil, s)
	s.level:SetPoint("TOPLEFT", s, "TOPRIGHT", 5, 3)
	s.level:SetPoint("BOTTOMLEFT", s, "BOTTOMRIGHT", 5, -2)
	s.level:SetWidth(28)
	local box = s.level:CreateTexture(nil, "BACKGROUND")
	box:SetAtlas("ui-hud-nameplates-levelindicator")
	box:SetAllPoints()
	local number = s.level:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	number:SetPoint("CENTER", -0.5, 0.5)
	number:SetText("61")
	s.levelGold = ns.CreateBarFrame(s)
	s.levelGold:SetPoint("TOPLEFT", s.level, "TOPLEFT", -2.25, -3)
	s.levelGold:SetPoint("BOTTOMRIGHT", s.level, "BOTTOMRIGHT", 0, 2)
	s.levelGold:Behind(s.level)
	s.levelGold:SetFrameLevel(s:GetFrameLevel())
	s.levelGold.top:SetFrameLevel(s:GetFrameLevel() + 3)
	s.name = s:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	s.name:SetWordWrap(false)
	local font = s.name:GetFont()
	if font then s.name:SetFont(font, nameSize or 11, "OUTLINE") end
	s.badge = ns.CreateBadge(s)

	function s:Paint(themeName, state, pct, life, holder, class)
		local theme = ns.THEMES[themeName]
		local dress = theme.dress
		local showLevel = not theme.wide or ns.db.retailLevel
		local full = showLevel and width or width + 33
		self:SetHeight(theme.barHeight)
		self.life:SetWidth(full * life)
		if dress then
			self.life:SetTexture(ns.MEDIA .. dress.bar)
			self.life:SetTexCoord(0, life, 0, 1)
			self.gold:Style(dress)
			self.levelGold:Style(dress)
			self.gold:ClearAllPoints()
			self.gold:SetPoint("TOPLEFT", self, "TOPLEFT", 0, 0)
			self.gold:SetPoint("BOTTOMRIGHT", self, "BOTTOMRIGHT", full - width, 0)
		else
			self.life:SetTexCoord(0, 1, 0, 1)
			self.life:SetAtlas("UI-HUD-CoolDownManager-Bar")
		end
		self.life:SetVertexColor(0.93, 0.17, 0.15)
		self.back:SetShown(not dress)
		self.gold:SetOn(dress ~= nil)
		self.levelGold:SetOn(dress ~= nil and showLevel)
		box:SetShown(not dress)
		number:SetShown(showLevel)
		self.name:ClearAllPoints()
		self.name:SetText(ns.L.SAMPLE_MOB)
		if theme.nameInside then
			self.name:SetJustifyH("LEFT")
			self.name:SetPoint("LEFT", 5, 0)
			self.name:SetPoint("RIGHT", full - width - 4, 0)
		else
			self.name:SetJustifyH("CENTER")
			self.name:SetPoint("BOTTOMLEFT", self, "TOPLEFT", 0, 2)
			self.name:SetPoint("RIGHT", self, "RIGHT", 0, 0) -- the game centres it over the bar
		end
		self.badge:Layout(self, self.level, theme)
		self.badge:Set(state, pct, holder, class, true)
	end
	return s
end
ns.CreateSample = CreateSample

local SAMPLES = {
	{ "HELD", 82, 0.9 }, { "SLIP", 14, 0.6 }, { "LOOSE", 71, 0.75, "Lyra", "MAGE" }, { "ALLY", 40, 0.45, "Borin", "WARRIOR" },
}

function ns.RefreshSamples()
	if not window or not window:IsShown() then return end
	for i, s in ipairs(samples) do
		local d = SAMPLES[i]
		s:Paint(ns.db.theme, d[1], d[2], d[3], d[4], d[5])
		s.dot:SetVertexColor(unpack(ns.Color(d[1])))
	end
	for name, card in pairs(cards) do card.sample:Paint(name, "HELD", 82, 0.8) end
end

---------------------------------------------------------------------------
-- Pages
---------------------------------------------------------------------------
local percent = function(v) return ("%d%%"):format(v) end
local signed = function(v) return (v > 0 and "+%d" or "%d"):format(v) end
local seconds = function(v) return ("%.1f s"):format(v) end
local hundred = function(v) return ("%d%%"):format(math.floor(v * 100 + 0.5)) end

local function PageTheme(p)
	local width = (CONTENT - 24) / 3
	for i, name in ipairs(ns.THEME_ORDER) do
		local b = CreateFrame("Button", nil, p)
		b:SetSize(width, 210)
		b:SetPoint("TOPLEFT", (i - 1) * (width + 12), 0)
		local border, fill = Panel(b, 0.07, 0.06, 0.05, 1)
		b.sample = CreateSample(b, 112)
		local grow = (width - 28) / 145 -- as wide as the text below it
		b.sample:SetScale(grow)
		b.sample:SetPoint("LEFT", b, "TOPLEFT", 14 / grow, -86 / grow)
		local title = Text(b, "THEME_" .. name, "GameFontNormal", width - 24)
		title:SetPoint("BOTTOMLEFT", 14, 30)
		local tip = Text(b, "THEME_" .. name .. "_TIP", "GameFontHighlightSmall", width - 24)
		tip:SetPoint("BOTTOMLEFT", 14, 13)
		tip:SetWordWrap(false)
		tip:SetAlpha(0.75)
		local mark = Icon(b, "Shield", 16)
		mark:SetPoint("BOTTOMRIGHT", -12, 28)
		mark:SetVertexColor(1, 0.82, 0.42)
		b:SetScript("OnClick", function() ns.PickTheme(name); Refresh() end)
		b:SetScript("OnEnter", function() if ns.db.theme ~= name then border:SetVertexColor(unpack(GOLD)) end end)
		local function Paint()
			local on = ns.db.theme == name
			mark:SetShown(on)
			if on then
				border:SetVertexColor(1, 0.82, 0.42)
				fill:SetVertexColor(0.17, 0.13, 0.08)
			else
				border:SetVertexColor(0.30, 0.24, 0.14)
				fill:SetVertexColor(0.07, 0.06, 0.05)
			end
		end
		b:SetScript("OnLeave", Paint)
		refreshers[#refreshers + 1] = Paint
		cards[name] = b
	end
	local note = Text(p, "THEME_NOTE", "GameFontHighlightSmall", HALF - 14)
	note:SetPoint("TOPLEFT", HALF + 22, -223)
	note:SetAlpha(0.75)
	local toggles = CreateFrame("Frame", nil, p)
	toggles:SetPoint("TOPLEFT", 0, -222)
	toggles:SetSize(CONTENT, 42)
	Switch(toggles, 1, "RETAIL_LEVEL", "retailLevel", function() ns.FixSlide(ns.Theme(), ns.db); ns.RefreshSkins() end)
end

local RIGHT = HALF + 10

local function PageBadge(p)
	Caption(p, "PLACE", 2, -2)
	Choice(p, 0, -20, CONTENT, ns.PLACES, function(v) return ns.L["PLACE_" .. v] end, "place", function() ns.db.offsetX, ns.db.offsetY = 0, 0 end)
	local toggles = CreateFrame("Frame", nil, p)
	toggles:SetPoint("TOPLEFT", 0, -60)
	toggles:SetSize(CONTENT, 90)
	Switch(toggles, 1, "SHOW_PERCENT", "showPercent")
	Switch(toggles, 2, "SHOW_ICON", "showIcon")
	Switch(toggles, 3, "SHOW_HOLDER", "showHolder")
	Switch(toggles, 4, "SHOW_TAUNT", "showTaunt", nil, function()
		local name = ns.TauntName()
		return name and ns.L.SHOW_TAUNT_TIP:format(name) or ns.L.NO_TAUNT
	end)
	local third = (CONTENT - 40) / 3
	Slider(p, 2, -168, third - 4, "SIZE", "scale", 0.7, 1.8, 0.05, hundred)
	Slider(p, third + 22, -168, third - 4, "TEXT_SIZE", "textSize", -2, 4, 1, signed)
	Slider(p, third * 2 + 42, -168, third - 4, "OPACITY", "opacity", 0.3, 1, 0.05, hundred)
	Slider(p, 2, -222, HALF - 4, "OFFSET_X", "offsetX", -100, 100, 1, signed, nil, function() return ns.SlideRange(ns.Theme(), ns.db) end)
	Slider(p, RIGHT + 2, -222, HALF - 4, "OFFSET_Y", "offsetY", -40, 40, 1, signed)
end

-- Opens the game's color picker for one state.
local function PickColor(state)
	local db = ns.db
	if db.palette ~= "custom" then
		db.colors = ns.Copy(ns.PALETTES[db.palette])
		db.palette = "custom"
	end
	local before = ns.Copy(db.colors[state])
	local function Apply(r, g, b)
		db.colors[state] = { r, g, b }
		ns.UpdatePalette()
		Changed()
	end
	ColorPickerFrame:SetupColorPickerAndShow({
		r = before[1], g = before[2], b = before[3], hasOpacity = false,
		swatchFunc = function() Apply(ColorPickerFrame:GetColorRGB()) end,
		cancelFunc = function() Apply(before[1], before[2], before[3]) end,
	})
	ns.UpdatePalette()
	Refresh()
end

local function PageAggro(p)
	Switch(p, 1, "ONLY_RISK", "onlyRisk")
	Switch(p, 2, "ONLY_TARGET", "onlyTarget")
	Switch(p, 3, "SKIP_MINOR", "skipMinor")
	Slider(p, RIGHT + 2, -50, HALF - 4, "WARN_AT", "warnAt", 5, 60, 5, percent)
	Caption(p, "COLORS", 2, -108)
	Choice(p, 0, -126, CONTENT, { "normal", "safe", "custom" }, function(v) return ns.L["PALETTE_" .. v] end, "palette", ns.UpdatePalette)
	local each = (CONTENT - 30) / 4
	for i, state in ipairs({ "HELD", "SLIP", "LOOSE", "ALLY" }) do
		local b = CreateFrame("Button", nil, p)
		b:SetSize(each, 34)
		b:SetPoint("TOPLEFT", (i - 1) * (each + 10), -166)
		local border = Panel(b, 0.135, 0.11, 0.085, 1)
		border:SetVertexColor(0.30, 0.24, 0.14)
		local swatch = b:CreateTexture(nil, "ARTWORK")
		ns.Slice(swatch, "PanelFill", 16)
		swatch:SetScale(0.4)
		swatch:SetPoint("LEFT", 25, 0)
		swatch:SetSize(50, 50)
		local label = Text(b, state, "GameFontHighlight", each - 48)
		label:SetPoint("LEFT", 38, 0)
		label:SetWordWrap(false)
		b:SetScript("OnEnter", function() border:SetVertexColor(unpack(GOLD)) end)
		b:SetScript("OnLeave", function() border:SetVertexColor(0.30, 0.24, 0.14) end)
		b:SetScript("OnClick", function() PickColor(state) end)
		refreshers[#refreshers + 1] = function() swatch:SetVertexColor(unpack(ns.Color(state))) end
	end
	local tip = Caption(p, "COLORS_TIP", 2, -210)
	tip:SetFontObject(GameFontHighlightSmall)
	tip:SetAlpha(0.75)
end

local function StopMoving()
	if window.moving then window.moving = false; ns.MoveToast(false) end
end

local function PageWarn(p)
	Switch(p, 1, "TOAST", "toast")
	Switch(p, 2, "WARN_SLIP", "warnSlip")
	Switch(p, 3, "COUNTER", "counter", function() StopMoving(); ns.QueueCounter() end)
	Slider(p, RIGHT + 2, -50, HALF - 4, "GLOW", "glow", 0, 1, 0.05, hundred)
	Caption(p, "SOUND", 2, -108)
	Choice(p, 0, -126, HALF, { "Chime", "Bell", "Wood" }, function(v) return ns.L["SOUND_" .. v] end, "sound", function() ns.PlayChime() end)
	Slider(p, RIGHT + 2, -108, HALF - 4, "VOLUME", "volume", 0, 100, 20, percent, function() ns.PlayChime() end)
	Slider(p, 2, -168, HALF - 4, "TOAST_SCALE", "toastScale", 0.7, 1.8, 0.05, hundred, function() ns.PlaceToast() end)
	Slider(p, RIGHT + 2, -168, HALF - 4, "TOAST_TIME", "toastTime", 1, 6, 0.5, seconds)
	Slider(p, 2, -216, HALF - 4, "DELAY", "delay", 0.1, 1.5, 0.05, function(v) return ("%.2f s"):format(v) end)
	local width = (HALF - 10) / 2
	local test = Button(p, width, "TEST", function() StopMoving(); Refresh(); ns.TestWarning() end)
	test:SetPoint("TOPLEFT", RIGHT, -222)
	window.move = Button(p, width, nil, function()
		window.moving = not window.moving
		ns.MoveToast(window.moving)
		Refresh()
	end)
	window.move:SetPoint("LEFT", test, "RIGHT", 10, 0)
end

local function PageRules(p)
	Caption(p, "ROLE", 2, -2)
	Choice(p, 0, -20, CONTENT, { "auto", "tank", "other" }, function(v) return ns.L["ROLE_" .. v] end, "role", ns.CheckRole)
	local note = Text(p, nil, "GameFontHighlightSmall", CONTENT - 4)
	note:SetPoint("TOPLEFT", 2, -56)
	note:SetAlpha(0.75)
	refreshers[#refreshers + 1] = function() note:SetText(ns.tank and ns.L.ROLE_NOTE_TANK or ns.L.ROLE_NOTE_OTHER) end
	local toggles = CreateFrame("Frame", nil, p)
	toggles:SetPoint("TOPLEFT", 0, -96)
	toggles:SetSize(CONTENT, 90)
	Switch(toggles, 1, "SMART_TAB", "smartTab", ns.UpdateSmartTab, function()
		return not IsInGroup() and ns.L.TAB_SOLO or ns.smartWorks and ns.L.TAB_OK or ns.L.TAB_LIMITED
	end)
	Switch(toggles, 2, "MOUSE_FIRST", "mouseFirst", ns.UpdateSmartTab)
	Switch(toggles, 3, "ONLY_GROUP", "onlyGroup")
	-- Named after the tank stance of your class; the classes without one do not get this rule.
	local stance = Switch(toggles, 4, "ONLY_STANCE", "onlyFury", function() ns.CheckStance() end, function()
		local _, class = ns.StanceName()
		return ns.L.ONLY_STANCE_TIP:format(class or "")
	end)
	refreshers[#refreshers + 1] = function()
		local name = ns.StanceName()
		stance:SetShown(name ~= nil)
		stance.title:SetText(ns.L.ONLY_STANCE:format(name or ""))
	end
	Caption(p, "RESCUE", 2, -204)
	local key
	key = Button(p, CONTENT, nil, function()
		if InCombatLockdown() then return end
		key.waiting = not key.waiting
		key:EnableKeyboard(key.waiting)
		key.Paint()
	end)
	key:SetPoint("TOPLEFT", 0, -222)
	key:EnableKeyboard(false)
	key.Paint = function()
		key.label:SetText(key.waiting and ns.L.RESCUE_WAIT or ns.RescueKey() or ns.L.RESCUE_NONE)
		key.fill:SetVertexColor(key.waiting and 0.36 or 0.12, key.waiting and 0.27 or 0.1, key.waiting and 0.13 or 0.075)
	end
	key:SetScript("OnKeyDown", function(self, pressed)
		if not self.waiting or pressed:find("SHIFT") or pressed:find("CTRL") or pressed:find("ALT") then return end
		if pressed == "ESCAPE" then
			ns.SetRescueKey(nil)
		else
			ns.SetRescueKey((IsAltKeyDown() and "ALT-" or "") .. (IsControlKeyDown() and "CTRL-" or "") .. (IsShiftKeyDown() and "SHIFT-" or "") .. pressed)
		end
		self.waiting = false
		self:EnableKeyboard(false)
		self.Paint()
	end)
	key:SetScript("OnHide", function(self) self.waiting = false; self:EnableKeyboard(false) end)
	refreshers[#refreshers + 1] = key.Paint
end

local function PageGeneral(p)
	Caption(p, "LANGUAGE", 2, -2)
	Choice(p, 0, -20, CONTENT, ns.LANGUAGES, ns.LanguageName, "language", ns.SetLanguage)
	local commands = Text(p, "COMMANDS", "GameFontHighlightSmall", CONTENT - 4)
	commands:SetPoint("TOPLEFT", 2, -68)
	commands:SetAlpha(0.75)
	local toggles = CreateFrame("Frame", nil, p)
	toggles:SetPoint("TOPLEFT", 0, -96)
	toggles:SetSize(CONTENT, 42)
	Switch(toggles, 1, "BUTTON", "button", ns.UpdateButton)
	Switch(toggles, 2, "DOCK", "dock", ns.UpdateButton)
	-- The window only changes size when the mouse is let go: growing under the cursor would make the slider jump.
	local size = Slider(p, 2, -152, HALF - 4, "WINDOW_SIZE", "windowScale", 0.8, 2, 0.01, hundred, function()
		if not IsMouseButtonDown("LeftButton") then ns.ScaleWindow() end
	end)
	size:SetScript("OnMouseUp", function() C_Timer.After(0, function() ns.Safe("window", ns.ScaleWindow) end) end)
	Slider(p, RIGHT + 2, -152, HALF - 4, "BUTTON_SIZE", "buttonSize", 22, 72, 1, function(v) return ("%d"):format(v) end, ns.UpdateButton)
	local reset = Button(p, HALF, "RESET", function() ns.ResetAll() end)
	reset:SetPoint("TOPLEFT", 0, -208)
	local tip = Text(p, "RESET_TIP", "GameFontHighlightSmall", HALF - 14)
	tip:SetPoint("LEFT", reset, "RIGHT", 22, 0)
	tip:SetAlpha(0.75)
end

local PAGES = {
	{ "PAGE_THEME", "IconTheme", PageTheme }, { "PAGE_RULES", "IconKeys", PageRules },
	{ "PAGE_BADGE", "IconBadge", PageBadge }, { "PAGE_AGGRO", "Shield", PageAggro },
	{ "PAGE_WARN", "IconBell", PageWarn }, { "PAGE_GENERAL", "IconGear", PageGeneral },
}

function ns.ShowPage(index)
	window.page = index
	for i, p in ipairs(pages) do
		local on = i == index
		p:SetShown(on)
		tabs[i].fill:SetAlpha(on and 1 or 0)
		tabs[i].bar:SetShown(on)
		local r, g, b = 0.72, 0.67, 0.58
		if on then r, g, b = 1, 0.85, 0.48 end
		tabs[i].icon:SetVertexColor(r, g, b)
		tabs[i].label:SetTextColor(r, g, b)
	end
end

function Refresh()
	if not window then return end
	for _, t in ipairs(texts) do t[1]:SetText(ns.L[t[2]]) end
	for _, fn in ipairs(refreshers) do fn() end
	window.move.label:SetText(window.moving and ns.L.DONE or ns.L.MOVE)
	ns.RefreshSamples()
end

ns.RefreshOptions = Refresh

function ns.ResetAll()
	StopMoving()
	local before = ns.db.styleBefore
	for key, value in pairs(ns.defaults) do ns.db[key] = ns.Copy(value) end
	if before ~= "" and not InCombatLockdown() then C_CVar.SetCVar("nameplateStyle", before) end
	ns.db.theme = C_CVar.GetCVar("nameplateStyle") == "0" and "retail" or "forever"
	ns.db.showIcon = ns.Theme().defaultIcon or false
	ns.UpdatePalette()
	ns.SetLanguage("auto")
	ns.PlaceToast()
	ns.UpdateSmartTab()
	ns.QueueCounter()
	ns.CheckRole()
	ns.ApplyEnabled()
	ns.ResetButton()
	ns.ScaleWindow()
	ns.RefreshSkins()
	Changed()
end

-- Keeps the window where it is, and never lets it outgrow the screen.
function ns.ScaleWindow()
	if not window then return end
	local room = math.min(UIParent:GetWidth() * 0.96 / W, UIParent:GetHeight() * 0.96 / H)
	local new, old = math.min(ns.db.windowScale, room), window:GetScale()
	if math.abs(new - old) < 0.001 then return end
	local x, y = window:GetCenter()
	local cx, cy = UIParent:GetCenter()
	if not (x and cx) then window:SetScale(new) return end
	window:SetScale(new)
	window:ClearAllPoints()
	window:SetPoint("CENTER", UIParent, "CENTER", (x * old - cx) / new, (y * old - cy) / new)
end

local function Create()
	window = CreateFrame("Frame", "EasyTankLifeOptions", UIParent)
	window:SetSize(W, H)
	window:SetPoint("CENTER")
	window:SetFrameStrata("DIALOG")
	ns.ScaleWindow()
	window:SetClampedToScreen(true)
	window:SetMovable(true)
	window:EnableMouse(true)
	window:RegisterForDrag("LeftButton")
	window:SetScript("OnDragStart", window.StartMoving)
	window:SetScript("OnDragStop", window.StopMovingOrSizing)
	Panel(window, 0.105, 0.085, 0.065, 0.98, 1):SetVertexColor(unpack(GOLD))
	table.insert(UISpecialFrames, "EasyTankLifeOptions")

	-- Side: logo, pages, reset
	local logo = Icon(window, "Logo", 42)
	logo:SetPoint("TOPLEFT", 16, -20)
	local title = Text(window, nil, "GameFontNormalLarge")
	title:SetPoint("TOPLEFT", 65, -23)
	title:SetText("Easy Tank")
	local second = Text(window, nil, "GameFontNormalLarge") -- two lines, level with the logo: the switch needs the width
	second:SetPoint("TOPLEFT", 65, -42)
	second:SetText("Life")
	local version = Text(window, nil, "GameFontHighlightSmall")
	version:SetPoint("BOTTOMLEFT", second, "BOTTOMRIGHT", 6, 1)
	version:SetText(ns.VERSION)
	version:SetAlpha(0.6)
	-- The switch for the whole addon, in line with the right edge of the page buttons.
	local power = CreateFrame("Button", nil, window)
	power:SetSize(40, 42)
	power:SetPoint("TOPRIGHT", window, "TOPLEFT", SIDE - 6, -20)
	local track, paint = Toggle(power)
	track:SetPoint("RIGHT", 0, 0)
	power:SetScript("OnClick", function() ns.SetEnabled(not ns.db.enabled) end)
	refreshers[#refreshers + 1] = function() paint(ns.db.enabled) end
	local divider = window:CreateTexture(nil, "ARTWORK")
	divider:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 0.35)
	divider:SetWidth(1)
	divider:SetPoint("TOPLEFT", SIDE + 10, -20)
	divider:SetPoint("BOTTOMLEFT", SIDE + 10, 20)
	for i, page in ipairs(PAGES) do
		local b = CreateFrame("Button", nil, window)
		b:SetSize(SIDE - 22, 38)
		b:SetPoint("TOPLEFT", 16, -84 - (i - 1) * 42)
		b.fill = b:CreateTexture(nil, "BACKGROUND")
		ns.Slice(b.fill, "PanelFill", 16)
		b.fill:SetScale(0.6)
		b.fill:SetAllPoints()
		b.fill:SetVertexColor(0.24, 0.18, 0.1)
		b.bar = b:CreateTexture(nil, "ARTWORK")
		b.bar:SetColorTexture(1, 0.82, 0.42, 1)
		b.bar:SetSize(3, 20)
		b.bar:SetPoint("LEFT", 3, 0)
		b.icon = Icon(b, page[2], 18)
		b.icon:SetPoint("LEFT", 13, 0)
		b.label = Text(b, page[1], "GameFontNormal", SIDE - 66)
		b.label:SetPoint("LEFT", 40, 0)
		b.label:SetWordWrap(false)
		b:SetScript("OnClick", function() ns.ShowPage(i) end)
		tabs[i] = b
	end

	-- Top: live preview
	local head = Text(window, nil, "GameFontNormal")
	refreshers[#refreshers + 1] = function() head:SetText(ns.db.enabled and ns.L.SUBTITLE or ns.L.OFF) end
	head:SetPoint("TOPLEFT", SIDE + 24, -22)
	local close = CreateFrame("Button", nil, window)
	close:SetSize(26, 26)
	close:SetPoint("TOPRIGHT", -12, -12)
	local x = Icon(close, "IconClose", 18)
	x:SetPoint("CENTER")
	x:SetVertexColor(0.85, 0.7, 0.4)
	close:SetScript("OnEnter", function() x:SetVertexColor(1, 0.4, 0.3) end)
	close:SetScript("OnLeave", function() x:SetVertexColor(0.85, 0.7, 0.4) end)
	close:SetScript("OnClick", function() window:Hide() end)

	local stage = CreateFrame("Frame", nil, window)
	stage:SetPoint("TOPLEFT", SIDE + 24, -46)
	stage:SetSize(CONTENT, 138)
	refreshers[#refreshers + 1] = function() stage:SetAlpha(ns.db.enabled and 1 or 0.35) end
	Panel(stage, 0.17, 0.19, 0.165, 1):SetVertexColor(0.36, 0.29, 0.16)
	for i, d in ipairs(SAMPLES) do
		local x, y = (i - 1) % 2 * (CONTENT / 2), -math.floor((i - 1) / 2) * 62
		local s = CreateSample(stage, 112, 10)
		s:SetPoint("LEFT", stage, "TOPLEFT", x + 122, y - 46)
		s.dot = Icon(stage, "Shield", 9)
		s.dot:SetPoint("LEFT", stage, "TOPLEFT", x + 16, y - 46)
		local caption = Text(stage, d[1], "GameFontHighlightSmall", 86)
		caption:SetPoint("LEFT", s.dot, "RIGHT", 4, 0)
		caption:SetWordWrap(false)
		samples[i] = s
	end

	for i, page in ipairs(PAGES) do
		local p = CreateFrame("Frame", nil, window)
		p:SetPoint("TOPLEFT", SIDE + 24, -200)
		p:SetPoint("BOTTOMRIGHT", -16, 16)
		pages[i] = p
		page[3](p)
	end
	ns.ShowPage(1)
	window:SetScript("OnShow", function() ns.ScaleWindow(); Refresh() end)
	window:SetScript("OnHide", StopMoving)
	window:Hide()
end

function ns.ToggleOptions()
	if not window then Create() end
	window:SetShown(not window:IsShown())
end

-- Entry in the game's own Options > AddOns list.
table.insert(ns.starters, function()
	if not (Settings and Settings.RegisterCanvasLayoutCategory) then return end
	local page = CreateFrame("Frame")
	page:Hide()
	page:SetScript("OnShow", function(self)
		if not self.button then
			self.button = Button(self, 200, nil, ns.ToggleOptions)
			self.button:SetPoint("TOPLEFT", 16, -16)
		end
		self.button.label:SetText(ns.L.OPEN)
	end)
	Settings.RegisterAddOnCategory(Settings.RegisterCanvasLayoutCategory(page, "Easy Tank Life"))
end)
