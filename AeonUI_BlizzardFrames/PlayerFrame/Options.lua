local AUI = select(2, ...)

local Schema = AUI.Schema

---The settings fields and frame-free rules for Blizzard's player frame.
---@class AUIBlizzardPlayerOptions
---@field CENTER_NAME_PATH string
---@field CLASS_COLOR_PATH string health tinted with the player's class color
---@field HIDE_RESOURCE_PATH string the power bar hidden and health grown into its row
---@field LAYOUTS {MERGED: AUIBlizzardLayout, MERGED_RESOURCE: AUIBlizzardLayout}
---@field HEALTH_MERGED {container: number, barTop: number, bar: number, maskTop: number, mask: number} the merged
---health geometry: the container's height, the bar's offset above the container and height, and Blizzard's mask's
---offset above the bar and height
---@field HEALTH_TEXT_PATH string a `blizzardHealthTextPosition` choice
---@field HEALTH_TEXT_POSITIONS string[] the Text Position choices, in the order the page lists them
---@field HEALTH_TEXT_ANCHORS table<string, table<string, {[1]: string, [2]: number, [3]: number}>> each position's
---point and offsets on the health bar container, by text key; MIDDLE is Blizzard's own
---@field TEXTS string[] the text keys: the name, the health bar's texts and the power bar's texts
---@field BARS string[] the bar keys, also `TEXTS` keys: health and power
---@field BLIZZARD_TEXTURE string the texture choice keeping Blizzard's own fill
---@field BAR_ATLASES table<string, string> each `BARS` key's Blizzard fill: health's own, and power's mana fill as the
---sample of its fills by power type
---@field BAR_SAMPLES table<string, string[]> each `BARS` key's Texture list samples, best first: portrait-off bars, which
---fill their row, where the frame's own fills keep margins for Blizzard's mask
---@field HEALTH_COLOR number[] the health fill's color on a bar texture without class color
---@field MAX_INSET number the texts' greatest inset from the bar's ends
---@field NAME_BANNER {left: number, top: number, right: number, bottom: number} the name banner inside the frame art,
---as offsets from `PlayerFrameContentMain`'s top left
---@field OUF_PLAYER_PATH string the oUF player frame's switch, owned by AeonUI_UnitFrames
---@field MIN_SIZE number
---@field MAX_SIZE number
---@field TRAY_PATH string the spell tray's switch
---@field TRAY_SLOTS string[] the tray's slot keys, in the order they fill
---@field TRAY_TEXTURE string
---@field TRAY AUIBlizzardTrayGeometry
---@field RACIALS table<string, number[]> each race file's active racial spells
---@field MANA_CLASSES table<string, true> the class files that use mana potions
---@field AMMO_PATH string the ammo gauge's switch
---@field AMMO_TEXT string the ammo gauge count's text key, for `TextPath`'s font fields
---@field AMMO_CIRCLE string the gauge's atlas, Blizzard's level circle
---@field AMMO_MASK string the round mask over the circle's interior
---@field AMMO_PLACE {left: number, top: number} the gauge's top left on `PlayerFrameContentMain`
---@field AMMO_INTERIOR number the mask's inset inside the circle: its dark interior
---@field AMMO_ICON_INSET number the icon's inset inside the circle, wider than the mask so the icon's frame falls
---outside it
---@field AMMO_LOW number gold below this many shots
---@field AMMO_CRITICAL number red below this many shots
---@field THROWN_LOW number gold below this share of a thrown weapon's full durability
---@field THROWN_CRITICAL number red below this share
---@field WEAPON_CLASS number `Enum.ItemClass.Weapon`
---@field PROJECTILE_CLASS number `Enum.ItemClass.Projectile`
---@field THROWN number `Enum.ItemWeaponSubclass.Thrown`
---@field AMMO_FIRED table<number, number> each ammo-firing weapon subclass's projectile subclass
---@alias AUIBlizzardLayoutKey "MERGED"|"MERGED_RESOURCE"
---@alias AUIBlizzardAmmoLevel "NORMAL"|"LOW"|"CRITICAL"

