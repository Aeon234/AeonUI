---@class AUIOptions
---@field Rows AUIOptionsRows
---@field RowMixin AUIOptionsRow
---@field PageMixin AUIOptionsPage
---@field Designer AUIOptionsDesigner
---@field Sidebar AUIOptionsSidebar
---@field Search AUIOptionsSearch
---@field Profiles AUIPage the window's own page; it names no group and is not in the base's list
---@field Window AUIOptionsWindow

---@type AUI, AUIOptions
local AUI, Options = AeonUI, select(2, ...)

local L = AUI.L
local Controls = AUI.Controls
local Geometry = AUI.Geometry
local Pixel = AUI.Pixel
local Schema = AUI.Schema
local Store = AUI.Store

-- A row's height, in units.
local HEIGHT = 26

-- A section's header: its height, and where its text starts from its top left corner, in units.
local HEADER_HEIGHT = 45
local HEADER_LEFT = 7
local HEADER_TOP = 16

-- Where a row's label starts, from its left edge; and where its reset icon and its control start, from its middle. In
-- units.
local LABEL_LEFT = 37
local RESET_LEFT = -104
local CONTROL_LEFT = -80

local RESET_SIZE = 16

-- How wide a slider is, with its two buttons, and each dropdown of a position is, in units.
local SLIDER_WIDTH = 200
local POINT_WIDTH = 116

-- What lies between two parts of one control, and what a box's art takes at its left beyond its own width, in units.
local GAP = 5
local BOX_ART = 5

-- What a text area's box keeps free at the right for the scroll bar, in units.
local TEXT_SCROLL_BAR = 18

-- A color's swatch: its size, and how wide the black line around its color is, in units.
local SWATCH_WIDTH = 46
local SWATCH_HEIGHT = 20
local SWATCH_LINE = 1
-- Half a step of a color's 255 levels: two colors nearer than that in every part are the same color.
local COLOR_STEP = 1 / 510

-- How wide a choice's dropdown and a name's box are, and how tall the box is, in units.
local CHOICE_WIDTH = 200
local NAME_WIDTH = 195
local NAME_HEIGHT = 20

-- The side of the picture before a choice's name, in units, and the size a picture's file is taken to have where the
-- client is told the part of it in pixels.
local PICTURE_SIZE = 16
local PICTURE_FILE = 4096

-- How tall a string's list may be before it scrolls, and the size its choices are shown at in their own face, in units.
local LIST_HEIGHT = 400
local FACE_SIZE = 12

-- A choice's texture sample behind its name: how opaque it is, where it starts right of the entry's mark and what it
-- keeps free of the entry's other edges, in units. The menu gives every entry the widest one's width.
local SAMPLE_ALPHA = 0.6
local SAMPLE_LEFT = 18
local SAMPLE_INSET = 2

-- The chosen texture's sample behind the closed dropdown's name: where it starts from the dropdown's top left corner,
-- and how far above the arrow's bottom edge it ends, at the arrow's left edge. In units.
local CHOSEN_LEFT = 6
local CHOSEN_TOP = 4
local CHOSEN_BOTTOM = 9

---What every row of a page shares, and the controls of the rows that are no settings: those of the Profiles page.
---@class AUIOptionsRows
---@field spacing number what lies between two rows, in units
---@field nameLetters integer how many letters a profile's name may have
---@field offAlpha number a grayed row's alpha
---@field titleLeft number where a page's title lies from the page area's top left corner, in units
---@field titleTop number
---@field rowsTop number how far under the page area's top edge the first row of a page without tabs starts, in units
---@field markAlpha number how white the band behind a marked row is
local Rows = {
	spacing = 9,
	nameLetters = 30,
	offAlpha = 0.45,
	titleLeft = 7,
	titleTop = 22,
	rowsTop = 62,
	markAlpha = 0.08,
}
Options.Rows = Rows

