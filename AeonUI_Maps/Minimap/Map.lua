local AUI = select(2, ...)

local Schema = AUI.Schema

local SQUARE_MASK = "Interface\\BUTTONS\\WHITE8X8"
local HYBRID_ADDON = "Blizzard_HybridMinimap"
local BRONZE_ATLAS = "heavybronze-frame-basic"
-- How far the bronze frame reaches past the map on each side.
local BRONZE_OUT = { left = 9, top = 11, right = 7, bottom = 8 }
-- The room Blizzard's container keeps around its map: 215 by 226 around 198.
local CONTAINER_PAD = { width = 17, height = 28 }
local CLEAR = { r = 0, g = 0, b = 0, a = 0 }

Schema:Choices("minimapBorderStyle", { "FOREVER_MINIMAL_SHADED", "BRONZE" })
Schema:Boolean("minimap.enabled", false)
Schema:Number("minimap.size", 100, 100, 150, true)
Schema:Choice("minimap.border.style", "minimapBorderStyle", "FOREVER_MINIMAL_SHADED")

---@class AUIMinimapGeometry
---@field width number the square's side
---@field height number the square's side

---Restyles Blizzard's own minimap where it stands: square, sized from the profile and bordered. Blizzard's Edit Mode
---keeps placing and scaling `MinimapCluster`.
---@class AUIMinimap
---@field active boolean the module took the minimap over this session
---@field waiting boolean a login in combat waits for combat to end before taking it over
---@field pending boolean a change made in combat waits for combat to end
---@field geometry AUIMinimapGeometry? the map's size while active
---@field owner Frame? the border's owner, covering the map
---@field border AUIBorder?
---@field bronze Texture?
---@field hidden Frame?
local Map = {
	BASE_SIDE = 198,
	PIN_LEVEL = 5,
	active = false,
	waiting = false,
	pending = false,
}
AUI.Minimap = Map

---@param size number percent of Blizzard's map
---@return number side
function Map:Side(size)
	return self.BASE_SIDE * size / 100
end

---@return "FOREVER_MINIMAL_SHADED"|"BRONZE" style the stored style, or Forever Minimal Shaded where the client lacks
---the bronze atlas
function Map:BorderStyle()
	local style = AUI.Profile:Get("minimap.border.style")

	if style == "BRONZE" and AUI.can.bronzeBorder then
		return style
	end

	return "FOREVER_MINIMAL_SHADED"
end

---@return boolean
function Map:IsEnabled()
	return AUI.Profile:Get("minimap.enabled") == true
end

---@return boolean needed the switch differs from what this session runs, which only a reload changes
function Map:ReloadNeeded()
	return self:IsEnabled() ~= (self.active or self.waiting == true)
end

function Map:Build()
	local owner = CreateFrame("Frame", nil, Minimap)
	local hidden = CreateFrame("Frame")

	owner:SetAllPoints()
	hidden:Hide()

	local bronze = owner:CreateTexture(nil, "BORDER")

	bronze:SetPoint("TOPLEFT", -BRONZE_OUT.left, BRONZE_OUT.top)
	bronze:SetPoint("BOTTOMRIGHT", BRONZE_OUT.right, -BRONZE_OUT.bottom)
	bronze:Hide()

	self.owner = owner
	self.hidden = hidden
	self.bronze = bronze
	self.border = AUI.Border:Create(owner, true)
end

