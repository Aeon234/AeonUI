local AUI, UF = AeonUI, select(2, ...)

local Fade = AUI.Fade
local Frames = UF.Frames
local HealthBar = UF.HealthBar

-- The fade rule: whole in combat, with a target or below full health, otherwise faded. The times are in seconds.
local FADED = 0.4
local FADE_IN = 0.2
local FADE_OUT = 0.5
local FADE_HOLD = 2

-- The frame's alpha by the share of health left. `WriteAlpha` sets its points.
local FADE_CURVE = C_CurveUtil.CreateCurve()
FADE_CURVE:SetType(Enum.LuaCurveType.Step)

---The Player Frame. It is whole in combat and with a target, which can be read. Whether health is full cannot be
---read, so otherwise each health update shows the frame and starts the hold again, and the curve keeps it whole while
---health is below full.
---@class UFPlayer : UFFeature
---@field frame UFUnitFrame? created the first time the feature is on out of combat lockdown
---@field held boolean? in combat or with a target, as last read; nil while the feature is off
local Player = AUI.Features:New("player", {
	enabled = { kind = "boolean", default = true, label = ENABLE },
	position = { kind = "position", default = { "BOTTOMRIGHT", "BOTTOM", -200, 469 }, layout = true, apply = "Place" },
	width = { kind = "number", default = 280, min = 100, max = 800, step = 1, layout = true, apply = "Place" },
	height = { kind = "number", default = 36, min = 10, max = 200, step = 1, layout = true, apply = "Place" },
}) --[[@as UFPlayer]]
UF.Player = Player

---Writes the engine's value as the frame's alpha: below full health the frame is whole whatever the value, and at
---full health it has the value. A step curve gives a point's own value at the point and keeps it up to the next.
---@param frame UFUnitFrame
---@param value number
local function WriteAlpha(frame, value)
	if value == 1 then
		frame:SetAlpha(1)

		return
	end

	FADE_CURVE:ClearPoints()
	FADE_CURVE:AddPoint(0, 1)
	FADE_CURVE:AddPoint(1, value)
	frame:SetAlpha(UnitHealthPercent(frame.__unit, true, FADE_CURVE) --[[@as number]])
end

function Player:Enable()
	local owner = self.owner

	owner:On("PLAYER_REGEN_DISABLED", self.UpdateFade)
	owner:On("PLAYER_REGEN_ENABLED", self.UpdateFade)
	owner:On("PLAYER_TARGET_CHANGED", self.UpdateFade)
	owner:AfterCombat(self.SetOn, true)
	-- A frame that is still on from before gets no update.
	self:UpdateFade()
end

function Player:Disable()
	local frame = self.frame

	self.held = nil

	if frame then
		Fade:Drop(frame)
	end

	self.owner:AfterCombat(self.SetOn, false)
end

function Player:Apply()
	self:Place()
end

---Places the frame now, or when combat ends.
function Player:Place()
	self.owner:AfterCombat(self.PlaceNow)
end

---@param frame UFUnitFrame
function Player:Build(frame)
	-- Kept at once, so the frame can be turned off when a later line raises an error.
	self.frame = frame
	Fade:Sink(frame, WriteAlpha)
	HealthBar:Create(frame, "RIGHT", -6, true)

	frame.Health.PreUpdate = function()
		self:OnHealth(frame)
	end
	-- Also after a loading screen and when the frame shows.
	frame.PostUpdate = function()
		self:UpdateFade()
	end
end

---Follows combat and the target. Combat is read from the unit, since lockdown is not engaged yet at a login in combat
---and when combat starts. A secret answer counts as combat, which leaves the frame whole.
function Player:UpdateFade()
	local frame = self.frame

	if not frame or not self.running then
		return
	end

	local held = AUI:Readable(UnitAffectingCombat("player"), true) or UnitExists("target")

	if held == self.held then
		return
	end

	self.held = held

	if held then
		Fade:To(frame, 1, FADE_IN)
	else
		Fade:To(frame, FADED, FADE_OUT, FADE_HOLD)
	end
end

---Shows the frame and starts the hold again, unless the rule holds it whole. A frame turned off in combat still has
---its health updated until combat ends.
---@param frame UFUnitFrame
function Player:OnHealth(frame)
	if self.held or not self.running then
		return
	end

	Fade:Set(frame, 1)
	Fade:To(frame, FADED, FADE_OUT, FADE_HOLD)
end

---Brings the frame to on or off. `Enable` and `Disable` ask for it by this one method, so the later request in a
---fight replaces the earlier one.
---@param on boolean
function Player:SetOn(on)
	if self.frame then
		Frames:SetOn(self.frame, on)
	elseif on then
		Frames:Spawn(self, "player", "AeonUIPlayer")
		-- Requests that waited for combat to end run in no set order, so `PlaceNow` may have found no frame.
		self:PlaceNow()
	end
end

function Player:PlaceNow()
	local frame, db = self.frame, self.db

	if frame then
		AUI.Placement:Apply(frame, db.position, db.width, db.height)
		HealthBar:Inset(frame)
	end
end
