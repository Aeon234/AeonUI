local AUI, UF = AeonUI, select(2, ...)

local BarText = UF.BarText

---A frame's health bar, which oUF's Health element fills.
---@class UFHealthBar : StatusBar
---@field border AUIBorder the border around it, on the unit frame itself
---@field text FontString the health text, or the one the frame has in its place
---@field name FontString? a second text on the bar
---@field edge Frame? holds the low-health edge; its alpha is secret and is never read back
---@field overlay Frame? what `Overlay` made
---@field HealingAll StatusBar? oUF's name for the incoming heals' bar, while that part is on
---@field incomingHealClampMode Enum.UnitIncomingHealClampMode? what oUF has the client hold incoming heals inside
---@field incomingHealOverflow number? how far past the bar's end oUF lets incoming heals reach, as a share of the bar
---@field DamageAbsorb StatusBar? oUF's name for the damage absorb's bar, while that part is on
---@field OverDamageAbsorbIndicator Frame? oUF's name for what it shows while the absorb is more than the bar has room for
---@field overAbsorb StatusBar? the bar inside that indicator, which `PostUpdate` fills
---@field HealAbsorb StatusBar? oUF's name for the heal absorb's bar, while that part is on
---@field healAbsorbClampMode Enum.UnitHealAbsorbClampMode? what oUF has the client hold a heal absorb inside
---@field healAbsorbMode Enum.UnitHealAbsorbMode? whether oUF has the client take incoming heals off a heal absorb
---@field damageAbsorbClampMode Enum.UnitDamageAbsorbClampMode? what oUF has the client hold a damage absorb inside
---@field ForceUpdate fun(bar: UFHealthBar) oUF's, set when the element is turned on
---@field colorReaction boolean has oUF register `UNIT_FACTION`
---@field UpdateColor fun(frame: UFUnitFrame, event: string)
---@field PreUpdate fun(bar: UFHealthBar, unit: string)? oUF calls it before each update; the frame's feature may set it
---@field Write fun(bar: UFHealthBar, unit: string)? writes the health text; nil for a bar without one
---@field PostUpdate fun(bar: UFHealthBar, unit: string, health: number, max: number) oUF calls it after each update

-- A flat fill.
local FLAT = [[Interface\Buttons\WHITE8X8]]

---Creates health bars, and every other bar with their fill.
---@class UFHealthBarFactory
---@field bars StatusBar[] every bar `CreateBar` has made
---@field texture string|number the file or the atlas of every bar's fill; the flat one until `SetTexture` gives another
local HealthBar = { bars = {}, texture = FLAT }
UF.HealthBar = HealthBar

-- The backing's gray, #111111.
local BACKING = 17 / 255

-- The health text's font size, in units.
local TEXT_SIZE = 24

-- The low-health edge's alpha by the share of health left: whole up to 35%, gone from 40%. The points at 0 and 1 cover
-- every share, so nothing rests on what the client gives outside a curve's points.
local EDGE_CURVE = C_CurveUtil.CreateCurve()
EDGE_CURVE:SetType(Enum.LuaCurveType.Linear)
EDGE_CURVE:AddPoint(0, 1)
EDGE_CURVE:AddPoint(0.35, 1)
EDGE_CURVE:AddPoint(0.4, 0)
EDGE_CURVE:AddPoint(1, 0)

local EDGE_COLOR = { 1, 1, 1 }

---Returns the color of a unit's class. The caller has found the unit to be a player or a follower.
---@param unit string
---@param colors table oUF's colors
---@return ColorMixin? color nil when the client gives none
function HealthBar:ClassColor(unit, colors)
	local _, class = UnitClass(unit)

	-- A secret class cannot be a table key. The client's function takes it.
	if issecretvalue(class) then
		return C_ClassColor.GetClassColor(class)
	end

	return colors.class[class]
end

---Returns the color of a unit's health bar.
---@param unit string
---@param colors table oUF's colors
---@return ColorMixin? color nil for a unit with no reaction to the player
local function UnitColor(unit, colors)
	if not UnitIsConnected(unit) then
		return colors.disconnected
	elseif not UnitPlayerControlled(unit) and UnitIsTapDenied(unit) then
		return colors.tapped
	elseif UnitIsPlayer(unit) or UnitInPartyIsAI(unit) then
		return HealthBar:ClassColor(unit, colors)
	end

	local reaction = UnitReaction(unit, "player")

	return reaction and colors.reaction[reaction]
end

-- The element's events that change no color.
local COLORLESS = {
	UNIT_HEALTH = true,
	UNIT_MAXHEALTH = true,
	UNIT_ABSORB_AMOUNT_CHANGED = true,
	UNIT_HEAL_ABSORB_AMOUNT_CHANGED = true,
	UNIT_HEAL_PREDICTION = true,
}

---Colors the bar by its unit. oUF calls it with every update of the element, and health and absorbs change no color.
---@param frame UFUnitFrame
---@param event string
local function UpdateColor(frame, event)
	if COLORLESS[event] then
		return
	end

	local color = UnitColor(frame.__unit, frame.colors)

	if color then
		HealthBar:SetColor(frame.Health, color:GetRGB())
	end
end

---Writes the unit's health and how many percent of its maximum that is, and sets the low-health edge's alpha. All are
---secret and go to the client unread. It is the `Write` of a bar with this text.
---@param bar UFHealthBar
---@param unit string
function HealthBar.WriteHealth(bar, unit)
	bar.text:SetFormattedText(
		"%s | %.0f%%",
		AbbreviateNumbers(UnitHealth(unit)),
		UnitHealthPercent(unit, true, CurveConstants.ScaleTo100) --[[@as number]]
	)

	local edge = bar.edge

	if edge then
		edge:SetAlpha(UnitHealthPercent(unit, true, EDGE_CURVE) --[[@as number]])
	end
