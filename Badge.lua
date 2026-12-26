-- The small badge that sits by the health bar.
local _, ns = ...

local ICONS = { HELD = "Shield", SLIP = "Shield", LOOSE = "Broken", ALLY = "Ally", IDLE = "Shield", CALM = "Shield", NEAR = "Shield", ONME = "Shield" }

local Badge = {}
Badge.__index = Badge

local function Slice(tex, file, margin)
	tex:SetTexture(ns.MEDIA .. file)
	tex:SetTextureSliceMargins(margin, margin, margin, margin)
	if tex.SetTextureSliceMode and Enum.UITextureSliceMode then
		tex:SetTextureSliceMode(Enum.UITextureSliceMode.Stretched)
	end
end
ns.Slice = Slice

function ns.CreateBadge(parent)
	local b = setmetatable({}, Badge)
	local f = CreateFrame("Frame", nil, parent)
	b.frame = f
	f:SetFrameStrata(parent:GetFrameStrata())
	f:SetFrameLevel(parent:GetFrameLevel() + 60)
	f:EnableMouse(false)

	b.glow = f:CreateTexture(nil, "BACKGROUND", nil, -2)
	b.glow:SetTexture(ns.MEDIA .. "Glow")
	b.glow:SetPoint("TOPLEFT", -14, 11)
	b.glow:SetPoint("BOTTOMRIGHT", 14, -11)
	b.glow:SetBlendMode("ADD")
	b.glow:SetAlpha(0)

	b.fill = f:CreateTexture(nil, "BACKGROUND")
	b.border = f:CreateTexture(nil, "BORDER")
	b.icon = f:CreateTexture(nil, "ARTWORK")

	b.text = f:CreateFontString(nil, "OVERLAY")
	b.text:SetFontObject(GameFontHighlightSmall)
	b.text:SetWordWrap(false)
	b.holder = f:CreateFontString(nil, "OVERLAY")
	b.holder:SetFontObject(GameFontHighlightSmall)
	b.holder:SetJustifyH("LEFT")
	b.holder:SetWordWrap(false)

	-- Golden shield, only on loose mobs: lit when your taunt is ready.
	local t = CreateFrame("Frame", nil, f)
	t:SetSize(14, 14)
	t.icon = t:CreateTexture(nil, "ARTWORK")
	t.icon:SetAllPoints()
	t.icon:SetTexture(ns.MEDIA .. "Taunt")
	t.cooldown = CreateFrame("Cooldown", nil, t, "CooldownFrameTemplate")
	t.cooldown:SetAllPoints()
	t.cooldown:SetDrawEdge(false)
	t.cooldown:SetDrawBling(false)
	t.cooldown:SetHideCountdownNumbers(true)
	t.cooldown:SetSwipeTexture(ns.MEDIA .. "Shield") -- the shadow follows the shield's outline
	t.cooldown:SetSwipeColor(0, 0, 0, 0.7)
	t:Hide()
	b.taunt = t

	-- Slow, soft pulse; the engine animates it, so it costs no script time.
	local pulse = b.glow:CreateAnimationGroup()
	pulse:SetLooping("BOUNCE")
	local a = pulse:CreateAnimation("Alpha")
	a:SetFromAlpha(0.12)
	a:SetDuration(0.7)
	a:SetSmoothing("IN_OUT")
	b.pulse, b.pulseAlpha = pulse, a

	f:Hide()
	return b
end

function Badge:Style(theme)
	local db, look = ns.db, ns.Look(theme)
	self.look = look
	if self.theme ~= theme then
		self.theme = theme
		local art = theme.badge
		for region, file in pairs({ fill = "Back", border = "Line" }) do
			local tex = self[region]
			Slice(tex, art.art .. file, 18)
			tex:SetScale(art.slice)
			tex:SetAllPoints()
		end
		self.fill:SetVertexColor(unpack(art.back))
	end
	local font = self.text:GetFont()
	if font then
		self.text:SetFont(font, theme.font + look.textSize, "OUTLINE")
		self.holder:SetFont(font, theme.font - 1 + look.textSize, "OUTLINE")
	end
	self.icon:SetSize(theme.icon + look.textSize, theme.icon + look.textSize)
	self.frame:SetHeight(theme.height + look.textSize)
	self.frame:SetAlpha(db.opacity)
	self.pulseAlpha:SetToAlpha(math.max(0.12, db.glow))