---Gives a frame a row's height and its label at the left. The caller places the frame and gives it a width.
---@param row Frame
---@param text string
---@return FontString
function Rows:Label(row, text)
	local label = row:CreateFontString(nil, "ARTWORK", "GameFontNormal")

	row:SetHeight(HEIGHT)
	label:SetPoint("LEFT", LABEL_LEFT, 0)
	label:SetPoint("RIGHT", row, "CENTER", RESET_LEFT - GAP, 0)
	label:SetJustifyH("LEFT")
	label:SetWordWrap(false)
	label:SetText(text)

	return label
end

---Gives a frame a section header's height and its text. The caller places the frame and gives it a width.
---@param row Frame
---@param text string
function Rows:Header(row, text)
	local header = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightLarge")

	row:SetHeight(HEADER_HEIGHT)
	header:SetPoint("TOPLEFT", HEADER_LEFT, -HEADER_TOP)
	header:SetText(text)
end

---Creates a checkbox where a row's control starts.
---@param row Frame
---@param onChange fun(checked: boolean) runs for a click, not for `SetChecked`
---@return CheckButton
function Rows:Check(row, onChange)
	local checkbox = Controls:Checkbox(row, onChange)

	checkbox:SetPoint("LEFT", row, "CENTER", CONTROL_LEFT, 0)

	return checkbox
end

---Creates a dropdown where a row's control starts. The caller calls its `GenerateMenu` after the list has changed, which
---shows the value from the new list.
---@param row Frame
---@param choices string[] read each time the menu opens
---@param getValue fun(): string? nil while none is chosen
---@param onChange fun(value: string)
---@param names table<string, string>? what the choices are called in the list
---@return DropdownButton
function Rows:Choice(row, choices, getValue, onChange, names)
	local dropdown = Controls:Dropdown(row, choices, getValue, onChange, names)

	dropdown:SetPoint("LEFT", row, "CENTER", CONTROL_LEFT, 0)
	dropdown:SetWidth(CHOICE_WIDTH)

	return dropdown
end

---Creates a button where a row's control starts, or right of the control the row already has.
---@param row Frame
---@param text string
---@param onClick fun()
---@param after Region? the row's other control
---@return Button
function Rows:Action(row, text, onClick, after)
	local button = Controls:Button(row, text, onClick)

	if after then
		button:SetPoint("LEFT", after, "RIGHT", GAP, 0)
	else
		button:SetPoint("LEFT", row, "CENTER", CONTROL_LEFT, 0)
	end

	return button
end

---Creates a text box for a profile's name where a row's control starts. Enter and Escape give the keyboard back.
---@param row Frame
---@param onChange fun(name: string) runs for every change, also one made by `SetText`, with the text trimmed
---@return EditBox
function Rows:Name(row, onChange)
	local box = CreateFrame("EditBox", nil, row, "InputBoxTemplate")

	box:SetSize(NAME_WIDTH, NAME_HEIGHT)
	box:SetPoint("LEFT", row, "CENTER", CONTROL_LEFT + BOX_ART, 0)
	box:SetAutoFocus(false)
	box:SetMaxLetters(self.nameLetters)
	-- The template clears the focus on Escape.
	box:SetScript("OnEnterPressed", box.ClearFocus)
	box:SetScript("OnTextChanged", function()
		onChange(strtrim(box:GetText()))
	end)
	box:HookScript("OnHide", box.ClearFocus)

	return box
end

---The client's text area: a scroll frame around a box of many lines.
---@class AUIOptionsTextArea : ScrollFrame
---@field EditBox EditBox
---@field CharCount FontString the template's count of the letters left

