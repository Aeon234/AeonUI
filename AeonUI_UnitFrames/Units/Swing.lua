---@type AUI, UF
local AUI, UF = AeonUI, select(2, ...)

local L = AUI.L
local FadeRule = UF.FadeRule
local HealthBar = UF.HealthBar
local Pixel = AUI.Pixel
local Test = UF.Test

-- The rows from the top down: the swing each shows, and its height in layout pixels. `UnitAttackSpeed` gives the three
-- speeds in the same order.
local ROWS = {
	{ kind = Enum.PlayerSwingType.MainHand, height = 17 },
	{ kind = Enum.PlayerSwingType.OffHand, height = 5 },
	{ kind = Enum.PlayerSwingType.Ranged, height = 5 },
}

-- What lies between two rows, and the height of the three with it, in layout pixels.
local GAP = 2
local HEIGHT = 31

-- A row's fill, the Player Cast Bar's: #D6D6D6.
local COLOR = { 214 / 255, 214 / 255, 214 / 255 }

-- The main-hand row's fill while a next-swing attack is queued, #FFB333, and Cleave's own, #F77070.
local QUEUE_COLOR = { 1, 179 / 255, 51 / 255 }
local CLEAVE_COLOR = { 247 / 255, 112 / 255, 112 / 255 }

-- The next-swing attacks of each class that has them, by the spell ID of their first rank, each with the fill it gives:
-- Heroic Strike and Cleave, Maul, Raptor Strike.
local NEXT_SWING = {
	WARRIOR = { [78] = QUEUE_COLOR, [845] = CLEAVE_COLOR },
	DRUID = { [6807] = QUEUE_COLOR },
	HUNTER = { [2973] = QUEUE_COLOR },
}

-- A paladin's seals: each with the color of its bar on the seal row, and the spell IDs of its ranks, the first of which
-- names it.
local SEALS = {
	-- Righteousness, #F2D966
	{
		color = { 242 / 255, 217 / 255, 102 / 255 },
		ids = { 20154, 21084, 20287, 20288, 20289, 20290, 20291, 20292, 20293, 27155 },
	},
	-- The Crusader, #F28C33
	{ color = { 242 / 255, 140 / 255, 51 / 255 }, ids = { 21082, 20162, 20305, 20306, 20307, 20308, 27158 } },
	-- Command, #BF59F2
	{ color = { 191 / 255, 89 / 255, 242 / 255 }, ids = { 20375, 20915, 20918, 20919, 20920, 27170 } },
	-- Justice, #99A6BF
	{ color = { 153 / 255, 166 / 255, 191 / 255 }, ids = { 20164 } },
	-- Light, #FFF2B3
	{ color = { 1, 242 / 255, 179 / 255 }, ids = { 20165, 20347, 20348, 20349, 27160 } },
	-- Wisdom, #59A6FF
	{ color = { 89 / 255, 166 / 255, 1 }, ids = { 20166, 20356, 20357, 27166 } },
	-- Fury, #F24033
	{ color = { 242 / 255, 64 / 255, 51 / 255 }, ids = { 1311649, 1311656, 20163, 20419, 20421, 20422, 20423 } },
	-- Martyrdom, #E666B3
	{ color = { 230 / 255, 102 / 255, 179 / 255 }, ids = { 407798 } },
}

-- A seal's bar runs down with the seal's time left, which the client writes.
local SEAL_BAR = {
	interpolation = Enum.StatusBarInterpolation.Immediate,
	direction = Enum.StatusBarTimerDirection.RemainingTime,
}

-- A hunter's Auto Shot and the Shoot of a wand are a cast over the end of the ranged swing, which moving holds up: the
-- classes that have one, the cast's length in seconds, and the color of its part of the ranged row while the player
-- stands, #4DD959, and moves, #F23333.
local SHOT_CLASSES = { HUNTER = true, PRIEST = true, MAGE = true, WARLOCK = true }
local SHOT_CAST = 0.5
local STANDING_COLOR = { 77 / 255, 217 / 255, 89 / 255, 0.6 }
local MOVING_COLOR = { 242 / 255, 51 / 255, 51 / 255, 0.6 }