---A Hide Resource layout: AeonUI's art, the `PlayerFrameContainer` texture it replaces and that texture's Blizzard atlas.
---@class AUIBlizzardLayout
---@field texture string
---@field art string
---@field atlas string

---The tray's place on `PlayerFrameContentMain` under two or three rows, its size, and each socket's left edge, top and
---size inside it.
---@class AUIBlizzardTrayGeometry
---@field left number
---@field top {plain: number, resource: number}
---@field width number
---@field height number
---@field sockets number[]
---@field socketTop number
---@field socketSize number

local Options = {
	CENTER_NAME_PATH = "blizzardFrames.player.centerName",
	CLASS_COLOR_PATH = "blizzardFrames.player.classColor",
	HIDE_RESOURCE_PATH = "blizzardFrames.player.hideResource",
	LAYOUTS = {
		MERGED = {
			texture = "Interface\\AddOns\\AeonUI\\Media\\Textures\\PlayerFrame\\Merged",
			art = "FrameTexture",
			atlas = "UI-HUD-UnitFrame-Player-PortraitOn",
		},
		MERGED_RESOURCE = {
			texture = "Interface\\AddOns\\AeonUI\\Media\\Textures\\PlayerFrame\\MergedClassResource",
			art = "AlternatePowerFrameTexture",
			atlas = "UI-HUD-UnitFrame-Player-PortraitOn-ClassResource",
		},
	},
	-- Camelot's container (15), bar (20, 3 above) and mask (32, 6 above the bar) grown 11 into the row below. The mask
	-- scales its transparent margins with its height, so it grows and rises further to keep its opening on the rows.
	HEALTH_MERGED = { container = 26, barTop = 6, bar = 38, maskTop = 11, mask = 60 },
	HEALTH_TEXT_PATH = "blizzardFrames.player.health.position",
	HEALTH_TEXT_POSITIONS = { "TOP", "MIDDLE", "BOTTOM" },
	HEALTH_TEXT_ANCHORS = {
		TOP = { LeftText = { "TOPLEFT", 2, -1 }, RightText = { "TOPRIGHT", -2, -1 }, HealthBarText = { "TOP", 0, -1 } },
		MIDDLE = { LeftText = { "LEFT", 2, 0 }, RightText = { "RIGHT", -2, 0 }, HealthBarText = { "CENTER", 0, 0 } },
		BOTTOM = { LeftText = { "BOTTOMLEFT", 2, 1 }, RightText = { "BOTTOMRIGHT", -2, 1 }, HealthBarText = { "BOTTOM", 0, 1 } },
	},
	TEXTS = { "name", "health", "power" },
	BARS = { "health", "power" },
	BLIZZARD_TEXTURE = "BLIZZARD",
	BAR_ATLASES = {
		health = "UI-HUD-UnitFrame-Player-PortraitOn-Bar-Health",
		power = "UI-HUD-UnitFrame-Player-PortraitOn-Bar-Mana",
	},
	BAR_SAMPLES = {
		health = { "UI-HUD-UnitFrame-Player-PortraitOff-Bar-Health", "UI-HUD-UnitFrame-Party-PortraitOff-Bar-Health" },
		power = { "UI-HUD-UnitFrame-Player-PortraitOff-Bar-Mana", "UI-HUD-UnitFrame-Party-PortraitOff-Bar-Mana" },
	},
	HEALTH_COLOR = { 0, 1, 0 },
	MAX_INSET = 20,
	-- The 2x art's banner spans x 145-383 and y 28-56; the art is centered on the 232x100 frame.
	NAME_BANNER = { left = 91, top = -28.5, right = 207, bottom = -42.5 },
	OUF_PLAYER_PATH = "frames.player.enabled",
	MIN_SIZE = 6,
	MAX_SIZE = 24,
	TRAY_PATH = "blizzardFrames.player.tray.enabled",
	TRAY_SLOTS = { "racial", "healthstone", "healing", "mana", "bandage" },
	TRAY_TEXTURE = "Interface\\AddOns\\AeonUI\\Media\\Textures\\PlayerFrame\\Tray",
	-- The tray's top separator lies over the frame art's bottom border: x 138 and y 112 (two rows) or 134 (three rows)
	-- of the 2x art, whose top left is at 17,-14.5 on the frame.
	TRAY = {
		left = 86,
		top = { plain = -70.5, resource = -81.5 },
		width = 126.5,
		height = 29.5,
		sockets = { 3.5, 28, 52.5, 77.5, 102 },
		socketTop = 3.5,
		socketSize = 21,
	},
	-- Each race's active racial; a list holds a class's variants, and the first one known is shown.
	RACIALS = {
		Human = { 20600 },
		Dwarf = { 20594 },
		NightElf = { 20580 },
		Gnome = { 20589 },
		Orc = { 20572 },
		Scourge = { 7744 },
		Tauren = { 20549 },
		Troll = { 20554, 26296, 26297 },
	},
	MANA_CLASSES = { DRUID = true, HUNTER = true, MAGE = true, PALADIN = true, PRIEST = true, SHAMAN = true,
		WARLOCK = true },
	AMMO_PATH = "blizzardFrames.player.ammo.enabled",
	AMMO_TEXT = "ammo",
	AMMO_CIRCLE = "UI-HUD-UnitFrame-SmallCircle",
	AMMO_MASK = "Interface\\CharacterFrame\\TempPortraitAlphaMask",
	-- The level circle's BOTTOMLEFT 13,7 on the 232x100 frame, mirrored across the portrait's middle row (y -49).
	AMMO_PLACE = { left = 13, top = -5 },
	-- The 2x art (78 px) has its shadow and gold ring in its outer 13 px; the dark interior starts 6.5 in at 1x.
	AMMO_INTERIOR = 6.5,
	-- An icon's baked frame is its outer 8%; 26 / 0.84 is about 31 across, 4 in from the 39 circle's edge.
	AMMO_ICON_INSET = 4,
	AMMO_LOW = 200,
	AMMO_CRITICAL = 50,
	THROWN_LOW = 0.25,
	THROWN_CRITICAL = 0.1,
	WEAPON_CLASS = 2,
	PROJECTILE_CLASS = 6,
	THROWN = 16,
	-- Bows (2) and crossbows (18) fire arrows (2), guns (3) bullets (3).
	AMMO_FIRED = { [2] = 2, [18] = 2, [3] = 3 },
}
AUI.BlizzardPlayerOptions = Options