---Creates a text area that fills a frame from where a row's label starts to its right edge. The caller gives the frame
---its height. Escape gives the keyboard back. Nothing of it runs per frame.
---@param row Frame
---@return EditBox box holds the text
function Rows:Text(row)
	local area = CreateFrame("ScrollFrame", nil, row, "InputScrollFrameTemplate") --[[@as AUIOptionsTextArea]]
	local box = area.EditBox

	area:SetPoint("TOPLEFT", LABEL_LEFT, 0)
	area:SetPoint("BOTTOMRIGHT")
	area.CharCount:Hide()
	-- The template gives the box its width as it loads, before the area has one.
	area:SetScript("OnSizeChanged", function(_, width)
		box:SetWidth(width - TEXT_SCROLL_BAR)
	end)
	-- The template brings the cursor into view from a script that runs every frame. Here that is done as the cursor
	-- moves, after the template has noted where it is; a changed text does it through the template's own script.
	box:SetScript("OnUpdate", nil)
	box:HookScript("OnCursorChanged", function()
		ScrollingEdit_OnUpdate(box, 0, area)
	end)
	box:HookScript("OnHide", box.ClearFocus)

	return box
end

---One row of a settings page: a setting's label, its control and a reset icon, which shows while the value differs from
---the default.
---@class AUIOptionsRow : Frame
---@field setting AUISetting
---@field write fun(setting: AUISetting, value: any) writes a value the row's control gave
---@field display fun(value: any) shows a value in the control
---@field controls table[] the parts of the control that take input; each has `SetEnabled`
---@field reset Button
---@field label FontString the row's label; a row of several lines places it on its first
local RowMixin = {}
Options.RowMixin = RowMixin

---Has the page write a value the row's control gave.
---@param row AUIOptionsRow
---@param value any
local function Write(row, value)
	row.write(row.setting, value)
end

---@param row AUIOptionsRow
---@param text string
---@param after Region the part the text follows
---@return FontString
local function CreatePartLabel(row, text, after)
	local label = row:CreateFontString(nil, "ARTWORK", "GameFontHighlight")

	label:SetPoint("LEFT", after, "RIGHT", GAP, 0)
	label:SetText(text)

	return label
end

---One function per kind. Each creates the row's control and returns the function that shows a value in it.
---@type table<string, fun(row: AUIOptionsRow): fun(value: any)>
local BUILDERS = {}

BUILDERS.boolean = function(row)
	local checkbox = Controls:Checkbox(row, function(checked)
		Write(row, checked)
	end)

	checkbox:SetPoint("LEFT", row, "CENTER", CONTROL_LEFT, 0)
	row.controls = { checkbox }

	return function(value)
		checkbox:SetChecked(value)
	end
end

BUILDERS.number = function(row)
	local setting = row.setting

	-- The slider also reports a value it was given.
	local function Take(value)
		if value ~= Store:Get(setting) then
			Write(row, value)
		end
	end

	local slider = Controls:Slider(row, setting, Take, true)
	local box = Controls:NumberBox(row, function()
		return Store:Get(setting)
	end, function(value)
		Take(math.max(setting.min or value, math.min(setting.max or value, value)))
	end)

	slider:SetPoint("LEFT", row, "CENTER", CONTROL_LEFT, 0)
	slider:SetWidth(SLIDER_WIDTH)
	box:SetPoint("LEFT", slider, "RIGHT", GAP + BOX_ART, 0)
	row.controls = { slider, box }

	return function(value)
		slider:SetValue(value)
		box:SetText(value)
	end
end

---Returns the names of a choice's values, each after its picture, which is the client's texture markup.
---@param setting AUISetting a choice
---@param picture fun(value: string): string|number, boolean, number[]? the setting's `picture`
---@return table<string, string>
local function PictureNames(setting, picture)
	local names, given = {}, setting.names

	for _, value in ipairs(setting.values --[[@as string[] ]]) do
		local asset, isAtlas, coords = picture(value)
		local markup

		if isAtlas then
			markup = CreateAtlasMarkup(asset --[[@as string]], PICTURE_SIZE, PICTURE_SIZE)
		elseif coords then
			markup = CreateTextureMarkup(
				asset,
				PICTURE_FILE,
				PICTURE_FILE,
				PICTURE_SIZE,
				PICTURE_SIZE,
				coords[1],
				coords[2],
				coords[3],
				coords[4]
			)
		else
			markup = CreateSimpleTextureMarkup(asset, PICTURE_SIZE)
		end

		names[value] = markup .. " " .. (given and given[value] or value)
	end

	return names
end

