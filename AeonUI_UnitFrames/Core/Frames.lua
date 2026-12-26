---@type AUI, UF
local AUI, UF = AeonUI, select(2, ...)

local oUF = UF.oUF

---A feature whose frames oUF spawns.
---@class UFFeature : AUIFeature
---@field frame UFUnitFrame? created the first time the feature is on out of combat lockdown
---@field frames UFUnitFrame[]? the frames of a feature with several, which has no `frame`; each is added as it is built
---@field castBar UFCastBar? created the first time it is on; nil for a feature without one
---@field held boolean? the fade rule's last answer; nil while the feature is off and for one without a rule
---@field testing boolean? the frame is in test mode
---@field Build fun(self: UFFeature, frame: UFUnitFrame) keeps a new frame, creates its parts and names oUF's widgets
---@field Place fun(self: UFFeature) places the frame now, or when combat ends
---@field PlaceNow fun(self: UFFeature) places the frame and lays out its parts, when there is one
---@field SetTest fun(self: UFFeature, on: boolean) shows the frame with sample content, or gives it back to the game
---@field BuildCastBar fun(self: UFFeature, bar: UFCastBar)? adds the parts that only this feature's cast bar has
---@field SetOn fun(self: UFFeature, on: boolean) brings the frame, and what goes with it, to on or off
---@field FillTest fun(self: UFFeature) writes the frame's sample content, for test mode
---@field ApplyTexts fun(self: UFFeature) brings the frame's texts in line with their settings
---@field ApplyIndicators fun(self: UFFeature)? brings the frame's indicators in line with theirs; nil for a feature
---without indicators

---Spawns unit frames and turns them on and off. All of it is refused in combat lockdown, so a feature calls these
---through the combat queue.
---@class UFFrames
---@field elements string[] the oUF elements in use
---@field spawning UFFeature? the feature whose frame is being spawned, for the style to read
---@field parked table<UFUnitFrame, table<string, function>> per frame that is off, its handlers of oUF's core events
local Frames = { elements = { "Health", "Power", "Castbar" }, parked = {} }
UF.Frames = Frames

-- The events oUF's core registers on a frame and never takes off, and whether each fires without a unit.
local CORE_EVENTS = {
	INSTANCE_ENCOUNTER_ENGAGE_UNIT = true,
	PLAYER_ENTERING_WORLD = true,
	PLAYER_FOCUS_CHANGED = true,
	PLAYER_TARGET_CHANGED = true,
	UNIT_ENTERED_VEHICLE = false,
	UNIT_EXITED_VEHICLE = false,
	UNIT_PET = false,
	UNIT_TARGETABLE_CHANGED = false,
}

---Registers the unit events a feature has on its frame beside oUF's, or takes them off.
---@param frame UFUnitFrame
---@param on boolean
local function SetOwnEvents(frame, on)
	local events = frame.events

	if not events then
		return
	end

	for event, handler in pairs(events) do
		if on then
			frame:RegisterEvent(event, handler)
		else
			frame:UnregisterEvent(event, handler)
		end
	end
end

---Shows the unit's tooltip and turns the frame's border white, whatever its style.
---@param frame UFUnitFrame
local function OnEnter(frame)
	GameTooltip_SetDefaultAnchor(GameTooltip, frame)
	GameTooltip:SetUnit(frame.__unit)
	frame.Health.border:SetColor(1, 1, 1, 1)
end

---Hides the tooltip and draws the frame's border as it was.
---@param frame UFUnitFrame
local function OnLeave(frame)
	local border = frame.Health.border

	GameTooltip:Hide()
	border:Follow(border.follows)
end

-- The one oUF style. oUF passes a style the frame and its unit, so the feature reaches it through `spawning`.
oUF:RegisterStyle("AeonUI", function(frame)
	local feature = Frames.spawning

	if not feature then
		error("AeonUI: a unit frame was spawned without a feature.")
	end

	Frames.spawning = nil
	frame:RegisterForClicks("AnyUp")
	feature:Build(frame)
	-- After the build, which made the border the two scripts color.
	frame:HookScript("OnEnter", OnEnter)
	frame:HookScript("OnLeave", OnLeave)
end)

---Creates a frame that is on and hands it to the feature's `Build`. Blizzard's own frame for the unit is gone until
---the next reload.
---@param feature UFFeature
---@param unit string
---@param name string the frame's global name
function Frames:Spawn(feature, unit, name)
	self.spawning = feature

	local frame = oUF:Spawn(unit, name)

	SetOwnEvents(frame, true)
	-- oUF updates a frame when it shows. This one was created shown.
	frame:UpdateAllElements("Spawn")
end

