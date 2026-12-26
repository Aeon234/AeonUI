---@type AUI, AUIOptions
local AUI, Options = AeonUI, select(2, ...)

local Controls = AUI.Controls
local Geometry = AUI.Geometry
local Store = AUI.Store

-- The band the drawing lies in: its height and what it keeps free around the frame, in units, and its gray, which a
-- dark backing and a black border both stand out from.
local BAND_HEIGHT = 160
local BAND_MARGIN = 40
local GROUND = 51 / 255

-- The largest and the smallest scale the frame is drawn at; it is drawn at a whole or a half one.
local MAX_SCALE = 2
local MIN_SCALE = 0.5

-- The gray of the drawn frame's backing, and the bar's fill until the real bar's is copied.
local BACKING = 17 / 255
local FLAT = [[Interface\Buttons\WHITE8X8]]

-- The colors of the line around the selected element and of the fainter one around another element under the mouse:
-- red, green, blue and alpha.
local OUTLINE = { 1, 0.82, 0, 1 }
local HOVER = { 78 / 255, 165 / 255, 252 / 255, 0.45 }

-- What lies between the band, the strip and the rows, the width of an element's button in the strip, and what lies
-- between a checkbox and its button, between two elements and between two lines of the strip, in units.
local GAP = 8
local LINE_GAP = 4
local BUTTON_WIDTH = 84
local CHECK_GAP = 2
local ELEMENT_GAP = 8

-- How far the area that takes the mouse reaches around an element, in units, so that an empty one can be taken too.
local HIT_PADDING = 3

-- How near an edge or the middle of a dragged element comes to an edge or the middle of the frame before it snaps
-- there, in units.
local SNAP_RANGE = 3

-- How far an arrow key moves the selected element across and up, in units.
local ARROWS = { LEFT = { -1, 0 }, RIGHT = { 1, 0 }, UP = { 0, 1 }, DOWN = { 0, -1 } }

-- The two points each of the outline's four lines lies between: top, bottom, left and right.
local LINES = {
	{ "TOPLEFT", "TOPRIGHT" },
	{ "BOTTOMLEFT", "BOTTOMRIGHT" },
	{ "TOPLEFT", "BOTTOMLEFT" },
	{ "TOPRIGHT", "BOTTOMRIGHT" },
}

---One element of a designer: its text or icon on the drawing, and its entry in the strip.
---@class AUIDesignerItem
---@field element AUIDesignerElement
---@field region FontString|Texture the element on the drawing
---@field hit Frame lies over it and takes the mouse
---@field outline Frame the line around it while it is selected
---@field check CheckButton
---@field button Button
---@field panel Frame? holds the element's rows; made when the element is first selected
---@field rows AUIOptionsRow[]?

---The drag in progress.
---@class AUIDesignerDrag
---@field index integer? the element held; nil while none is
---@field position table the element's stored position as the drag began
---@field x number where the cursor took the element, in screen pixels
---@field y number
---@field left number? the element's left edge then, from the frame's; nil when the client keeps its rectangle to itself
---@field bottom number
---@field width number
---@field height number

---The designer of a tab: a drawing of a frame, with its border and its bar as the real frame has them and the elements
---a feature names, a strip that turns each on and
---selects it, and the selected element's rows. It reads and writes the elements' settings and draws each as it looks
---on the real frame. An element under the mouse gets a faint line around it. A click on an element selects it, a drag moves it, and the arrow keys move the selected one. It
---runs per frame only while a mouse button holds an element.
---@class AUIOptionsDesigner
local Designer = {}
Options.Designer = Designer

---Returns where a span's lower end comes to lie along one axis: at the place nearest to it where one of its ends or its
---middle meets an end or the middle of the frame, when that is near enough, otherwise where it is.
---@param low number the span's lower end, from the frame's
---@param size number the span's length
---@param length number the frame's
---@return number
local function Snap(low, size, length)
	local best, nearest = low, SNAP_RANGE

	local function Try(place)
		local distance = math.abs(place - low)

		if distance <= nearest then
			best, nearest = place, distance
		end
	end

	Try(0)
	Try(length)
	Try(-size)
	Try(length - size)
	Try((length - size) / 2)

	return best
end

---Creates a line around a frame, hidden.
---@param parent Frame the frame the line is a child of, and lies around until it is given other points
---@param color number[]
---@return Frame
local function CreateOutline(parent, color)
	local outline = CreateFrame("Frame", nil, parent)

	outline:SetAllPoints(parent)
	outline:Hide()

	for index, points in ipairs(LINES) do
		local line = outline:CreateTexture(nil, "OVERLAY")

		line:SetColorTexture(color[1], color[2], color[3], color[4])
		line:SetPoint(points[1])
		line:SetPoint(points[2])

		if index <= 2 then
			line:SetHeight(1)
		else
			line:SetWidth(1)
		end
	end

	return outline