BUILDERS.choice = function(row)
	local setting = row.setting
	local picture = setting.picture
	local dropdown = Rows:Choice(row, setting.values --[[@as string[] ]], function()
		return Store:Get(setting)
	end, function(value)
		Write(row, value)
	end, picture and PictureNames(setting, picture) or setting.names)

	row.controls = { dropdown }

	return function()
		dropdown:Update()
	end
end

-- The font objects the lists' choices are shown in, by font file. A menu's text takes a font object and no file.
---@type table<string, Font>
local faces = {}
local faceCount = 0

---Returns a font object of a file, made on the first request and kept. For a file the client cannot load it has no
---font, and the menu's own shows.
---@param file string
---@return Font
local function Face(file)
	local font = faces[file]

	if not font then
		faceCount = faceCount + 1
		font = CreateFont("AeonUIOptionsFace" .. faceCount)
		faces[file] = font

		-- `SetFont` raises an error for a file the client cannot load.
		if not pcall(font.SetFont, font, file, FACE_SIZE, "") then
			font:SetFontObject(GameFontHighlight)
		end
	end

	return font
end

---Gives a texture its image.
---@param texture Texture
---@param asset string|number a file or an atlas
---@param isAtlas boolean?
---@param coords number[]? the part of a file: its left, right, top and bottom; the whole file without
function Rows:SetArt(texture, asset, isAtlas, coords)
	if isAtlas then
		texture:SetAtlas(asset --[[@as string]])
	else
		texture:SetTexture(asset)

		-- The whole file also after an atlas, which is a part of its file.
		if coords then
			texture:SetTexCoord(coords[1], coords[2], coords[3], coords[4])
		else
			texture:SetTexCoord(0, 1, 0, 1)
		end
	end
end

---Draws a choice's texture behind its name in a menu entry. The menu takes the texture back as it closes.
---@param button table the menu's entry
---@param asset string|number a file or an atlas
---@param isAtlas boolean?
local function ShowSample(button, asset, isAtlas)
	local sample = button:AttachTexture()

	Rows:SetArt(sample, asset, isAtlas)
	sample:SetDrawLayer("BACKGROUND")
	sample:SetAlpha(SAMPLE_ALPHA)
	sample:SetPoint("TOPLEFT", SAMPLE_LEFT, -SAMPLE_INSET)
	sample:SetPoint("BOTTOMRIGHT", -SAMPLE_INSET, SAMPLE_INSET)
end

---A string without a list: a text box from where a row's control starts to the row's right end. The text is written
---as the box loses focus, which Enter makes it do; Escape shows the stored text again. While the box has focus the row
---leaves what is typed in it alone. A text the store refuses is replaced by the stored one.
---@param row AUIOptionsRow
---@return fun(value: string)
local function BuildTextBox(row)
	local setting = row.setting
	local box = CreateFrame("EditBox", nil, row, "InputBoxTemplate")

	box:SetHeight(NAME_HEIGHT)
	box:SetPoint("LEFT", row, "CENTER", CONTROL_LEFT + BOX_ART, 0)
	box:SetPoint("RIGHT", row, "RIGHT", -GAP, 0)
	box:SetAutoFocus(false)

	if setting.maxLength then
		box:SetMaxLetters(setting.maxLength)
	end

	box:SetScript("OnEnterPressed", box.ClearFocus)
	box:SetScript("OnEscapePressed", function()
		box:SetText(Store:Get(setting))
		box:ClearFocus()
	end)
	box:HookScript("OnEditFocusLost", function()
		if box:GetText() ~= Store:Get(setting) then
			Write(row, box:GetText())
		end
	end)
	box:HookScript("OnHide", box.ClearFocus)
	row.controls = { box }

	return function(value)
		if not box:HasFocus() then
			box:SetText(value)
			box:SetCursorPosition(0)
		end
	end
end

