---@type AUI, UF
local AUI, UF = AeonUI, select(2, ...)

-- The Player Frame's owner holds the events, so they end with that frame.
local owner = UF.Player.owner

-- The classes that can carry a ranged weapon which needs ammo, or a thrown one.
local CLASSES = { HUNTER = true, ROGUE = true, WARRIOR = true }

-- What is counted for a ranged weapon, by its subclass: the ammo in the ammo slot, or the weapon's own throws.
local KINDS = {
	[Enum.ItemWeaponSubclass.Bows] = "AMMO",
	[Enum.ItemWeaponSubclass.Guns] = "AMMO",
	[Enum.ItemWeaponSubclass.Crossbow] = "AMMO",
	[Enum.ItemWeaponSubclass.Thrown] = "THROWN",
}

-- The mark's size and the count's font size, in units. The row hangs off the frame's top left corner: it begins this far
-- inside the left edge, its middle lies this far above the top edge, and the count follows the mark at this distance.
local MARK_SIZE = 22
local TEXT_SIZE = 20
local SPACING = 6
local RISE = 2
local GAP = 4

-- How many frame levels over the Player Frame the row lies: over the Debuff Bar's icons, whose lower row it crosses,
-- and over the frame's own low-health edge.
local LEVELS = 10

-- The share of the mark's art cut off at each side, where the client's icons have a frame of their own.
local CROP = 0.07

-- The count is gold below the first number and red below the second: shots, and for a thrown weapon the shares of its
-- full durability.
local LOW, CRITICAL = 200, 50
local THROWN_LOW, THROWN_CRITICAL = 0.25, 0.1

---The ammo text, on Forever: a mark and a count that hang off the Player Frame's top left corner while the ranged weapon
---needs ammo or is thrown. The mark is the icon of what is counted: the ammo in the ammo slot, or the thrown weapon,
---whose throws are its durability. It is a part of the Player Frame, with no setting of its own.
---@class UFAmmo
---@field mark Texture? created with the Player Frame, for a class that can carry such a weapon
---@field text FontString? the count, created with the mark
---@field weapon number? the ranged weapon's item, as last read
---@field kind string? what is counted for that weapon, a value of `KINDS`; nil for one that needs neither
---@field shown boolean? whether the text shows
---@field icon number? the mark's art, as last written; nil while the ammo slot is empty
---@field count number? the count, as last written for the weapon
---@field color ColorMixin? the count's color, as last written for the weapon
local Ammo = {}
UF.Ammo = Ammo

---Returns what is counted for a ranged weapon.
---@param weapon number an item ID
---@return string? kind nil for an item that needs no ammo and is not thrown
local function Kind(weapon)
	local _, _, _, _, _, classID, subclassID = C_Item.GetItemInfoInstant(weapon)

	if classID ~= Enum.ItemClass.Weapon then
		return nil
	end

	return KINDS[subclassID]
end

local function OnChanged()
	Ammo:Update()
end

---Registers an event unless it is registered, or takes it off.
---@param event string
---@param on boolean
local function Watch(event, on)
	if not on then
		owner:Off(event)
	elseif not owner.handlers[event] then
		owner:On(event, OnChanged)
	end
end

---Creates the mark and the count on a frame of their own over the Player Frame, for a class that can carry a counted
---weapon.
---@param frame UFUnitFrame the Player Frame
---@return UFAmmo? self for such a class
function Ammo:Build(frame)
	-- The player's own class can be read.
	local _, class = UnitClass("player")

	if not CLASSES[class] then
		return nil
	end

	local holder = CreateFrame("Frame", nil, frame)
	local mark, text = holder:CreateTexture(), holder:CreateFontString()

	holder:SetAllPoints(frame)
	holder:SetFrameLevel(frame:GetFrameLevel() + LEVELS)
	mark:SetSize(MARK_SIZE, MARK_SIZE)
	mark:SetPoint("LEFT", frame, "TOPLEFT", SPACING, RISE)
	mark:SetTexCoord(CROP, 1 - CROP, CROP, 1 - CROP)
	mark:Hide()
	-- A font string needs its font before its first text.
	text:SetFontObject(AUI.Fonts:Get(TEXT_SIZE, "OUTLINE"))
	text:SetPoint("LEFT", mark, "RIGHT", GAP, 0)
	text:Hide()
	self.mark, self.text = mark, text

	return self
end

---Reads the ranged weapon and what is counted for it, and writes the mark, the count and its color where they have
---changed. A value that cannot be read keeps the one last written. It follows the player's equipment from its first
---call on, and the count's own event only while the text shows: the bags' for ammo, durability's for a thrown weapon.
---The Player Frame calls it with each update of the whole frame and each time it is turned on, since its owner takes
---the events off as it is turned off.
function Ammo:Update()
	local mark, text = self.mark, self.text
	---@cast text -nil

	-- Another class, or the frame is still to be made.
	if not mark then
		return
	end

	Watch("PLAYER_EQUIPMENT_CHANGED", true)

	local weapon = AUI:Readable(GetInventoryItemID("player", INVSLOT_RANGED), self.weapon)

	if weapon ~= self.weapon then
		self.weapon, self.kind = weapon, weapon and Kind(weapon) or nil
		-- What the last weapon counted says nothing of this one.
		self.count, self.color = nil, nil
		text:SetText("")
	end

	local kind = self.kind
	local thrown = kind == "THROWN"

	Watch("BAG_UPDATE_DELAYED", kind == "AMMO")
	Watch("UPDATE_INVENTORY_DURABILITY", thrown)

	if not kind then
		if self.shown then
			self.shown, self.icon = nil, nil
			mark:Hide()
			text:Hide()
		end

		return
	end

	-- An empty slot has no art, as on the character sheet.
	local icon = AUI:Readable(GetInventoryItemTexture("player", thrown and INVSLOT_RANGED or INVSLOT_AMMO), self.icon)
	local count, low, critical = nil, LOW, CRITICAL

	if thrown then
		local durability, maximum = GetInventoryItemDurability(INVSLOT_RANGED)

		maximum = AUI:Readable(maximum)

		-- Without its full durability nothing says how worn the weapon is.
		if maximum then
			count, low, critical = AUI:Readable(durability), maximum * THROWN_LOW, maximum * THROWN_CRITICAL
		end
	elseif icon then
		count = AUI:Readable(GetInventoryItemCount("player", INVSLOT_AMMO))
	else
		-- An empty ammo slot.
		count = 0
	end

	if icon ~= self.icon then
		self.icon = icon
		mark:SetTexture(icon)
		mark:SetShown(icon ~= nil)
	end

	if count and count ~= self.count then
		local color = count < critical and RED_FONT_COLOR or count < low and NORMAL_FONT_COLOR or HIGHLIGHT_FONT_COLOR

		self.count = count
		text:SetFormattedText("%d", count)

		if color ~= self.color then
			self.color = color
			text:SetTextColor(color:GetRGB())
		end
	end

	if not self.shown then
		self.shown = true
		text:Show()
	end
end
