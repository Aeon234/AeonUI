local AUI, UF = AeonUI, select(2, ...)

---A frame's health bar, which oUF's Health element fills.
---@class UFHealthBar : StatusBar
---@field border AUIBorder the border around it, on the unit frame itself
---@field colorReaction boolean has oUF register `UNIT_FACTION`
---@field UpdateColor fun(frame: UFUnitFrame, event: string)

---Creates health bars.
---@class UFHealthBarFactory
local HealthBar = {}
UF.HealthBar = HealthBar

-- The backing's gray, #111111.
local BACKING = 17 / 255

-- A texture is needed before the fill can be turned into a flat color.
local FILL = [[Interface\TargetingFrame\UI-StatusBar]]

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
		local _, class = UnitClass(unit)

		-- A secret class cannot be a table key. The client's function takes it.
		if issecretvalue(class) then
			return C_ClassColor.GetClassColor(class)
		end

		return colors.class[class]
	end

	local reaction = UnitReaction(unit, "player")

	return reaction and colors.reaction[reaction]
end

---Colors the bar. oUF calls it with every update of the element, and health alone changes no color.
---@param frame UFUnitFrame
---@param event string
local function UpdateColor(frame, event)
	if event == "UNIT_HEALTH" or event == "UNIT_MAXHEALTH" then
		return
	end

	local color = UnitColor(frame.__unit, frame.colors)

	if color then
		frame.Health:SetStatusBarColor(color:GetRGB())
	end
end

---Creates a frame's health bar with its backing and border, and hands it to oUF as the Health element.
---@param frame UFUnitFrame
function HealthBar:Create(frame)
	local backing = AUI.Pixel:Texture(frame, "BACKGROUND")

	backing:SetAllPoints(frame)
	backing:SetColorTexture(BACKING, BACKING, BACKING)

	local bar = CreateFrame("StatusBar", nil, frame) --[[@as UFHealthBar]]

	bar:SetStatusBarTexture(FILL)
	bar:GetStatusBarTexture():SetColorTexture(1, 1, 1)
	bar.border = AUI.Border:Create(frame)
	bar.border:Apply()
	bar.colorReaction = true
	bar.UpdateColor = UpdateColor
	frame.Health = bar
	self:Inset(frame)
end

---Keeps the bar clear of the border. Needed after the border was laid out again.
---@param frame UFUnitFrame
function HealthBar:Inset(frame)
	local bar = frame.Health
	local left, right, top, bottom = bar.border:Insets()

	bar:SetPoint("TOPLEFT", frame, "TOPLEFT", left, -top)
	bar:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -right, bottom)
end
