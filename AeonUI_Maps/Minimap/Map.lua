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
-- How far the Forever Minimal Shaded art reaches past the map: its 10.5-texel outset at the border's 0.5 art scale.
local SHADED_OUT = 5
-- Each client's header, keyed by the bar that stretches: Forever's zone text button or Retail's `BorderTop`, which holds
-- the zone text and the clock. `tracking` is Blizzard's gap after the tracking button; `bar` and `button` how far a
-- button overlaps the bar or the button to its left, negative for a gap; `compartment` the addon compartment's side,
-- whose Forever art draws smaller inside its frame than the other buttons' (measured in game).
local HEADER = {
	zone = { tracking = 0, bar = 4, button = 1, compartment = 26 },
	border = { tracking = 2, bar = -1, button = -1, compartment = 18 },
}
-- The map's corner the day and night frame is centered on, for each stored placement.
local DIEL_CORNERS = { "BOTTOMLEFT", "BOTTOMRIGHT", "TOPLEFT", "TOPRIGHT" }

Schema:Choices("minimapBorderStyle", { "FOREVER_MINIMAL_SHADED", "BRONZE" })
Schema:Boolean("minimap.enabled", false)
Schema:Number("minimap.size", 100, 100, 150, true)
Schema:Choice("minimap.border.style", "minimapBorderStyle", "FOREVER_MINIMAL_SHADED")
Schema:Number("minimap.header.offset", 0, 0, 10, true)
Schema:Boolean("minimap.calendar.enabled", true)
Schema:Boolean("minimap.compartment.enabled", true)
Schema:Choices("minimapDielCorner", DIEL_CORNERS)
Schema:Choice("minimap.diel.corner", "minimapDielCorner", "BOTTOMLEFT")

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
---@field underneath boolean Edit Mode's Header Underneath puts the header below the map
local Map = {
	BASE_SIDE = 198,
	PIN_LEVEL = 5,
	active = false,
	waiting = false,
	pending = false,
	underneath = false,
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

	if AUI.can.minimapHeader then
		self:StretchZoneText()

		-- Retail's clock, which the zone text ends at, loads on demand.
		if MinimapCluster.BorderTop then
			EventUtil.ContinueOnAddOnLoaded("Blizzard_TimeManager", function()
				Map:StretchZoneText()
			end)
		end

		-- Edit Mode's Header Underneath decides the edge, at login and on every layout or setting change; Blizzard's
		-- own handler anchors the header's frames back to the cluster first.
		self.underneath = (MinimapCluster.BorderTop or MinimapCluster.ZoneTextButton):GetPoint(1) == "BOTTOM"
		hooksecurefunc(MinimapCluster, "SetHeaderUnderneath", function(_, underneath)
			Map.underneath = underneath == true
			Map:LayHeader()
		end)

		-- Blizzard shows and hides these as tracking turns on and addons register.
		for _, frame in ipairs({ MinimapCluster.Tracking, AddonCompartmentFrame }) do
			frame:HookScript("OnShow", function()
				Map:LayHeader()
			end)
			frame:HookScript("OnHide", function()
				Map:LayHeader()
			end)
		end
	end

	-- Forever's day and night frame is placed again from the container's center whenever Edit Mode scales the map.
	if MinimapCluster.DielFrame then
		hooksecurefunc(MinimapCluster, "SetEditModeScale", function()
			Map:PlaceDiel()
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

---Lets the zone text widen with the row. Forever's keeps its left inset and gains the same inset on the right; Retail's
---zone button runs from its bar's left to the clock, and its text, centered in a fixed width, is pinned to both sides.
function Map:StretchZoneText()
	local zone, bar, clock = MinimapCluster.ZoneTextButton, MinimapCluster.BorderTop, TimeManagerClockButton

	if not bar then
		MinimapZoneText:SetPoint("RIGHT", zone, "RIGHT", -8, -1)

		return
	end

	MinimapZoneText:ClearAllPoints()
	MinimapZoneText:SetPoint("LEFT", zone, "LEFT", 2, 1)
	MinimapZoneText:SetPoint("RIGHT", zone, "RIGHT", -2, 1)

	-- Blizzard's zone button reaches 8 into the clock's left edge, under its hit inset.
	if clock then
		zone:SetPoint("RIGHT", clock, "LEFT", 8, 0)
	else
		zone:SetPoint("RIGHT", bar, "RIGHT", -4, 0)
	end
end

---@param bottom boolean the header is below the map
---@return number gap the header's distance from the map: past the border's art, then the profile's offset
function Map:HeaderGap(bottom)
	local reach = SHADED_OUT

	if self:BorderStyle() == "BRONZE" then
		reach = bottom and BRONZE_OUT.bottom or BRONZE_OUT.top
	end

	return reach + AUI.Profile:Get("minimap.header.offset")
end

---Lines the header up along the map's top or bottom edge, tracking first, then the bar holding the zone text, the
---calendar and the addon compartment. The bar stretches over whatever width the shown buttons leave, so the row always
---spans the map.
function Map:LayHeader()
	if not self.active or not AUI.can.minimapHeader then
		return
	end

	local tracking = MinimapCluster.Tracking
	local bar = MinimapCluster.BorderTop or MinimapCluster.ZoneTextButton
	local spacing = MinimapCluster.BorderTop and HEADER.border or HEADER.zone
	local bottom = self.underneath
	local edge = bottom and "BOTTOM" or "TOP"
	local y = self:HeaderGap(bottom) + bar:GetHeight() / 2

	y = bottom and -y or y
	bar:ClearAllPoints()

	if tracking:IsShown() then
		-- Forever's button is wider than its frame and centered on it; Retail's sits inside its frame.
		local overhang = math.max(0, (tracking.Button:GetWidth() - tracking:GetWidth()) / 2)

		tracking:ClearAllPoints()
		tracking:SetPoint("LEFT", Minimap, edge .. "LEFT", overhang, y)
		bar:SetPoint("LEFT", tracking, "RIGHT", spacing.tracking, 0)
	else
		bar:SetPoint("LEFT", Minimap, edge .. "LEFT", 0, y)
	end

	local anchor, point, x, offset = Minimap, edge .. "RIGHT", 0, y

	for _, button in ipairs({ AddonCompartmentFrame, GameTimeFrame }) do
		if button:GetParent() ~= self.hidden and button:IsShown() then
			button:ClearAllPoints()
			button:SetPoint("RIGHT", anchor, point, x, offset)
			anchor, point, x, offset = button, "LEFT", spacing.button, 0
		end
	end

	if anchor ~= Minimap then
		x = spacing.bar
	end

	bar:SetPoint("RIGHT", anchor, point, x, offset)
end

---Centers Forever's day and night frame on the profile's corner of the map, so it follows the map's size and Edit Mode's
---scale.
function Map:PlaceDiel()
	local diel = MinimapCluster.DielFrame

	if not self.active or not diel then
		return
	end

	diel:ClearAllPoints()
	diel:SetPoint("CENTER", Minimap, AUI.Profile:Get("minimap.diel.corner"))
	diel:SetFrameLevel(Minimap:GetFrameLevel() + 2)
end

---Shows or puts away the calendar and the addon compartment, sizes the compartment as the row's other buttons, then lays
---the header out again.
function Map:ApplyHeader()
	if not AUI.can.minimapHeader then
		return
	end

	local Profile = AUI.Profile
	local side = (MinimapCluster.BorderTop and HEADER.border or HEADER.zone).compartment

	AddonCompartmentFrame:SetSize(side, side)
	GameTimeFrame:SetParent(Profile:Get("minimap.calendar.enabled") and MinimapCluster or self.hidden)
	AddonCompartmentFrame:SetParent(Profile:Get("minimap.compartment.enabled") and MinimapCluster or self.hidden)
	self:LayHeader()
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
	self:ApplyHeader()
	self:PlaceDiel()
	AUI.MinimapCoordinates:Apply()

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
