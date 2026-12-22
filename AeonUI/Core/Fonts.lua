local AUI = select(2, ...)

-- The alphabets a font family has a member for, and whether the shipped font has their letters.
local ALPHABETS = {
	{ name = "roman", shipped = true },
	{ name = "russian", shipped = true },
	{ name = "korean", shipped = false },
	{ name = "simplifiedchinese", shipped = false },
	{ name = "traditionalchinese", shipped = false },
}

---A family `Get` has made, with what it was asked for.
---@class AUIFontFamily
---@field font Font
---@field size number
---@field outline string? the family's own font flags

---The font families of AeonUI's text, which a font string takes with `SetFontObject`. The client draws a whole text in
---one member of its family, so a text with a Korean letter is drawn in the client's own font.
---@class AUIFonts
---@field families table<string, AUIFontFamily> the families `Get` has made, by their global names
---@field file string? the file of the members the shipped font has letters for; the shipped font while nil
---@field outline string? the font flags every family has in place of its own; each has its own while nil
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

---Returns the font family for a size and an outline, made on the first request and kept. It is in the file and with
---the outline `Set` was last given, when it was given any.
---@param size number
---@param outline string? the client's font flags, such as `OUTLINE`; no outline when nil
---@return Font
function Fonts:Get(size, outline)
	local name = "AeonUIFont" .. size .. (outline or "")
	local family = self.families[name]

	if not family then
		-- The media paths load after this file, so the path is read here.
		local font = self:Create(name, self.file or AUI.Media.font, size, self.outline or outline)

		family = { font = font, size = size, outline = outline }
		self.families[name] = family
	end

	return family.font
end

-- A font object that takes a file to find out whether the client can load it, made when first needed.
---@type Font?
local probe

---Returns whether the client can load a font file. `SetFont` raises an error for one it cannot, which a family does
---only with its first text.
---@param file string
---@return boolean
local function Loads(file)
	probe = probe or CreateFont("AeonUIFontProbe")

	return (pcall(probe.SetFont, probe, file, 12, ""))
end

---Gives every family another file and outline, now and for the families made later. A text holds its family, so every
---text follows. The members for Korean and Chinese keep the client's file and take the outline. A file the client cannot
---load is not taken, and the shipped font is.
---@param file string? a font file; the shipped font when nil
---@param outline string? font flags every family has in place of its own; each has its own when nil
function Fonts:Set(file, outline)
	if file and not Loads(file) then
		file = nil
	end

	if file == self.file and outline == self.outline then
		return
	end

	self.file, self.outline = file, outline

	for _, family in pairs(self.families) do
		local flags = outline or family.outline or ""

		for _, alphabet in ipairs(ALPHABETS) do
			local member = family.font:GetFontObjectForAlphabet(alphabet.name)

			member:SetFont(alphabet.shipped and (file or AUI.Media.font) or (member:GetFont()), family.size, flags)
		end
	end
end
