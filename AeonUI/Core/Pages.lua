local AUI = select(2, ...)

---One tab of a settings page.
---@class AUIPageTab
---@field id string kept as the tab last shown; pages of a kind share their ids, so the tab carries over between them
---@field label string
---@field gate AUISetting? a boolean setting of `rows`; while it is off, the tab's other rows are grayed
---@field rows AUISetting[] one row each, from the top

---A settings page, declared by the feature it belongs to. It has either tabs or rows.
---@class AUIPage
---@field id string the feature's id
---@field group string the name of the sidebar group the page is listed in
---@field label string
---@field glyph string the atlas drawn beside the label in the sidebar
---@field gate AUISetting? a boolean setting; while it is off, every other row of the page is grayed
---@field test string[]? the ids of the features the page puts in test mode while it is open
---@field tabs AUIPageTab[]?
---@field rows AUISetting[]? one row each, from the top

---The settings pages the features have declared, in the order they were added. The base reads none of them: the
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
