---@type AUI, UF
local AUI, UF = AeonUI, select(2, ...)

---The Buff Bar: the player's temporary weapon enchantments and then the player's buffs, from the holder's top right
---corner leftward and then down. A right click on an icon cancels its buff or enchantment. While the bar is on,
---Blizzard's buff frame is hidden.
UF.Buffs = UF.Auras:Bar({
	id = "buffs",
	name = "AeonUIBuffs",
	label = HUD_EDIT_MODE_BUFF_FRAME_LABEL,
	page = "player",
	tab = "auras",
	rows = UF.Player.auraRows,
	blizzard = "BuffFrame",
	position = { "TOPRIGHT", "TOPRIGHT", -317, -16 },
	-- Three rows of twelve icons with what lies between them, in layout pixels.
	width = 454,
	height = 112,
	size = 36,
	perRow = 12,
	anchor = "TOPRIGHT",
	cancel = "RightButtonUp",
	filter = "HELPFUL",
	-- The weapon enchantments come on top of these.
	maximum = 36,
	samples = 18,
	enchantments = true,
})