-- A string with a list: a dropdown of what the list holds as it opens, which scrolls when it is long. With a face,
-- each choice is shown in its own font. With a sample, each is shown over its texture, and so is the chosen one's name
-- on the closed dropdown. The base's dropdown hands out neither its menu nor its entries, which this one needs for all
-- three.
BUILDERS.string = function(row)
	local setting = row.setting
	local list, face, sample = setting.list, setting.face, setting.sample

	if not list then
		return BuildTextBox(row)
	end

	local dropdown = CreateFrame("DropdownButton", nil, row, "WowStyle1DropdownTemplate")

	local function IsSelected(choice)
		return choice == Store:Get(setting)
	end

	-- Returns nothing, so the client closes the menu as it does by default.
	local function Choose(choice)
		Write(row, choice)
	end

	dropdown:SetupMenu(function(_, menu)
		menu:SetScrollMode(LIST_HEIGHT)

		for _, choice in ipairs(list()) do
			local radio = menu:CreateRadio(choice, IsSelected, Choose, choice)

			if face then
				radio:AddInitializer(function(button)
					-- The menu has fitted the entry to its name in its own font.
					button.fontString:SetFontObject(Face(face(choice)))
					button.fontString:SetTextToFit(choice)
				end)
			end

			if sample then
				radio:AddInitializer(function(button)
					local asset, isAtlas = sample(choice)

					if asset then
						ShowSample(button, asset, isAtlas)
					end
				end)
			end
		end
	end)
	dropdown:SetPoint("LEFT", row, "CENTER", CONTROL_LEFT, 0)
	dropdown:SetWidth(CHOICE_WIDTH)
	row.controls = { dropdown }

	-- The chosen texture, between the dropdown's art and its name.
	local chosen

	if sample then
		chosen = dropdown:CreateTexture(nil, "ARTWORK")
		chosen:SetAlpha(SAMPLE_ALPHA)
		chosen:SetPoint("TOPLEFT", CHOSEN_LEFT, -CHOSEN_TOP)
		chosen:SetPoint("BOTTOMRIGHT", dropdown.Arrow, "BOTTOMLEFT", 0, CHOSEN_BOTTOM)
	end

	return function(value)
		-- A name that is not in the list, as one from another computer, still shows.
		dropdown:SetDefaultText(value)
		dropdown:Update()

		if chosen and sample then
			local asset, isAtlas = sample(value)

			if asset then
				Rows:SetArt(chosen, asset, isAtlas)
			end

			chosen:SetShown(asset ~= nil)
		end
	end
end

-- A swatch in the setting's color. A click opens the client's color picker, which writes each color it is moved to;
-- its Cancel writes the color the picker opened with.
-- shortcut: three parts, so a color with an alpha would lose it; hand the picker `hasOpacity` when a setting has one
BUILDERS.color = function(row)
	local setting = row.setting
	local swatch = CreateFrame("Button", nil, row)
	local line = swatch:CreateTexture(nil, "BACKGROUND")
	local color = swatch:CreateTexture(nil, "ARTWORK")

	swatch:SetSize(SWATCH_WIDTH, SWATCH_HEIGHT)
	swatch:SetPoint("LEFT", row, "CENTER", CONTROL_LEFT, 0)
	line:SetAllPoints()
	line:SetColorTexture(0, 0, 0)
	color:SetPoint("TOPLEFT", SWATCH_LINE, -SWATCH_LINE)
	color:SetPoint("BOTTOMRIGHT", -SWATCH_LINE, SWATCH_LINE)
	swatch:SetScript("OnClick", function()
		local value = Store:Get(setting)

		ColorPickerFrame:SetupColorPickerAndShow({
			r = value[1],
			g = value[2],
			b = value[3],
			hasOpacity = false,
			swatchFunc = function()
				local r, g, b = ColorPickerFrame:GetColorRGB()
				local now = Store:Get(setting)

				-- The picker also reports the color it opens with, which may come back rounded.
				if math.max(math.abs(r - now[1]), math.abs(g - now[2]), math.abs(b - now[3])) > COLOR_STEP then
					Write(row, { r, g, b })
				end
			end,
			cancelFunc = function(previous)
				Write(row, { previous.r, previous.g, previous.b })
			end,
		})
	end)
	row.controls = { swatch }

	return function(value)
		color:SetColorTexture(value[1], value[2], value[3])
	end
