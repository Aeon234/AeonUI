local AUI = select(2, ...)

---Consumables more than one feature looks for, best first, and the level rule for using one. Frame-free.
---@class AUIConsumables
---@field FIRST_AID number the First Aid skill line (Forever)
---@field MANA_POTIONS number[] mana potions, mana gems and healing-and-mana potions, best first (Forever)
---@field HEALTHSTONES number[] healthstones of both clients, best first
---@field HEALING_POTIONS number[] healing potions, Retail's then Forever's, best first
---@field BANDAGES {id: number, rank: number}[] bandages and the First Aid rank each needs, best first (Forever)
local Consumables = {
	FIRST_AID = 2942,
	MANA_POTIONS = { 13444, 23578, 18253, 13443, 18841, 8008, 8007, 6149, 274935, 9144, 5513, 3827, 5514, 3385, 2455,
		3087, 2456, 282013 },
	HEALTHSTONES = { 9421, 19012, 19013, 5510, 19010, 19011, 5509, 19008, 19009, 5511, 19006, 19007, 5512, 19004, 19005,
		224464 },
	HEALING_POTIONS = { 271884, 271883, 245918, 245919, 241304, 241305, 241298, 241299, 241306, 241307, 13446, 23579, 3928,
		18839, 247242, 1710, 247241, 929, 268883, 247240, 858, 268882, 247239, 118, 268881, 4596, 282011 },
	BANDAGES = {
		{ id = 232433, rank = 300 }, { id = 23684, rank = 225 }, { id = 14530, rank = 225 }, { id = 14529, rank = 200 },
		{ id = 8545, rank = 175 }, { id = 8544, rank = 150 }, { id = 6451, rank = 125 }, { id = 6450, rank = 100 },
		{ id = 3531, rank = 75 }, { id = 3530, rank = 50 }, { id = 2581, rank = 20 }, { id = 1251, rank = 1 },
	},
}
AUI.Consumables = Consumables

---@param level any an item's required level as the client returned it
---@param playerLevel any the player's level as the client returned it
---@return boolean usable the player is at or above the level; false while either is unknown
function Consumables.LevelAllowed(level, playerLevel)
	return type(level) == "number" and type(playerLevel) == "number" and playerLevel > 0 and level <= playerLevel
end
