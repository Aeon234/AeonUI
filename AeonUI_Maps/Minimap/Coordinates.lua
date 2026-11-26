local AUI = select(2, ...)

local Schema = AUI.Schema

-- Blizzard's coordinates are 90 wide for 10-size text, their top 8 under the map.
local BASE = { width = 90, size = 10 }
---@class AUIMinimapCoordinatesPlace
---@field point FramePoint the coordinates' point
---@field relative FramePoint the map's point it meets
---@field y number the distance from it

---@type table<string, AUIMinimapCoordinatesPlace>
local PLACES = {
	BELOW = { point = "TOP", relative = "BOTTOM", y = -8 },
	ABOVE = { point = "BOTTOM", relative = "TOP", y = 8 },
	INSIDE_BOTTOM = { point = "BOTTOM", relative = "BOTTOM", y = 4 },
	INSIDE_TOP = { point = "TOP", relative = "TOP", y = -4 },
}
-- The widest text the coordinates show, which the background is sized around.
local SAMPLE = "99.9, 99.9"
local BACKGROUND_PAD = { x = 5, y = 3 }

Schema:Choices("minimapCoordinatesPosition", { "BELOW", "ABOVE", "INSIDE_BOTTOM", "INSIDE_TOP" })
Schema:Choice("minimap.coordinates.position", "minimapCoordinatesPosition", "BELOW")
Schema:Number("minimap.coordinates.x", 0, -50, 50, true)
Schema:Number("minimap.coordinates.y", 0, -50, 50, true)
Schema:Number("minimap.coordinates.size", BASE.size, 8, 20, true)
Schema:Boolean("minimap.coordinates.background", false)

---Places, sizes and backs Blizzard's player coordinates under the minimap. Blizzard keeps updating their text and
---showing them by its `minimapShowPlayerCoords` setting.
---@class AUIMinimapCoordinates
---@field background Texture?
local Coordinates = {
	CVAR = "minimapShowPlayerCoords",
}
AUI.MinimapCoordinates = Coordinates

---@return boolean shown Blizzard's setting for showing the coordinates
function Coordinates:IsShown()
	return C_CVar.GetCVarBool(self.CVAR) == true
end

---@param shown boolean
function Coordinates:SetShown(shown)
	C_CVar.SetCVar(self.CVAR, shown and "1" or "0")
end

---Applies the profile's place, text size and background. Called by the minimap while it is active.
function Coordinates:Apply()
	local coords = MinimapCluster.MinimapContainer.PlayerCoords

	if not coords then
		return
	end

	local Profile = AUI.Profile
	local place = PLACES[Profile:Get("minimap.coordinates.position")]
	local size = Profile:Get("minimap.coordinates.size")
	local text = coords.CoordText
	local font, _, flags = text:GetFont()

	text:SetFont(font --[[@as string]], size, flags)
	coords:SetSize(BASE.width * size / BASE.size, size)
	coords:ClearAllPoints()
	coords:SetPoint(place.point, Minimap, place.relative, Profile:Get("minimap.coordinates.x"),
		place.y + Profile:Get("minimap.coordinates.y"))

	local background = self.background

	if not background then
		background = coords:CreateTexture(nil, "BACKGROUND")
		background:SetColorTexture(0, 0, 0, 0.6)
		background:SetPoint("CENTER")
		self.background = background
	end

	-- Blizzard writes the real text again within a tenth of a second.
	text:SetText(SAMPLE)
	background:SetSize(text:GetUnboundedStringWidth() + BACKGROUND_PAD.x * 2, size + BACKGROUND_PAD.y * 2)
	background:SetShown(Profile:Get("minimap.coordinates.background"))
end
