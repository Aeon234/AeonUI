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

---The Swing Timer, on Forever: a row each for the main hand, the off hand and the ranged weapon, in fixed places under
---one root. A row fills over its weapon's swing and is empty between swings and without a weapon. The root shows in
---combat and while a swing runs.
---@class UFSwing : AUIFeature
---@field root Frame! created the first time the feature is on
---@field rows UFSwingRow[] from the top down
---@field byKind table<number, UFSwingRow> the rows by swing type
---@field active integer how many rows have a swing that runs or has just landed
---@field testing boolean? whether the rows show sample content
---@field cast Frame? the Player Cast Bar's root, once that bar is made
---@field watching boolean? whether that root has the hooks
local Swing = AUI.Features:New("swing", settings) --[[@as UFSwing]]
UF.Swing = Swing
Swing.rows, Swing.byKind, Swing.active = {}, {}, 0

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
	local duration = row.duration

	if not row.ends then
		Swing.active = Swing.active + 1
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
	self:UpdateShown()
end

function Swing:Disable()
	for _, row in ipairs(self.rows) do
		End(row)
	end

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
---the fade rule reads it.
function Swing:UpdateShown()
	self.root:SetShown(self.testing or self.active > 0 or FadeRule:InCombat())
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
