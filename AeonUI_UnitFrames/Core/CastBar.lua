---@type AUI, UF
local AUI, UF = AeonUI, select(2, ...)

local L = AUI.L
local Fade = AUI.Fade
local Frames = UF.Frames
local HealthBar = UF.HealthBar
local Pixel = AUI.Pixel
local Test = UF.Test
local TwoInk = UF.TwoInk

-- A named cast bar's font sizes, how far its texts stay from the bar's ends and from each other, and the width kept free
-- for the time, in units. The time cannot be measured: 40 units hold `55.5`, the widest it is below a minute.
local NAME_SIZE = 22
local TIME_SIZE = 20
local SPACING = 6
local TIME_WIDTH = 40

-- What a named cast bar's name reads: the source, a middle dot and the spell.
local NAME_FORMAT = "%s \194\183 %s"

-- The stripes over the fill of a cast that cannot be interrupted, and how opaque their black is. On the Target's fill the
-- dark ink keeps a contrast of 4.7 to 1 on them.
local HATCH = [[Interface\AddOns\AeonUI_UnitFrames\Media\Textures\Hatch]]
local HATCH_ALPHA = 0.25

-- How long a cast that cannot be interrupted takes to appear, in seconds.
local FADE_IN = 0.2

-- A cast bar's width by default, in layout pixels.
local WIDTH = 369

-- A named cast bar's content in test mode: the cast out of 100 and its time.
local TEST_CAST = 50
local TEST_TIME = "1.5"

---A unit's cast bar, which oUF's Castbar element fills. It lies in a plain frame, its root, which combat lockdown does
---not reach. A root under `UIParent` is out of reach of the unit frame's alpha too.
---@class UFCastBar : StatusBar
---@field root Frame the frame that is placed, with the backing and the border; it shows while a cast runs
---@field border AUIBorder
---@field UpdatePips fun() in place of oUF's own
---@field PostCastStart fun(bar: UFCastBar, unit: string, spellID: number, notInterruptible: boolean?, name: string)
---oUF calls it when a cast starts and when an update finds one, before it shows the bar
---@field OnCast fun(bar: UFCastBar, unit: string, notInterruptible: boolean?, name: string)? a feature's own part of that,
---before the root shows; the last two may be secret
---@field OnEnd fun(bar: UFCastBar)? a feature's own part of the bar's hiding
---@field ForceUpdate fun(bar: UFCastBar) oUF's, set when the element is turned on

---A cast bar with a name, a time and the hatch. The spell's name, its times and whether it can be interrupted may be
---secret and go to the client unread.
---@class UFNamedCastBar : UFCastBar
---@field prefix string? what the name starts with: the bar's source; the name is the spell alone without one
---@field instant boolean? whether every cast appears at once
---@field name UFTwoInkText
---@field time UFTwoInkText written by the client, through the bindings
---@field bindings table[] the client's duration text bindings, one per copy of the time
---@field hatch Texture
---@field castID number? the cast on screen; nil while there is none and when the client gives none
---@field notInterruptible boolean whether that cast could not be interrupted as it appeared; may be secret
---@field PostCastUpdate fun(bar: UFNamedCastBar, unit: string, spellID: number, duration: LuaDurationObject)
---@field PostCastInterruptible fun(bar: UFNamedCastBar, unit: string, spellID: number, notInterruptible: boolean)

---A feature with a cast bar: its settings have the subgroup `castbar`, made by `CastBar:Settings`, and `CastBar:Attach`
---has given it the methods those settings name.
---@class UFCastBarFeature : UFFeature
---@field ToggleCastBar fun(self: UFCastBarFeature) brings the cast bar in line with its `enabled` setting now, or when
---combat ends
---@field PlaceCastBar fun(self: UFCastBarFeature) places the cast bar at once, also in combat
---@field ToggleCastBarNow fun(self: UFCastBarFeature) brings the cast bar in line with its `enabled` setting

---Creates cast bars, places them and turns them on and off.
---@class UFCastBarFactory
local CastBar = {}
UF.CastBar = CastBar

---Does nothing. oUF's own would create a frame for each stage of an empowered cast.
local function UpdatePips() end

