local AUI = select(2, ...)

-- The alphabets a font family has a member for, and whether the shipped font has their letters.
local ALPHABETS = {
	{ name = "roman", shipped = true },
	{ name = "russian", shipped = true },
	{ name = "korean", shipped = false },
	{ name = "simplifiedchinese", shipped = false },
	{ name = "traditionalchinese", shipped = false },
}

---The font families of AeonUI's text, which a font string takes with `SetFontObject`. The client draws a whole text in
---one member of its family, so a text with a Korean letter is drawn in the client's own font.
---@class AUIFonts
---@field families table<string, Font> the families `Get` has made, by their global names
local Fonts = { families = {} }
AUI.Fonts = Fonts

---Makes a font family from a file, with the client's own font for Korean and Chinese. A file that does not exist
---raises no error here; the client raises one for the first text set in the family.
---@param name string the family's global name, not in use yet
---@param file string
---@param size number
---@param outline string? the client's font flags, such as `OUTLINE`; no outline when nil
---@return Font
function Fonts:Create(name, file, size, outline)
	local members = {}

	for index, alphabet in ipairs(ALPHABETS) do
		members[index] = {
			alphabet = alphabet.name,
			file = alphabet.shipped and file or (GameFontNormal:GetFontObjectForAlphabet(alphabet.name):GetFont()),
			height = size,
			flags = outline or "",
		}
	end

	return CreateFontFamily(name, members)
end

---Returns the font family for a size and an outline, made on the first request and kept.
---@param size number
---@param outline string? the client's font flags, such as `OUTLINE`; no outline when nil
---@return Font
function Fonts:Get(size, outline)
	local name = "AeonUIFont" .. size .. (outline or "")
	local family = self.families[name]

	if not family then
		-- The media paths load after this file, so the path is read here.
		family = self:Create(name, AUI.Media.font, size, outline)
		self.families[name] = family
	end

	return family
end
