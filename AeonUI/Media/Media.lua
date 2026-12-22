local AUI = select(2, ...)

local LSM = LibStub("LibSharedMedia-3.0")

local PATH = [[Interface\AddOns\AeonUI\Media\]]

---The files AeonUI ships, by path. `Core/` and `DB/` load before this file, so their code reads a path when it runs,
---never at file scope.
---@class AUIMedia
---@field font string Expressway, the font of AeonUI's text
---@field glow string the glow a border's shadow is drawn with, laid out for the client's nine-slice
---@field borderForever string the Forever border: a white band with cut corners and a shadow inside it, 110 x 110
---@field borderThin string the Thin border: a rim with cut corners, 128 x 128
---@field borderMask string a square with cut corners, which cuts a backing and a fill to an art border's corners
---@field shadowForever string the Forever border's shadow, which follows its cut corners, 67 x 67
---@field logo string the infinity symbol, 64 x 64, with the margin a minimap button trims
local Media = {
	font = PATH .. [[Fonts\Expressway.ttf]],
	glow = PATH .. [[Textures\Glow]],
	borderForever = PATH .. [[Textures\BorderForever]],
	borderThin = PATH .. [[Textures\BorderThin]],
	borderMask = PATH .. [[Textures\BorderMask]],
	shadowForever = PATH .. [[Textures\ShadowForever]],
	logo = PATH .. [[Textures\Logo]],
}
AUI.Media = Media

-- The font has the Latin and the Russian letters. When the name is already registered, the library keeps that file.
LSM:Register(LSM.MediaType.FONT, "Expressway", Media.font, LSM.LOCALE_BIT_western + LSM.LOCALE_BIT_ruRU)