---Creates the cast bar of a feature's frame in a root, which it hides, with the parts only this feature's bar has. The
---caller places the root and names the bar as the frame's `Castbar`.
---@param feature UFFeature
---@param frame UFUnitFrame the feature's
---@param root Frame a plain frame
---@param color number[]
---@return UFCastBar
function CastBar:Create(feature, frame, root, color)
	root:Hide()

	local backing = HealthBar:CreateBacking(root)
	local bar = HealthBar:CreateBar(root) --[[@as UFCastBar]]
	local border = AUI.Border:Create(root)

	bar:SetStatusBarColor(color[1], color[2], color[3])
	bar.root = root
	-- An art border cuts the corners of the backing and the fill. `HealthBar:Inset` draws the border, as the root is
	-- placed.
	border:Mask(backing)
	border:Mask(bar:GetStatusBarTexture(), true)
	bar.border = border
	bar.UpdatePips = UpdatePips

	if feature.BuildCastBar then
		feature:BuildCastBar(bar, color)
	end

	-- The bar and the unit frame may both hide, in either order, and the frame also without a cast.
	local function HideRoot()
		if not root:IsShown() then
			return
		end

		root:Hide()

		if bar.OnEnd then
			bar:OnEnd()
		end
	end

	-- oUF delivers no events to a hidden unit frame, so a bar shown beside one would miss the end of its cast. The frame
	-- updates the bar as it shows again.
	bar.PostCastStart = function(_, unit, _, notInterruptible, castName)
		local visible = frame:IsVisible()

		if visible and bar.OnCast then
			bar:OnCast(unit, notInterruptible, castName)
		end

		root:SetShown(visible)
	end
	bar:SetScript("OnHide", HideRoot)
	frame:HookScript("OnHide", HideRoot)

	return bar
end

---Brings a feature's cast bar in line with its `enabled` setting. The first time it is on, the bar is created. While the
---player's is off, Blizzard's own cast bars have their events back. A feature calls this through the combat queue: turning
---the player's on hides Blizzard's, which lays out frames that may be protected.
---@param feature UFFeature
---@param name string the global name of the bar's root frame
---@param color number[]
function CastBar:Toggle(feature, name, color)
	local frame = feature.frame

	-- A frame that is still to be made or turned on gets its cast bar then, and one whose build raised an error gets none.
	if not frame or not frame.Health or Frames.parked[frame] then
		return
	end

	local on = feature.db.castbar.enabled

	if on == (frame.Castbar ~= nil) then
		return
	end

	if not on then
		Frames:SetElement(frame, "Castbar", false)
		frame.Castbar = nil

		return
	end

	local bar = feature.castBar or self:Create(feature, frame, CreateFrame("Frame", name, UIParent), color)

	feature.castBar = bar
	self:Place(feature)
	-- Named last, and only while the bar is on, since oUF turns on the element of a widget it finds.
	frame.Castbar = bar
	Frames:SetElement(frame, "Castbar", true)
	-- A cast may be running.
	bar:ForceUpdate()
end

---Places a feature's cast bar from its settings, when there is one, and keeps its fill clear of the border.
---@param feature UFFeature
function CastBar:Place(feature)
	local bar, db = feature.castBar, feature.db.castbar

	if bar then
		AUI.Placement:Apply(bar.root, db.position, db.width, db.height)
		HealthBar:Inset(bar.root, bar)
	end
end

---Registers the mover of a feature's cast bar, which edit mode shows only while the bar is on. It names the feature's
---settings page and its Cast Bar tab. A feature calls it each time it is turned on.
---@param feature UFFeature
---@param settings table the cast bar's declared settings
---@param label string
function CastBar:Mover(feature, settings, label)
	feature.owner:Mover({
		GetFrame = function()
			local bar = feature.castBar

			return bar and feature.db.castbar.enabled and bar.root or nil
		end,
		label = label,
		position = settings.position,
		width = settings.width,
		height = settings.height,
		page = feature.id,
		tab = "castbar",
	})
end

---Returns the declarations of a cast bar's settings: Enable, Position, Width and Height, each a layout setting. A feature
---has them as the subgroup `castbar` of its own.
---@param bottom number the default place: how far over the screen's bottom edge the bar's own is, on the screen's
---center line, in layout pixels
---@param height number the default height, in layout pixels
---@return table
function CastBar:Settings(bottom, height)
	return {
		enabled = { kind = "boolean", default = true, label = ENABLE, layout = true, apply = "ToggleCastBar" },
		position = {
			kind = "position",
			default = { "BOTTOM", "BOTTOM", 0, bottom },
			label = L["Position"],
			layout = true,
			apply = "PlaceCastBar",
		},
		width = {
			kind = "number",
			default = WIDTH,
			min = 100,
			max = 800,
			step = 1,
			label = L["Width"],
			layout = true,
			apply = "PlaceCastBar",
		},
		height = {
			kind = "number",
			default = height,
			min = 10,
			max = 200,
			step = 1,
			label = L["Height"],
			layout = true,
			apply = "PlaceCastBar",
		},
	}
