---@type AUI, UF
local AUI, UF = AeonUI, select(2, ...)

local L = AUI.L
local CastBar = UF.CastBar
local FadeRule = UF.FadeRule
local Frames = UF.Frames
local HealthBar = UF.HealthBar
local Indicators = UF.Indicators
local Absorbs = UF.Absorbs
local Test = UF.Test
local Texts = UF.Texts

-- The cast bar's fill, #D6D6D6.
local CAST_COLOR = { 214 / 255, 214 / 255, 214 / 255 }

-- Test mode's content: health and the cast, each out of 100.
local TEST_HEALTH = 65
local TEST_CAST = 50

---@type table
local settings = {
	enabled = { kind = "boolean", default = true, label = ENABLE, layout = true },
	position = {
		kind = "position",
		default = { "BOTTOMRIGHT", "BOTTOM", -200, 469 },
		label = L["Position"],
		layout = true,
		apply = "Place",
	},
	width = {
		kind = "number",
		default = 280,
		min = 100,
		max = 800,
		step = 1,
		label = L["Width"],
		layout = true,
		apply = "Place",
	},
	height = {
		kind = "number",
		default = 36,
		min = 10,
		max = 200,
		step = 1,
		label = L["Height"],
		layout = true,
		apply = "Place",
	},
	border = AUI.General:FrameBorder("Place"),
	absorbs = Absorbs:Setting(),
	castbar = CastBar:Settings(413, 17),
	texts = Texts:Settings({ { tag = "[curhp:abbr] | [perhp]%", size = 24, point = "RIGHT", x = -6 } }),
	indicators = Indicators:Settings({
		marker = { enabled = true, size = 22, point = "CENTER", relativePoint = "TOP" },
		leader = { enabled = true, size = 16, point = "CENTER", relativePoint = "TOPLEFT", x = 10 },
		combat = { enabled = false, size = 20, point = "CENTER" },
		resting = { enabled = false, size = 18, point = "LEFT", x = 6 },
	}),
}

---The Player Frame. It is whole in combat and with a target, and otherwise follows its health by the fade rule's health
---sink.
---@class UFPlayer : UFCastBarFeature
---@field auraRows (AUISetting|AUIPageHeader)[] the rows of the page's Buffs and Debuffs tab; the file of each bar adds
---its section
local Player = AUI.Features:New("player", settings) --[[@as UFPlayer]]
UF.Player = Player
Frames:Attach(Player)
Absorbs:Attach(Player)
Texts:Attach(Player, settings.texts)
Indicators:Attach(Player, settings.indicators)
CastBar:Attach(Player, "AeonUIPlayerCastBar", CAST_COLOR)
Player.auraRows = {}

AUI.Pages:Add({
	id = "player",
	group = UNITFRAME_LABEL,
	label = PLAYER,
	glyph = "UI-HUD-UnitFrame-Player-Group-LeaderIcon",
	gate = settings.enabled,
	test = { "player", "buffs", "debuffs" },
	tabs = {
		{
			id = "frame",
			label = L["Frame"],
			rows = {
				settings.enabled,
				settings.position,
				settings.width,
				settings.height,
				settings.border,
				settings.absorbs,
			},
		},
		Texts:Tab(Player),
		CastBar:Tab(settings.castbar),
		{ id = "auras", label = BUFFOPTIONS_LABEL, rows = Player.auraRows },
	},
})

function Player:Enable()
	local owner = self.owner

	Frames:Mover(self, settings, HUD_EDIT_MODE_PLAYER_FRAME_LABEL)
	CastBar:Mover(self, settings.castbar, L["Player Cast Bar"])
	owner:Test(self.SetTest)
	owner:On("PLAYER_REGEN_DISABLED", self.UpdateFade)
	owner:On("PLAYER_REGEN_ENABLED", self.UpdateFade)
	owner:On("PLAYER_TARGET_CHANGED", self.UpdateFade)

	-- Its events ended as the frame was turned off, and a frame that is still on from before gets no update.
	if UF.Ammo then
		UF.Ammo:Update()
	end

	owner:AfterCombat(self.SetOn, true)
	-- A frame that is still on from before gets no update.
	self:UpdateFade()
end

function Player:Disable()
	FadeRule:Drop(self)
	self.owner:AfterCombat(self.SetOn, false)
end

function Player:Apply()
	self:Place()
	self:ToggleCastBar()
	self:PlaceCastBar()
	self:ApplyTexts()
	Indicators.Sync(self)
end

---@param frame UFUnitFrame
function Player:Build(frame)
	-- Kept at once, so the frame can be turned off when a later line raises an error.
	self.frame = frame

	local ammo = UF.Ammo and UF.Ammo:Build(frame)

	frame.Health = HealthBar:Create(frame, true)
	Absorbs:Build(self, frame, frame.Health)
	Indicators:Build(self, frame, frame.Health, Texts:Build(self, frame, frame.Health))
	frame.Health.PreUpdate = FadeRule:HealthSink(self, frame)
	-- Also after a loading screen and when the frame shows.
	frame.PostUpdate = function()
		self:UpdateFade()
		Indicators:Update(frame)

		if ammo then
			ammo:Update()
		end
	end
end

---Has the Swing Timer follow the cast bar, which lies over its main-hand row.
---@param bar UFCastBar
function Player:BuildCastBar(bar)
	local swing = UF.Swing

	if swing then
		swing:WatchCastBar(bar.root)
	end
end

---Follows combat and the target.
function Player:UpdateFade()
	FadeRule:Follow(self, FadeRule:InCombat() or UnitExists("target"))
end

---Brings the frame to on or off. `Enable` and `Disable` ask for it by this one method, so the later request in a
---fight replaces the earlier one.
---@param on boolean
function Player:SetOn(on)
	-- A setting may have changed while the frame was off. A frame still to be made has no bar yet.
	Absorbs.Sync(self)
	Frames:Toggle(self, "player", "AeonUIPlayer", on)
	-- The setting may have changed while the frame was off or still to be made.
	self:ToggleCastBarNow()
	Texts.Sync(self)
	Indicators.Sync(self)
end

---Writes test mode's content: part health, the texts, the indicators, and half a cast while the cast bar is on.
function Player:FillTest()
	local frame = self.frame
	---@cast frame -nil
	local health, cast = frame.Health, frame.Castbar

	Test:FillBar(health, TEST_HEALTH)
	Absorbs:FillTest(health)
	Texts.Sync(self)
	Indicators.Sync(self)
	-- The low-health edge shows from 40% down.
	health.edge--[[@as Frame]]:SetAlpha(0)

	if cast then
		Test:FillBar(cast, TEST_CAST)
		cast.root:Show()
	end
end
