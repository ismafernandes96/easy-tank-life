-- Easy Tank Life: the round button that opens the settings. Loose on the screen, or docked on the minimap.
local _, ns = ...
local NAME = "Easy Tank Life"
local button

local function Place()
	local db = ns.db
	button:ClearAllPoints()
	if db.buttonX ~= 0 or db.buttonY ~= 0 then
		button:SetPoint("CENTER", UIParent, "BOTTOMLEFT", db.buttonX, db.buttonY)
	elseif Minimap then
		button:SetPoint("TOPLEFT", Minimap, "BOTTOMLEFT", 6, -6)
	else
		button:SetPoint("CENTER", UIParent, "CENTER", 0, 200)
	end
end

local function Create()
	local b = CreateFrame("Button", "EasyTankLifeButton", UIParent)
	button = b
	b:SetFrameStrata("MEDIUM")
	b:SetFrameLevel(20)
	b:SetClampedToScreen(true)
	b:SetMovable(true)
	b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	b:RegisterForDrag("LeftButton")
	local function Art(layer, file, out)
		local t = b:CreateTexture(nil, layer)
		t:SetTexture(ns.MEDIA .. file, nil, nil, "TRILINEAR")
		t:SetPoint("TOPLEFT", -out, out)
		t:SetPoint("BOTTOMRIGHT", out, -out)
		return t
	end
	Art("BACKGROUND", "Round", 5):SetVertexColor(0, 0, 0, 0.6)
	local icon = Art("ARTWORK", "Logo", 0)
	b.icon = icon
	local light = Art("HIGHLIGHT", "Round", 6)
	light:SetVertexColor(1, 0.85, 0.4, 0.5)
	light:SetBlendMode("ADD")
	local function Press(n)
		icon:SetPoint("TOPLEFT", n, -n)
		icon:SetPoint("BOTTOMRIGHT", -n, n)
	end
	b:SetScript("OnMouseDown", function() Press(1.5) end)
	b:SetScript("OnMouseUp", function() Press(0) end)
	b:SetScript("OnDragStart", function(self) self:StartMoving() end)
	b:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		self.dropped = GetTime()
		Press(0)
		local x, y = self:GetCenter()
		ns.db.buttonX, ns.db.buttonY = x, y
		Place()
	end)
	b:SetScript("OnClick", function(self)
		if self.dropped and GetTime() - self.dropped < 0.3 then return end -- it was only a drag
		ns.Safe("button", ns.ToggleOptions)
	end)
end

-- Docked, it is a standard minimap button, so button bars pick it up too.
local function Library()
	if not LibStub then return end
	local broker, icon = LibStub("LibDataBroker-1.1", true), LibStub("LibDBIcon-1.0", true)
	if not (broker and icon) then return end
	if not icon:IsRegistered(NAME) then
		if type(ns.db.minimapIcon) ~= "table" then ns.db.minimapIcon = {} end -- the library keeps the angle here
		ns.db.minimapIcon.hide = true
		icon:Register(NAME, broker:NewDataObject(NAME, {
			type = "launcher", label = NAME, text = NAME, icon = ns.MEDIA .. "Logo",
			OnClick = function() ns.Safe("button", ns.ToggleOptions) end,
			OnTooltipShow = function(tip)
				tip:AddLine("|cffe8c35aEasy Tank Life|r")
				tip:AddLine(ns.L.MINIMAP_HINT, 1, 1, 1)
			end,
		}), ns.db.minimapIcon)
	end
	return icon
end

function ns.UpdateButton()
	local db = ns.db
	local library = (db.dock or db.minimapIcon) and Library() -- untouched until you dock it once
	local docked = db.button and db.dock and library ~= nil
	if library then
		db.minimapIcon.hide = not docked
		if docked then library:Show(NAME) else library:Hide(NAME) end
	end
	if db.button and not docked then
		if not button then Create(); Place() end
		button:SetSize(db.buttonSize, db.buttonSize)
		button.icon:SetDesaturated(not db.enabled)
		button.icon:SetAlpha(db.enabled and 1 or 0.6)
		button:Show()
	elseif button then
		button:Hide()
	end
end

function ns.ResetButton()
	ns.UpdateButton()
	if button then Place() end
end

-- First time: join the Rota Certa button, if it is there, so the round buttons stay in a row.
local function JoinRow()
	local db, mate = ns.db, _G.RotaCertaBotao
	if not (button and mate and mate:IsVisible()) or db.buttonX ~= 0 or db.buttonY ~= 0 then return end
	local size = mate:GetWidth()
	local x, y = mate:GetCenter()
	if not x then return end
	local guide = _G.GPSProfissaoIcone
	local gx, gy, gs
	if guide and guide:IsVisible() and guide:GetCenter() then
		gs = guide:GetScale()
		gx, gy = guide:GetCenter()
		gx, gy, gs = gx * gs, gy * gs, gs * guide:GetWidth()
	end
	local step = size + 6
	for _, d in ipairs({ { -1, 0 }, { 1, 0 }, { -2, 0 }, { 2, 0 }, { 0, 1 } }) do
		local nx, ny = x + d[1] * step, y + d[2] * step
		local free = not gx or math.abs(nx - gx) > (size + gs) / 2 or math.abs(ny - gy) > (size + gs) / 2
		if free and nx > size and nx < UIParent:GetWidth() - size then
			db.buttonX, db.buttonY, db.buttonSize = nx, ny, math.floor(size + 0.5)
			ns.UpdateButton()
			Place()
			return
		end
	end
end

table.insert(ns.starters, function()
	ns.On("PLAYER_LOGIN", function()
		ns.UpdateButton()
		C_Timer.After(3, function() ns.Safe("button", JoinRow) end)
	end)
end)
