local AUI = select(2, ...)

---@param _ table
---@param key string
---@return string
local function FallBackToKey(_, key)
	return key
end

---@class AUILocale : table<string, string>
local L = setmetatable({}, { __index = FallBackToKey })
AUI.L = L

-- Chat messages (Core)
L["Version %s on %s."] = "Version %s on %s."
L["Retail"] = "Retail"
L["Forever"] = "Forever"
L["Your character could not be identified, so AeonUI is off for this session."] =
	"Your character could not be identified, so AeonUI is off for this session."
L["Saved settings could not be used and were set aside. AeonUI is using default settings."] =
	"Saved settings could not be used and were set aside. AeonUI is using default settings."
L["The feature \"%s\" ran into an error and is off for this session."] =
	"The feature \"%s\" ran into an error and is off for this session."

-- Why a setting refuses a value (DB)
L["Must be true or false."] = "Must be true or false."
L["Must be a number."] = "Must be a number."
L["Must be at least %s."] = "Must be at least %s."
L["Must be at most %s."] = "Must be at most %s."
L["Must be one of: %s."] = "Must be one of: %s."
L["Must be text."] = "Must be text."
L["Not a value this setting accepts."] = "Not a value this setting accepts."
L["Must be at most %d characters."] = "Must be at most %d characters."
L["Must be a color."] = "Must be a color."
L["Must be a position."] = "Must be a position."

-- Why a profile is refused (DB)
L["A profile needs a name."] = "A profile needs a name."
L["There is no profile named \"%s\"."] = "There is no profile named \"%s\"."
L["There is already a profile named \"%s\"."] = "There is already a profile named \"%s\"."
L["The active profile cannot be deleted."] = "The active profile cannot be deleted."
L["The Default profile cannot be deleted."] = "The Default profile cannot be deleted."
L["The Default profile cannot be renamed."] = "The Default profile cannot be renamed."

-- Why a profile string cannot be read (DB)
L["This is not an AeonUI profile string."] = "This is not an AeonUI profile string."
L["This profile string was made by a newer version of AeonUI."] =
	"This profile string was made by a newer version of AeonUI."
L["This profile string is damaged."] = "This profile string is damaged."

-- The tooltip of the minimap button and of the addon compartment entry: each click, beside what it opens (Launcher)
L["Left Click"] = "Left Click"
L["Right Click"] = "Right Click"

-- Chat messages (EditMode)
L["Edit mode is paused until combat ends."] = "Edit mode is paused until combat ends."

-- A mover's position: the frame's point, the screen's point and the offsets (EditMode)
L["%s to %s  %s, %s"] = "%s to %s  %s, %s"

-- The toolbar's count of moved frames that are not saved, and its text when there is none (EditMode)
L["%d unsaved"] = "%d unsaved"
L["Saved"] = "Saved"

-- The toolbar's controls (EditMode)
L["Grid Size"] = "Grid Size"
L["Snap"] = "Snap"
L["Outline"] = "Outline"

-- The rows of the selected mover's popup: the frame's point, the screen's point, the offsets and the size (EditMode)
L["Point"] = "Point"
L["To"] = "To"
L["X"] = "X"
L["Y"] = "Y"
L["Width"] = "Width"
L["Height"] = "Height"

-- A frame's position as one setting (settings pages)
L["Position"] = "Position"

-- The General page's first tab and header, and its rows that the client has no word for (General)
L["Look"] = "Look"
L["Borders"] = "Borders"
L["Forever and Thin Color"] = "Forever and Thin Color"
L["Shadow"] = "Shadow"

-- The tooltips of the two color rows and of a frame's own Border row (General)
L["Tints the 1 Pixel and 2 Pixels borders."] = "Tints the 1 Pixel and 2 Pixels borders."
L["Tints the Forever and Thin borders."] = "Tints the Forever and Thin borders."
L["Default follows the border chosen for every frame."] = "Default follows the border chosen for every frame."

-- The border styles (General)
L["1 Pixel"] = "1 Pixel"
L["2 Pixels"] = "2 Pixels"

-- The tag at the bottom of the screen, with what is in test mode (Test)
L["Test Mode: %s"] = "Test Mode: %s"

-- What the tag names while Outline has every frame in test mode (EditMode)
L["All Frames"] = "All Frames"
