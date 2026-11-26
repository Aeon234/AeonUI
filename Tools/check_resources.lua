-- Checks AeonUI_FrameKit/Frames/PowerColor.lua, ClassPower.lua and the resource frames' owner in AeonUI_PlayerBars outside the
-- game: power colors and their palette, segment arithmetic and colors, heights with extra mana, each switch's elements,
-- attaching to the power bar, frames spawned only when turned on and past combat, and Blizzard's frame left alone.
-- Run from any directory with Lua 5.1: lua Tools/check_resources.lua
-- Frames are the shared client's widgets with oUF's frame methods added; oUF's elements and drawing are not exercised here.

local root = (arg and arg[0] or ""):match("^(.-)[^/\\]*$") .. "../"
local client = assert(loadfile(root .. "Tools/stub_client.lua"))({ project = "retail" })
local Equal = client.Equal

-- Environment ---------------------------------------------------------------------------------------------

UNKNOWN = "Unknown"
SlashCmdList = {}
C_AddOns = {
	GetAddOnMetadata = function() end,
}
Enum = { StatusBarInterpolation = { Immediate = 0, ExponentialEaseOut = 1 }, PowerType = { Essence = 19 } }
C_SpecializationInfo = {
	GetSpecialization = function()
		return 2
	end,
}

function UnitClass()
	return "Mage", "MAGE"
end

function UnitIsPlayer()
	return true
end

function UnitInPartyIsAI()
	return false
end

function GetCVar()
	return "0"
end

local AUI = {}

assert(loadfile(root .. "AeonUI/Core/Core.lua"))("AeonUI", AUI)
AUI.L = setmetatable({}, { __index = function(_, key)
	return key
end })
AUI.Pixel = function()
	return 0.5
end
AUI.Border = {
	ART_COLOR = { r = 0.5, g = 0.4, b = 0.3 },
	Create = function()
		return Mixin(CreateFrame("Frame"), { Layout = function() end })
	end,
	CellDividerWidth = function()
		return nil
	end,
	StyleCellDivider = function()
		return false
	end,
}
AUI.Media = {
	FLAT = "flat",
	SetBarTexture = function() end,
	Font = function(_, name)
		return name
	end,
	FontFlags = function(_, outline)
		return outline
	end,
}
AUI.Tags = { Register = function() end }
AUI.UnitFrame = {
	specs = {},
	BORDER_LEVEL = 6,
	Style = function() end,
	CreateBar = function(_, frame)
		return CreateFrame("StatusBar", nil, frame), frame:CreateTexture(), AUI.Border:Create()
	end,
	StyleBar = function() end,
	AnchorBackground = function() end,
}
AUI.Text = {
	Create = function() end,
	Apply = function() end,
}
AUI.HealthColor = { Paint = function() end }
AUI.Fading = { Start = function() end, Add = function() end }
AUI.RangeFade = { Start = function() end }
AUI.Events = { Register = function() end }
AUI.Indicators = {
	Register = function() end,
	SetElement = function(_, frame, element, on)
		frame.elements = frame.elements or {}
		frame.elements[element] = on

		-- oUF gives an element ForceUpdate as it enables it.
		if on and frame[element] then
			frame[element].ForceUpdate = frame[element].ForceUpdate or function() end
		end
	end,
}

local handlers = {}

AUI.Callbacks = {
	Register = function(_, channel, _, handler)
		handlers[channel] = handler
	end,
}

function LibStub()
	return {
		RegisterCallback = function() end,
		ReduceMotion = function()
			return false
		end,
	}
end

local spawned, disabledBlizzard = {}, 0

-- The methods oUF gives a frame it spawns. These record what a check reads.
local UNIT_FRAME = {
	Enable = function(self)
		self.enabled = true
	end,
	Disable = function(self)
		self.enabled = false
	end,
	UpdateAllElements = function(self)
		self.updated = true
	end,
	RegisterEvent = function(self, event)
		self.registered = self.registered or {}
		self.registered[event] = true
	end,
	IsElementEnabled = function(self, element)
		return self.elements ~= nil and self.elements[element] == true
	end,
}

