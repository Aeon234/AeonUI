---@class UF
---@field oUF table the embedded oUF, which writes itself here
---@field Look UFLook
---@field Frames UFFrames
---@field FadeRule UFFadeRule
---@field BarText UFBarText
---@field HealthBar UFHealthBarFactory
---@field CastBar UFCastBarFactory
---@field Absorbs UFAbsorbs
---@field Auras UFAuras
---@field Test UFTest
---@field Player UFPlayer
---@field Target UFTarget
---@field TargetTarget UFTargetTarget
---@field Focus UFFocus
---@field Pet UFPet
---@field Boss UFBoss
---@field Buffs UFAuraBar
---@field Debuffs UFAuraBar
---@field Swing UFSwing? the Swing Timer; nil where its file does not load, which is on Retail
---@field Ammo UFAmmo? the ammo text; nil on Retail
---@field Happiness UFHappiness? the pet's mood icon; nil on Retail
---@field WriteName fun(self: UF, text: FontString, unit: string)
local AUI, UF = AeonUI, select(2, ...)

---A unit frame: the secure button oUF spawns, with the fields and methods of oUF's that AeonUI uses.
---@class UFUnitFrame : Button
---@field __unit string the unit the frame shows, which is the vehicle while its unit drives one
---@field __realUnit string? the frame's own unit while it shows that unit's vehicle
---@field colors table oUF's colors
---@field Health UFHealthBar!
---@field Power UFPowerBar? the Target Frame's
---@field Castbar UFCastBar? the cast bar, while its setting is on
---@field events table<string, function>? the unit events its feature has on it beside oUF's, registered while it is on
---@field PreUpdate fun(self: UFUnitFrame, event: string)? oUF calls it before an update of every element
---@field PostUpdate fun(self: UFUnitFrame, event: string)? oUF calls it after an update of every element
---@field Enable fun(self: UFUnitFrame) registers the unit watch, which shows the frame while its unit exists
---@field Disable fun(self: UFUnitFrame) unregisters the unit watch and hides the frame
---@field IsEnabled fun(self: UFUnitFrame): boolean whether the unit watch is registered
---@field RegisterEvent fun(self: UFUnitFrame, event: string, handler: function, unitless: boolean?)
---@field UnregisterEvent fun(self: UFUnitFrame, event: string, handler: function)
---@field EnableElement fun(self: UFUnitFrame, name: string, unit: string?)
---@field DisableElement fun(self: UFUnitFrame, name: string, unit: string?)
---@field IsElementEnabled fun(self: UFUnitFrame, name: string): boolean?
---@field UpdateAllElements fun(self: UFUnitFrame, event: string)

---Writes a unit's name, which may be secret and goes to the client unread. The second value is a surname on Forever
---and a realm on Retail, where it is left out.
---@param text FontString
---@param unit string
function UF:WriteName(text, unit)
	local name, surname = UnitName(unit)

	-- A secret surname counts as one.
	if AUI.isForever and type(surname) == "string" and (issecretvalue(surname) or surname ~= "") then
		text:SetFormattedText("%s %s", name, surname)
	else
		text:SetText(name)
	end
end
