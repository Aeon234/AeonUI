local AUI, UF = AeonUI, select(2, ...)

local Frames = UF.Frames
local HealthBar = UF.HealthBar

---A unit's cast bar, which oUF's Castbar element fills. It lies in a plain frame under `UIParent`, so neither combat
---lockdown nor the unit frame's alpha reaches it.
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

---Creates cast bars, places them and turns them on and off.
---@class UFCastBarFactory
local CastBar = {}
UF.CastBar = CastBar

---Does nothing. oUF's own would create a frame for each stage of an empowered cast.
local function UpdatePips() end

---Creates the cast bar of a feature's frame, hidden, with the parts only this feature's bar has.
---@param feature UFFeature
---@param frame UFUnitFrame the feature's
---@param name string the global name of the bar's root frame
---@param color number[]
---@return UFCastBar
local function Create(feature, frame, name, color)
	local root = CreateFrame("Frame", name, UIParent)

	root:Hide()
	HealthBar:CreateBacking(root)

	local bar = HealthBar:CreateBar(root) --[[@as UFCastBar]]

	bar:SetStatusBarColor(color[1], color[2], color[3])
	bar.root = root
	bar.border = AUI.Border:Create(root)
	bar.border:Apply()
	bar.UpdatePips = UpdatePips

	if feature.BuildCastBar then
		feature:BuildCastBar(bar)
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

	local bar = feature.castBar or Create(feature, frame, name, color)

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