end

---Creates an element's rows under the strip, one for each setting it names.
---@param body Frame
---@param strip Frame
---@param element AUIDesignerElement
---@param write fun(setting: AUISetting, value: any)
---@return Frame panel
---@return AUIOptionsRow[] rows
local function CreateRows(body, strip, element, write)
	local panel = CreateFrame("Frame", nil, body)
	local rows = {}

	panel:SetPoint("TOPLEFT", strip, "BOTTOMLEFT", 0, -GAP)
	panel:SetPoint("BOTTOMRIGHT", body, "BOTTOMRIGHT")

	for index, setting in ipairs(element.rows) do
		local row = Mixin(CreateFrame("Frame", nil, panel), Options.RowMixin) --[[@as AUIOptionsRow]]

		row:Init(setting, write)

		if index == 1 then
			row:SetPoint("TOPLEFT")
			row:SetPoint("TOPRIGHT")
		else
			row:SetPoint("TOPLEFT", rows[index - 1], "BOTTOMLEFT", 0, -Options.Rows.spacing)
			row:SetPoint("TOPRIGHT", rows[index - 1], "BOTTOMRIGHT", 0, -Options.Rows.spacing)
		end

		rows[index] = row
	end

	return panel, rows
end

---Draws a text as it looks on the real frame, at its stored place.
---@param item AUIDesignerItem
---@param region FontString the text on the real frame
---@param box Frame the drawing of the frame
local function DrawText(item, region, box)
	local element, text = item.element, item.region --[[@as FontString]]
	local position = Store:Get(element.position)
	local file, size, flags = region:GetFont()

	-- The real frame gives a text its font as it makes it.
	text:SetFont(file --[[@as string]], size, flags)
	text:SetTextColor(region:GetTextColor())
	text:SetWidth(element.width and Store:Get(element.width) or 0)
	text:SetJustifyH(region:GetJustifyH())
	-- The text may be secret, and goes to the client unread.
	text:SetText(region:GetText())
	text:ClearAllPoints()
	text:SetPoint(position[1], box, position[2], position[3], position[4])
end

---Draws an icon from what its element names, at its stored size and place.
---@param item AUIDesignerItem
---@param box Frame the drawing of the frame
local function DrawIcon(item, box)
	local element, icon = item.element, item.region --[[@as Texture]]
	local position, size = Store:Get(element.position), Store:Get(element.size --[[@as AUISetting]])
	local source = element.icon
	---@cast source -nil

	Options.Rows:SetArt(icon, source())
	icon:SetSize(size, size)
	icon:ClearAllPoints()
	icon:SetPoint(position[1], box, position[2], position[3], position[4])
end

