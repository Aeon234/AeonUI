local AUI = select(2, ...)

-- A button's narrowest width, and what its text keeps free on both sides together, in units.
local BUTTON_WIDTH = 96
local BUTTON_PADDING = 16

-- How tall a slider is, in units. Its art is 19 tall and in the middle.
local SLIDER_HEIGHT = 20

-- A number box's size, in units. Its art is 20 tall.
local NUMBER_WIDTH = 60
local NUMBER_HEIGHT = 20

-- How far a dialog's title lies under its top edge, and its close button inside its top right corner, in units.
local TITLE_OFFSET = 16
local CLOSE_OFFSET = 4

-- The nine points, in the order the dropdowns of a position list them.
local POINTS = { "TOPLEFT", "TOP", "TOPRIGHT", "LEFT", "CENTER", "RIGHT", "BOTTOMLEFT", "BOTTOM", "BOTTOMRIGHT" }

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
---@return Frame dialog
---@return FontString title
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

	return dialog, text
end

---Creates the strip along a frame's top edge that moves the frame while it is dragged. The frame is movable, and the
---client saves no place for it.
---@param frame Frame
---@param height number how tall the strip is, in units
function Controls:Handle(frame, height)
	local handle = CreateFrame("Frame", nil, frame)

	local function Stop()
		frame:StopMovingOrSizing()
	end

	handle:SetPoint("TOPLEFT")
	handle:SetPoint("TOPRIGHT")
	handle:SetHeight(height)
	handle:EnableMouse(true)
	handle:RegisterForDrag("LeftButton")
	handle:SetScript("OnDragStart", function()
		frame:StartMoving()
		-- The client would otherwise save the place and restore it at the next login.
		frame:SetUserPlaced(false)
	end)
	handle:SetScript("OnDragStop", Stop)
	-- A frame may be hidden while it is dragged.
	handle:SetScript("OnHide", Stop)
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
---@param bare boolean? without the value at the right, for a slider with a number box beside it
---@return MinimalSliderWithSteppersTemplate
function Controls:Slider(parent, setting, onChange, bare)
	local min, max, step = setting.min, setting.max, setting.step
	---@cast min -nil
	---@cast max -nil
	---@cast step -nil
	local slider = CreateFrame("Frame", nil, parent, "MinimalSliderWithSteppersTemplate")
	local right = MinimalSliderWithSteppersMixin.Label.Right

	slider:SetHeight(SLIDER_HEIGHT)
	slider:Init(min, min, max, (max - min) / step, bare and {} or { [right] = CreateMinimalSliderFormatter(right) })
	slider:RegisterCallback(MinimalSliderWithSteppersMixin.Event.OnValueChanged, function(_, value)
		onChange(value)
	end, slider)

	return slider
end

---Creates a dropdown that lists texts and shows the chosen one. The caller places it and sets its width, and calls its
---`Update` after the value has changed in another way, or its `GenerateMenu` after the list has.
---@param parent Frame
---@param choices string[] read each time the menu opens, so the caller may change the list
---@param getValue fun(): string? called at once, and each time the dropdown shows its value; nil while none is chosen
---@param onChange fun(value: string)
---@param names table<string, string>? what the choices are called in the list; a choice without a name is its own
---@return DropdownButton
function Controls:Dropdown(parent, choices, getValue, onChange, names)
	local dropdown = CreateFrame("DropdownButton", nil, parent, "WowStyle1DropdownTemplate")

	local function IsSelected(choice)
		return choice == getValue()
	end

	-- Returns nothing, so the client closes the menu as it does by default.
	local function Choose(choice)
		onChange(choice)
	end

	dropdown:SetupMenu(function(_, menu)
		for _, choice in ipairs(choices) do
			menu:CreateRadio(names and names[choice] or choice, IsSelected, Choose, choice)
		end
	end)

	return dropdown
end

---Creates a box for a whole number, which may be negative. Enter takes what is typed. Anything that is not a whole
---number, Escape and a lost focus bring the value back. The caller places it, and shows a value with `SetText`.
---@param parent Frame
---@param getValue fun(): number
---@param onChange fun(value: number) may take another value than the one typed; the box then shows that one
---@return EditBox
function Controls:NumberBox(parent, getValue, onChange)
	local box = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")

	box:SetSize(NUMBER_WIDTH, NUMBER_HEIGHT)
	box:SetAutoFocus(false)
	box:SetScript("OnEnterPressed", function()
		local digits = box:GetText():match("^%s*([+-]?%d+)%s*$")

		if digits then
			onChange(tonumber(digits) --[[@as number]])
		end

		box:ClearFocus()
	end)
	-- The template clears the focus on Escape.
	box:HookScript("OnEditFocusLost", function()
		box:SetText(tostring(getValue()))
	end)
	box:HookScript("OnHide", box.ClearFocus)

	return box
end

---Creates the four controls of a position: a dropdown for each point and a box for each offset. The caller places them.
---@param parent Frame
---@param getPosition fun(): table returns `{ point, relativePoint, x, y }`
---@param onAnchor fun(point: string, relativePoint: string)
---@param onOffsets fun(x: number, y: number)
---@return DropdownButton point
---@return DropdownButton relativePoint
---@return EditBox x
---@return EditBox y
function Controls:Position(parent, getPosition, onAnchor, onOffsets)
	local point = self:Dropdown(parent, POINTS, function()
		return getPosition()[1]
	end, function(value)
		onAnchor(value, getPosition()[2])
	end)
	local relativePoint = self:Dropdown(parent, POINTS, function()
		return getPosition()[2]
	end, function(value)
		onAnchor(getPosition()[1], value)
	end)
	local x = self:NumberBox(parent, function()
		return getPosition()[3]
	end, function(value)
		onOffsets(value, getPosition()[4])
	end)
	local y = self:NumberBox(parent, function()
		return getPosition()[4]
	end, function(value)
		onOffsets(getPosition()[3], value)
	end)

	return point, relativePoint, x, y
end