end

---Returns the Cast Bar tab of a feature's settings page.
---@param settings table the cast bar's declared settings
---@return AUIPageTab
function CastBar:Tab(settings)
	return {
		id = "castbar",
		label = HUD_EDIT_MODE_CAST_BAR_LABEL,
		gate = settings.enabled,
		rows = { settings.enabled, settings.position, settings.width, settings.height },
	}
end

---@param feature UFCastBarFeature
local function ToggleCastBar(feature)
	feature.owner:AfterCombat(feature.ToggleCastBarNow)
end

---@param feature UFCastBarFeature
local function PlaceCastBar(feature)
	CastBar:Place(feature)
end

---Gives a feature the three methods its cast bar's settings and its own `Apply` and `SetOn` call.
---@param feature UFFeature
---@param name string the global name of the bar's root frame
---@param color number[] the bar's fill
function CastBar:Attach(feature, name, color)
	---@cast feature UFCastBarFeature
	feature.ToggleCastBar, feature.PlaceCastBar = ToggleCastBar, PlaceCastBar

	function feature:ToggleCastBarNow()
		CastBar:Toggle(self, name, color)
	end
end

-- The time in seconds: with one decimal below a minute, and whole above it.
local timeFormatter = C_StringUtil.CreateSecondsFormatter()
timeFormatter:SetDefaultAbbreviation(Enum.SecondsFormatterAbbreviation.OneLetter)
timeFormatter:SetStripIntervalWhitespace(Enum.SecondsFormatterIntervalWhitespace.Strip)
timeFormatter:SetMinInterval(Enum.SecondsFormatterInterval.Seconds)
timeFormatter:SetMaxInterval(Enum.SecondsFormatterInterval.Seconds)
timeFormatter:SetMillisecondsThreshold(60)

---Returns the ID of the cast a unit has and its duration object. Both may be nil. Only values that are never secret are
---tested.
---@param unit string
---@return number? castID
---@return LuaDurationObject? duration
local function ReadCast(unit)
	local _, _, _, _, _, isTradeSkill, _, _, _, castID = UnitCastingInfo(unit)

	if isTradeSkill ~= nil then
		return castID, (UnitCastingDuration(unit))
	end

	local _, _, _, _, _, _, _, _, isEmpowered, _, channelID = UnitChannelInfo(unit)

	if isEmpowered then
		return channelID, (UnitEmpoweredChannelDuration(unit))
	end

	return channelID, (UnitChannelDuration(unit))
end

---Has the client write what is left of a duration into both copies of the time, or ends that and empties them.
---@param bar UFNamedCastBar
---@param duration LuaDurationObject?
local function SetCastTime(bar, duration)
	for _, binding in ipairs(bar.bindings) do
		if duration then
			binding:SetDuration(duration)
			binding:SetEnabled(true)
			-- Not left to the client's next tick, which would draw the last cast's time until then.
			binding:UpdateFontString()
		else
			binding:SetEnabled(false)
		end
	end

	if not duration then
		bar.time:SetText("")
	end
end

---Writes a named cast bar's name, which may be secret and goes to the client unread.
---@param bar UFNamedCastBar
---@param name string the spell's
local function WriteName(bar, name)
	if bar.prefix then
		bar.name:SetFormattedText(NAME_FORMAT, bar.prefix, name)
	else
		bar.name:SetText(name)
	end
end

---Writes a cast's name, time and hatch. A cast that can be interrupted is there at once, and any other fades in unless
---the bar is an instant one. The bar is updated again with every update of the frame, and a cast that is on screen does
---not fade in again.
---@param bar UFNamedCastBar
---@param unit string
---@param notInterruptible boolean?
---@param name string
local function StartCast(bar, unit, notInterruptible, name)
	local castID, duration = ReadCast(unit)

	-- The client may give nil. A secret cannot be compared.
	if not issecretvalue(notInterruptible) and notInterruptible == nil then
		notInterruptible = false
	end
	---@cast notInterruptible -nil

	WriteName(bar, name)
	SetCastTime(bar, duration)
	bar.hatch:SetAlphaFromBoolean(notInterruptible, HATCH_ALPHA, 0)

	if bar.instant or castID and castID == bar.castID then
		return
	end

	bar.castID, bar.notInterruptible = castID, notInterruptible
	Fade:Set(bar.root, 0)
	Fade:To(bar.root, 1, FADE_IN)
