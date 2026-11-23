local AUI = select(2, ...)

local Schema = AUI.Schema

---The settings fields and frame-free rules for Blizzard's player frame.
---@class AUIBlizzardPlayerOptions
---@field CENTER_NAME_PATH string
---@field TEXTS string[] the text keys: the name, the health bar's texts and the power bar's texts
---@field NAME_BANNER {left: number, top: number, right: number, bottom: number} the name banner inside the frame art,
---as offsets from `PlayerFrameContentMain`'s top left
---@field OUF_PLAYER_PATH string the oUF player frame's switch, owned by AeonUI_UnitFrames
---@field MIN_SIZE number
---@field MAX_SIZE number
local Options = {
	CENTER_NAME_PATH = "blizzardFrames.player.centerName",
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

Schema:Boolean(Options.CENTER_NAME_PATH, true)

for _, text in ipairs(Options.TEXTS) do
	Schema:Boolean(Options:TextPath(text, "custom"), false)
	Schema:String(Options:TextPath(text, "font"), "Friz Quadrata TT", 64)
	Schema:Number(Options:TextPath(text, "size"), 10, Options.MIN_SIZE, Options.MAX_SIZE, true)
	Schema:Choice(Options:TextPath(text, "outline"), "fontOutline", "SLUG")
end
