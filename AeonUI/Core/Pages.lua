local AUI = select(2, ...)

---A section's header among the rows of a tab or a page: text over the rows that follow it, up to the next header.
---@class AUIPageHeader
---@field header string
---@field gate AUISetting? a boolean setting of that section; while it is off, the section's other rows are grayed. Such a
---section has a switch of its own, and neither the page's gate nor the tab's reaches its rows

---One thing the designer of a tab shows on its drawing of a frame, selects and moves: a text, which has `GetRegion`, or
---an icon, which has `icon` and `size`.
---@class AUIDesignerElement
---@field label string
---@field enabled AUISetting a boolean; while it is off, the element is not drawn and its rows are grayed
---@field position AUISetting a position against the frame the drawing shows
---@field width AUISetting? a number: the width of the box the element is cut in, 0 for none
---@field size AUISetting? a number: the side of an icon, in units
---@field line integer? the line of the strip the element's entry is on; the first without one
---@field rows AUISetting[] the settings shown for the element while it is selected, from the top
---@field GetRegion (fun(): FontString?)? a text on the real frame, whose look the drawing copies; nil while it has none
---@field icon (fun(): string|number, boolean, number[]?)? what an icon is drawn from: a file, or an atlas with true,
---and the part of a file

---What a tab with a designer shows in place of rows.
---@class AUIDesignerSpec
---@field GetSize fun(): number, number the size of the bordered frame the drawing shows, in units; the elements are
---placed against what its border leaves of it
---@field GetBorder (fun(): string?)? the border style the frame follows; the default's without one
---@field GetBar (fun(): StatusBar?, (string|number)?)? the bar on the real frame, whose color and value the drawing
---copies, and the file or the atlas of its fill; nothing while the frame has none
---@field elements AUIDesignerElement[]

---One tab of a settings page.
---@class AUIPageTab
---@field id string kept as the tab last shown; pages of a kind share their ids, so the tab carries over between them
---@field label string
---@field gate AUISetting? a boolean setting of `rows`; while it is off, the tab's other rows are grayed
---@field rows (AUISetting|AUIPageHeader)[] one row each, from the top
---@field designer AUIDesignerSpec? the settings window draws a designer under the tab's rows

---A settings page, declared by the feature or the settings group it belongs to. It has either tabs or rows.
---@class AUIPage
---@field id string the id of the feature or of the group
---@field group string the name of the sidebar group the page is listed in
---@field label string
---@field glyph string the atlas drawn beside the label in the sidebar
---@field gate AUISetting? a boolean setting; while it is off, every other row of the page is grayed, but for those of a
---section with a gate of its own
---@field test string[]? the ids of the features the page puts in test mode while it is open
---@field tabs AUIPageTab[]?
---@field rows (AUISetting|AUIPageHeader)[]? one row each, from the top

---The settings pages that were declared, in the order they were added. The base reads none of them: the
---settings window builds its sidebar and its pages from the list.
---@class AUIPages
---@field list AUIPage[]
local Pages = { list = {} }
AUI.Pages = Pages

---Adds a page. Creates no frame.
---@param page AUIPage
function Pages:Add(page)
	self.list[#self.list + 1] = page
end