-- The bandages best first, and the First Aid rank each needs.
local BANDAGE_IDS, BANDAGE_RANKS = {}, {}

for index, bandage in ipairs(AUI.Consumables.BANDAGES) do
	BANDAGE_IDS[index], BANDAGE_RANKS[bandage.id] = bandage.id, bandage.rank
end

---What the spell tray's rules read from the game; the module answers from the client, the offline checks from fixtures.
---@class AUIBlizzardTrayGame
---@field on fun(slot: string): boolean the slot's switch
---@field racial number? the race's racial the player knows
---@field class string? the player's class file
---@field warlockInGroup boolean a group member is a warlock
---@field count fun(id: number): number the item carried
---@field level fun(id: number): number? the item's required level, nil while unknown
---@field playerLevel number?
---@field firstAid number? the First Aid rank, nil where it cannot be read

---@class AUIBlizzardTrayEntry
---@field slot string a `TRAY_SLOTS` key
---@field spell number? a spell to show
---@field item number? an item to show
---@field have boolean the item is carried; false shows it desaturated

---The best item of `list` the player may use: the best carried, or else the best they could use, not carried.
---@param list number[] best first
---@param game AUIBlizzardTrayGame
---@param allowed (fun(id: number): boolean)? a further rule, such as the First Aid rank
---@return number? id
---@return boolean have
local function Best(list, game, allowed)
	local fallback

	for _, id in ipairs(list) do
		if AUI.Consumables.LevelAllowed(game.level(id), game.playerLevel) and (not allowed or allowed(id)) then
			if game.count(id) > 0 then
				return id, true
			end

			fallback = fallback or id
		end
	end

	return fallback, false
