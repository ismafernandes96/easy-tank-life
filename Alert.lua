-- A quiet notice: small, short, and never more than one sound every few seconds.
local _, ns = ...

local toast
local lastSound = -10
local counter

local function Create()
	toast = CreateFrame("Frame", "EasyTankLifeToast", UIParent)
	toast:SetSize(236, 34)
	toast:SetFrameStrata("HIGH")
	toast:SetClampedToScreen(true)
	toast:Hide()

	local fill = toast:CreateTexture(nil, "BACKGROUND")
	ns.Slice(fill, "PanelFill", 16)
	fill:SetAllPoints()
	fill:SetVertexColor(0.13, 0.105, 0.08, 0.88)
	local border = toast:CreateTexture(nil, "BORDER")
	ns.Slice(border, "PanelBorder", 16)
	border:SetAllPoints()
	border:SetVertexColor(0.79, 0.62, 0.27, 0.9)

	local icon = toast:CreateTexture(nil, "ARTWORK")
	icon:SetTexture(ns.MEDIA .. "Broken")
	icon:SetSize(18, 18)
	icon:SetPoint("LEFT", 11, 0)
	toast.icon = icon

	icon:ClearAllPoints()
	toast.text = toast:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	toast.text:SetPoint("CENTER", 13, 0)
	toast.text:SetWordWrap(false)
	icon:SetPoint("RIGHT", toast.text, "LEFT", -7, 0)

	local g = toast:CreateAnimationGroup()
	local function Alpha(from, to, duration, delay, order)
		local a = g:CreateAnimation("Alpha")
		a:SetFromAlpha(from); a:SetToAlpha(to); a:SetDuration(duration)
		a:SetStartDelay(delay); a:SetOrder(order); a:SetSmoothing("IN_OUT")
		return a
	end
	Alpha(0, 1, 0.2, 0, 1)
	toast.fade = Alpha(1, 0, 0.6, 1.7, 2)
	g:SetScript("OnFinished", function() if not toast.moving then toast:Hide() end end)
	toast.anim = g

	toast:SetMovable(true)
	toast:RegisterForDrag("LeftButton")
	toast:SetScript("OnDragStart", function(self) self:StartMoving() end)
	toast:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		local x, y = self:GetCenter()
		x, y = x * ns.db.toastScale, y * ns.db.toastScale
		local ux, uy = UIParent:GetCenter()
		ns.db.toastX, ns.db.toastY = math.floor(x - ux + 0.5), math.floor(y - uy + 0.5)
		ns.PlaceToast()
	end)
	toast:EnableMouse(false)
	ns.PlaceToast()
end

local function PlaceNotice()
	if not toast then return end
	local k = ns.db.toastScale
	toast:ClearAllPoints()
	toast:SetScale(k)
	toast:SetPoint("CENTER", UIParent, "CENTER", ns.db.toastX / k, ns.db.toastY / k)
end

local function PlaceCounter()
	if not counter then return end
	counter:ClearAllPoints()
	counter:SetPoint("CENTER", UIParent, "CENTER", ns.db.counterX, ns.db.counterY)
end

function ns.PlaceToast() PlaceNotice(); PlaceCounter() end

function ns.PlayChime()
	local level = math.floor(ns.db.volume / 20 + 0.5)
	if level > 0 then PlaySoundFile(ns.MEDIA .. ns.db.sound .. level .. ".ogg", "SFX") end
end

-- mob may be a hidden value; it is only handed over to be drawn.
function ns.ShowToast(state, mob, who, class)
	if not toast then Create() end
	toast.icon:SetTexture(ns.MEDIA .. (state == "LOOSE" and "Broken" or "Shield"))
	toast.icon:SetVertexColor(unpack(ns.Color(state)))
	if who then
		local c = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
		local hex = c and ("%02x%02x%02x"):format(math.floor(c.r * 255), math.floor(c.g * 255), math.floor(c.b * 255)) or "ffffff"
		toast.text:SetFormattedText("%s  |cffffd100>|r  |cff" .. hex .. "%s|r", mob, who)
	else
		toast.text:SetText(mob)
	end
	toast.anim:Stop()
	toast.fade:SetStartDelay(ns.db.toastTime)
	toast:Show()
	if not toast.moving then toast.anim:Play() end
