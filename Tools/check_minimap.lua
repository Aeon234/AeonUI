-- Checks the Minimap module outside the game: its settings and their bounds, the map's side for each size, the border
-- style each client can draw, leaving Blizzard's minimap alone while off, squaring and sizing it while on, keeping that
-- through Blizzard's own reconfiguring and combat, and which profile changes re-apply it.
-- Run from any directory with Lua 5.1: lua Tools/check_minimap.lua
-- Loads the real files against the shared stub client. It proves the logic, not the drawing.

local root = (arg and arg[0] or ""):match("^(.-)[^/\\]*$") .. "../"
local client = assert(loadfile(root .. "Tools/stub_client.lua"))({ project = "forever" })
local Equal = client.Equal

-- Environment ---------------------------------------------------------------------------------------------

local BLIZZARD_MASK = "ui-hud-minimap-frame-generic-mask"

UNKNOWN = "Unknown"
MINIMAP_PLAYER_COORDS = "%.1f, %.1f"
SlashCmdList = {}
PixelUtil = { GetPixelToUIUnitFactor = function()
	return 0.5
end }
function CallErrorHandler(message)
	error(message, 0)
end

C_AddOns = {
	GetAddOnMetadata = function() end,
	IsAddOnLoaded = function()
		return false
	end,
}
local onLoaded = {}
EventUtil = {
	ContinueOnAddOnLoaded = function(name, callback)
		onLoaded[name] = callback
	end,
}
local ignored = 0
C_Minimap = {
	SetIgnoreRotateMinimap = function()
		ignored = ignored + 1
	end,
}

-- Blizzard's minimap as both clients build it: the cluster, its container, the map and the round frame art.
MinimapCluster = CreateFrame("Frame", "MinimapCluster", UIParent)
MinimapCluster.MinimapContainer = CreateFrame("Frame", nil, MinimapCluster)
MinimapCluster.MinimapContainer:SetSize(215, 226)
CreateFrame("Minimap", "Minimap", MinimapCluster.MinimapContainer)
Minimap:SetSize(198, 198)
Minimap:SetMaskTexture(BLIZZARD_MASK)
Minimap.ZoomIn = CreateFrame("Button", nil, Minimap)
Minimap.ZoomOut = CreateFrame("Button", nil, Minimap)
Minimap.ZoomHitArea = CreateFrame("Frame", nil, Minimap)
CreateFrame("Frame", "MinimapBackdrop", Minimap)
MinimapCompassTexture = MinimapBackdrop:CreateTexture()
MinimapCompassTextureUnderlay = MinimapBackdrop:CreateTexture()
-- Forever's header: tracking, zone text, calendar and addon compartment as Blizzard anchors them, and the day and night
-- frame on the container's center.
local zone = CreateFrame("Button", nil, MinimapCluster)
MinimapCluster.ZoneTextButton = zone
zone:SetSize(152, 23)
zone:SetPoint("TOP", MinimapCluster, "TOP", 10, 0)
MinimapZoneText = zone:CreateFontString()
MinimapZoneText:SetSize(110, 12)
MinimapZoneText:SetPoint("LEFT", zone, "LEFT", 8, -1)
local tracking = CreateFrame("Frame", nil, MinimapCluster)
MinimapCluster.Tracking = tracking
tracking:SetSize(17, 17)
tracking:SetPoint("RIGHT", zone, "LEFT")
tracking.Button = CreateFrame("DropdownButton", nil, tracking)
tracking.Button:SetSize(23, 23)
CreateFrame("Button", "GameTimeFrame", MinimapCluster):SetSize(23, 23)
GameTimeFrame:SetPoint("TOPLEFT", zone, "TOPRIGHT", -4, 0)
CreateFrame("DropdownButton", "AddonCompartmentFrame", MinimapCluster):SetSize(23, 22)
AddonCompartmentFrame:SetPoint("TOP", GameTimeFrame, "BOTTOM", 0, 1)
local coords = CreateFrame("Frame", nil, MinimapCluster.MinimapContainer)
MinimapCluster.MinimapContainer.PlayerCoords = coords
coords:SetSize(90, 10)
coords:SetPoint("BOTTOM", Minimap, "BOTTOM", 0, -18)
coords.CoordText = coords:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
coords.CoordText.stringWidth = 48
local diel = CreateFrame("Frame", nil, MinimapCluster.MinimapContainer)
MinimapCluster.DielFrame = diel
diel:SetPoint("CENTER", MinimapCluster.MinimapContainer, "CENTER", 55, 86)
function MinimapCluster:SetHeaderUnderneath(underneath)
	zone:ClearAllPoints()
	zone:SetPoint(underneath and "BOTTOM" or "TOP", self, underneath and "BOTTOM" or "TOP", -1, underneath and 8 or 0)
	AddonCompartmentFrame:ClearAllPoints()
	AddonCompartmentFrame:SetPoint(underneath and "BOTTOM" or "TOP", GameTimeFrame, underneath and "TOP" or "BOTTOM")