-- How long a row stays full after its swing has landed, in seconds.
local GRACE = 0.25

-- How far ahead of its time a timer may act, in seconds, since two readings of the clock are compared.
local SLACK = 0.01

-- Test mode's content: how far each row is filled, out of 100.
local TEST_SWING = 50

---@type table
local settings = {
	enabled = { kind = "boolean", default = true, label = ENABLE, layout = true },
	position = {
		kind = "position",
		default = { "TOP", "BOTTOM", 0, 430 },
		label = L["Position"],
		layout = true,
		apply = "Place",
	},
	width = {
		kind = "number",
		default = 369,
		min = 100,
		max = 800,
		step = 1,
		label = L["Width"],
		layout = true,
		apply = "Place",
	},
}

---A bordered frame of the Swing Timer with its backing and its bar.
---@class UFSwingBar : Frame
---@field bar StatusBar the fill; its `border` is the frame's

---A paladin's seal row, in the place of the off-hand and the ranged row. Its own bar is empty but for test mode's
---sample; while a seal is up the client shows that seal's bar over it.
---@class UFSwingSeal : UFSwingBar
---@field container UFAuraContainer the client's, with a slot for each seal

---One row of the Swing Timer: a bordered frame whose bar the client fills over the length of a swing.
---@class UFSwingRow : UFSwingBar
---@field duration LuaDurationObject the running swing's, which the bar follows
---@field seconds number? the length of the row's last swing
---@field ends number? when the running swing lands, as `GetTime` counts; nil while the row is empty
---@field due number? when the row's timer is to act, as `GetTime` counts; nil while none is set
---@field OnTimer fun() what the row's timer calls
---@field window StatusBar? on the ranged row of a class whose shot is a cast: the part of the swing that is the cast,
---shown while a swing runs

---The Swing Timer, on Forever: a row each for the main hand, the off hand and the ranged weapon, in fixed places under
---one root. A row fills over its weapon's swing and is empty between swings and without a weapon. A paladin has the
---main-hand row and, in the place of the other two, a row for the seal that is up. The root shows in combat and while
---a swing runs.
---@class UFSwing : AUIFeature
---@field root Frame! created the first time the feature is on
---@field rows UFSwingRow[] from the top down
---@field byKind table<number, UFSwingRow> the rows by swing type; a paladin's main-hand row alone
---@field active integer how many rows have a swing that runs or has just landed
---@field testing boolean? whether the rows show sample content
---@field shown boolean? whether the root shows
---@field class string? the player's class, once it could be read
---@field attacks table<string, number[]>? the class's next-swing attacks by name, each with the fill it gives; nil for a
---class without one
---@field seal UFSwingSeal? a paladin's seal row; nil for another class
---@field color number[] the main-hand row's fill
---@field shot number? a hunter's ranged speed as it was last read
---@field cast Frame? the Player Cast Bar's root, once that bar is made
---@field watching boolean? whether that root has the hooks
local Swing = AUI.Features:New("swing", settings) --[[@as UFSwing]]
UF.Swing = Swing
Swing.rows, Swing.byKind, Swing.active, Swing.color = {}, {}, 0, COLOR

AUI.Pages:Add({
	id = "swing",
	group = UNITFRAME_LABEL,
	label = SWING_TIMER_LABEL,
	glyph = "pvptalents-warmode-swords",
	gate = settings.enabled,
	test = { "swing" },
	rows = { settings.enabled, settings.position, settings.width },
})

---Empties a row and ends its swing.
---@param row UFSwingRow
local function End(row)
	if row.ends then
		row.ends, row.due = nil, nil
		Swing.active = Swing.active - 1
	end

	-- A range and a value in place of the swing's duration.
	row.bar:SetMinMaxValues(0, 1)
	row.bar:SetValue(0)

	if row.window then
		row.window:Hide()
	end
end

