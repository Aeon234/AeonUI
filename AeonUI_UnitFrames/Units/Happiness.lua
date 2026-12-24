---@type AUI, UF
local AUI, UF = AeonUI, select(2, ...)

-- The icon's size, and how far it stays from the bar's left end, in units.
local SIZE = 22
local SPACING = 6

-- The client's art for a pet's mood, by what `C_PetInfo.GetPetHappiness` reads: unhappy, content, happy.
local ATLASES = { "UI-PetMad", "UI-PetNeutral", "UI-PetHappiness" }

---The mood of a hunter's pet, on Forever: an icon inside the Pet Frame's left end, shown while the client gives the pet a
---mood. It is a part of the Pet Frame, with no setting of its own.
---@class UFHappiness
---@field icon Texture? created with the Pet Frame, for a hunter
---@field atlas string? the art the icon shows; nil while it is hidden
local Happiness = {}
UF.Happiness = Happiness

local function OnHappiness()
	Happiness:Update()
end

-- The Pet Frame's own event beside oUF's, registered for its unit while the frame is on.
local EVENTS = { UNIT_HAPPINESS = OnHappiness }

---Shows the icon with an art, or hides it. The icon is written only when that has changed.
---@param icon Texture
---@param atlas string?
local function Show(icon, atlas)
	if atlas ~= Happiness.atlas then
		Happiness.atlas = atlas

		if atlas then
			icon:SetAtlas(atlas)
		end

		icon:SetShown(atlas ~= nil)
	end
end

---Creates the icon on a hunter's Pet Frame, over the health bar's fill, and has the frame follow the pet's mood.
---@param frame UFUnitFrame the Pet Frame
---@param health UFHealthBar
---@return UFHappiness? self for a hunter
function Happiness:Build(frame, health)
	-- The player's own class can be read.
	local _, class = UnitClass("player")

	if class ~= "HUNTER" then
		return nil
	end

	local icon = UF.HealthBar:Overlay(health):CreateTexture(nil, "OVERLAY")

	icon:SetSize(SIZE, SIZE)
	icon:SetPoint("LEFT", health, "LEFT", SPACING, 0)
	icon:Hide()
	self.icon = icon
	frame.events = EVENTS

	return self
end

---Shows the pet's mood, or hides the icon while the client gives none. The Pet Frame calls it with each update of the
---whole frame, for a hunter.
function Happiness:Update()
	local icon = self.icon
	---@cast icon -nil
	local mood = AUI:Readable((C_PetInfo.GetPetHappiness()))

	Show(icon, mood and ATLASES[mood] or nil)
end

---Shows test mode's content: a happy pet's icon, for a hunter.
function Happiness:FillTest()
	if self.icon then
		Show(self.icon, ATLASES[3])
	end
end