end

---The tray's entries in slot order, packed left: a slot switched off or not applicable is left out.
---@param game AUIBlizzardTrayGame
---@return AUIBlizzardTrayEntry[] entries
function Options:TrayEntries(game)
	local Consumables = AUI.Consumables
	local entries = {}

	local function Item(slot, list, allowed)
		local id, have = Best(list, game, allowed)

		if id then
			entries[#entries + 1] = { slot = slot, item = id, have = have }
		end
	end

	for _, slot in ipairs(self.TRAY_SLOTS) do
		if game.on(slot) then
			if slot == "racial" and game.racial then
				entries[#entries + 1] = { slot = slot, spell = game.racial, have = true }
			elseif slot == "healthstone" then
				local id, have = Best(Consumables.HEALTHSTONES, game)

				if id and (have or game.class == "WARLOCK" or game.warlockInGroup) then
					entries[#entries + 1] = { slot = slot, item = id, have = have }
				end
			elseif slot == "healing" then
				Item(slot, Consumables.HEALING_POTIONS)
			elseif slot == "mana" and self.MANA_CLASSES[game.class or ""] then
				Item(slot, Consumables.MANA_POTIONS)
			elseif slot == "bandage" and game.firstAid then
				Item(slot, BANDAGE_IDS, function(id)
					return game.firstAid >= BANDAGE_RANKS[id]
				end)
			end
		end
	end

	return entries
end

---@param slot string a `TRAY_SLOTS` key
---@return string path its switch
function Options:TrayPath(slot)
	return "blizzardFrames.player.tray." .. slot
end

---What the ammo gauge reads from the game; the module answers from the client, the offline checks from fixtures.
---@class AUIBlizzardAmmoGame
---@field weaponClass number? the ranged slot's item class
---@field weaponSubclass number?
---@field durability number? the ranged weapon's durability, nil while unreadable
---@field maxDurability number? nil for a weapon without durability
---@field ammoSubclass number? the ammo slot's projectile subclass, nil while it holds no projectile
---@field count number? the equipped ammo carried, nil while unreadable

---@class AUIBlizzardAmmoState
---@field thrown boolean the count is a thrown weapon's throws
---@field fires number? the projectile subclass the weapon fires
---@field count number? shots or throws left, nil while unreadable
---@field level AUIBlizzardAmmoLevel
---@field empty boolean no ammo equipped
---@field mismatch boolean the equipped ammo does not fit the weapon

---@param count number?
---@param low number
---@param critical number
---@return AUIBlizzardAmmoLevel level
local function AmmoLevel(count, low, critical)
	if count == nil or count >= low then
		return "NORMAL"
	end

	return count < critical and "CRITICAL" or "LOW"
end

---What the gauge shows: a bow, crossbow or gun's ammo, or a thrown weapon's throws (one durability each).
---@param game AUIBlizzardAmmoGame
---@return AUIBlizzardAmmoState? state nil while the ranged slot holds neither
function Options:AmmoState(game)
	local subclass = game.weaponSubclass

	if game.weaponClass ~= self.WEAPON_CLASS or not subclass then
		return nil
	end

	if subclass == self.THROWN then
		local maximum = game.maxDurability

		if not maximum or maximum <= 0 then
			return nil
		end

		return {
			thrown = true,
			count = game.durability,
			level = AmmoLevel(game.durability, maximum * self.THROWN_LOW, maximum * self.THROWN_CRITICAL),
			empty = false,
			mismatch = false,
		}
	end

	local fires = self.AMMO_FIRED[subclass]

	if not fires then
		return nil
	end

	local empty = game.ammoSubclass == nil
	local mismatch = not empty and game.ammoSubclass ~= fires
	local count = (empty or mismatch) and 0 or game.count

	return {
		thrown = false,
		fires = fires,
		count = count,
		level = AmmoLevel(count, self.AMMO_LOW, self.AMMO_CRITICAL),
		empty = empty,
		mismatch = mismatch,
	}
end

---@param hide boolean Hide Resource is on
---@param alternate boolean Blizzard shows the alternate power bar in a third row, as for a druid in an animal form
---@return AUIBlizzardLayoutKey? layout a `LAYOUTS` key, or nil for Blizzard's own
function Options:Layout(hide, alternate)
	if not hide then
		return nil
	end

	return alternate and "MERGED_RESOURCE" or "MERGED"
end

---Each bar text's point and offsets on its bar: the position's anchors with the left and right texts moved `inset` in
---from the ends.
---@param position string a `HEALTH_TEXT_POSITIONS` choice
---@param inset number
---@return table<string, {[1]: string, [2]: number, [3]: number}> anchors by text key
function Options:TextAnchors(position, inset)
	local anchors = {}

	for key, anchor in pairs(self.HEALTH_TEXT_ANCHORS[position]) do
		---@type number
		local x = anchor[2]

		if key == "LeftText" then
			x = x + inset
		elseif key == "RightText" then
			x = x - inset
		end

		anchors[key] = { anchor[1], x, anchor[3] }
	end

	return anchors
end

---The atlas a bar's Blizzard choice shows in the Texture list: the first sample the client has, else its own fill.
---@param bar string a `BARS` key
---@param exists fun(atlas: string): any `C_Texture.GetAtlasInfo`, or a stand-in
---@return string atlas
function Options:SampleAtlas(bar, exists)
	for _, atlas in ipairs(self.BAR_SAMPLES[bar]) do
		if exists(atlas) then
			return atlas
		end
	end

	return self.BAR_ATLASES[bar]
end

---@param text string a `TEXTS` key or `AMMO_TEXT`
---@param field string "font", "size" or "outline"; for a `BARS` key also "texture" or "inset"
---@return string path
function Options:TextPath(text, field)
	return "blizzardFrames.player." .. text .. "." .. field
end

Schema:Choices("blizzardHealthTextPosition", Options.HEALTH_TEXT_POSITIONS)

Schema:Boolean(Options.CENTER_NAME_PATH, true)
Schema:Boolean(Options.CLASS_COLOR_PATH, false)
Schema:Boolean(Options.HIDE_RESOURCE_PATH, false)
Schema:Choice(Options.HEALTH_TEXT_PATH, "blizzardHealthTextPosition", "MIDDLE")

Schema:Boolean(Options.TRAY_PATH, false)

for _, slot in ipairs(Options.TRAY_SLOTS) do
	Schema:Boolean(Options:TrayPath(slot), true)
end

Schema:Boolean(Options.AMMO_PATH, false)

-- Blizzard's own look: the name is GameFontNormalSmall and the bar texts TextStatusBarText, both Friz Quadrata 10,
-- the bar texts outlined.
for _, text in ipairs(Options.TEXTS) do
	Schema:String(Options:TextPath(text, "font"), "Friz Quadrata TT", 64)
	Schema:Number(Options:TextPath(text, "size"), 10, Options.MIN_SIZE, Options.MAX_SIZE, true)
	Schema:Choice(Options:TextPath(text, "outline"), "fontOutline", text == "name" and "SLUG" or "SLUG_OUTLINE")
end

-- The ammo count always takes its own font; Arial Narrow is the level text's.
Schema:String(Options:TextPath(Options.AMMO_TEXT, "font"), "Arial Narrow", 64)
Schema:Number(Options:TextPath(Options.AMMO_TEXT, "size"), 9, Options.MIN_SIZE, Options.MAX_SIZE, true)
Schema:Choice(Options:TextPath(Options.AMMO_TEXT, "outline"), "fontOutline", "SLUG_OUTLINE")

for _, bar in ipairs(Options.BARS) do
	Schema:String(Options:TextPath(bar, "texture"), Options.BLIZZARD_TEXTURE, 64)
	Schema:Number(Options:TextPath(bar, "inset"), 0, 0, Options.MAX_INSET, true)
end