---Sets a row's timer.
---@param row UFSwingRow
---@param seconds number
local function Wait(row, seconds)
	row.due = GetTime() + seconds
	C_Timer.After(seconds, row.OnTimer)
end

---Runs when a row's timer fires. `C_Timer.After` gives nothing to cancel, so a timer may fire after its swing has ended
---or before the time of one set since: it then does nothing. A swing that has begun again moves the timer on.
---@param row UFSwingRow
local function EndSwing(row)
	local due, ends, now = row.due, row.ends, GetTime()

	if not due or not ends or now < due - SLACK then
		return
	end

	local rest = ends + GRACE - now

	if rest > 0 then
		Wait(row, rest)

		return
	end

	End(row)

	if Swing.active == 0 then
		Swing:UpdateShown()
	end
end

---Begins a swing on a row: the client fills the bar over its length, and a timer empties the row once it has landed.
---Swings that follow one another share a timer, and one that ends before the timer's time sets its own.
---@param row UFSwingRow
---@param seconds number the swing's length, above zero
local function Start(row, seconds)
	local ends = GetTime() + seconds
	local duration, window = row.duration, row.window

	if not row.ends then
		Swing.active = Swing.active + 1
	end

	-- The client sizes the cast's share of the swing. A swing shorter than the cast is all cast.
	if window then
		if seconds ~= row.seconds then
			window:SetMinMaxValues(0, seconds)
			window:SetValue(SHOT_CAST)
		end

		window:Show()
	end

	row.seconds, row.ends = seconds, ends
	duration:SetTimeFromEnd(ends, seconds)
	row.bar:SetTimerDuration(duration, Enum.StatusBarInterpolation.Immediate, Enum.StatusBarTimerDirection.ElapsedTime)

	if not row.due or ends + GRACE < row.due then
		Wait(row, seconds + GRACE)
	end
end

---Follows a weapon that has changed on a row whose swing runs: the swing begins again at the weapon's speed. A speed
---that cannot be read keeps the length of the row's last swing, and a place left without a weapon ends the swing.
---@param row UFSwingRow
---@param speed number? the weapon's, which may be secret
local function Restart(row, speed)
	if not row.ends then
		return
	end

	speed = AUI:Readable(speed, row.seconds)

	if speed and speed > 0 then
		Start(row, speed)
	else
		End(row)
	end
end

---Gives the main-hand row a fill, unless it has it.
---@param color number[]
local function Paint(color)
	if color ~= Swing.color then
		Swing.color = color
		Swing.rows[1].bar:SetStatusBarColor(color[1], color[2], color[3])
	end
end

---Colors the shot's window by whether the player moves.
---@param window StatusBar
---@param moving boolean
local function PaintWindow(window, moving)
	local color = moving and MOVING_COLOR or STANDING_COLOR

	window:SetStatusBarColor(color[1], color[2], color[3], color[4])
end

---Creates the shot's window over a row's bar, hidden: a bar of its own that fills from the end the swing lands on.
---@param row UFSwingRow
---@return StatusBar
local function CreateWindow(row)
	local window = HealthBar:CreateBar(row.bar)

	window:Hide()
	window:SetAllPoints(row.bar)
	window:SetReverseFill(true)

	return window
end

---Creates a bordered frame with its backing and its bar, empty.
---@param root Frame
---@return UFSwingBar
local function CreateRow(root)
	local frame = CreateFrame("Frame", nil, root) --[[@as UFSwingBar]]
	local bar = HealthBar:CreateBar(frame)

	HealthBar:CreateBacking(frame)
	bar--[[@as UFCastBar]].border = AUI.Border:Create(frame)
	frame.bar = bar

	return frame
end