---Turns one of oUF's elements on or off for the frame's own unit, also while it shows that unit's vehicle. oUF silences
---Blizzard's cast bars, and gives them their events back, for `player` alone.
---@param frame UFUnitFrame
---@param name string
---@param on boolean
function Frames:SetElement(frame, name, on)
	local unit = frame:GetAttribute("unit")

	if on then
		frame:EnableElement(name, unit)
	else
		frame:DisableElement(name, unit)
	end
end

---Turns a spawned frame on or off. A frame that is off is hidden and has no event registered.
---@param frame UFUnitFrame
---@param on boolean
function Frames:SetOn(frame, on)
	local parked = self.parked[frame]

	if on == not parked then
		return
	end

	if parked then
		self.parked[frame] = nil

		for event, handler in pairs(parked) do
			frame:RegisterEvent(event, handler, CORE_EVENTS[event])
		end

		SetOwnEvents(frame, true)

		for _, name in ipairs(self.elements) do
			self:SetElement(frame, name, true)
		end

		-- The events above are registered for one unit. In a vehicle oUF needs two, and registers them again only when
		-- it finds the units changed.
		frame.__realUnit = nil
		-- Shows the frame, and oUF then updates its unit and every element.
		frame:Enable()

		return
	end

	parked = {}
	self.parked[frame] = parked

	for event in pairs(CORE_EVENTS) do
		local handler = frame[event]

		if handler then
			parked[event] = handler
			frame:UnregisterEvent(event, handler)
		end
	end

	SetOwnEvents(frame, false)

	for _, name in ipairs(self.elements) do
		self:SetElement(frame, name, false)
	end

	frame:Disable()
end

---Brings a feature's one frame to on or off. The first time it is on, the frame is spawned.
---@param feature UFFeature
---@param unit string
---@param name string the frame's global name
---@param on boolean
function Frames:Toggle(feature, unit, name, on)
	if feature.frame then
		self:SetOn(feature.frame, on)
	elseif on then
		self:Spawn(feature, unit, name)
		-- Requests that waited for combat to end run in no set order, so `PlaceNow` may have found no frame.
		feature:PlaceNow()
	end
end

---Brings the frames of a feature with several to on or off. Their units are `unit` with a number from 1 behind it, and
---their names `name` with the same number. The first time they are on, they are spawned.
---@param feature UFFeature
---@param unit string
---@param name string
---@param count integer how many frames the feature has
---@param on boolean
function Frames:ToggleMembers(feature, unit, name, count, on)
	local frames, spawned = feature.frames, false
	---@cast frames -nil

	for index = 1, count do
		if frames[index] then
			self:SetOn(frames[index], on)
		elseif on then
			self:Spawn(feature, unit .. index, name .. index)
			spawned = true
		end
	end

	if spawned then
		-- Requests that waited for combat to end run in no set order, so `PlaceNow` may have found no frame.
		feature:PlaceNow()
	end
end

---Registers the mover of a feature's frame, which names the feature's settings page and its Frame tab. A feature calls
---it each time it is turned on.
---@param feature UFFeature
---@param settings table the feature's declared settings
---@param label string
function Frames:Mover(feature, settings, label)
	feature.owner:Mover({
		GetFrame = function()
			return feature.frame
		end,
		label = label,
		position = settings.position,
		width = settings.width,
		height = settings.height,
		page = feature.id,
		tab = "frame",
	})
end

---Places a feature's frame from its settings, draws its border and keeps its health bar clear of that.
---@param frame UFUnitFrame
---@param feature UFFeature
function Frames:Place(frame, feature)
	local db = feature.db

	AUI.Placement:Apply(frame, db.position, db.width, db.height)
	UF.HealthBar:Inset(frame, frame.Health, db.border)
end

---@param feature UFFeature
local function Apply(feature)
	feature:Place()
	feature:ApplyTexts()

	if feature.ApplyIndicators then
		feature:ApplyIndicators()
	end
end

---@param feature UFFeature
local function Place(feature)
	feature.owner:AfterCombat(feature.PlaceNow)
end

---@param feature UFFeature
local function PlaceNow(feature)
	if feature.frame then
		Frames:Place(feature.frame, feature)
	end
end

---@param feature UFFeature
---@param on boolean
local function SetTest(feature, on)
	-- `Test.lua` loads after this file.
	UF.Test:Set(feature, on)
end

---Gives a feature the four methods every unit frame's feature has: `Apply`, which places the frame and applies its
---texts and indicators; `Place`, which does
---so now or when combat ends; `PlaceNow`; and `SetTest`. A feature with more to apply, lay out or show in test mode
---defines its own after this call.
---@param feature UFFeature
function Frames:Attach(feature)
	feature.Apply, feature.Place, feature.PlaceNow, feature.SetTest = Apply, Place, PlaceNow, SetTest
end
