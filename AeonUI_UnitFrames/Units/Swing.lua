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

-- A hunter's Auto Shot is a cast over the end of the ranged swing, which moving holds up: the cast's length in seconds,
-- and the color of its part of the ranged row while the player stands, #4DD959, and moves, #F23333.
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

---One row of the Swing Timer: a bordered frame whose bar the client fills over the length of a swing.
---@class UFSwingRow : Frame
---@field bar StatusBar the fill; its `border` is the row's
---@field duration LuaDurationObject the running swing's, which the bar follows
---@field seconds number? the length of the row's last swing
---@field ends number? when the running swing lands, as `GetTime` counts; nil while the row is empty
---@field due number? when the row's timer is to act, as `GetTime` counts; nil while none is set
---@field OnTimer fun() what the row's timer calls
---@field window StatusBar? on a hunter's ranged row: the part of the swing that is Auto Shot's cast, shown while a
---swing runs

---The Swing Timer, on Forever: a row each for the main hand, the off hand and the ranged weapon, in fixed places under
---one root. A row fills over its weapon's swing and is empty between swings and without a weapon. The root shows in
---combat and while a swing runs.
---@class UFSwing : AUIFeature
---@field root Frame! created the first time the feature is on
---@field rows UFSwingRow[] from the top down
---@field byKind table<number, UFSwingRow> the rows by swing type
---@field active integer how many rows have a swing that runs or has just landed
---@field testing boolean? whether the rows show sample content
---@field shown boolean? whether the root shows
---@field class string? the player's class, once it could be read
---@field attacks table<string, number[]>? the class's next-swing attacks by name, each with the fill it gives; nil for a
---class without one
---@field color number[] the main-hand row's fill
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

---Colors the Auto Shot window by whether the player moves.
---@param window StatusBar
---@param moving boolean
local function PaintWindow(window, moving)
	local color = moving and MOVING_COLOR or STANDING_COLOR

	window:SetStatusBarColor(color[1], color[2], color[3], color[4])
end

---Creates the Auto Shot window over a row's bar, hidden: a bar of its own that fills from the end the swing lands on.
---@param row UFSwingRow
---@return StatusBar
local function CreateWindow(row)
	local window = HealthBar:CreateBar(row.bar)

	window:Hide()
	window:SetAllPoints(row.bar)
	window:SetReverseFill(true)

	return window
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
		local row = CreateFrame("Frame", nil, root) --[[@as UFSwingRow]]
		local bar = HealthBar:CreateBar(row)

		HealthBar:CreateBacking(row)
		bar--[[@as UFCastBar]].border = AUI.Border:Create(row)
		bar:SetStatusBarColor(COLOR[1], COLOR[2], COLOR[3])
		row.bar, row.duration = bar, C_DurationUtil.CreateDuration()
		row.OnTimer = function()
			EndSwing(row)
		end
		self.rows[index], self.byKind[spec.kind] = row, row
	end
end

---Learns what the player's class adds to the rows: for one with next-swing attacks, the main-hand row follows the
---queued attack, and a hunter's ranged row shows Auto Shot's cast. A class that cannot be read is asked for again the
---next time the feature is turned on.
function Swing:WatchClass()
	if not self.class then
		local _, class = UnitClass("player")

		class = AUI:Readable(class)

		if not class then
			return
		end

		self.class = class
		self.attacks = LearnNames(NEXT_SWING[class])

		if class == "HUNTER" then
			self.rows[3].window = CreateWindow(self.rows[3])
		end
	end
end

---Follows what colors a row while the rows show, and nothing of it while they are hidden: the action bar's state, for a
---class with next-swing attacks, and a hunter's moves.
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

	-- The swing before it may have taken the queued attack with it.
	if self.attacks and row == self.rows[1] then
		self:ReadQueue()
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

---Shows each row half filled, or gives the rows back to the swings.
---@param on boolean
function Swing:SetTest(on)
	self.testing = on or nil

	for _, row in ipairs(self.rows) do
		End(row)

		if on then
			Test:FillBar(row.bar, TEST_SWING)
		end
	end

	self:UpdateShown()
end