end

-- level: Blizzard's level box, when the layout has one.
function Badge:Layout(anchor, level, theme)
	local db = ns.db
	theme = theme or ns.Theme()
	self:Style(theme)
	local look = self.look
	local f, k = self.frame, look.scale
	local hasLevel = level and level:IsShown() and not (theme.wide and not db.retailLevel)
	-- "out" is how far the bar's frame reaches beyond the bar: edges must match it.
	local out = theme.dress and theme.dress.out or 2.4
	local corner, inX, inY = anchor, out, out
	if hasLevel then
		corner = level
		if theme.dress then inX, inY = out, out - 3 else inX, inY = -theme.padX, -theme.padY end
	elseif level and level:IsShown() and theme.wide then
		inX = out + 33 -- the Retail bar also covers the room of the missing level box
	end
	local low, high = ns.SlideRange(theme, look)
	local slide = math.max(low, math.min(high, look.offsetX))
	local function At(point, target, relative, x, y)
		self.at = { point, target, relative, x, y + look.offsetY, slide, k }
	end
	f:SetScale(k)
	self.outward = true -- taunt shield and ally name go to the right, over free space
	if look.place == "left" then
		At("BOTTOMLEFT", anchor, "TOPLEFT", -out, out + theme.gap - (theme.dress and 1 or 0))
	elseif look.place == "side" then
		At("LEFT", corner, "RIGHT", inX + 3, 0)
	elseif look.place == "below" then
		At("TOPRIGHT", corner, "BOTTOMRIGHT", inX, -(theme.dress and out or -theme.padY) - 3)
	elseif theme.overLevel and hasLevel then
		At("BOTTOMRIGHT", corner, "TOPRIGHT", inX, inY + theme.gap)
	else
		-- A tab: its open bottom rests on the bar's own top line.
		self.outward = false
		At("BOTTOMRIGHT", anchor, "TOPRIGHT", hasLevel and out or inX, out + theme.gap - (theme.dress and 1 or 0))
	end
	-- Room to slide until the other end of the bar (the level box counts, unless the badge starts before it).
	local width = anchor:GetWidth()
	self.span, self.fromLeft = nil, look.place == "left"
	if look.place ~= "side" and not ns.IsSecret(width) and type(width) == "number" and width > 0 then
		self.span = width + out * 2
		self.spare = 0
		if theme.dress and hasLevel and look.place == "above" then
			self.spare = 33 -- starts before the level box: a badge too wide for the bar may go over it
		elseif level and level:IsShown() then
			self.span = self.span + 33 - (theme.dress and 0 or out + theme.padX)
		end
	end
	self.last = nil
	self:Put()
	self.taunt:ClearAllPoints()
	if self.outward then
		self.taunt:SetPoint("LEFT", f, "RIGHT", 3, 0)
	else
		self.taunt:SetPoint("RIGHT", f, "LEFT", -3, 0)
	end
	self.state, self.pct, self.sized = nil, nil, false
end

-- The far edge depends on how wide the badge is, so this also runs when its text changes width.
function Badge:Put()
	local a = self.at
	if not a then return end
	local x, k = a[6], a[7]
	if self.span and self.width then
		local room = self.span - self.width * k
		if self.fromLeft then
			x = math.min(math.max(0, room), x)
		else
			x = math.max(math.min(-room, self.spare), x)
		end
	end
	if x == self.last then return end
	self.last = x
	self.frame:ClearAllPoints()
	self.frame:SetPoint(a[1], a[2], a[3], (a[4] + x) / k, a[5] / k)
end

local function Width(fs, fallback)
	local w = fs:GetStringWidth()
	if ns.IsSecret(w) or type(w) ~= "number" then return fallback end
	return math.ceil(w)
end