AUI.oUF = {
	colors = {
		power = {
			MANA = { r = 0, g = 0, b = 1 },
			RAGE = {
				r = 1, g = 0, b = 0,
				SetRGB = function(self, r, g, b)
					self.r, self.g, self.b = r, g, b
				end,
			},
		},
		class = { MAGE = { r = 0.2, g = 0.7, b = 0.9 } },
	},
	RegisterStyle = function(self, name, style)
		self.styles = self.styles or {}
		self.styles[name] = style
	end,
	SetActiveStyle = function(self, name)
		self.active = name
	end,
	DisableBlizzard = function()
		disabledBlizzard = disabledBlizzard + 1
	end,
	Spawn = function(self, unit, name)
		local frame = Mixin(CreateFrame("Button", name, UIParent), UNIT_FRAME)

		self:DisableBlizzard(unit)
		frame.name = name
		spawned[#spawned + 1] = name
		self.styles[self.active](frame, unit)

		return frame
	end,
}

assert(loadfile(root .. "AeonUI/Profile/Schema.lua"))("AeonUI", AUI)
assert(loadfile(root .. "AeonUI_FrameKit/Frames/Options.lua"))("AeonUI", AUI)
assert(loadfile(root .. "AeonUI_FrameKit/Frames/PowerColor.lua"))("AeonUI", AUI)
assert(loadfile(root .. "AeonUI_PlayerBars/Resources/PlayerPower.lua"))("AeonUI", AUI)
assert(loadfile(root .. "AeonUI_PlayerBars/Resources/ClassPower.lua"))("AeonUI", AUI)
assert(loadfile(root .. "AeonUI_PlayerBars/Resources/Resources.lua"))("AeonUI", AUI)

local Schema, Options, PowerColor, ClassPower, Resources = AUI.Schema, AUI.UnitFrameOptions, AUI.PowerColor,
	AUI.ClassPower, AUI.Resources
local ALL = Options.ALL
local config = Schema:Defaults()

Options.BarLook = function()
	return {}
end

AUI.Profile = {
	Get = function(_, path)
		return Schema:Read(config, path)
	end,
}

local function Set(path, value)
	Schema:Write(config, path, value)
end

-- Power colors --------------------------------------------------------------------------------------------

local settings = PowerColor:Resolve("playerPower")
Equal("power type by default", settings.mode, "type")
Equal("full opacity", settings.fillAlpha, 100)
Equal("the bar's background", settings.background, "custom")
Equal("reads the bar background", settings.barBackground.r, 0.067)

local base, class = { r = 1, g = 0, b = 0 }, { r = 0, g = 1, b = 0 }

Equal("power type keeps oUF's color", PowerColor:Fill(settings, base, class), base)
settings.mode = "class"
Equal("class takes the class color", PowerColor:Fill(settings, base, class), class)
Equal("no class color keeps the type", PowerColor:Fill(settings, base, nil), base)
settings.mode = "custom"
Equal("custom", PowerColor:Fill(settings, base, class), settings.color)
Equal("background is the bar's", PowerColor:Background(settings, base), settings.barBackground)
settings.background = "power"
Equal("or the power color", PowerColor:Background(settings, base).r, 1)
Equal("at the bar background's opacity", PowerColor:Background(settings, base).a, 1)

Set(ALL .. "powerColors.mode", "class")
Equal("a bar follows All Frames", PowerColor:Resolve("playerPower").mode, "class")
Set(Options:Path("playerPower", "powerColors.mode"), "custom")
Equal("until it holds its own", PowerColor:Resolve("playerPower").mode, "custom")
config = Schema:Defaults()

PowerColor:ApplyPalette()
Equal("mana starts from its own default", AUI.oUF.colors.power.MANA.g, 0.55)
Equal("no palette keeps Blizzard's", AUI.oUF.colors.power.RAGE.r, 1)
Set(ALL .. "powerColors.palette.MANA", { r = 0.5, g = 0.5, b = 0.5 })
Set(ALL .. "powerColors.palette.RAGE", { r = 0.1, g = 0.2, b = 0.3 })
PowerColor:ApplyPalette()
Equal("a set color replaces the entry", AUI.oUF.colors.power.MANA.r, 0.5)
Equal("through its own setter", AUI.oUF.colors.power.RAGE.g, 0.2)
config = Schema:Defaults()
PowerColor:ApplyPalette()
Equal("a cleared one gives its default back", AUI.oUF.colors.power.MANA.g, 0.55)
Equal("or Blizzard's", AUI.oUF.colors.power.RAGE.g, 0)
Equal("kept from before", PowerColor:Blizzard("RAGE").r, 1)
Equal("a type the client lacks has none", PowerColor:Blizzard("PAIN"), nil)

-- Arithmetic ----------------------------------------------------------------------------------------------

local spots = ClassPower:Segments(100, 5, 5)
Equal("five segments", #spots, 5)
Equal("equal widths", spots[1].w, 16)
Equal("spaced", spots[2].x, 21)
Equal("ending at the width", spots[5].x + spots[5].w, 100)
Equal("no count, no segments", #ClassPower:Segments(100, 0, 5), 0)

settings = { extraMana = false, height = 10, extraManaHeight = 4 }
Equal("the resource alone", ClassPower:Height(settings), 10)
settings.extraMana = true
Equal("with extra mana", ClassPower:Height(settings), 16)

local r = ClassPower:Shade({ r = 1, g = 1, b = 1 }, true)
Equal("a partial segment is darker", r, 0.6)
r = ClassPower:Shade({ 0.5, 0.5, 0.5 })
Equal("a list color works", r, 0.5)

-- Resources -----------------------------------------------------------------------------------------------

Resources:Start()
Equal("nothing spawned with all off", #spawned, 0)
Equal("nothing started", Resources.started == true, false)
Equal("settings are followed", handlers.Profile ~= nil, true)

client:SetCombat(true)
Set(Options.RESOURCES_PATH, true)
handlers.Profile(Resources, Options.RESOURCES_PATH)
Equal("in combat it waits", #spawned, 0)
client:SetCombat(false)
Resources:Start()
Equal("then both spawn", table.concat(spawned, " "), "AeonUIPlayerPower AeonUIClassPower")
Equal("Blizzard's player frame stays", disabledBlizzard, 0)
AUI.oUF:DisableBlizzard()
Equal("the step is restored for what comes after", disabledBlizzard, 1)
disabledBlizzard = 0

local power, resource = Resources.objects.playerPower, Resources.objects.classPower

Equal("its size", power.width, 360)
Equal("its place", power.points[1][5], -184)
Equal("it shows", power.enabled, true)
Equal("the power element runs", power.elements.Power, true)
Equal("oUF's power element on its bar", power.Power, power.Bar)
Equal("in power colors", power.Power.colorPower, true)
Equal("repainted by the palette's step", power.Power.PostUpdateColor, PowerColor.PostUpdateColor)
Equal("the power bar does not fade by default", AUI.Profile:Get(Options:Path("playerPower", "fade.idle.enabled")), false)
Equal("nor the class resource", AUI.Profile:Get(Options:Path("classPower", "fade.idle.enabled")), false)
Equal("no hover on a bar with no mouse", Schema.fields[Options:Path("playerPower", "bars.hover")], nil)
Equal("stands on the power bar", resource.points[1][2], power)
Equal("its top", resource.points[1][3], "TOP")
Equal("touching it by default", resource.points[1][5], 0)
Equal("no class resource, no empty border", resource.Holder.shown, resource.elements.Runes == true)
resource.ClassPower.PostVisibility(resource.ClassPower, true)
Equal("a resource shows the holder", resource.Holder.shown, true)
Equal("the rest of the segments in the holder", resource.ClassPower[1].parent, resource.Holder)
Equal("attached", ClassPower:IsAttached(), true)
Equal("the resource runs", resource.elements.ClassPower, true)
Equal("runes too", resource.elements.Runes, true)
Equal("filled runes stand on the left", resource.Runes.sortOrder, "asc")
Equal("drawn as it spawns", resource.updated, true)
Equal("the power bar too", power.updated, true)
Equal("read again once the client knows the specialization", resource.registered.SPELLS_CHANGED, true)
Equal("extra mana does not", resource.elements.AdditionalPower, false)

Set(Options:Path("classPower", "extraMana"), true)
handlers.Profile(Resources, Options:Path("classPower", "extraMana"))
Equal("extra mana turns on", resource.elements.AdditionalPower, true)
Equal("the frame grows", resource.height, 16)
Equal("extra mana under the resource", resource.ExtraHolder.points[1][4], 0)
Equal("past its height", resource.ExtraHolder.points[1][5], -12)

Set(Options:Path("classPower", "attachY"), -3)
handlers.Profile(Resources, Options:Path("classPower", "attachY"))
Equal("it can overlap the power bar", resource.points[1][5], -3)

-- Colors, dividers and smooth fill on the live frame.
settings = ClassPower:Resolve()
Equal("Spec by default", settings.colorMode, "spec")
Equal("a specialization's rune color", ClassPower:BaseColor(settings, "RUNES", base), settings["palette.RUNES_FROST"])
Equal("Spec without its own color is the type's", ClassPower:BaseColor(settings, "CHI", base), settings["palette.CHI"])
Equal("oUF's for a resource with none", ClassPower:BaseColor(settings, "ICICLES", base), base)
settings.colorMode = "type"
Equal("Power Type's rune color", ClassPower:BaseColor(settings, "RUNES", base), settings["palette.RUNES"])
settings.colorMode = "class"
Equal("Class", ClassPower:BaseColor(settings, "RUNES", base), AUI.oUF.colors.class.MAGE)
settings.colorMode = "custom"
Equal("Custom", ClassPower:BaseColor(settings, "RUNES", base), settings.color)
settings.recharge = true
Equal("the recharge color for a filling segment", ClassPower:SegmentColor(settings, base, false, true), 0.5)
settings.recharge = false
Equal("or darker", ClassPower:SegmentColor(settings, { r = 1, g = 1, b = 1 }, false, true), 0.6)
Equal("charged", ClassPower:SegmentColor(settings, base, true, false), settings.chargedColor.r)
Equal("dividers between the segments", resource.Holder.Dividers[1] ~= nil, true)
Equal("Spacing is the divider's width", resource.Holder.Dividers[1].width, 1)
Equal("the dividers of what runs last", resource.Holder.count, 6)
resource.ClassPower.PostUpdate(resource.ClassPower, nil, nil)
Equal("a resource turned off clears without an error", resource.Holder.count, 6)
Equal("smooth fill off by default", power.Power.smoothing, 0)
Set(Options.RESOURCES_SMOOTH, true)
handlers.Profile(Resources, Options.RESOURCES_SMOOTH)
Equal("smooth fill on", power.Power.smoothing, 1)
Equal("extra mana too", resource.AdditionalPower.smoothing, 1)
Set(Options.RESOURCES_SMOOTH, false)

Set(Options:Path("classPower", "attach"), "screen")
handlers.Profile(Resources, Options:Path("classPower", "attach"))
Equal("Screen keeps its own place", resource.points[1][2], UIParent)
Equal("a mover then", ClassPower:IsAttached(), false)

Set(Options.RESOURCES_PATH, false)
resource.ClassPower[1]:Show()
handlers.Profile(Resources, Options.RESOURCES_PATH)
Equal("off stops the power bar", power.enabled, false)
Equal("its element", power.elements.Power, false)
Equal("off stops the class resource", resource.enabled, false)
Equal("its elements", resource.elements.ClassPower, false)
Equal("and extra mana", resource.elements.AdditionalPower, false)
Equal("and its segments hide", resource.ClassPower[1].shown, false)

Set(Options.RESOURCES_PATH, true)
handlers.Profile(Resources, Options.RESOURCES_PATH)
Equal("on again runs them", resource.elements.ClassPower, true)
Equal("no second spawn", #spawned, 2)

io.stdout:write(("check_resources: %d checks passed\n"):format(client.checks))
