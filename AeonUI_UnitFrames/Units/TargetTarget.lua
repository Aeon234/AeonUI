---@type AUI, UF
local AUI, UF = AeonUI, select(2, ...)

local L = AUI.L
local FadeRule = UF.FadeRule
local Frames = UF.Frames
local HealthBar = UF.HealthBar
local Absorbs = UF.Absorbs
local Test = UF.Test
local Texts = UF.Texts

-- How often the frame is updated while it shows, in seconds. The client has no event for most of what changes on it.
local REFRESH = 0.5

-- Test mode's content: health out of 100.
local TEST_HEALTH = 65

---@type table
local settings = {
	enabled = { kind = "boolean", default = true, label = ENABLE, layout = true },
	position = {
		kind = "position",
		default = { "BOTTOMLEFT", "BOTTOM", 201, 432 },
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
	-- The name, in the frame's width less a margin on each side.
	texts = Texts:Settings({ { tag = "[name]", size = 20, point = "CENTER", width = 120 } }),
}

---Target of Target. The client's unit watch shows it while the target has a target. It is whole in combat and faded out
---of it.
---@class UFTargetTarget : UFFeature
---@field ticker FunctionContainer? updates the frame; set while it runs, which is while the frame shows and is on
local TargetTarget = AUI.Features:New("targettarget", settings) --[[@as UFTargetTarget]]
UF.TargetTarget = TargetTarget
Frames:Attach(TargetTarget)
Absorbs:Attach(TargetTarget)
Texts:Attach(TargetTarget, settings.texts)

AUI.Pages:Add({
	id = "targettarget",
	group = UNITFRAME_LABEL,
	label = SHOW_TARGET_OF_TARGET_TEXT,
	glyph = "UI-HUD-UnitFrame-Target-HighLevelTarget_Icon",
	gate = settings.enabled,
	test = { "targettarget", "target" },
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
		Texts:Tab(TargetTarget),
	},
})

-- One function for every ticker.
local function Tick()
	TargetTarget:Refresh()
end

function TargetTarget:Enable()
	local owner = self.owner

	Frames:Mover(self, settings, SHOW_TARGET_OF_TARGET_TEXT)
	owner:Test(self.SetTest)
	owner:On("PLAYER_TARGET_CHANGED", self.Refresh)
	owner:OnUnit("UNIT_TARGET", self.Refresh, "target")
	owner:On("PLAYER_REGEN_DISABLED", self.UpdateFade)
	owner:On("PLAYER_REGEN_ENABLED", self.UpdateFade)
	-- A frame that is still on from before gets no other update.
	self:Refresh()
	owner:AfterCombat(self.SetOn, true)
end

function TargetTarget:Disable()
	self:StopTicker()
	FadeRule:Drop(self)
	self.owner:AfterCombat(self.SetOn, false)
end

---@param frame UFUnitFrame
function TargetTarget:Build(frame)
	-- Kept at once, so the frame can be turned off when a later line raises an error.
	self.frame = frame

	local health = HealthBar:Create(frame)
	Absorbs:Build(self, frame, health)
	Texts:Build(self, frame, health)

	frame:HookScript("OnHide", function()
		self:StopTicker()
	end)

	frame.PreUpdate = HealthBar.ClearColor
	-- Also when the frame shows. oUF sets `OnShow` after this method, so a hook on it made here would be lost.
	frame.PostUpdate = function()
		-- oUF updates a frame as it shows, also one shown for test mode.
		if self.testing then
			return
		end

		self:StartTicker(frame)
		self:UpdateFade()
	end
	-- Named last, since oUF registers events for a widget it finds, also on a frame whose build raised an error.
	frame.Health = health
end

---Updates the whole frame. While it is hidden this does nothing, since oUF updates it as it shows, and oUF skips a frame
---that still shows with its unit gone. In test mode the frame keeps its sample content.
function TargetTarget:Refresh()
	local frame = self.frame

	if frame and not self.testing and frame:IsVisible() then
		frame:UpdateAllElements("Refresh")
	end
end

---Starts the ticker, unless it runs. oUF may update a frame that is hidden, or one turned off in combat, which stays on
---screen until combat ends.
---@param frame UFUnitFrame
function TargetTarget:StartTicker(frame)
	if not self.ticker and self.running and frame:IsVisible() then
		self.ticker = C_Timer.NewTicker(REFRESH, Tick)
	end
end

function TargetTarget:StopTicker()
	if self.ticker then
		self.ticker:Cancel()
		self.ticker = nil
	end
end

function TargetTarget:UpdateFade()
	FadeRule:Follow(self, FadeRule:InCombat())
end

---Brings the frame to on or off. `Enable` and `Disable` ask for it by this one method, so the later request in a
---fight replaces the earlier one.
---@param on boolean
function TargetTarget:SetOn(on)
	-- A setting may have changed while the frame was off. A frame still to be made has no bar yet.
	Absorbs.Sync(self)
	Frames:Toggle(self, "targettarget", "AeonUITargetTarget", on)
	Texts.Sync(self)
	-- A frame without a unit gets no update, and its fade is to be over before it first shows.
	self:UpdateFade()
end

---Writes test mode's content: part health in a friendly unit's color, and the texts.
function TargetTarget:FillTest()
	local frame = self.frame
	---@cast frame -nil
	local health = frame.Health
	local r, g, b = frame.colors.reaction[5]:GetRGB()

	Test:FillBar(health, TEST_HEALTH)
	Absorbs:FillTest(health)
	HealthBar:SetColor(health, r, g, b)
	Texts.Sync(self)
end