---Creates a paladin's seal row, from the off-hand row's top edge to the ranged row's bottom edge. Each seal the client
---knows has a slot of the client's aura container, whose button the client shows for as long as the player has a buff
---with one of the seal's spell IDs. The button holds a bar in the seal's color, which the client runs down with the
---buff's time left. So the row is empty without a seal, and addon code reads no aura and follows no event for it.
---@param root Frame
---@param off UFSwingRow
---@param ranged UFSwingRow
---@return UFSwingSeal
local function CreateSeal(root, off, ranged)
	local row = CreateRow(root) --[[@as UFSwingSeal]]
	local bar = row.bar
	local container = CreateFrame("AuraContainer", nil, bar, "CustomAuraContainerTemplate") --[[@as UFAuraContainer]]
	local sample = SEALS[1].color

	row:SetPoint("TOPLEFT", off, "TOPLEFT", 0, 0)
	row:SetPoint("BOTTOMRIGHT", ranged, "BOTTOMRIGHT", 0, 0)
	bar:SetStatusBarColor(sample[1], sample[2], sample[3])
	bar:SetMinMaxValues(0, 1)
	bar:SetValue(0)
	-- A rectangle from the start, as an aura set's container has. In Blizzard's Edit Mode the client would read sample
	-- auras in place of the player's, none of which is a seal.
	container:SetPoint("TOPLEFT", bar, "TOPLEFT", 0, 0)
	container:SetSize(1, 1)
	container:SetEditModePreviewEnabled(false)
	container:SetUnit("player")

	for index, seal in ipairs(SEALS) do
		local color, ids = seal.color, {}
		local name = C_Spell.GetSpellName(seal.ids[1])

		-- A rank counts only under the seal's own name, so an ID that is another spell on this client brings no buff of
		-- that spell into the seal's slot. A seal the client does not know has no name and no slot.
		if name then
			for _, id in ipairs(seal.ids) do
				if C_Spell.GetSpellName(id) == name then
					ids[id] = true
				end
			end

			container:AddAuraSlot("seal" .. index, "HELPFUL", {
				candidateFilters = { includeSpellIDs = ids },
				-- The client denies addon code the button once auras are secret, so it is finished here.
				initializeFrame = function(button)
					local fill = HealthBar:CreateBar(button)

					button:SetAllPoints(bar)
					button:EnableMouse(false)
					fill:SetAllPoints(bar)
					fill:SetStatusBarColor(color[1], color[2], color[3])
					-- Full, should the client not take the bar: the seal then shows for as long as it is up.
					fill:SetMinMaxValues(0, 1)
					fill:SetValue(1)
					button:SetDurationBar(fill, SEAL_BAR)
				end,
			})
		end
	end

	row.container = container

	return row
end

---Returns spells by name, which the ranks of a spell share.
---@param byId table<number, number[]>? the spells by spell ID, each with a fill
---@return table<string, number[]>? byName nil when the client knows none of them
local function LearnNames(byId)
	local byName

	if byId then
		for id, color in pairs(byId) do
			local name = C_Spell.GetSpellName(id)

			if name then
				byName = byName or {}
				byName[name] = color
			end
		end
	end

	return byName
end

---Begins the swings that run again, each at its weapon's speed.
---@param main number? the three speeds, as `UnitAttackSpeed` returns them
---@param off number?
---@param ranged number?
local function RestartAll(main, off, ranged)
	local rows = Swing.rows

	Restart(rows[1], main)
	Restart(rows[2], off)
	Restart(rows[3], ranged)
end

---Keeps a hunter's ranged speed while it can be read, for a melee swing in a fight that makes it secret.
---@param speed number? the third of the speeds `UnitAttackSpeed` returns
local function KeepRanged(_, _, speed)
	Swing.shot = AUI:Readable(speed, Swing.shot)
end

---Begins the ranged row's swing again, running or not: at the ranged weapon's speed; while that speed is secret, at the
---length of the row's last swing or else at the speed last read; and not at all without a ranged weapon.
---@param speed number? the third of the speeds `UnitAttackSpeed` returns
local function BeginRanged(_, _, speed)
	local row = Swing.rows[3]

	speed = AUI:Readable(speed, row.seconds or Swing.shot)

	if speed and speed > 0 then
		Start(row, speed)
	end
end

