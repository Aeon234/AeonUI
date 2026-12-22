---@type AUI, UF
local AUI, UF = AeonUI, select(2, ...)

local L = AUI.L

-- The holder's size: two rows of six icons with what lies between them, in layout pixels.
local WIDTH = 280
local HEIGHT = 92

-- An icon's size in layout pixels, how many a row holds and how many there are at most.
local ICON_SIZE = 45
local PER_ROW = 6
local MAXIMUM = 12

---@type table
local settings = {
	enabled = { kind = "boolean", default = true, label = ENABLE, layout = true },
	position = {
		kind = "position",
		default = { "BOTTOMRIGHT", "BOTTOM", -200, 507 },
		label = L["Position"],
		layout = true,
		apply = "Place",
	},
}

---The Debuff Bar: the player's debuffs in a holder of its own, from its bottom right corner leftward and then up, in the
---client's order. The client's aura container fills it. While the bar is on, Blizzard's debuff frame is hidden.
---@class UFDebuffs : AUIFeature
---@field holder Frame! `AeonUIDebuffs`, created the first time the feature is on
---@field auras UFAuraSet! created with the holder
local Debuffs = AUI.Features:New("debuffs", settings) --[[@as UFDebuffs]]
UF.Debuffs = Debuffs

-- The bar's section of the Player page's Buffs and Debuffs tab.
do
	local rows = UF.Player.auraRows

	rows[#rows + 1] = { header = HUD_EDIT_MODE_DEBUFF_FRAME_LABEL, gate = settings.enabled }
	rows[#rows + 1] = settings.enabled
	rows[#rows + 1] = settings.position
end

function Debuffs:Enable()
	local owner = self.owner

	owner:Mover({
		GetFrame = function()
			return self.holder
		end,
		label = HUD_EDIT_MODE_DEBUFF_FRAME_LABEL,
		position = settings.position,
		width = WIDTH,
		height = HEIGHT,
		page = "player",
		tab = "auras",
	})
	owner:Test(self.SetTest)

	if not self.holder then
		self.holder = CreateFrame("Frame", "AeonUIDebuffs", UIParent)
		self.auras = UF.Auras:Create(
			self.holder,
			"player",
			{ size = ICON_SIZE, perRow = PER_ROW, anchor = "BOTTOMRIGHT", dispel = true }
		)
		self.auras:AddGroup("debuffs", "HARMFUL", MAXIMUM)
	end

	self.holder:Show()
	UF.Auras:SetBlizzardHidden(DebuffFrame, true)
end

function Debuffs:Disable()
	self.holder:Hide()
	UF.Auras:SetBlizzardHidden(DebuffFrame, false)
end

function Debuffs:Apply()
	self:Place()
end

---Places the holder at once, also in combat: neither it nor the client's container is protected.
function Debuffs:Place()
	AUI.Placement:Apply(self.holder, self.db.position, WIDTH, HEIGHT)
end

---Shows sample icons in place of the player's debuffs, or gives the bar back to the game.
---@param on boolean
function Debuffs:SetTest(on)
	self.auras:SetTest(on, MAXIMUM)
end
