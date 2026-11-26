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
-- The backdrop's room around the widest text the coordinates show, and its art: a tiled fill inside an 8-unit edge.
local BACKDROP_PAD = { x = 10, y = 8 }
local BACKDROP = {
	bgFile = "Interface\\ChatFrame\\ChatFrameBackground",
	edgeFile = "Interface\\AddOns\\" .. AUI.name .. "\\Media\\Textures\\CoordinatesBorder",
	tile = true,
	tileEdge = true,
	tileSize = 8,
	edgeSize = 8,
}
local BACKDROP_ALPHA = 0.6

Schema:Choices("minimapCoordinatesPosition", { "BELOW", "ABOVE", "INSIDE_BOTTOM", "INSIDE_TOP" })
Schema:Choice("minimap.coordinates.position", "minimapCoordinatesPosition", "BELOW")
Schema:Number("minimap.coordinates.x", 0, -50, 50, true)
Schema:Number("minimap.coordinates.y", 0, -50, 50, true)
Schema:Number("minimap.coordinates.size", BASE.size, 8, 20, true)
Schema:Boolean("minimap.coordinates.background", false)

---Places, sizes and backs Blizzard's player coordinates under the minimap. Blizzard keeps updating their text and
---showing them by its `minimapShowPlayerCoords` setting.
---@class AUIMinimapCoordinates
---@field backdrop Frame? the background, under the coordinates
---@field measure FontString? the widest text at the coordinates' font, unseen, which the backdrop is sized around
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

	if not self.backdrop then
		self:BuildBackdrop(coords, coords.CoordText)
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

	local backdrop, measure = self.backdrop --[[@as Frame]], self.measure --[[@as FontString]]

	measure:SetFont(font --[[@as string]], size, flags)
	backdrop:SetSize(measure:GetUnboundedStringWidth() + BACKDROP_PAD.x, size + BACKDROP_PAD.y)
	backdrop:SetShown(Profile:Get("minimap.coordinates.background"))
end

---Makes the background once: a backdrop beside Blizzard's coordinates, centered on them and drawn under them, with an
---unseen copy of their widest text to size it by, so the coordinates' own text is never touched.
---@param coords Frame Blizzard's coordinates
---@param text FontString their text
function Coordinates:BuildBackdrop(coords, text)
	local backdrop = CreateFrame("Frame", nil, coords:GetParent(), "BackdropTemplate")

	backdrop:SetBackdrop(BACKDROP)
	backdrop:SetBackdropColor(0, 0, 0, BACKDROP_ALPHA)
	backdrop:SetBackdropBorderColor(0, 0, 0, BACKDROP_ALPHA)
	-- Blizzard's backdrop insets its fill from the edge pieces' outer corners, which leaves gaps inside this edge art.
	backdrop.Center:ClearAllPoints()
	backdrop.Center:SetPoint("TOPLEFT", backdrop.TopLeftCorner, "BOTTOMRIGHT")
	backdrop.Center:SetPoint("BOTTOMRIGHT", backdrop.BottomRightCorner, "TOPLEFT")
	backdrop:SetPoint("CENTER", coords)
	backdrop:SetFrameLevel(Minimap:GetFrameLevel() + 2)
	coords:SetFrameLevel(backdrop:GetFrameLevel() + 1)

	local measure = backdrop:CreateFontString(nil, "ARTWORK")
	local font, size, flags = text:GetFont()

	measure:SetAlpha(0)
	measure:SetPoint("CENTER")
	measure:SetFont(font --[[@as string]], size, flags)
	measure:SetText(MINIMAP_PLAYER_COORDS:format(99.9, 99.9))

	self.backdrop = backdrop
	self.measure = measure
end