end
function MinimapCluster:SetEditModeScale(scale)
	diel:ClearAllPoints()
	diel:SetPoint("CENTER", self.MinimapContainer, "CENTER", 55 * scale, 86 * scale)
end
-- Forever's reconfiguring on every rotateMinimap change: the frame art's size and Blizzard's own mask again.
function MinimapCluster:UpdateMinimapConfig()
	self.MinimapContainer:SetSize(215, 226)
	Minimap:SetMaskTexture(BLIZZARD_MASK)
end
local function BlizzardShape()
	return "ROUND"
end
GetMinimapShape = BlizzardShape

local AUI = {}
assert(loadfile(root .. "AeonUI/Core/Core.lua"))("AeonUI", AUI)
AUI.L = setmetatable({}, { __index = function(_, key)
	return key
end })
AUI.can = { minimapConfig = true, bronzeBorder = true, minimapHeader = true }
local registered = {}
AUI.Events = {
	Register = function(_, event, owner, handler)
		registered[event] = function(...)
			handler(owner, ...)
		end
	end,
	Unregister = function(_, event)
		registered[event] = nil
	end,
}
local coalesced = {}
AUI.Events.Coalesce = function(_, key, work)
	coalesced[key] = work
end
local function NextFrame()
	for key, work in pairs(coalesced) do
		coalesced[key] = nil
		work()
	end