---Hides the main-hand row while the Player Cast Bar shows, which lies in its place. It also runs as that bar's root
---shows and hides: a hook cannot be taken off again, so it does nothing while the feature is off.
local function FollowCast()
	local cast = Swing.cast

	if not cast or not Swing.running then
		return
	end

	if not Swing.watching then
		Swing.watching = true
		cast:HookScript("OnShow", FollowCast)
		cast:HookScript("OnHide", FollowCast)
	end

	Swing.rows[1]:SetShown(not cast:IsShown())
end

function Swing:Enable()
	local owner = self.owner

	owner:Mover({
		GetFrame = function()
			return self.root
		end,
		label = HUD_EDIT_MODE_SWING_TIMER_LABEL,
		position = settings.position,
		width = settings.width,
		height = HEIGHT,
		page = "swing",
	})
	owner:Test(self.SetTest)
	owner:On("PLAYER_SWING", self.OnSwing)
	owner:On("WEAPON_SLOT_CHANGED", self.OnWeaponChanged)
	owner:On("PLAYER_REGEN_DISABLED", self.UpdateShown)
	owner:On("PLAYER_REGEN_ENABLED", self.UpdateShown)

	if not self.root then
		self:Build()
	end

	FollowCast()
	self:WatchClass()
	self:UpdateShown()
end

function Swing:Disable()
	for _, row in ipairs(self.rows) do
		End(row)
	end

	self.shown = false
	self.root:Hide()
end

function Swing:Apply()
	self:Place()
end

---Creates the root and the three rows, empty. The rows are lower than any art border's least side, so each keeps a line
---and nothing of it is masked.
function Swing:Build()
	local root = CreateFrame("Frame", "AeonUISwing", UIParent)

	root:Hide()
	self.root = root

	for index, spec in ipairs(ROWS) do
		local row = CreateRow(root) --[[@as UFSwingRow]]

		row.bar:SetStatusBarColor(COLOR[1], COLOR[2], COLOR[3])
		row.duration = C_DurationUtil.CreateDuration()
		row.OnTimer = function()
			EndSwing(row)
		end
		self.rows[index], self.byKind[spec.kind] = row, row
	end
end

---Learns what the player's class adds to the rows, once: for one with next-swing attacks, the main-hand row follows the
---queued attack; a paladin has the seal row in the place of the off-hand and the ranged row, whose swings are then not
---followed; the ranged row of a hunter and of a class with a wand shows the shot's cast. A class that cannot be read is
---asked for again the next time the feature is turned on.
function Swing:WatchClass()
	if not self.class then
		local _, class = UnitClass("player")

		class = AUI:Readable(class)

		if not class then
			return
		end

		self.class = class
		self.attacks = LearnNames(NEXT_SWING[class])

		if class == "PALADIN" then
			local rows, byKind = self.rows, self.byKind

			rows[2]:Hide()
			rows[3]:Hide()
			byKind[ROWS[2].kind], byKind[ROWS[3].kind] = nil, nil
			self.seal = CreateSeal(self.root, rows[2], rows[3])
		elseif SHOT_CLASSES[class] then
			self.rows[3].window = CreateWindow(self.rows[3])
		end
	end

	if self.class == "HUNTER" then
		KeepRanged(UnitAttackSpeed("player"))
	end
end

---Follows what colors a row while the rows show, and nothing of it while they are hidden: the action bar's state, for a
---class with next-swing attacks, and the moves of a class whose shot is a cast.
---@param shown boolean
function Swing:WatchRows(shown)
	local owner, window = self.owner, self.rows[3].window

	if self.attacks then
		if shown then
			owner:On("ACTIONBAR_UPDATE_STATE", self.ReadQueue)
			self:ReadQueue()
		else
			owner:Off("ACTIONBAR_UPDATE_STATE")
		end
	end

	if not window then
		return
	end

	if shown then
		owner:On("PLAYER_STARTED_MOVING", self.OnMoving)
		owner:On("PLAYER_STOPPED_MOVING", self.OnMoving)
		PaintWindow(window, IsPlayerMoving())
	else
		owner:Off("PLAYER_STARTED_MOVING")
		owner:Off("PLAYER_STOPPED_MOVING")
	end
