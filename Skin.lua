-- Dresses the bar for the Retail and Easy Tank themes. With the Forever theme
-- nothing here runs: Blizzard's nameplate stays exactly as it is.
local _, ns = ...

local skins = {}   -- unit frame -> state
local BLIZZARD_BAR = "UI-HUD-CoolDownManager-Bar"
local LEVEL_ROOM = 33 -- gap (5) + level box (28)

-- A back and a line around a box. Also used by the options preview.
function ns.CreateBarFrame(parent)
	local f = CreateFrame("Frame", nil, parent)
	f.back = f:CreateTexture(nil, "BACKGROUND", nil, -8)
	local top = CreateFrame("Frame", nil, f)
	top:SetAllPoints()
	f.top = top
	f.line = top:CreateTexture(nil, "OVERLAY")
	function f:Style(dress)
		if self.dress == dress then return end
		self.dress = dress
		for region, file in pairs({ back = "Back", line = "Line" }) do
			local tex = self[region]
			ns.Slice(tex, dress.art .. file, 18)
			tex:SetScale(0.25)
			tex:ClearAllPoints()
			tex:SetPoint("TOPLEFT", self, "TOPLEFT", -dress.out * 4, dress.out * 4)
			tex:SetPoint("BOTTOMRIGHT", self, "BOTTOMRIGHT", dress.out * 4, -dress.out * 4)
		end
		self.back:SetVertexColor(unpack(dress.back))
		self.line:SetVertexColor(unpack(dress.line))
	end
	-- The game draws its bar on the same level as the nameplate, so a back of our own on that level can
	-- land on top of the life. Living inside the bar, on its lowest layer, it is always behind.
	function f:Behind(host)
		self.back:SetParent(host)
		self.back:SetDrawLayer("BACKGROUND", -8)
	end
	function f:SetOn(on)
		self:SetShown(on)
		self.back:SetShown(on)
	end
	return f
end

local function PaintTarget(s)
	local dress = ns.Theme().dress
	if not dress then return end
	local target = C_NamePlate.GetNamePlateForUnit("target")
	local c = target ~= nil and target == s.plate and dress.target or dress.line
	s.frame.line:SetVertexColor(unpack(c))
	s.level.line:SetVertexColor(unpack(c))
end

function ns.MarkTarget()
	for _, s in pairs(skins) do if s.on then PaintTarget(s) end end
end

local function Fade(bar, level, alpha)
	bar.bgTexture:SetAlpha(alpha)
	if bar.selectedBorder then bar.selectedBorder:SetAlpha(alpha) end
	if bar.deselectedOverlay then bar.deselectedOverlay:SetAlpha(alpha) end
	if level and level.playerLevelDiffIcon then level.playerLevelDiffIcon:SetAlpha(alpha) end
	if level and level.selectedBorder then level.selectedBorder:SetAlpha(alpha) end
end

local function Dress(uf, s)
	local theme = ns.Theme()
	local dress = theme.dress
	local container, level = uf.HealthBarsContainer, uf.PlayerLevelDiffFrame
	local bar = container.healthBar
	local hasLevel = level ~= nil and level:IsShown()
	local hideLevel = hasLevel and theme.wide and not ns.db.retailLevel
	bar.barTexture:SetTexture(ns.MEDIA .. dress.bar)
	Fade(bar, level, 0)
	-- Retail has no level box: the bar takes its room, level with the cast bar below.
	bar:ClearAllPoints()
	bar:SetPoint("TOPLEFT", container, "TOPLEFT", 0, 0)
	bar:SetPoint("BOTTOMRIGHT", container, "BOTTOMRIGHT", hideLevel and LEVEL_ROOM or 0, 0)
	if level then level:SetAlpha(hideLevel and 0 or 1) end
	s.frame:Style(dress)
	s.level:Style(dress)
	s.frame:SetOn(true)
	s.level:SetOn(hasLevel and not hideLevel)
	PaintTarget(s)
end

local function Create(uf)
	local s = { frame = ns.CreateBarFrame(UIParent), level = ns.CreateBarFrame(UIParent) }
	s.frame:Behind(uf.HealthBarsContainer.healthBar)
	if uf.PlayerLevelDiffFrame then s.level:Behind(uf.PlayerLevelDiffFrame) end
	s.frame:SetOn(false)
	s.level:SetOn(false)
	-- The game redraws its bar when sizes change: dress it again afterwards.
	if uf.UpdateAnchors then
		hooksecurefunc(uf, "UpdateAnchors", function()
			if s.on then ns.Safe("skin", Dress, uf, s) end
		end)
	end
	skins[uf] = s
	return s
end

local function Ready(uf)
	return uf and uf.HealthBarsContainer and uf.HealthBarsContainer.healthBar
		and uf.HealthBarsContainer.healthBar.barTexture
end

local function Seat(frame, plate, level)
	frame:SetParent(plate)
	frame:SetFrameStrata(plate:GetFrameStrata())
	frame:SetFrameLevel(level)
	frame.top:SetFrameLevel(level + 4)
	frame:ClearAllPoints()
end

-- The game reuses unit frames on other nameplates, so the frames are re-seated each time.
function ns.ApplySkin(plate, uf)
	if not ns.Theme().dress then ns.RemoveSkin(uf) return end
	if not Ready(uf) then return end
	local s = skins[uf] or Create(uf)
	s.on, s.plate = true, plate
	local level = plate:GetFrameLevel()
	Seat(s.frame, plate, level)
	s.frame:SetAllPoints(uf.HealthBarsContainer.healthBar)
	Seat(s.level, plate, level)
	if uf.PlayerLevelDiffFrame then
		-- Same top and bottom as the bar, and one shared line between the two.
		s.level:SetPoint("TOPLEFT", uf.PlayerLevelDiffFrame, "TOPLEFT", -2.25, -3)
		s.level:SetPoint("BOTTOMRIGHT", uf.PlayerLevelDiffFrame, "BOTTOMRIGHT", 0, 2)
	end
	ns.Safe("skin", Dress, uf, s)
end

local function Undress(uf)
	local container, level = uf.HealthBarsContainer, uf.PlayerLevelDiffFrame
	local bar = container.healthBar
	bar.barTexture:SetAtlas(BLIZZARD_BAR, true)
	bar:ClearAllPoints()
	bar:SetPoint("TOPLEFT", container, "TOPLEFT", 0, 0)
	bar:SetPoint("BOTTOMRIGHT", container, "BOTTOMRIGHT", 0, 0)
	Fade(bar, level, 1)
	if level then level:SetAlpha(1) end
end

function ns.RemoveSkin(uf)
	local s = uf and skins[uf]
	if not s or not s.on then return end
	s.on, s.plate = false, nil
	s.frame:SetOn(false)
	s.level:SetOn(false)
	ns.Safe("skin", Undress, uf)
end
