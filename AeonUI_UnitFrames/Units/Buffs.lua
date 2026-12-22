---@type AUI, UF
local AUI, UF = AeonUI, select(2, ...)

local L = AUI.L

-- The holder's size: three rows of twelve icons with what lies between them, in layout pixels.
local WIDTH = 454
local HEIGHT = 112

-- An icon's size in layout pixels, how many a row holds, and how many buffs there are at most. The weapon enchantments
-- come on top of those.
local ICON_SIZE = 36
local PER_ROW = 12
local MAXIMUM = 36

-- How many sample icons test mode shows.
local SAMPLES = 18

---@type table
local settings = {
	enabled = { kind = "boolean", default = true, label = ENABLE, layout = true },
	position = {
		kind = "position",
		default = { "TOPRIGHT", "TOPRIGHT", -317, -16 },
		label = L["Position"],
		layout = true,
		apply = "Place",
	},
}

---The Buff Bar: the player's temporary weapon enchantments and then the player's buffs in a holder of its own, from its
---top right corner leftward and then down, in the client's order. The client's aura container fills it, and a right
---click on an icon cancels its buff or enchantment. While the bar is on, Blizzard's buff frame is hidden.
---@class UFBuffs : AUIFeature
---@field holder Frame! `AeonUIBuffs`, created the first time the feature is on
---@field auras UFAuraSet! created with the holder
local Buffs = AUI.Features:New("buffs", settings) --[[@as UFBuffs]]
UF.Buffs = Buffs

-- The bar's section of the Player page's Buffs and Debuffs tab.
do
	local rows = UF.Player.auraRows

	rows[#rows + 1] = { header = HUD_EDIT_MODE_BUFF_FRAME_LABEL, gate = settings.enabled }
	rows[#rows + 1] = settings.enabled
	rows[#rows + 1] = settings.position
end

function Buffs:Enable()
	local owner = self.owner

	owner:Mover({
		GetFrame = function()
			return self.holder
		end,
		label = HUD_EDIT_MODE_BUFF_FRAME_LABEL,
		position = settings.position,
		width = WIDTH,
		height = HEIGHT,
		page = "player",
		tab = "auras",
	})
	owner:Test(self.SetTest)

	if not self.holder then
		self.holder = CreateFrame("Frame", "AeonUIBuffs", UIParent)
		self.auras = UF.Auras:Create(
			self.holder,
			"player",
			{ size = ICON_SIZE, perRow = PER_ROW, anchor = "TOPRIGHT", cancel = "RightButtonUp" }
		)
		self.auras:AddEnchantments()
		self.auras:AddGroup("buffs", "HELPFUL", MAXIMUM)
	end

	self.holder:Show()
	UF.Auras:SetBlizzardHidden(BuffFrame, true)
end

function Buffs:Disable()
	self.holder:Hide()
	UF.Auras:SetBlizzardHidden(BuffFrame, false)
end

function Buffs:Apply()
	self:Place()
end

---Places the holder at once, also in combat: neither it nor the client's container is protected.
function Buffs:Place()
	AUI.Placement:Apply(self.holder, self.db.position, WIDTH, HEIGHT)
end

---Shows sample icons in place of the player's buffs, or gives the bar back to the game.
---@param on boolean
function Buffs:SetTest(on)
	self.auras:SetTest(on, SAMPLES)
end
