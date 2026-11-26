-- Development commands for the maps. Not packaged.
local AUI = select(2, ...)

---@param frame table
---@return string text a frame's center, size and scale in screen pixels' units
local function Rect(frame)
	local x, y = frame:GetCenter()
	local scale = frame:GetEffectiveScale()

	return ("center %.1f, %.1f  size %.1f x %.1f  scale %.3f"):format((x or 0) * scale, (y or 0) * scale,
		frame:GetWidth() * scale, frame:GetHeight() * scale, scale)
end

---Prints where Blizzard's minimap cluster, its container and the map are on screen, and the border style drawn.
local function MapReport()
	local module = AUI.Minimap

	if not module.active then
		AUI:Print("map: the Minimap module is not active this session.")

		return
	end

	AUI:Print("map: screen %.0f x %.0f", GetPhysicalScreenSize())
	AUI:Print("MinimapCluster: %s", Rect(MinimapCluster))
	AUI:Print("MinimapContainer: %s", Rect(MinimapCluster.MinimapContainer))
	AUI:Print("Minimap: %s", Rect(Minimap))
	AUI:Print("border %s", module:BorderStyle())
end

---Prints the player's position as a world map marker row, ready to paste into WorldMap/Data.lua under its map.
---@param note string anything typed after the command, printed beside the row
local function Mark(note)
	local mapID = C_Map.GetBestMapForUnit("player")
	local position = mapID and C_Map.GetPlayerMapPosition(mapID, "player")

	if not position then
		AUI:Print("mark: no map position here (inside an instance, or no map)")

		return
	end

	local x, y = position:GetXY()
	local info = C_Map.GetMapInfo(mapID)

	AUI:Print("mark: [%d] = { -- %s", mapID, info and info.name or "?")
	AUI:Print("  { %.1f, %.1f },%s", x * 100, y * 100, note ~= "" and (" -- " .. note) or "")
end

local Dev = AUI.Dev

Dev:Register("map", MapReport)
Dev:Register("mark", Mark)
Dev:Register("worldmap", function(rest)
	(Dev.WorldMapProbe --[[@as AUIWorldMapProbe]]):Command(rest)
end)