end

---Writes what oUF's update leaves: the frame's health text, and all of the unit's absorbs on the bar that shows the part
---the health bar has no room for. The amounts are secret and go to the client unread.
---@param bar UFHealthBar
---@param unit string
---@param _ number
---@param max number the unit's maximum health
local function PostUpdate(bar, unit, _, max)
	local over = bar.overAbsorb

	if bar.Write then
		bar:Write(unit)
	end

	if over then
		over:SetMinMaxValues(0, max)
		over:SetValue(UnitGetTotalAbsorbs(unit))
	end
end

---Creates the low-health edge: a white border on a frame of its own that covers the bar, so it lies just inside the
---unit frame's border, whose art style cuts its corners.
---@param bar UFHealthBar
---@return Frame
local function CreateEdge(bar)
	local edge = CreateFrame("Frame", nil, bar)
	local border = AUI.Border:Create(edge)

	edge:SetAllPoints(bar)
	edge:SetFrameLevel(bar:GetFrameLevel() + BarText.level)
	border:Apply("LINE_2", EDGE_COLOR)

	-- The style made the lines.
	for _, line in ipairs(border.lines --[[@as Texture[] ]]) do
		bar.border:Mask(line, true)
	end

	return edge
end

---Creates a bar's backing, opaque and dark, which fills its frame.
---@param frame Frame
---@return Texture
function HealthBar:CreateBacking(frame)
	local backing = AUI.Pixel:Texture(frame, "BACKGROUND")

	backing:SetAllPoints(frame)
	backing:SetColorTexture(BACKING, BACKING, BACKING)

	return backing
end

---Creates a status bar with the fill every bar has. The flat fill is white until it is colored.
---@param parent Frame
---@return StatusBar
function HealthBar:CreateBar(parent)
	local bar = CreateFrame("StatusBar", nil, parent)

	bar:SetStatusBarTexture(self.texture)
	self.bars[#self.bars + 1] = bar

	return bar
end

---Gives every bar another fill, now and for the bars made later. It goes through the bar, which crops a file and an
---atlas to its value alike; the bar keeps its texture object, with its color and its masks.
---@param file (string|number)? a file or an atlas; the flat fill when nil
function HealthBar:SetTexture(file)
	file = file or FLAT

	if file == self.texture then
		return
	end

	self.texture = file

	for _, bar in ipairs(self.bars) do
		bar:SetStatusBarTexture(file)
	end
end

---Returns the frame that holds what a unit frame draws on its health bar besides the bar's texts: over the bar's parts,
---under the texts, and not clipped to the bar. Made on the first request.
---@param bar UFHealthBar
---@return Frame
function HealthBar:Overlay(bar)
	local overlay = bar.overlay

	if not overlay then
		overlay = CreateFrame("Frame", nil, bar)
		overlay:SetAllPoints(bar)
		overlay:SetFrameLevel(bar:GetFrameLevel() + BarText.level - 1)
		bar.overlay = overlay
	end

	return overlay
end

---Creates a frame's health bar with its backing, border and health text; an art border cuts the corners of the backing
---and the fill. The caller sets it as the frame's `Health` after everything that can fail, since oUF registers events
---for a widget it finds, also on a frame whose build raised an error. Without a point the bar has no health text.
---@param frame UFUnitFrame
---@param point FramePoint? the point of the bar the text's own same point is held at
---@param x number? how far right of it the text is, in units
---@param lowHealth boolean? whether the bar has the low-health edge
---@return UFHealthBar
function HealthBar:Create(frame, point, x, lowHealth)
	local backing = self:CreateBacking(frame)
	local bar = self:CreateBar(frame) --[[@as UFHealthBar]]
	local border = AUI.Border:Create(frame)

	-- `Inset` draws the border, with the frame's first placing.
	border:Mask(backing)
	border:Mask(bar:GetStatusBarTexture(), true)
	bar.border = border
	bar.colorReaction = true
	bar.UpdateColor = UpdateColor
	bar.PostUpdate = PostUpdate
	-- The texts lie over what the bar's parts draw.
	BarText:Holder(bar):SetFrameLevel(bar:GetFrameLevel() + BarText.level)

	if point then
		---@cast x -nil
		bar.text = BarText:Create(bar, TEXT_SIZE, point, x)
		bar.Write = HealthBar.WriteHealth
	end

	if lowHealth then
		bar.edge = CreateEdge(bar)
	end

	self:Inset(frame, bar)

	return bar
end

---Takes the last unit's color off a frame's health bar before an update of every element, since a unit with no reaction
---to the player gives it no color. A frame whose unit changes has it as its `PreUpdate`.
---@param frame UFUnitFrame
function HealthBar.ClearColor(frame)
	HealthBar:SetColor(frame.Health, 1, 1, 1)
end

---Colors a bar's fill. The color may be secret.
---@param bar UFHealthBar
---@param r number
---@param g number
---@param b number
function HealthBar:SetColor(bar, r, g, b)
	bar:SetStatusBarColor(r, g, b)
end

---Draws the bar's border, which follows the default, and keeps the bar clear of it. Needed after the frame was sized,
---after its border setting was written and after the border was laid out again.
---@param frame Frame the bordered frame
---@param bar UFHealthBar|UFCastBar
---@param style string? the frame's own border setting; the default's style without one
function HealthBar:Inset(frame, bar, style)
	local border = bar.border

	border:Follow(style)

	local left, right, top, bottom = border:Insets()

	bar:SetPoint("TOPLEFT", frame, "TOPLEFT", left, -top)
	bar:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -right, bottom)
end