end

---Ends a cast's time and its fade. Its name and hatch are hidden with the bar, and the next cast writes its own first.
---@param bar UFNamedCastBar
local function EndCast(bar)
	bar.castID = nil
	SetCastTime(bar, nil)
	Fade:Drop(bar.root)
end

---Follows a cast that was delayed or whose times changed.
---@param bar UFNamedCastBar
---@param duration LuaDurationObject
local function UpdateCast(bar, _, _, duration)
	SetCastTime(bar, duration)
end

---Follows a cast that can or cannot be interrupted from now on. The value is oUF's own and can be read. A cast that can be
---interrupted is whole at once, and one that no longer can be keeps the alpha it has.
---@param bar UFNamedCastBar
---@param notInterruptible boolean
local function ChangeInterruptible(bar, _, _, notInterruptible)
	bar.hatch:SetAlphaFromBoolean(notInterruptible, HATCH_ALPHA, 0)

	if not notInterruptible then
		Fade:Set(bar.root, 1)
	end
end

---Makes a cast bar a named one: adds its texts and hatch. They share two clip frames: the hatch covers the whole bar and
---is cut at the end of the fill, so its stripes stand still while the bar fills. A feature calls it from `BuildCastBar`.
---@param bar UFCastBar
---@param prefix string? what the name starts with; the name is the spell alone without one
---@param color number[] the bar's fill
---@param size number? the name's font size, in units; 22 without one
---@param instant boolean? whether every cast appears at once, also one that cannot be interrupted
function CastBar:BuildNamed(bar, prefix, color, size, instant)
	---@cast bar UFNamedCastBar
	local root = bar.root
	local clips = TwoInk:CreateClips(bar)
	local hatch = Pixel:Texture(clips.fill, "BACKGROUND")

	hatch:SetAllPoints(bar)
	hatch:SetHorizTile(true)
	hatch:SetVertTile(true)
	hatch:SetTexture(HATCH, "REPEAT", "REPEAT")
	hatch:SetVertexColor(0, 0, 0)
	bar.border:Mask(hatch, true)

	local name = TwoInk:Create(bar, size or NAME_SIZE, "LEFT", SPACING, clips)
	local time = TwoInk:Create(bar, TIME_SIZE, "RIGHT", -SPACING, clips)

	name:EndAt(bar, -(SPACING + TIME_WIDTH + SPACING), "LEFT")
	name:SetFillColor(color[1], color[2], color[3])
	time:SetFillColor(color[1], color[2], color[3])

	bar.prefix, bar.hatch, bar.name, bar.time, bar.bindings = prefix, hatch, name, time, {}
	bar.notInterruptible, bar.instant = false, instant

	for index, copy in ipairs({ time.onFill, time.onEmpty }) do
		local binding = C_DurationUtil.CreateDurationTextBinding()

		binding:SetFormatter(timeFormatter)
		binding:SetFontString(copy)
		binding:SetEnabled(false)
		bar.bindings[index] = binding
	end

	if not instant then
		-- A cast that can be interrupted has full alpha whatever the value.
		Fade:Sink(root, function(_, value)
			root:SetAlphaFromBoolean(bar.notInterruptible, value, 1)
		end)
	end

	bar.OnCast, bar.OnEnd = StartCast, EndCast
	bar.PostCastUpdate, bar.PostCastInterruptible = UpdateCast, ChangeInterruptible
end

---Writes a named cast bar's test content and shows it: half a cast of the client's word for a spell, with a time, whole
---and without the hatch.
---@param bar UFNamedCastBar
function CastBar:FillNamed(bar)
	Test:FillBar(bar, TEST_CAST)
	WriteName(bar, STAT_CATEGORY_SPELL)
	bar.time:SetText(TEST_TIME)
	bar.hatch:SetAlpha(0)
	-- The last cast's may be secret, and decides the root's alpha.
	bar.notInterruptible = false
	Fade:Drop(bar.root)
	bar.root:Show()
end