end

---Returns the size of the frame or column of frames a position setting places, in layout pixels, from the mover its
---feature has registered.
---@param position AUISetting
---@return number? width nil when no running feature has a mover for the setting
---@return number? height
local function FindSize(position)
	for _, feature in ipairs(AUI.Features.list) do
		for _, spec in ipairs(feature.owner.movers) do
			if spec.position == position then
				return AUI.EditMode:Size(spec)
			end
		end
	end
end

---Returns how far under a row's top edge the middle of one of its lines lies, as a negative offset.
---@param line integer
---@return number
local function LineY(line)
	return -(HEIGHT / 2 + (line - 1) * (HEIGHT + Rows.spacing))
end

---Places a label on one of a row's lines, between the bounds a one-line row's label has.
---@param label FontString
---@param row Frame
---@param line integer
local function PlaceLabel(label, row, line)
	local y = LineY(line)

	label:ClearAllPoints()
	label:SetPoint("LEFT", row, "TOPLEFT", LABEL_LEFT, y)
	label:SetPoint("RIGHT", row, "TOP", RESET_LEFT - GAP, y)
end

-- A position is one row of three lines: its anchor, then each offset with a slider and a box.
BUILDERS.position = function(row)
	local setting = row.setting
	-- What each offset's slider reads of a setting. shortcut: the bounds are the screen's as the row is built; rebuild
	-- them if a resolution change is ever seen to matter.
	local screenWidth = math.floor(Pixel:LayoutWidth() + 0.5)
	local limits = {
		[3] = { min = -screenWidth, max = screenWidth, step = 1 },
		[4] = { min = -Pixel.layoutHeight, max = Pixel.layoutHeight, step = 1 },
	}
	-- Set while the sliders are given the stored offsets. A slider reports a value it was given, and cannot hold one
	-- outside its bounds. That value is not the user's and is not written.
	local showing = false

	local function GetPosition()
		return Store:Get(setting)
	end

	---@param index integer where the offset is in a position: 3 for X, 4 for Y
	---@return MinimalSliderWithSteppersTemplate
	local function CreateSlider(index)
		return Controls:Slider(row, limits[index] --[[@as AUISetting]], function(value)
			if showing then
				return
			end

			local position = GetPosition()
			local new = { position[1], position[2], position[3], position[4] }

			new[index] = value
			Write(row, new)
		end, true)
	end

	local point, relativePoint, x, y = Controls:Position(row, GetPosition, function(newPoint, newRelativePoint)
		local position = GetPosition()
		local newX, newY = position[3], position[4]
		local width, height = FindSize(setting)

		-- The frame stays where it is and its offsets change, as in edit mode. Without a mover its size is not known,
		-- and the offsets are kept.
		if width and height then
			newX, newY = Geometry:Reanchor(position, newPoint, newRelativePoint, width, height, Pixel:LayoutWidth())
		end

		Write(row, { newPoint, newRelativePoint, newX, newY })
	end, function(newX, newY)
		local position = GetPosition()

		-- A typed offset is held inside its slider's bounds. The other one is kept as it is stored.
		if newX ~= position[3] then
			newX = math.max(limits[3].min, math.min(limits[3].max, newX))
		end

		if newY ~= position[4] then
			newY = math.max(limits[4].min, math.min(limits[4].max, newY))
		end

		Write(row, { position[1], position[2], newX, newY })
	end)
	local xSlider, ySlider = CreateSlider(3), CreateSlider(4)

	row.label:SetText(L["Anchor"])
	PlaceLabel(row.label, row, 1)
	PlaceLabel(Rows:Label(row, L["X Offset"]), row, 2)
	PlaceLabel(Rows:Label(row, L["Y Offset"]), row, 3)
	row:SetHeight(3 * HEIGHT + 2 * Rows.spacing)

	row.reset:ClearAllPoints()
	row.reset:SetPoint("LEFT", row, "TOP", RESET_LEFT, LineY(1))

	point:SetPoint("LEFT", row, "TOP", CONTROL_LEFT, LineY(1))
	point:SetWidth(POINT_WIDTH)
	relativePoint:SetPoint("LEFT", CreatePartLabel(row, L["To"], point), "RIGHT", GAP, 0)
	relativePoint:SetWidth(POINT_WIDTH)

	xSlider:SetPoint("LEFT", row, "TOP", CONTROL_LEFT, LineY(2))
	xSlider:SetWidth(SLIDER_WIDTH)
	x:SetPoint("LEFT", xSlider, "RIGHT", GAP + BOX_ART, 0)
	ySlider:SetPoint("LEFT", row, "TOP", CONTROL_LEFT, LineY(3))
	ySlider:SetWidth(SLIDER_WIDTH)
	y:SetPoint("LEFT", ySlider, "RIGHT", GAP + BOX_ART, 0)
	row.controls = { point, relativePoint, xSlider, x, ySlider, y }

	return function(value)
		point:Update()
		relativePoint:Update()
		showing = true
		xSlider:SetValue(value[3])
		ySlider:SetValue(value[4])
		showing = false
		x:SetText(value[3])
		y:SetText(value[4])
	end
