local AUI = select(2, ...)

local Schema = AUI.Schema

---The settings fields and frame-free rules for Blizzard's player frame.
---@class AUIBlizzardPlayerOptions
---@field CENTER_NAME_PATH string
---@field CLASS_COLOR_PATH string health tinted with the player's class color
---@field HEALTH_TEXT_PATH string a `blizzardHealthTextPosition` choice
---@field HEALTH_TEXT_POSITIONS string[] the Text Position choices, in the order the page lists them
---@field HEALTH_TEXT_ANCHORS table<string, table<string, {[1]: string, [2]: number, [3]: number}>> each position's
---point and offsets on the health bar container, by text key; MIDDLE is Blizzard's own
---@field TEXTS string[] the text keys: the name, the health bar's texts and the power bar's texts
---@field NAME_BANNER {left: number, top: number, right: number, bottom: number} the name banner inside the frame art,
---as offsets from `PlayerFrameContentMain`'s top left
---@field OUF_PLAYER_PATH string the oUF player frame's switch, owned by AeonUI_UnitFrames
---@field MIN_SIZE number
---@field MAX_SIZE number
local Options = {
	CENTER_NAME_PATH = "blizzardFrames.player.centerName",
	CLASS_COLOR_PATH = "blizzardFrames.player.classColor",
	HEALTH_TEXT_PATH = "blizzardFrames.player.health.position",
	HEALTH_TEXT_POSITIONS = { "TOP", "MIDDLE", "BOTTOM" },
	HEALTH_TEXT_ANCHORS = {
		TOP = { LeftText = { "TOPLEFT", 2, -1 }, RightText = { "TOPRIGHT", -2, -1 }, HealthBarText = { "TOP", 0, -1 } },
		MIDDLE = { LeftText = { "LEFT", 2, 0 }, RightText = { "RIGHT", -2, 0 }, HealthBarText = { "CENTER", 0, 0 } },
		BOTTOM = { LeftText = { "BOTTOMLEFT", 2, 1 }, RightText = { "BOTTOMRIGHT", -2, 1 }, HealthBarText = { "BOTTOM", 0, 1 } },
	},
	TEXTS = { "name", "health", "power" },
	-- The 2x art's banner spans x 145-383 and y 28-56; the art is centered on the 232x100 frame.
	NAME_BANNER = { left = 91, top = -28.5, right = 207, bottom = -42.5 },
	OUF_PLAYER_PATH = "frames.player.enabled",
	MIN_SIZE = 6,
	MAX_SIZE = 24,
}
AUI.BlizzardPlayerOptions = Options

---@param text string a `TEXTS` key
---@param field string "custom", "font", "size" or "outline"
---@return string path
function Options:TextPath(text, field)
	return "blizzardFrames.player." .. text .. "." .. field
end

Schema:Choices("blizzardHealthTextPosition", Options.HEALTH_TEXT_POSITIONS)

Schema:Boolean(Options.CENTER_NAME_PATH, true)
Schema:Boolean(Options.CLASS_COLOR_PATH, false)
Schema:Choice(Options.HEALTH_TEXT_PATH, "blizzardHealthTextPosition", "MIDDLE")

for _, text in ipairs(Options.TEXTS) do
	Schema:Boolean(Options:TextPath(text, "custom"), false)
	Schema:String(Options:TextPath(text, "font"), "Friz Quadrata TT", 64)
	Schema:Number(Options:TextPath(text, "size"), 10, Options.MIN_SIZE, Options.MAX_SIZE, true)
	Schema:Choice(Options:TextPath(text, "outline"), "fontOutline", "SLUG")
end
