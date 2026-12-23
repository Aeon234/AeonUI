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
---@field keeps boolean? whether it keeps its own outline whatever every family is given

---The font families of AeonUI's text, which a font string takes with `SetFontObject`. The client draws a whole text in
---one member of its family, so a text with a Korean letter is drawn in the client's own font.
---@class AUIFonts
---@field families table<string, AUIFontFamily> the families `Get` has made, by their global names
---@field file string? the file of the members the shipped font has letters for; the shipped font while nil
---@field outline string? the font flags every family that does not keep its own has in its place; each has its own
---while nil
---@field slug boolean? whether every family is drawn with the client's slug rendering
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

---Returns the font flags of a family: its own outline, or the one every family has in its place, and `SLUG` before it
---while slug rendering is on.
---@param self AUIFonts
---@param own string? the family's own font flags
---@param keeps boolean? whether the family keeps its own outline
---@return string
local function Flags(self, own, keeps)
	local flags = not keeps and self.outline or own

	if self.slug then
		return flags and "SLUG, " .. flags or "SLUG"
	end

	return flags or ""
end

---Returns the font family for a size and an outline, made on the first request and kept. It is in the file and with
---the outline and the rendering `Set` was last given, when it was given any.
---@param size number
---@param outline string? the client's font flags, such as `OUTLINE`; no outline when nil
---@param keeps boolean? whether the family keeps that outline whatever `Set` gives: for a text in dark ink, which a
---dark outline would fill in
---@return Font
function Fonts:Get(size, outline, keeps)
	local name = "AeonUIFont" .. size .. (outline or "") .. (keeps and "Own" or "")
	local family = self.families[name]

	if not family then
		-- The media paths load after this file, so the path is read here.
		local font = self:Create(name, self.file or AUI.Media.font, size, Flags(self, outline, keeps))

		family = { font = font, size = size, outline = outline, keeps = keeps }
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

---Gives every family another file, outline and rendering, now and for the families made later. A text holds its family,
---so every text follows. The members for Korean and Chinese keep the client's file and take the rest. A file the client
---cannot load is not taken, and the shipped font is.
---@param file string? a font file; the shipped font when nil
---@param outline string? font flags every family that does not keep its own has in its place; each has its own when nil
---@param slug boolean? whether every family is drawn with the client's slug rendering, beside its outline
function Fonts:Set(file, outline, slug)
	if file and not Loads(file) then
		file = nil
	end

	slug = slug or nil

	if file == self.file and outline == self.outline and slug == self.slug then
		return
	end

	self.file, self.outline, self.slug = file, outline, slug

	for _, family in pairs(self.families) do
		local flags = Flags(self, family.outline, family.keeps)

		for _, alphabet in ipairs(ALPHABETS) do
			local member = family.font:GetFontObjectForAlphabet(alphabet.name)

			member:SetFont(alphabet.shipped and (file or AUI.Media.font) or (member:GetFont()), family.size, flags)
		end
	end
end