-- Sizes the box to its contents, so the margins are the same on both sides.
local function Fit(self, name, class)
	local db, theme, look = ns.db, self.theme, self.look
	local wanted = look.showIcon
	local icon = wanted or not db.showPercent or self.noNumber
	local percent = db.showPercent and not self.noNumber
	local textWidth = percent and Width(self.text, 26 + look.textSize * 3) or 0
	local iconSize = icon and theme.icon + look.textSize or 0
	local inner = iconSize + (icon and percent and 2 or 0) + textWidth
	local inside = name and not self.outward
	if name then
		self.holder:SetText(name)
		local c = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
		if c then self.holder:SetTextColor(c.r, c.g, c.b) else self.holder:SetTextColor(1, 1, 1) end
	end
	local nameWidth = name and math.min(64, Width(self.holder, 64)) or 0
	if inside then inner = inner + 5 + nameWidth end
	local width = math.max(theme.minWidth, inner + theme.pad * 2)
	local x = (width - inner) / 2
	self.frame:SetWidth(width)
	self.width = width
	self:Put()

	self.icon:SetShown(icon)
	self.icon:ClearAllPoints()
	self.icon:SetPoint("LEFT", x, 0)
	self.text:SetShown(percent)
	self.text:ClearAllPoints()
	self.text:SetPoint("LEFT", x + iconSize + (icon and 2 or 0), 0)
	self.holder:SetShown(name ~= nil)
	if name then
		self.holder:ClearAllPoints()
		self.holder:SetWidth(nameWidth + 1)
		if inside then
			self.holder:SetPoint("LEFT", x + inner - nameWidth, 0)
		else
			self.holder:SetPoint("LEFT", self.frame, "RIGHT", self.taunt:IsShown() and 20 or 4, 0)
		end
	end
end

local function Paint(self, c)
	local line, t = self.theme.badge.line, self.theme.badge.tint
	if c then
		self.border:SetVertexColor(line[1] + (c[1] - line[1]) * t, line[2] + (c[2] - line[2]) * t, line[3] + (c[3] - line[3]) * t)
	else
		self.border:SetVertexColor(line[1], line[2], line[3])
	end
end

local function Calm(self)
	self.pulse:Stop()
	self.glow:SetAlpha(0)
	self.taunt:Hide()
	Paint(self)
end

-- state: HELD, SLIP, LOOSE, ALLY, IDLE. pct may be nil.
function Badge:Set(state, pct, holderName, holderClass, sample)
	if not ns.db.showHolder then holderName = nil end
	local changed = not self.sized or self.state ~= state or self.pct ~= pct or self.holderName ~= holderName
	if self.state ~= state then
		self.state = state
		local c = ns.Color(state)
		self.icon:SetTexture(ns.MEDIA .. ICONS[state])
		self.icon:SetVertexColor(c[1], c[2], c[3], 1)
		self.text:SetVertexColor(1, 1, 1, 1)
		self.text:SetTextColor(c[1], c[2], c[3])
		if state == "LOOSE" then
			Paint(self, c)
			self.glow:SetVertexColor(c[1], c[2], c[3])
			if ns.db.glow > 0 then self.pulse:Play() else self.pulse:Stop(); self.glow:SetAlpha(0) end
			ns.PaintTaunt(self.taunt, sample)
		else
			Calm(self)
		end
	end
	if changed then
		self.pct, self.holderName, self.sized, self.noNumber = pct, holderName, true, pct == nil
		self.text:SetText(pct and (pct .. "%") or "")
		Fit(self, holderName, holderClass)
	end
	self.frame:Show()
end

-- The game hid the values: hand them over untouched and let the client draw them.
function Badge:SetHidden(isTanking, scaled)
	if self.state ~= "HIDDEN" then
		self.state, self.pct, self.noNumber = "HIDDEN", nil, false
		self.icon:SetTexture(ns.MEDIA .. "Shield")
		self.text:SetTextColor(1, 1, 1)
		self.text:SetText("100%")
		Calm(self)
		Fit(self, nil)
		self.sized = false
	end
	ns.held = ns.held or CreateColor(unpack(ns.Color("HELD")))
	ns.loose = ns.loose or CreateColor(unpack(ns.Color("LOOSE")))
	-- Without a tank's job, having the mob on you is the bad side.
	local yes, no = ns.held, ns.loose
	if not ns.tank then yes, no = no, yes end
	self.icon:SetVertexColorFromBoolean(isTanking, yes, no)
	self.text:SetVertexColorFromBoolean(isTanking, yes, no)
	self.text:SetFormattedText("%.0f%%", scaled)
	self.frame:Show()
end

function Badge:Clear()
	if self.state then
		self.state = nil
		self.pulse:Stop()
	end
	self.frame:Hide()
end
