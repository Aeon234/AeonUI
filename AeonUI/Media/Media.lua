local AUI = select(2, ...)

local LSM = LibStub("LibSharedMedia-3.0")

local PATH = [[Interface\AddOns\AeonUI\Media\]]

---The files AeonUI ships, by path. `Core/` and `DB/` load before this file, so their code reads a path when it runs,
---never at file scope.
---@class AUIMedia
---@field font string Expressway, the font of AeonUI's text
---@field glow string the glow a border's shadow is drawn with, laid out for the client's nine-slice
---@field logo string the infinity symbol, 64 x 64, with the margin a minimap button trims
local Media = {
	font = PATH .. [[Fonts\Expressway.ttf]],
	glow = PATH .. [[Textures\Glow]],
	logo = PATH .. [[Textures\Logo]],
}
AUI.Media = Media

-- The font has the Latin and the Russian letters. When the name is already registered, the library keeps that file.
LSM:Register(LSM.MediaType.FONT, "Expressway", Media.font, LSM.LOCALE_BIT_western + LSM.LOCALE_BIT_ruRU)