end

---Places the root at once, also in combat, since nothing of it is protected, and lays the rows out under one another
---in whole physical pixels, each bar clear of its border.
function Swing:Place()
	local root, db = self.root, self.db
	local gap, top = Pixel:Count(GAP, root), 0

	AUI.Placement:Apply(root, db.position, db.width, HEIGHT)

	for index, row in ipairs(self.rows) do
		local height = Pixel:Count(ROWS[index].height, root)

		row:SetPoint("TOPLEFT", root, "TOPLEFT", 0, -top)
		row:SetPoint("TOPRIGHT", root, "TOPRIGHT", 0, -top)
		row:SetHeight(height)
		HealthBar:Inset(row, row.bar --[[@as UFCastBar]])
		top = top + height + gap
	end

	if self.seal then
		HealthBar:Inset(self.seal, self.seal.bar --[[@as UFCastBar]])
	end
end

---Shows the root in combat, while a swing runs or has just landed, and in test mode. Combat is read from the unit, as
---the fade rule reads it. What colors a row is followed only while the root shows.
function Swing:UpdateShown()
	local shown = self.testing or self.active > 0 or FadeRule:InCombat()

	if shown ~= self.shown then
		self.shown = shown
		self.root:SetShown(shown)
		self:WatchRows(shown)
	end
end

---Follows a swing the player has begun. In test mode the rows keep their sample content.
---@param seconds number the swing's length
---@param kind Enum.PlayerSwingType
function Swing:OnSwing(_, seconds, kind)
	seconds, kind = AUI:Readable(seconds), AUI:Readable(kind)

	local row = kind and self.byKind[kind]

	if not row or not seconds or seconds <= 0 or self.testing then
		return
	end

	local idle = self.active == 0

	Start(row, seconds)

	if idle then
		self:UpdateShown()
	end

	if row ~= self.rows[1] then
		return
	end

	-- The swing before it may have taken the queued attack with it.
	if self.attacks then
		self:ReadQueue()
	end

	-- A hunter's melee swing holds Auto Shot back by a whole ranged swing, and the client reports no ranged swing for it.
	if self.class == "HUNTER" then
		BeginRanged(UnitAttackSpeed("player"))
	end
end

---Gives the main-hand row the fill of the next-swing attack that is queued, or its own. It runs with the action bar's
---state and with a main-hand swing.
function Swing:ReadQueue()
	local color = COLOR

	for name, own in pairs(self.attacks) do
		if AUI:Readable(C_Spell.IsCurrentSpell(name)) then
			color = own

			break
		end
	end

	Paint(color)
end

---Follows the player as they begin and end a move.
---@param event string
function Swing:OnMoving(event)
	local window = self.rows[3].window
	---@cast window -nil

	PaintWindow(window, event == "PLAYER_STARTED_MOVING")
end

---Begins the swings that run again when a weapon is moved into or out of its place, as Blizzard's swing timer does on
---the same event.
function Swing:OnWeaponChanged()
	if self.class == "HUNTER" then
		KeepRanged(UnitAttackSpeed("player"))
	end

	if self.active == 0 then
		return
	end

	RestartAll(UnitAttackSpeed("player"))
	self:UpdateShown()
end

---Has the Player Cast Bar's root followed, which the Player Frame gives when it has made that bar. Nothing is hooked
---while the feature is off.
---@param root Frame
function Swing:WatchCastBar(root)
	self.cast = root
	FollowCast()
end

---Shows each row half filled, or gives the rows back to the swings and the seal row to the client.
---@param on boolean
function Swing:SetTest(on)
	local seal = self.seal

	self.testing = on or nil

	for _, row in ipairs(self.rows) do
		End(row)

		if on then
			Test:FillBar(row.bar, TEST_SWING)
		end
	end

	if seal then
		-- A container that is not enabled shows no aura, so the row's own bar is the sample.
		seal.container:SetEnabled(not on)
		Test:FillBar(seal.bar, on and TEST_SWING or 0)
	end

	self:UpdateShown()
end