end

---Shows a row's tooltip: the setting's label over its description.
---@param row AUIOptionsRow
local function ShowTip(row)
	local setting = row.setting

	-- The row is as wide as the page, so the tooltip is held at the cursor.
	GameTooltip:SetOwner(row, "ANCHOR_CURSOR_RIGHT")
	GameTooltip_SetTitle(GameTooltip, setting.label)
	GameTooltip_AddNormalLine(GameTooltip, setting.tip, true)
	GameTooltip:Show()
end

---@param reset Button
local function ShowResetTip(reset)
	GameTooltip:SetOwner(reset, "ANCHOR_RIGHT")
	GameTooltip:SetText(RESET_TO_DEFAULT)
	GameTooltip:Show()
end

---Creates the row's parts for a setting. The caller places the row and gives it a width.
---@param setting AUISetting one of a declared tree, of a kind that has a row
---@param write fun(setting: AUISetting, value: any) writes a value and has the row shown again
function RowMixin:Init(setting, write)
	local build = BUILDERS[setting.kind]

	if not build then
		error(("AeonUI: there is no settings row for the kind %s."):format(setting.kind))
	end

	local reset = CreateFrame("Button", nil, self)

	self.setting, self.write, self.reset = setting, write, reset
	self.label = Rows:Label(self, setting.label --[[@as string]])

	reset:SetSize(RESET_SIZE, RESET_SIZE)
	reset:SetPoint("LEFT", self, "CENTER", RESET_LEFT, 0)
	reset:SetNormalAtlas("common-icon-undo")
	reset:SetHighlightAtlas("common-icon-undo", "ADD")
	reset:SetScript("OnEnter", ShowResetTip)
	reset:SetScript("OnLeave", GameTooltip_Hide)
	reset:SetScript("OnClick", function()
		Write(self, setting.default)
	end)

	self.display = build(self)

	-- A grayed row keeps its tooltip, which may say why it is gray.
	if setting.tip then
		self:SetScript("OnEnter", ShowTip)
		self:SetScript("OnLeave", GameTooltip_Hide)
		-- The two scripts turn the frame's whole mouse on.
		self:SetMouseClickEnabled(false)
	end
end

---Shows the setting's value, and the reset icon while that is not the default. A row that is not enabled is grayed and
---takes no input.
---@param enabled boolean
function RowMixin:Refresh(enabled)
	local setting = self.setting
	local value = Store:Get(setting)

	self.display(value)
	self.reset:SetShown(not Schema:Equal(value, setting.default))
	self.reset:SetEnabled(enabled)
	self:SetAlpha(enabled and 1 or Rows.offAlpha)

	for _, control in ipairs(self.controls) do
		control:SetEnabled(enabled)
	end
end
