---@type AUI, UF
local AUI, UF = AeonUI, select(2, ...)

local L = AUI.L
local FadeRule = UF.FadeRule
local Frames = UF.Frames
local HealthBar = UF.HealthBar
local Absorbs = UF.Absorbs
local Test = UF.Test

-- The name's font size, and how far it stays from each end of the bar, in units.
local NAME_SIZE = 20
local NAME_SPACING = 6

-- Test mode's content: health out of 100.
local TEST_HEALTH = 65

---@type table
local settings = {
	enabled = { kind = "boolean", default = true, label = ENABLE, layout = true },
	position = {
		kind = "position",
		default = { "BOTTOMRIGHT", "BOTTOM", -200, 432 },
		label = L["Position"],
		layout = true,
		apply = "Place",
	},
	width = {
		kind = "number",
		default = 132,
		min = 100,
		max = 800,
		step = 1,
		label = L["Width"],
		layout = true,
		apply = "Place",
	},
	height = {
		kind = "number",
		default = 35,
		min = 10,
		max = 200,
		step = 1,
		label = L["Height"],
		layout = true,
		apply = "Place",
	},
	border = AUI.General:FrameBorder("Place"),
	absorbs = Absorbs:Setting(),
}

---The Pet Frame. The client's unit watch shows it while there is a pet, and oUF points it at the player while the player
---drives a vehicle. It is whole in combat, and otherwise follows its health by the fade rule's health sink.
---@class UFPet : UFFeature
---@field name FontString? the unit's name, in the bar's middle
local Pet = AUI.Features:New("pet", settings) --[[@as UFPet]]
UF.Pet = Pet
Frames:Attach(Pet)
Absorbs:Attach(Pet)

AUI.Pages:Add({
	id = "pet",
	group = UNITFRAME_LABEL,
	label = PET,
	glyph = "WildBattlePetCapturable",
	gate = settings.enabled,
	test = { "pet" },
	rows = {
		settings.enabled,
		settings.position,
		settings.width,
		settings.height,
		settings.border,
		settings.absorbs,
	},
})

function Pet:Enable()
	local owner = self.owner

	Frames:Mover(self, settings, HUD_EDIT_MODE_PET_FRAME_LABEL)
	owner:Test(self.SetTest)
	owner:OnUnit("UNIT_NAME_UPDATE", self.UpdateName, "pet")
	owner:On("PLAYER_REGEN_DISABLED", self.UpdateFade)
	owner:On("PLAYER_REGEN_ENABLED", self.UpdateFade)
	owner:AfterCombat(self.SetOn, true)
	-- A frame that is still on from before gets no update.
	self:UpdateName()
	self:UpdateFade()
end

function Pet:Disable()
	FadeRule:Drop(self)
	self.owner:AfterCombat(self.SetOn, false)
end

---@param frame UFUnitFrame
function Pet:Build(frame)
	-- Kept at once, so the frame can be turned off when a later line raises an error.
	self.frame = frame

	local health = HealthBar:Create(frame)
	Absorbs:Build(self, frame, health)
	local name = UF.BarText:Create(health, NAME_SIZE, "LEFT", NAME_SPACING)
	local happiness = UF.Happiness and UF.Happiness:Build(frame, health)

	UF.BarText:EndAt(name, health, -NAME_SPACING, "CENTER")
	health.text = name
	health.PreUpdate = FadeRule:HealthSink(self, frame)
	self.name = name

	frame.PreUpdate = HealthBar.ClearColor
	-- Also after a loading screen, when the frame shows and when it changes between the pet and the player.
	frame.PostUpdate = function()
		self:UpdateName()
		self:UpdateFade()

		if happiness then
			happiness:Update()
		end
	end

	-- Named last, since oUF registers events for a widget it finds, also on a frame whose build raised an error.
	frame.Health = health
end

---Writes the name of the unit the frame shows. An event may come before the frame is made or with no pet: the name is
---then written with the frame's update as it shows. In test mode the frame keeps its sample content.
function Pet:UpdateName()
	local frame, name = self.frame, self.name

	if not frame or not name or self.testing then
		return
	end

	local unit = frame.__unit

	-- Without the unit there is no name to write.
	if UnitExists(unit) or UnitIsVisible(unit) then
		UF:WriteName(name, unit)
	end
end

---Follows combat. A hidden frame is left as it is: the update it gets as it shows asks again.
function Pet:UpdateFade()
	local frame = self.frame

	if frame and frame:IsShown() then
		FadeRule:Follow(self, FadeRule:InCombat())
	end
end

---Brings the frame to on or off. `Enable` and `Disable` ask for it by this one method, so the later request in a
---fight replaces the earlier one.
---@param on boolean
function Pet:SetOn(on)
	-- A setting may have changed while the frame was off. A frame still to be made has no bar yet.
	Absorbs.Sync(self)
	Frames:Toggle(self, "pet", "AeonUIPet", on)
end

---Writes test mode's content: part health and a name, in a friendly unit's color.
function Pet:FillTest()
	local frame = self.frame
	---@cast frame -nil
	local health = frame.Health
	local r, g, b = frame.colors.reaction[5]:GetRGB()

	Test:FillBar(health, TEST_HEALTH)
	Absorbs:FillTest(health)
	HealthBar:SetColor(health, r, g, b)
	health.text:SetText(PET)

	if UF.Happiness then
		UF.Happiness:FillTest()
	end
end