---Creates a tab's designer in the tab's frame.
---@param body Frame
---@param spec AUIDesignerSpec
---@return fun() refresh reads the settings and the real frame again
function Designer:Build(body, spec)
	local band, strip = CreateFrame("Frame", nil, body), CreateFrame("Frame", nil, body)
	-- The drawn frame: its backing and its border, the bar inside the border, and over the bar the box the elements
	-- are placed against.
	local outer = CreateFrame("Frame", nil, band)
	local bar, box = CreateFrame("StatusBar", nil, outer), CreateFrame("Frame", nil, outer)
	local border = AUI.Border:Create(outer)
	local ground, backing = band:CreateTexture(nil, "BACKGROUND"), outer:CreateTexture(nil, "BACKGROUND")

	box:SetFrameLevel(bar:GetFrameLevel() + 1)

	-- The line around the element under the mouse, which lies around one element at a time.
	local hover = CreateOutline(box, HOVER)
	---@type AUIDesignerItem[]
	local items = {}
	---@type AUIDesignerDrag
	local drag = {}
	-- The strip's lines, and the last element of each.
	---@type Frame[]
	local lines = {}
	---@type AUIDesignerItem[]
	local last = {}
	local selected = 1
	local Refresh

	local function Write(setting, value)
		local ok, reason = Store:Set(setting, value)

		if not ok and reason then
			AUI:Print("%s", reason)
		end

		Refresh()
	end

	local function Select(index)
		selected = index
		hover:Hide()
		Refresh()
	end

	---Returns how far the held element has gone, in whole units: as far as the cursor, along one axis with Shift held,
	---and up to where it snaps.
	---@return number x
	---@return number y
	local function Travel()
		local cursorX, cursorY = GetCursorPosition()
		local scale = box:GetEffectiveScale()
		local x, y = (cursorX - drag.x) / scale, (cursorY - drag.y) / scale

		if IsShiftKeyDown() then
			local axis = Geometry:Axis(x, y)

			if axis == "x" then
				y = 0
			elseif axis == "y" then
				x = 0
			end
		end

		if drag.left then
			local width, height = box:GetSize()

			-- An axis the element has not gone along is left as it is.
			if x ~= 0 then
				x = Snap(drag.left + x, drag.width, width) - drag.left
			end

			if y ~= 0 then
				y = Snap(drag.bottom + y, drag.height, height) - drag.bottom
			end
		end

		return math.floor(x + 0.5), math.floor(y + 0.5)
	end

	-- The band's `OnUpdate` while an element is held.
	local function Follow()
		local position = drag.position
		local x, y = Travel()

		items[drag.index --[[@as integer]]].region:SetPoint(position[1], box, position[2], position[3] + x, position[4] + y)
	end

	---Takes an element as the mouse button goes down on it.
	---@param index integer
	local function StartDrag(index)
		local item = items[index]
		local region = item.region
		-- A rectangle that follows a secret text may be secret too.
		local left, bottom = AUI:Readable(region:GetLeft()), AUI:Readable(region:GetBottom())
		local width, height = AUI:Readable(region:GetWidth()), AUI:Readable(region:GetHeight())

		drag.index, drag.position, drag.left = index, Store:Get(item.element.position), nil
		drag.x, drag.y = GetCursorPosition()

		if left and bottom and width and height then
			drag.left, drag.bottom, drag.width, drag.height = left - box:GetLeft(), bottom - box:GetBottom(), width, height
		end

		band:SetScript("OnUpdate", Follow)
	end

	---Ends the drag. The element is stored where it lies: by its offsets, and by another anchor pair when it has come
	---to lie elsewhere against the frame. Without its rectangle the pair is kept.
	---@param write boolean false to leave the element where it was stored
	local function StopDrag(write)
		local index = drag.index

		if not index then
			return
		end

		local position = drag.position
		local x, y = Travel()

		band:SetScript("OnUpdate", nil)
		drag.index = nil

		if not write or (x == 0 and y == 0) then
			return
		end

		local new = { position[1], position[2], position[3] + x, position[4] + y }

		if drag.left then
			local width, height = box:GetSize()
			local left, bottom = drag.left, drag.bottom
			local point, relativePoint = Geometry:Pick(left, bottom, drag.width, drag.height, width, height)
			local newPoint, newRelativePoint, newX, newY =
				Geometry:Pick(left + x, bottom + y, drag.width, drag.height, width, height)

			if newPoint ~= point or newRelativePoint ~= relativePoint then
				new = { newPoint, newRelativePoint, newX, newY }
			end
		end

		Write(items[index].element.position, new)
	end

	band:SetPoint("TOPLEFT")
	band:SetPoint("TOPRIGHT")
	band:SetHeight(BAND_HEIGHT)
	ground:SetAllPoints()
	ground:SetColorTexture(GROUND, GROUND, GROUND)
	outer:SetPoint("CENTER")
	backing:SetAllPoints()
	backing:SetColorTexture(BACKING, BACKING, BACKING)
	bar:SetStatusBarTexture(FLAT)
	bar:SetAllPoints(box)
	-- An art border cuts the corners of both.
	border:Mask(backing)
	border:Mask(bar:GetStatusBarTexture(), true)
	strip:SetPoint("TOPLEFT", band, "BOTTOMLEFT", 0, -GAP)
	strip:SetPoint("TOPRIGHT", band, "BOTTOMRIGHT", 0, -GAP)

	for index, element in ipairs(spec.elements) do
		-- An icon lies under the texts, as on the real frame.
		local region = element.icon and box:CreateTexture(nil, "ARTWORK") or box:CreateFontString(nil, "OVERLAY")
		local hit = CreateFrame("Frame", nil, box)
		local check = Controls:Checkbox(strip, function(checked)
			Write(element.enabled, checked)
		end)
		local button = Controls:Button(strip, element.label, function()
			Select(index)
		end)
		local number = element.line or 1
		local line, previous = lines[number], last[number]

		if not line then
			line = CreateFrame("Frame", nil, strip)
			lines[number] = line
		end

		if not element.icon then
			region--[[@as FontString]]:SetWordWrap(false)
			-- A text lies over an icon, and takes the mouse where the two meet.
			hit:SetFrameLevel(box:GetFrameLevel() + 2)
		end

		-- Neither a font string nor a texture takes the mouse.
		hit:SetPoint("TOPLEFT", region, -HIT_PADDING, HIT_PADDING)
		hit:SetPoint("BOTTOMRIGHT", region, HIT_PADDING, -HIT_PADDING)
		hit:EnableMouse(true)
		hit:SetScript("OnMouseDown", function(_, mouseButton)
			Select(index)

			if mouseButton == "LeftButton" then
				StartDrag(index)
			end
		end)
		hit:SetScript("OnMouseUp", function()
			StopDrag(true)
		end)
		-- The selected element has its own line, and a held one may pass under another.
		hit:SetScript("OnEnter", function()
			if index ~= selected and not drag.index then
				hover:ClearAllPoints()
				hover:SetAllPoints(hit)
				hover:Show()
			end
		end)
		hit:SetScript("OnLeave", function()
			hover:Hide()
		end)

		if previous then
			check:SetPoint("LEFT", previous.button, "RIGHT", ELEMENT_GAP, 0)
		else
			check:SetPoint("LEFT", line)
		end

		button:SetWidth(BUTTON_WIDTH)
		button:SetPoint("LEFT", check, "RIGHT", CHECK_GAP, 0)
		items[index] = {
			element = element,
			region = region,
			hit = hit,
			outline = CreateOutline(hit, OUTLINE),
			check = check,
			button = button,
		}
		last[number] = items[index]
	end

	local lineHeight = items[1].button:GetHeight()

	for number, line in ipairs(lines) do
		local top = (number - 1) * (lineHeight + LINE_GAP)

		line:SetPoint("TOPLEFT", 0, -top)
		line:SetPoint("TOPRIGHT", 0, -top)
		line:SetHeight(lineHeight)
	end

	strip:SetHeight(#lines * lineHeight + (#lines - 1) * LINE_GAP)
	-- The window closes as combat starts, also under a held element.
	band:SetScript("OnHide", function()
		StopDrag(false)
	end)
	band:EnableKeyboard(true)
	-- An arrow moves the selected element while it is on. Every other key goes on to the game.
	band:SetScript("OnKeyDown", function(_, key)
		-- The client refuses the call below in combat lockdown.
		if InCombatLockdown() then
			return
		end

		local arrow, element = ARROWS[key], items[selected].element

		if Store:Get(element.enabled) ~= true then
			arrow = nil
		end

		band:SetPropagateKeyboardInput(arrow == nil)

		if arrow then
			local position = Store:Get(element.position)

			Write(element.position, { position[1], position[2], position[3] + arrow[1], position[4] + arrow[2] })
		end
	end)
	-- Every release goes on, so a movement key that was down before an arrow was pressed does not stay down.
	band:SetScript("OnKeyUp", function()
		if not InCombatLockdown() then
			band:SetPropagateKeyboardInput(true)
		end
	end)

	function Refresh()
		local width, height = spec.GetSize()
		local room = band:GetWidth()
		local scale = (BAND_HEIGHT - 2 * BAND_MARGIN) / height

		-- A band the client has still to lay out has no width.
		if room > 0 then
			scale = math.min(scale, (room - 2 * BAND_MARGIN) / width)
		end

		outer:SetSize(width, height)
		outer:SetScale(math.max(MIN_SCALE, math.min(MAX_SCALE, math.floor(scale * 2) / 2)))
		-- As the real frame lays itself out: the border in the frame's style, and the bar clear of it.
		border:Follow(spec.GetBorder and spec.GetBorder() or nil)

		local left, right, top, bottom = border:Insets()
		local real, texture

		if spec.GetBar then
			real, texture = spec.GetBar()
		end

		box:SetPoint("TOPLEFT", outer, "TOPLEFT", left, -top)
		box:SetPoint("BOTTOMRIGHT", outer, "BOTTOMRIGHT", -right, bottom)
		bar:SetShown(real ~= nil)

		if real then
			bar:SetStatusBarTexture(texture or FLAT)
			-- The color and the value may be secret, and go to the client unread.
			bar:SetStatusBarColor(real:GetStatusBarColor())
			bar:SetMinMaxValues(real:GetMinMaxValues())
			bar:SetValue(real:GetValue())
		end

		for index, item in ipairs(items) do
			local element = item.element
			local on = Store:Get(element.enabled) == true
			local region = on and element.GetRegion and element.GetRegion() or nil
			-- An icon is drawn from its settings alone, so it shows before the real frame has it.
			local shown = region ~= nil or (on and element.icon ~= nil)
			local chosen = index == selected

			item.check:SetChecked(on)
			item.region:SetShown(shown)
			item.hit:SetShown(shown)
			item.outline:SetShown(chosen)

			if chosen then
				item.button:LockHighlight()
			else
				item.button:UnlockHighlight()
			end

			if region then
				DrawText(item, region, box)
			elseif shown then
				DrawIcon(item, box)
			end

			if chosen and not item.panel then
				item.panel, item.rows = CreateRows(body, strip, element, Write)
			end

			if item.panel then
				item.panel:SetShown(chosen)
			end

			if chosen then
				for _, row in ipairs(item.rows --[[@as AUIOptionsRow[] ]]) do
					row:Refresh(on)
				end
			end
		end
	end

	return Refresh
end