---Squares the map and its indoor variant, and keeps Blizzard's round frame art and zoom buttons out of sight.
function Map:TakeOver()
	Minimap:SetArchBlobRingScalar(0)
	Minimap:SetQuestBlobRingScalar(0)
	Minimap:SetTaskBlobRingScalar(0)

	-- Blizzard re-shows and re-textures the frame art but never sets its alpha.
	for _, texture in ipairs({ MinimapCompassTexture or false, MinimapCompassTextureUnderlay or false,
		MinimapBackdrop and MinimapBackdrop.StaticOverlayTexture or false }) do
		if texture then
			texture:SetAlpha(0)
		end
	end

	for _, key in ipairs({ "ZoomIn", "ZoomOut", "ZoomHitArea" }) do
		if Minimap[key] then
			Minimap[key]:SetParent(self.hidden)
		end
	end

	GetMinimapShape = function()
		return "SQUARE"
	end

	-- Forever sizes the container and sets its own mask again whenever rotation is switched.
	if AUI.can.minimapConfig then
		hooksecurefunc(MinimapCluster, "UpdateMinimapConfig", function()
			Map:Shape()
		end)
	end

	if C_AddOns.IsAddOnLoaded(HYBRID_ADDON) then
		self:MaskHybrid()
	else
		EventUtil.ContinueOnAddOnLoaded(HYBRID_ADDON, function()
			Map:MaskHybrid()
		end)
	end

	AUI.Events:Register("PLAYER_REGEN_ENABLED", self, self.OnCombatEnded)
	AUI.Callbacks:Register("Profile", self, self.OnProfileChanged)
end

---Gives the indoor map the square mask in place of its round one.
function Map:MaskHybrid()
	local hybrid = HybridMinimap

	if hybrid and hybrid.CircleMask then
		hybrid.CircleMask:SetTexture(SQUARE_MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
	end
end

---Puts the square mask, the map's side and the container's room around it on Blizzard's frames.
function Map:Shape()
	local geometry = self.geometry

	if not geometry then
		return
	end

	local side = geometry.width

	Minimap:SetMaskTexture(SQUARE_MASK)
	Minimap:SetSize(side, side)
	MinimapCluster.MinimapContainer:SetSize(side + CONTAINER_PAD.width, side + CONTAINER_PAD.height)

	-- The cluster sizes itself to its children only when laid out; Edit Mode's box and clamping use that size.
	if MinimapCluster.Layout then
		MinimapCluster:Layout()
	end
end

---Sizes and borders the map from the active profile. Out of combat only; in combat the latest request waits for combat
---to end.
function Map:Apply()
	if not self.active then
		return
	end

	if InCombatLockdown() then
		self.pending = true

		return
	end

	self.pending = false

	local side = self:Side(AUI.Profile:Get("minimap.size"))

	self.geometry = { width = side, height = side }
	self:Shape()

	local bronze = self:BorderStyle() == "BRONZE"
	local border = self.border --[[@as AUIBorder]]
	local frame = self.bronze --[[@as Texture]]

	if bronze then
		frame:SetAtlas(BRONZE_ATLAS)
	end

	frame:SetShown(bronze)
	border:Apply({ style = bronze and "NONE" or "FOREVER_MINIMAL_SHADED", color = AUI.Border.ART_COLOR,
		background = CLEAR })
	border:SetFrameLevel(Minimap:GetFrameLevel() + 1)

	-- A zoom change makes the map draw again at its new size.
	local zoom = Minimap:GetZoom()

	Minimap:SetZoom(zoom > 0 and 0 or 1)
	Minimap:SetZoom(zoom)

	-- LibDBIcon places every addon's button from the map's size and shape once; setting its radius places them again.
	local icon = AUI.Broker.icon

	if icon then
		icon:SetButtonRadius(icon.radius)
	end
end

function Map:OnCombatEnded()
	if self.pending then
		self:Apply()
	end
end

---Applies minimap changes once per frame, however many arrive (a slider's drag).
---@param path string?
function Map:OnProfileChanged(path)
	if path ~= nil and path:sub(1, 8) ~= "minimap." then
		return
	end

	AUI.Events:Coalesce("minimapApply", function()
		Map:Apply()
	end)
end

---Takes the minimap over at login when the module is enabled; a login in combat waits for combat to end.
function Map:Start()
	if self.active or not self:IsEnabled() then
		return
	end

	if InCombatLockdown() then
		self.waiting = true
		AUI.Events:Register("PLAYER_REGEN_ENABLED", self, function()
			AUI.Events:Unregister("PLAYER_REGEN_ENABLED", self)
			self.waiting = false
			self:Start()
		end)

		return
	end

	self:Build()
	self:TakeOver()
	self.active = true
	self:Apply()
end