end
-- LibDBIcon as the base's broker holds it: re-placing every button records the radius it was given.
local radii = {}
AUI.Broker = { icon = { radius = 5, SetButtonRadius = function(_, radius)
	radii[#radii + 1] = radius
end } }
local layouts = 0
function MinimapCluster:Layout()
	layouts = layouts + 1
end
local rotating = false
C_CVar = { GetCVarBool = function(name)
	return name == "rotateMinimap" and rotating
end }
function GetPlayerFacing()
	return 1.5
end
AUI.WorldMapMarkers = {}
for _, file in ipairs({ "AeonUI/Core/Callbacks.lua", "AeonUI/Profile/Schema.lua", "AeonUI/UI/Border.lua",
	"AeonUI_Maps/Minimap/Map.lua", "AeonUI_Maps/Minimap/Coordinates.lua", "AeonUI_Maps/WorldMap/MinimapPins.lua" }) do
	assert(loadfile(root .. file))("AeonUI", AUI)
end

local Schema, Map = AUI.Schema, AUI.Minimap

-- A profile owner reduced to reading the schema's defaults and stored values.
local stored = {}
AUI.Profile = {
	Get = function(_, path)
		return Schema:Read(stored, path)
	end,
}

-- Settings ------------------------------------------------------------------------------------------------

Equal("off by default", Map:IsEnabled(), false)
Equal("size defaults to 100", AUI.Profile:Get("minimap.size"), 100)
Equal("below 100 refused", (Schema:CheckValue("minimap.size", 90)), false)
Equal("above 150 refused", (Schema:CheckValue("minimap.size", 160)), false)
Equal("150 accepted", (Schema:CheckValue("minimap.size", 150)), true)
Equal("default style", AUI.Profile:Get("minimap.border.style"), "FOREVER_MINIMAL_SHADED")
Equal("a stored BRONZE is a valid choice", (Schema:CheckValue("minimap.border.style", "BRONZE")), true)
Equal("an old style is not", (Schema:CheckValue("minimap.border.style", "METAL")), false)
Equal("the earlier layout's calendar and compartment tables stay valid", (Schema:ValidateConfig({ minimap = {
	calendar = { iconSize = 100 }, compartment = { enabled = true } } })), true)

-- Side and style ------------------------------------------------------------------------------------------

Equal("100 % is Blizzard's map", Map:Side(100), 198)
Equal("150 % is half again", Map:Side(150), 297)
Equal("the default style draws as itself", Map:BorderStyle(), "FOREVER_MINIMAL_SHADED")
Schema:Write(stored, "minimap.border.style", "BRONZE")
Equal("bronze where the atlas exists", Map:BorderStyle(), "BRONZE")
AUI.can.bronzeBorder = false
Equal("bronze falls back without the atlas", Map:BorderStyle(), "FOREVER_MINIMAL_SHADED")
AUI.can.bronzeBorder = true
Schema:Clear(stored, "minimap.border.style")

-- Off -----------------------------------------------------------------------------------------------------

client.calls, client.hooks = 0, 0
Map:Start()
Equal("off, it is not active", Map.active, false)
Equal("off, Blizzard's map keeps its size", Minimap:GetWidth(), 198)
Equal("off, and its mask", Minimap.mask, BLIZZARD_MASK)
Equal("off, and its shape", GetMinimapShape(), "ROUND")
Equal("off, no widget is touched", client.calls, 0)
Equal("off, nothing is hooked", client.hooks, 0)
Equal("off, no reload is needed", Map:ReloadNeeded(), false)
Schema:Write(stored, "minimap.enabled", true)
Equal("switched on, a reload is needed", Map:ReloadNeeded(), true)

-- Login in combat -----------------------------------------------------------------------------------------

client:SetCombat(true)
Map:Start()
Equal("a login in combat waits", Map.waiting, true)
Equal("and changes nothing yet", Minimap.mask, BLIZZARD_MASK)
Equal("while waiting, no reload is needed", Map:ReloadNeeded(), false)
client:SetCombat(false)
registered.PLAYER_REGEN_ENABLED()
Equal("combat ending starts it", Map.active, true)
Equal("and it no longer waits", Map.waiting, false)

-- On ------------------------------------------------------------------------------------------------------

Equal("the map is square", Minimap.mask, "Interface\\BUTTONS\\WHITE8X8")
Equal("other addons are told so", GetMinimapShape(), "SQUARE")
Equal("at 100 % it is Blizzard's size", Minimap:GetWidth(), 198)
Equal("the pin layer reads the side", Map.geometry.width .. " " .. Map.geometry.height, "198 198")
Equal("the compass ring is invisible", MinimapCompassTexture:GetAlpha(), 0)
Equal("and its rotated underlay", MinimapCompassTextureUnderlay:GetAlpha(), 0)
Equal("the zoom buttons are put away", Minimap.ZoomIn:IsVisible(), false)
Equal("rotation is left to the player", ignored, 0)
Equal("every addon's minimap button is placed again", table.concat(radii, " "), "5")
Equal("the cluster is laid out around the map", layouts > 0, true)
rotating = true
Equal("minimap pins turn with a turning map", select(2, AUI.WorldMapMinimap:Shape()), 1.5)
rotating = false
Equal("and stay north-up otherwise", select(2, AUI.WorldMapMinimap:Shape()), nil)
HybridMinimap = CreateFrame("Frame", "HybridMinimap", UIParent)
HybridMinimap.CircleMask = HybridMinimap:CreateTexture()
onLoaded.Blizzard_HybridMinimap()
Equal("the indoor map loading later is squared too", HybridMinimap.CircleMask:GetTexture(), "Interface\\BUTTONS\\WHITE8X8")
Equal("one border texture is shown, the Forever art", Map.bronze == nil or not Map.bronze:IsShown(), true)

Schema:Write(stored, "minimap.size", 150)
Map:OnProfileChanged("minimap.size")
NextFrame()
Equal("150 % sizes the map", Minimap:GetWidth(), 297)
Equal("and the pin layer's side", Map.geometry.width, 297)
Equal("the container makes room for it", MinimapCluster.MinimapContainer:GetWidth() >= 297, true)

MinimapCluster:UpdateMinimapConfig()
Equal("Blizzard's reconfiguring keeps the square", Minimap.mask, "Interface\\BUTTONS\\WHITE8X8")
Equal("and the container's room", MinimapCluster.MinimapContainer:GetWidth() >= 297, true)
local laidOut = layouts
MinimapCluster:UpdateMinimapConfig()
Equal("and lays the cluster out again", layouts, laidOut + 1)

Schema:Write(stored, "minimap.border.style", "BRONZE")
Map:OnProfileChanged("minimap.border.style")
NextFrame()
Equal("bronze shows the atlas", Map.bronze and Map.bronze.atlas, "heavybronze-frame-basic")
Equal("and it is shown", Map.bronze:IsShown(), true)
Schema:Write(stored, "minimap.border.style", "FOREVER_MINIMAL_SHADED")
Map:OnProfileChanged("minimap.border.style")
NextFrame()
Equal("back to Forever hides it", Map.bronze:IsShown(), false)

-- Header and day and night ------------------------------------------------------------------------------

---@param frame table
---@param index integer?
---@return string anchor the point, the frame it is relative to and the relative point
local function Anchor(frame, index)
	local point, relative, relativePoint, x, y = frame:GetPoint(index)
	local names = { [Minimap] = "map", [zone] = "zone", [tracking] = "tracking", [GameTimeFrame] = "calendar",
		[AddonCompartmentFrame] = "compartment" }

	return ("%s %s %s %s %s"):format(point, names[relative] or "?", relativePoint, x or 0, y or 0)
end

Equal("calendar and compartment default on", AUI.Profile:Get("minimap.calendar.enabled")
	and AUI.Profile:Get("minimap.compartment.enabled"), true)
-- The row sits past the Forever Minimal Shaded art (5) by its offset (0), centered half its height (11.5) further.
Equal("tracking starts on the map's left edge, its button flush", Anchor(tracking), "LEFT map TOPLEFT 3 16.5")
Equal("the zone text follows tracking", Anchor(zone, 1), "LEFT tracking RIGHT 0 0")
Equal("and stretches to the calendar", Anchor(zone, 2), "RIGHT calendar LEFT 4 0")
Equal("the calendar sits beside the compartment", Anchor(GameTimeFrame), "RIGHT compartment LEFT 1 0")
Equal("the compartment ends the row on the map's right edge", Anchor(AddonCompartmentFrame),
	"RIGHT map TOPRIGHT 0 16.5")
Equal("the compartment is sized up to match its art to the row", AddonCompartmentFrame:GetWidth() .. " "
	.. AddonCompartmentFrame:GetHeight(), "26 26")
Equal("the zone's text widens with it", Anchor(MinimapZoneText, 2), "RIGHT zone RIGHT -8 -1")
Equal("day and night sits on the map's bottom-left corner", Anchor(diel), "CENTER map BOTTOMLEFT 0 0")

Schema:Write(stored, "minimap.calendar.enabled", false)
Map:OnProfileChanged("minimap.calendar.enabled")
NextFrame()
Equal("calendar off puts it away", GameTimeFrame:IsVisible(), false)
Equal("and the zone text reaches the compartment", Anchor(zone, 2), "RIGHT compartment LEFT 4 0")
Schema:Write(stored, "minimap.compartment.enabled", false)
Map:OnProfileChanged("minimap.compartment.enabled")
NextFrame()
Equal("both off, the zone text reaches the map's edge", Anchor(zone, 2), "RIGHT map TOPRIGHT 0 16.5")
Schema:Clear(stored, "minimap.calendar.enabled")
Schema:Clear(stored, "minimap.compartment.enabled")
Map:OnProfileChanged(nil)
NextFrame()
Equal("back on, both return", GameTimeFrame:IsVisible() and AddonCompartmentFrame:IsVisible(), true)
Equal("and the row is whole again", Anchor(zone, 2), "RIGHT calendar LEFT 4 0")

AddonCompartmentFrame:Hide()
AddonCompartmentFrame:GetScript("OnHide")()
Equal("Blizzard hiding the empty compartment closes the gap", Anchor(GameTimeFrame), "RIGHT map TOPRIGHT 0 16.5")
AddonCompartmentFrame:Show()
AddonCompartmentFrame:GetScript("OnShow")()
tracking:Hide()
tracking:GetScript("OnHide")()
Equal("without tracking the zone text starts at the map's edge", Anchor(zone, 1), "LEFT map TOPLEFT 0 16.5")
tracking:Show()
tracking:GetScript("OnShow")()

Equal("the header's offset stops at 10", (Schema:CheckValue("minimap.header.offset", 11)), false)
Equal("the row starts on top, as Edit Mode's header found at login", Map.underneath, false)
Schema:Write(stored, "minimap.header.offset", 10)
Map:OnProfileChanged("minimap.header.offset")
NextFrame()
MinimapCluster:SetHeaderUnderneath(true)
Equal("Edit Mode's Header Underneath lines it up below the map, the offset further", Anchor(tracking),
	"LEFT map BOTTOMLEFT 3 -26.5")
Equal("and keeps the compartment in the row", Anchor(AddonCompartmentFrame), "RIGHT map BOTTOMRIGHT 0 -26.5")
Schema:Write(stored, "minimap.border.style", "BRONZE")
Map:OnProfileChanged("minimap.border.style")
NextFrame()
Equal("the bronze frame's deeper bottom pushes it out", Anchor(tracking), "LEFT map BOTTOMLEFT 3 -29.5")
Schema:Clear(stored, "minimap.border.style")
Schema:Clear(stored, "minimap.header.offset")
Map:OnProfileChanged(nil)
NextFrame()
Equal("a profile change keeps Edit Mode's edge", Anchor(tracking), "LEFT map BOTTOMLEFT 3 -16.5")
MinimapCluster:SetHeaderUnderneath(false)
Equal("turning it off puts the row back on top", Anchor(tracking), "LEFT map TOPLEFT 3 16.5")

for _, corner in ipairs({ "BOTTOMRIGHT", "TOPLEFT", "TOPRIGHT" }) do
	Schema:Write(stored, "minimap.diel.corner", corner)
	Map:OnProfileChanged("minimap.diel.corner")
	NextFrame()
	Equal("day and night moves to " .. corner, Anchor(diel), "CENTER map " .. corner .. " 0 0")
end
MinimapCluster:SetEditModeScale(1.2)
Equal("Edit Mode's scale keeps it on the corner", Anchor(diel), "CENTER map TOPRIGHT 0 0")
Schema:Clear(stored, "minimap.diel.corner")

-- Retail's header: a bar holding the zone text and the clock, tracking's button inside its frame.
local border = CreateFrame("Frame", nil, MinimapCluster)
MinimapCluster.BorderTop = border
border:SetSize(175, 16)
zone:ClearAllPoints()
zone:SetPoint("LEFT", border, "LEFT", 4, 0)
tracking.Button:SetSize(13, 14)
CreateFrame("Button", "TimeManagerClockButton", MinimapCluster):SetPoint("TOPRIGHT", border, "TOPRIGHT", -4, 0)
Map:StretchZoneText()
Map:OnProfileChanged(nil)
NextFrame()
local names = { [border] = "bar", [TimeManagerClockButton] = "clock" }
---@param frame table
---@param index integer?
---@return string anchor
local function RetailAnchor(frame, index)
	local point, relative, relativePoint, x, y = frame:GetPoint(index)

	return ("%s %s %s %s %s"):format(point, names[relative] or Anchor(frame, index):match("^%S+ (%S+)"), relativePoint,
		x or 0, y or 0)
end
Equal("on Retail tracking's frame starts at the map's edge", Anchor(tracking), "LEFT map TOPLEFT 0 13")
Equal("the bar follows it with Blizzard's gap", Anchor(border, 1), "LEFT tracking RIGHT 2 0")
Equal("and stretches to the calendar", Anchor(border, 2), "RIGHT calendar LEFT -1 0")
Equal("the calendar keeps a gap to the compartment", Anchor(GameTimeFrame), "RIGHT compartment LEFT -1 0")
Equal("Retail's compartment matches its buttons", AddonCompartmentFrame:GetWidth(), 18)
Equal("the zone button ends at the clock", RetailAnchor(zone, 2), "RIGHT clock LEFT 8 0")
Equal("its text spans it", RetailAnchor(MinimapZoneText, 1) .. ", " .. RetailAnchor(MinimapZoneText, 2),
	"LEFT zone LEFT 2 1, RIGHT zone RIGHT -2 1")
MinimapCluster:SetHeaderUnderneath(true)
Equal("a Retail header underneath", Anchor(AddonCompartmentFrame), "RIGHT map BOTTOMRIGHT 0 -13")
MinimapCluster:SetHeaderUnderneath(false)
MinimapCluster.BorderTop = nil
Map:OnProfileChanged(nil)
NextFrame()

-- Coordinates ---------------------------------------------------------------------------------------------

Equal("coordinates keep Blizzard's place under the map", Anchor(coords), "TOP map BOTTOM 0 -8")
Equal("and its size", coords:GetWidth() .. " " .. coords:GetHeight(), "90 10")
local backdrop = AUI.MinimapCoordinates.backdrop
Equal("their background is off", backdrop:IsShown(), false)
Equal("it is LS: Minimap's backdrop, its border art shipped with the base",
	backdrop.backdrop.edgeFile:match("[^\\]+$") .. " " .. backdrop.backdrop.edgeSize, "CoordinatesBorder 8")
Equal("at 60 % black", table.concat(backdrop.backdropColor, " "), "0 0 0 0.6")
Equal("drawn under the coordinates", coords:GetFrameLevel() > backdrop:GetFrameLevel(), true)
Equal("and sized by its own copy of the widest text", AUI.MinimapCoordinates.measure:GetText(), "99.9, 99.9")
coords.CoordText:SetText("55.8, 59.8")
AUI.MinimapCoordinates.measure.stringWidth = 48
Schema:Write(stored, "minimap.coordinates.position", "INSIDE_TOP")
Schema:Write(stored, "minimap.coordinates.x", -12)
Schema:Write(stored, "minimap.coordinates.y", 3)
Schema:Write(stored, "minimap.coordinates.size", 14)
Schema:Write(stored, "minimap.coordinates.background", true)
Map:OnProfileChanged("minimap.coordinates.size")
NextFrame()
Equal("they move inside the top, offset", Anchor(coords), "TOP map TOP -12 -1")
Equal("their frame grows with the text", coords:GetWidth() .. " " .. coords:GetHeight(), "126 14")
Equal("the text takes the size", select(2, coords.CoordText:GetFont()), 14)
Equal("the coordinates' own text is left alone", coords.CoordText:GetText(), "55.8, 59.8")
Equal("the background is shown around the widest text, as LS: Minimap pads it", backdrop:IsShown()
	and backdrop:GetWidth() .. " " .. backdrop:GetHeight(), "58 22")
for _, path in ipairs({ "position", "x", "y", "size", "background" }) do
	Schema:Clear(stored, "minimap.coordinates." .. path)
end
Map:OnProfileChanged(nil)
NextFrame()

-- Combat and coalescing -----------------------------------------------------------------------------------

client:SetCombat(true)
Schema:Write(stored, "minimap.size", 120)
Map:OnProfileChanged("minimap.size")
NextFrame()
Schema:Write(stored, "minimap.size", 130)
Map:OnProfileChanged("minimap.size")
NextFrame()
Equal("in combat the size waits", Minimap:GetWidth(), 297)
Equal("and is pending", Map.pending, true)
client:SetCombat(false)
registered.PLAYER_REGEN_ENABLED()
Equal("combat ending lands the latest size", Minimap:GetWidth(), Map:Side(130))
Equal("nothing is pending after", Map.pending, false)

local applied = 0
local apply = Map.Apply
function Map:Apply()
	applied = applied + 1
end
Map:OnProfileChanged("fixture.width")
NextFrame()
Equal("other settings do nothing", applied, 0)
Map:OnProfileChanged("minimap.size")
Map:OnProfileChanged("minimap.border.style")
NextFrame()
Equal("several changes apply once a frame", applied, 1)
Map:OnProfileChanged(nil)
NextFrame()
Equal("a profile switch applies", applied, 2)
Map.Apply = apply

io.stdout:write(("check_minimap: %d checks passed\n"):format(client.checks))
