local AUI = select(2, ...)

-- A button's narrowest width, and what its text keeps free on both sides together, in units.
local BUTTON_WIDTH = 96
local BUTTON_PADDING = 16

-- How tall a slider is, in units. Its art is 19 tall and in the middle.
local SLIDER_HEIGHT = 20

-- How far a dialog's title lies under its top edge, and its close button inside its top right corner, in units.
local TITLE_OFFSET = 16
local CLOSE_OFFSET = 4

---The controls AeonUI's windows share, made from the client's own templates. Each call creates a new one.
---@class AUIControls
local Controls = {}
AUI.Controls = Controls

---Creates a window with the client's dialog border, a title and a close button. It takes the mouse, so nothing under it
---is clicked through it. The caller sizes and places it.
---@param name string the frame's global name
---@param parent Frame
---@param title string
---@param onClose fun() runs when the close button is clicked; the dialog does not hide by itself
---@return Frame
function Controls:Dialog(name, parent, title, onClose)
	local dialog = CreateFrame("Frame", name, parent)
	local text = dialog:CreateFontString(nil, "ARTWORK", "GameFontHighlightLarge")
	local close = CreateFrame("Button", nil, dialog, "UIPanelCloseButtonNoScripts")

	CreateFrame("Frame", nil, dialog, "DialogBorderTranslucentTemplate")
	text:SetPoint("TOP", 0, -TITLE_OFFSET)
	text:SetText(title)
	close:SetPoint("TOPRIGHT", -CLOSE_OFFSET, -CLOSE_OFFSET)
	-- The template has a fixed level of its own, far above the dialog's.
	close:SetFrameLevel(dialog:GetFrameLevel() + 2)
	close:SetScript("OnClick", onClose)
	dialog:EnableMouse(true)

	return dialog
end

---Creates a panel button that is wide enough for its text.
---@param parent Frame
---@param text string
---@param onClick fun()
---@return Button
function Controls:Button(parent, text, onClick)
	local button = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")

	button:SetText(text)
	button:SetWidth(math.max(BUTTON_WIDTH, button:GetTextWidth() + BUTTON_PADDING))
	button:SetScript("OnClick", onClick)

	return button
end

---Creates a checkbox without a text. The caller places it.
---@param parent Frame
---@param onChange fun(checked: boolean) runs for a click, not for `SetChecked`
---@return CheckButton
function Controls:Checkbox(parent, onChange)
	local checkbox = CreateFrame("CheckButton", nil, parent, "MinimalCheckboxTemplate")

	checkbox:SetScript("OnClick", function()
		onChange(checkbox:GetChecked())
	end)

	return checkbox
end

---Creates a slider for a number, with a button at each end and its value at the right, outside its bounds. It stands at
---the lowest value until `SetValue`. The caller places it and sets its width.
---@param parent Frame
---@param setting AUISetting one with `min`, `max` and `step`
---@param onChange fun(value: number) runs for every new value, also one given to `SetValue`
---@return MinimalSliderWithSteppersTemplate
function Controls:Slider(parent, setting, onChange)
	local min, max, step = setting.min, setting.max, setting.step
	---@cast min -nil
	---@cast max -nil
	---@cast step -nil
	local slider = CreateFrame("Frame", nil, parent, "MinimalSliderWithSteppersTemplate")
	local right = MinimalSliderWithSteppersMixin.Label.Right

	slider:SetHeight(SLIDER_HEIGHT)
	slider:Init(min, min, max, (max - min) / step, { [right] = CreateMinimalSliderFormatter(right) })
	slider:RegisterCallback(MinimalSliderWithSteppersMixin.Event.OnValueChanged, function(_, value)
		onChange(value)
	end, slider)

	return slider
end
