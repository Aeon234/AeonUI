---@type AUI, UF
local AUI, UF = AeonUI, select(2, ...)

-- The frame's size, and how far it stays from the bar's left end, in units.
local SIZE = 22
local SPACING = 6

-- The client's art for a happy pet, which is test mode's content.
local TEST_ATLAS = "UI-PetHappiness"

---The client's frame for a pet's mood, with the parts of it used here.
---@class UFHappinessFrame : Frame
---@field Texture Texture
---@field UpdateHappiness fun(self: UFHappinessFrame) shows the pet's mood, or hides the frame for a pet without one

---The mood of a hunter's pet, on Forever: the client's own happiness frame, taken from the client's pet frame to the Pet
---Frame's left end. It follows the pet's mood by its own events and keeps its tooltip, and what another addon has put
---on it comes with it. It is a part of the Pet Frame, with no setting of its own.
---@class UFHappiness
---@field frame UFHappinessFrame? taken with the Pet Frame, for a hunter
local Happiness = {}
UF.Happiness = Happiness

---Takes the client's happiness frame to a hunter's Pet Frame, over the health bar's fill.
---@param health UFHealthBar
---@return UFHappiness? self for a hunter
function Happiness:Build(health)
	-- The player's own class can be read.
	local _, class = UnitClass("player")
	local mood = PetFrameHappiness --[[@as UFHappinessFrame?]]

	if class ~= "HUNTER" or not mood then
		return nil
	end

	mood:SetParent(UF.HealthBar:Overlay(health))
	mood:ClearAllPoints()
	mood:SetSize(SIZE, SIZE)
	mood:SetPoint("LEFT", health, "LEFT", SPACING, 0)
	self.frame = mood

	return self
end

---Has the frame show the pet's mood again, which ends test mode's content. The Pet Frame calls it with each update of
---the whole frame, for a hunter. Between those the frame follows the pet by its own events.
function Happiness:Update()
	self.frame--[[@as UFHappinessFrame]]:UpdateHappiness()
end

---Shows test mode's content: a happy pet's icon, for a hunter.
function Happiness:FillTest()
	local mood = self.frame

	if mood then
		mood.Texture:SetAtlas(TEST_ATLAS)
		mood:Show()
	end
end