end

function ns.HideToast()
	if toast and not toast.moving then toast.anim:Stop(); toast:Hide() end
end

function ns.TestWarning()
	ns.ShowToast("LOOSE", ns.L.SAMPLE_MOB, "Lyra", "MAGE")
	ns.PlayChime()
end

-- Optional counter: how many of the mobs you are fighting are on you.
local function CreateCounter()
	counter = CreateFrame("Frame", "EasyTankLifeCounter", UIParent)
	counter:SetSize(66, 26)
	counter:SetFrameStrata("MEDIUM")
	counter:SetClampedToScreen(true)
	counter:SetMovable(true)
	counter:RegisterForDrag("LeftButton")
	counter:SetScript("OnDragStart", function(self) self:StartMoving() end)
	counter:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		local x, y = self:GetCenter()
		local ux, uy = UIParent:GetCenter()
		ns.db.counterX, ns.db.counterY = math.floor(x - ux + 0.5), math.floor(y - uy + 0.5)
		ns.PlaceToast()
	end)
	counter:EnableMouse(false)
	local fill = counter:CreateTexture(nil, "BACKGROUND")
	ns.Slice(fill, "PanelFill", 16)
	fill:SetScale(0.7)
	fill:SetAllPoints()
	fill:SetVertexColor(0.13, 0.105, 0.08, 0.88)
	counter.border = counter:CreateTexture(nil, "BORDER")
	ns.Slice(counter.border, "PanelBorder", 16)
	counter.border:SetScale(0.7)
	counter.border:SetAllPoints()
	counter.icon = counter:CreateTexture(nil, "ARTWORK")
	counter.icon:SetSize(14, 14)
	counter.text = counter:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	counter.text:SetPoint("CENTER", 9, 0)
	counter.icon:SetPoint("RIGHT", counter.text, "LEFT", -4, 0)
	counter:Hide()
	ns.PlaceToast()
end

local function PaintCounter(mine, total, loose)
	local c = ns.Color(loose > 0 and "LOOSE" or "HELD")
	counter.icon:SetTexture(ns.MEDIA .. (loose > 0 and "Broken" or "Shield"))
	counter.icon:SetVertexColor(c[1], c[2], c[3])
	counter.border:SetVertexColor(unpack(loose > 0 and c or ns.GOLD))
	counter.text:SetText(mine .. "/" .. total)
	counter:Show()
end

local function UpdateCounter()
	if not ns.db.counter and not counter then return end
	if not counter then CreateCounter() end
	if counter.moving then return end
	local mine, total, loose = 0, 0, 0
	for _, rec in pairs(ns.plates) do
		local s = rec.state
		if s == "HELD" or s == "SLIP" then mine, total = mine + 1, total + 1
		elseif s == "LOOSE" then loose, total = loose + 1, total + 1 end
	end
	if not ns.db.counter or total == 0 then counter:Hide() else PaintCounter(mine, total, loose) end
end
ns.QueueCounter = ns.Debounce(0.1, "counter", UpdateCounter)

function ns.MoveToast(on)
	if not toast then Create() end
	if ns.db.counter or counter then
		if not counter then CreateCounter() end
		counter.moving = on
		counter:EnableMouse(on)
		if on and ns.db.counter then PaintCounter(4, 5, 1) else counter:Hide(); ns.QueueCounter() end
	end
	toast.moving = on
	toast:EnableMouse(on)
	toast.anim:Stop()
	toast:SetAlpha(1)
	if on then
		ns.ShowToast("LOOSE", ns.L.DRAG_ME)
	else
		toast:Hide()
	end
end

function ns.Warn(unit, holder)
	local now = GetTime()
	if ns.db.toast then
		ns.ShowToast("LOOSE", UnitName(unit), holder and holder.name, holder and holder.class)
	end
	if now - lastSound >= 3 then
		lastSound = now
		ns.PlayChime()
	end
end

function ns.WarnSlip(unit)
	if ns.db.toast then ns.ShowToast("SLIP", UnitName(unit)) end
end
