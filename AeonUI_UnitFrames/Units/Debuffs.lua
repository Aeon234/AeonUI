---@type AUI, UF
local AUI, UF = AeonUI, select(2, ...)

---The Debuff Bar: the player's debuffs, from the holder's bottom right corner leftward and then up. While the bar is
---on, Blizzard's debuff frame is hidden.
UF.Debuffs = UF.Auras:Bar({
	id = "debuffs",
	name = "AeonUIDebuffs",
	label = HUD_EDIT_MODE_DEBUFF_FRAME_LABEL,
	page = "player",
	tab = "auras",
	rows = UF.Player.auraRows,
	blizzard = "DebuffFrame",
	position = { "BOTTOMRIGHT", "BOTTOM", -200, 507 },
	-- Two rows of six icons with what lies between them, in layout pixels.
	width = 280,
	height = 92,
	size = 45,
	perRow = 6,
	anchor = "BOTTOMRIGHT",
	dispel = true,
	filter = "HARMFUL",
	maximum = 12,
	samples = 12,
})
