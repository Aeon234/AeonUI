local AUI, UF = AeonUI, select(2, ...)

local Frames = UF.Frames
local HealthBar = UF.HealthBar

---The Player Frame.
---@class UFPlayer : UFFeature
---@field frame UFUnitFrame? created the first time the feature is on out of combat lockdown
local Player = AUI.Features:New("player", {
	enabled = { kind = "boolean", default = true, label = ENABLE },
	position = { kind = "position", default = { "BOTTOMRIGHT", "BOTTOM", -200, 469 }, layout = true, apply = "Place" },
	width = { kind = "number", default = 280, min = 100, max = 800, step = 1, layout = true, apply = "Place" },
	height = { kind = "number", default = 36, min = 10, max = 200, step = 1, layout = true, apply = "Place" },
}) --[[@as UFPlayer]]
UF.Player = Player

function Player:Enable()
	self.owner:AfterCombat(self.SetOn, true)
end

function Player:Disable()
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
	HealthBar:Create(frame, "RIGHT", -6, true)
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
