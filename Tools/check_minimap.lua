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
AUI.can = { minimapConfig = true, bronzeBorder = true }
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
	"AeonUI_Maps/Minimap/Map.lua", "AeonUI_Maps/WorldMap/MinimapPins.lua" }) do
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
