local AUI = select(2, ...)

---@class AUIDev
---@field commands table<string, fun(rest: string)> self-tests by name, each added by the file it tests
---@field eventsOwner AUIEventOwner? the owner `events` registers through, created on first use
---@field combatOwner AUIEventOwner? the owner `combat` makes its requests through, created on first use
---@field late AUIFeature? the feature `feature late` registers after login
---@field loginLockdown boolean? what `InCombatLockdown()` read at `PLAYER_LOGIN`
---@field scaleOwner AUIEventOwner? the owner `scale watch` listens through, created on first use
---@field shadowQuiet number[]? the shadow's own color while `shadow loud` has replaced it
---@field secure Button? the protected frame `shadow secure` tests on, created on first use
---@field secureBorder AUIBorder? its border
---@field secureOwner AUIEventOwner? the owner that listens for refused calls, created with the frame
local Dev = { commands = {} }
AUI.Dev = Dev

-- Read for `scale`: whether a login or reload in combat starts in combat lockdown.
AUI.Events:Owner(Dev):On("PLAYER_LOGIN", function()
	Dev.loginLockdown = InCombatLockdown()
end)

---Runs the named self-test, or lists the names when there is no such test. The client build and the command are
---printed first, so a pasted result carries both.
---@param message string the text after `/aui dev`
function Dev:Command(message)
	-- The pattern matches any string, so neither capture is nil.
	local name, rest = message:match("^(%S*)%s*(.*)$")
	---@cast name -nil
	---@cast rest -nil
	local command = self.commands[name:lower()]
	local version, build, _, interface = GetBuildInfo()

	AUI:Print("%s.%s, interface %d: %s", version, build, interface, message)

	if not AUI.Store.root then
		AUI:Print("off for this session: the store is not loaded")

		return
	end

	if command then
		command(rest)

		return
	end

	local names = {}

	for key in pairs(self.commands) do
		names[#names + 1] = key
	end

	table.sort(names)
	AUI:Print("dev commands: %s", #names > 0 and table.concat(names, ", ") or "none yet")
end

---@param event string
---@param unit string?
local function PrintEvent(_, event, unit)
	AUI:Print("%s %s", event, unit or "")
end

---`events` listens to target changes and to the player's health; `events off` releases both. Running `events` twice
---without `off` raises the duplicate-registration error.
---@param rest string
Dev.commands.events = function(rest)
	Dev.eventsOwner = Dev.eventsOwner or AUI.Events:Owner(Dev)

	if rest:lower() == "off" then
		Dev.eventsOwner:Release()
		AUI:Print("events released")

		return
	end

	Dev.eventsOwner:On("PLAYER_TARGET_CHANGED", PrintEvent)
	Dev.eventsOwner:OnUnit("UNIT_HEALTH", PrintEvent, "player")
	AUI:Print("events on: PLAYER_TARGET_CHANGED, UNIT_HEALTH for player")
end

---@param value string
local function PrintCombat(_, value)
	AUI:Print("combat: %s (lockdown %s)", value, tostring(InCombatLockdown()))
end

---`combat <value>` prints the value at once out of combat. In combat it prints once, when combat ends, with the value
---of the latest run. `combat off` releases the owner, which drops a value that waits.
---@param rest string
Dev.commands.combat = function(rest)
	Dev.combatOwner = Dev.combatOwner or AUI.Events:Owner(Dev)

	if rest:lower() == "off" then
		Dev.combatOwner:Release()
		AUI:Print("combat released")

		return
	end

	Dev.combatOwner:AfterCombat(PrintCombat, rest)
end

-- The test feature's settings: one of each kind, two of them in a subgroup, and `fail`, which names the method that
-- raises an error.
---@type table<string, any>
local settings = {
	enabled = { kind = "boolean", default = false },
	width = { kind = "number", default = 369, min = 100, max = 800, apply = "Place" },
	anchor = { kind = "choice", default = "LEFT", values = { "LEFT", "CENTER", "RIGHT" } },
	text = {
		name = { kind = "string", default = "Test", maxLength = 16 },
		color = { kind = "color", default = { 1, 1, 1 } },
	},
	position = { kind = "position", default = { "CENTER", "CENTER", 0, 0 }, apply = "Place" },
	fail = { kind = "choice", default = "none", values = { "none", "available", "enable", "disable", "apply" } },
}

---The test feature: a gray bar with a label in Expressway, placed from its `position` and `width` settings, that prints
---a line per target change.
---@class AUIDevFeature : AUIFeature
---@field frame Frame! the root frame, created by the first `Enable`
---@field fill Texture! the frame's color
---@field label FontString! the `text.name` setting, in the `text.color` setting, on the side the `anchor` setting names
---@field plain string? the client font the label was created with, which `media plain` swaps in
---@field border AUIBorder! the frame's border, which draws nothing until `border` applies a style
---@field twin Texture! `place twin`: a bar of the frame's size, laid out in plain units with no rounding
---@field gauge Texture! `place twin`: a square 16 units wide in the screen's bottom left corner
local Feature = AUI.Features:New("dev", settings)

-- The test frame's height, in layout pixels.
local HEIGHT = 26

-- The label's font size, and its distance from the border at the side it hangs from.
local LABEL_SIZE = 19
local LABEL_PAD = 4

---Creates one of the two `place twin` textures, hidden.
---@param frame Frame
---@return Texture
local function Aid(frame)
	local texture = AUI.Pixel:Texture(frame)

	texture:SetColorTexture(1, 0.5, 0)
	texture:Hide()

	return texture
end

---Raises an error when the `fail` setting names `step`.
---@param feature AUIFeature
---@param step string
local function FailAt(feature, step)
	if feature.db.fail == step then
		error(("dev: %s raises an error, as the fail setting asks"):format(step))
	end
end

function Feature:Available()
	FailAt(self, "available")

	return true
end

function Feature:Enable()
	local frame = self.frame

	if not frame then
		frame = CreateFrame("Frame", "AeonUIDevFrame", UIParent)
		-- Kept at once, so `Disable` can hide the frame when a later line here raises an error.
		self.frame = frame
		self.fill = AUI.Pixel:Texture(frame)
		self.fill:SetColorTexture(0.5, 0.5, 0.5)
		-- Created with a client font, so the label still has a font when Expressway does not load.
		self.label = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
		self.plain = self.label:GetFont()
		self.label:SetFont(AUI.Media.font, LABEL_SIZE, "")
		self.border = AUI.Border:Create(frame)
		self.border:Mask(self.fill, true)
		self.twin = Aid(frame)
		self.gauge = Aid(frame)
		self.gauge:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 0, 0)
		self.gauge:SetSize(16, 16)
	end

	frame:Show()
	self.owner:On("PLAYER_TARGET_CHANGED", self.OnTarget)
	FailAt(self, "enable")
	AUI:Print("feature: Enable")
end

function Feature:Disable()
	FailAt(self, "disable")
	self.frame:Hide()
	AUI:Print("feature: Disable")
end

function Feature:Apply()
	FailAt(self, "apply")

	local text = self.db.text
	local color = text.color

	self.label:SetText(text.name)
	self.label:SetTextColor(color[1], color[2], color[3], color[4] or 1)
	self:Inset()
	self:Place()
	AUI:Print("feature: Apply")
end

---Keeps the fill and the label clear of the border, by the insets the border reports. The label hangs from the side
---the `anchor` setting names, by one point, so it keeps its own size.
function Feature:Inset()
	local frame, fill, label = self.frame, self.fill, self.label
	local left, right, top, bottom = self.border:Insets()
	local anchor = self.db.anchor
	local x = anchor == "LEFT" and left + LABEL_PAD or anchor == "RIGHT" and -right - LABEL_PAD or 0

	fill:SetPoint("TOPLEFT", frame, "TOPLEFT", left, -top)
	fill:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -right, bottom)
	label:ClearAllPoints()
	label:SetPoint(anchor, frame, anchor, x, 0)
end

---Places the frame through the combat queue, as a protected frame's feature would.
function Feature:Place()
	self.owner:AfterCombat(self.PlaceNow)
end

---Places the frame from its settings, and the twin two heights above it, or below when the position hangs from the
---top.
function Feature:PlaceNow()
	local position, width = self.db.position, self.db.width
	local lift = (position[1]:find("TOP", 1, true) and -2 or 2) * HEIGHT
	local twin = self.twin

	AUI.Placement:Apply(self.frame, position, width, HEIGHT)
	twin:ClearAllPoints()
	twin:SetPoint(position[1], UIParent, position[2], position[3], position[4] + lift)
	twin:SetSize(width, HEIGHT)
	AUI:Print("feature: placed (lockdown %s)", tostring(InCombatLockdown()))
end

---@param event string
function Feature:OnTarget(event)
	AUI:Print("feature: %s", event)
end

---Formats a value for chat, a table with its keys in order.
---@param value any
---@return string
local function Show(value)
	if type(value) ~= "table" then
		return tostring(value)
	end

	local keys, parts = {}, {}

	for key in pairs(value) do
		keys[#keys + 1] = key
	end

	table.sort(keys, function(a, b)
		return tostring(a) < tostring(b)
	end)

	for index, key in ipairs(keys) do
		parts[index] = ("%s = %s"):format(tostring(key), Show(value[key]))
	end

	return "{" .. table.concat(parts, ", ") .. "}"
end

---Reads a typed value: `true`, `false`, a number, a comma list of those, otherwise the text itself.
---@param text string
---@return any
local function ParseValue(text)
	if text:find(",", 1, true) then
		local list = {}

		for part in text:gmatch("[^,%s]+") do
			list[#list + 1] = ParseValue(part)
		end

		return list
	elseif text == "true" then
		return true
	elseif text == "false" then
		return false
	end

	return tonumber(text) or text
end

---`db` prints the active profile's name, whether a bad root is kept, the test group as resolved and what the
---profile has saved.
Dev.commands.db = function()
	local store = AUI.Store

	AUI:Print("db: profile %s, bad %s", store.profile, type(store.root.bad))
	AUI:Print("resolved: %s", Show(AUI.db.dev))
	AUI:Print("saved: %s", Show(store.root.profiles[store.profile]))
end

---Writes one setting from typed text.
---@param tree table the settings the path starts in
---@param text string `<path> <value>`, the keys of the path joined by dots
---@return boolean ok
---@return string? reason why nothing was written
function Dev:Set(tree, text)
	local path, value = text:match("^(%S+)%s+(.+)$")
	---@type any
	local setting = tree

	for key in (path or ""):gmatch("[^.]+") do
		setting = type(setting) == "table" and setting[key] or nil
	end

	if not path or type(setting) ~= "table" or not setting.path then
		return false, "type the path of a setting and a value, for example width 400 or text.color 1,0,0"
	end

	return AUI.Store:Set(setting, ParseValue(value))
end

---`set <path> <value>` writes one setting of the test group, for example `set width 400` or `set text.color 1,0,0`,
---then prints what `db` prints. A refused value prints the reason.
---@param rest string
Dev.commands.set = function(rest)
	local ok, reason = Dev:Set(settings, rest)

	if not ok then
		AUI:Print("set refused: %s", reason)

		return
	end

	Dev.commands.db("")
end

---`profile` lists the profiles, the active one marked, and the character's saved entry. `profile <name>` makes the
---profile when it is missing and switches to it; `profile <name> from <source>` makes it a copy of the source first.
---Both then print what `db` prints. A refused name prints the reason.
---@param rest string
Dev.commands.profile = function(rest)
	local store = AUI.Store
	local text = rest:match("^(.-)%s*$")
	---@cast text -nil

	if text ~= "" then
		local name, source = text:match("^(.-)%s+from%s+(.+)$")
		local ok, reason = store:Create(name or text, source)

		if not ok then
			AUI:Print("profile refused: %s", reason)

			return
		end

		Dev.commands.db("")

		return
	end

	local names = {}

	for name in pairs(store.root.profiles) do
		names[#names + 1] = name == store.profile and name .. " (active)" or name
	end

	table.sort(names)
	AUI:Print("profiles: %s", table.concat(names, ", "))
	AUI:Print("chars entry: %s", Show(store.root.chars[store.guid]))
end

---@param owner AUIEventOwner
---@return string events the events the owner holds, in order, or `none`
---@return integer pending how many of its requests wait for combat to end
local function OwnerState(owner)
	local events, pending = {}, 0

	for event in pairs(owner.handlers) do
		events[#events + 1] = event
	end

	table.sort(events)

	for _ in pairs(AUI.Combat.pending[owner] or {}) do
		pending = pending + 1
	end

	return #events > 0 and table.concat(events, ", ") or "none", pending
end

---Formats what the registry holds for one feature: its state, how often `Enable` ran, the events its owner holds
---and how many of its requests wait for combat to end.
---@param feature AUIFeature
---@return string
function Dev:FeatureLine(feature)
	local state = feature.failed and "failed"
		or feature.running and "on"
		or feature.db.enabled and feature.unavailable and "unavailable"
		or "off"
	local events, pending = OwnerState(feature.owner)

	return ("%s: %s, enables %d, events %s, pending %d"):format(feature.id, state, feature.enables, events, pending)
end

---`feature on` and `feature off` write the test feature's `enabled` setting, as a settings row would; `feature`
---alone changes nothing. Each then prints the feature's line of `zero`. `feature late` registers a second feature
---after login, starts it and prints its line. To make a method fail, write the `fail` setting: `set fail enable`.
---@param rest string
Dev.commands.feature = function(rest)
	local word = rest:lower()

	if word == "late" then
		if not Dev.late then
			local late = AUI.Features:New("devlate", { enabled = { kind = "boolean", default = true } })

			function late:Enable()
				AUI:Print("late: Enable, enabled %s", tostring(self.db.enabled))
			end

			Dev.late = late
			AUI.Features:Start()
		end

		AUI:Print("%s", Dev:FeatureLine(Dev.late))

		return
	elseif word == "on" or word == "off" then
		AUI.Store:Set(settings.enabled, word == "on")
	end

	AUI:Print("%s", Dev:FeatureLine(Feature))
end

---`edit` prints every mover on screen with its rectangle in physical pixels and whether the frame it stands for has the
---same one, then whether edit mode is open or paused, the selected mover and the settings that are previewed and not
---saved.
Dev.commands.edit = function()
	local editMode = AUI.EditMode
	local made, shown = 0, 0

	for _, mover in pairs(editMode.movers) do
		made = made + 1

		if mover:IsShown() then
			shown = shown + 1

			local left, bottom, width, height = Dev:PixelRect(mover)
			local frameLeft, frameBottom, frameWidth, frameHeight = Dev:PixelRect(mover.frame)
			local same = left ~= nil
				and frameLeft ~= nil
				and math.abs(left - frameLeft) < 0.01
				and math.abs(bottom - frameBottom) < 0.01
				and math.abs(width - frameWidth) < 0.01
				and math.abs(height - frameHeight) < 0.01

			AUI:Print(
				"edit: %s left %.3f, bottom %.3f, %.3f x %.3f pixels, %s",
				mover.spec.label,
				left or 0,
				bottom,
				width,
				height,
				same and "over its frame" or "NOT OVER ITS FRAME"
			)
		end
	end

	local pending = {}

	for setting in pairs(editMode.pending) do
		pending[#pending + 1] = table.concat(setting.path, ".")
	end

	table.sort(pending)

	local state = editMode:IsOpen() and "open" or "closed"

	if editMode.owner.handlers.PLAYER_REGEN_ENABLED then
		state = "paused"
	end

	AUI:Print("edit: %s, movers made %d, shown %d", state, made, shown)
	AUI:Print(
		"edit: selected %s, unsaved %s",
		editMode.selected and editMode.selected.spec.label or "none",
		#pending > 0 and table.concat(pending, ", ") or "none"
	)
end

---`test` prints the features in test mode, whether the tag shows and what the test mode service's owner holds.
Dev.commands.test = function()
	local test = AUI.Test
	local ids = {}

	for owner in pairs(test.active) do
		ids[#ids + 1] = owner.target.id
	end

	table.sort(ids)
	AUI:Print(
		"test mode: %s; tag %s; owner %s",
		#ids > 0 and table.concat(ids, ", ") or "none",
		test.tag and test.tag:IsShown() and "shown" or "hidden",
		(OwnerState(test.owner))
	)
end

---`zero` prints a line per registered feature, then every global whose name starts with `AeonUI` and holds a
---frame, shown or hidden, and what the walk over the globals cost. A feature that is off has no events, nothing
---pending and no frame shown.
Dev.commands.zero = function()
	for _, feature in ipairs(AUI.Features.list) do
		AUI:Print("%s", Dev:FeatureLine(feature))
	end

	local start = debugprofilestop()
	local count, frames = 0, {}

	for name, value in pairs(_G) do
		count = count + 1

		if type(name) == "string" and name:sub(1, 6) == "AeonUI" and C_Widget.IsFrameWidget(value) then
			frames[#frames + 1] = ("%s %s"):format(name, value:IsShown() and "shown" or "hidden")
		end
	end

	table.sort(frames)
	AUI:Print("frames named AeonUI*: %s", #frames > 0 and table.concat(frames, ", ") or "none")
	AUI:Print("scanned %d globals in %.1f ms", count, debugprofilestop() - start)
end

---Prints one line for a scale or display event. The scale service was registered first, so the scale read here is
---the one it left.
---@param event string
local function PrintScaleEvent(_, event)
	AUI:Print("scale: %s, UIParent %.4f", event, UIParent:GetScale())
end

---`scale` prints the scale `UIParent` is kept at and has, its size in units, the screen in pixels, the game's two
---scale console variables, combat lockdown now and as read at login, whether `UIParent` is protected, and what the
---scale service's owner holds. `scale <number>` first sets that scale on `UIParent` directly, in or out of combat;
---`scale apply` first asks the service to apply its own. `scale watch` prints a line per scale or display event
---until `scale watch off`.
---@param rest string
Dev.commands.scale = function(rest)
	local scale = AUI.Scale
	local word = rest:lower()
	local number = tonumber(word)

	if number and number > 0 then
		UIParent:SetScale(number)
	elseif word == "apply" then
		scale:Apply()
	elseif word == "watch" or word == "watch off" then
		Dev.scaleOwner = Dev.scaleOwner or AUI.Events:Owner(Dev)
		Dev.scaleOwner:Release()

		if word == "watch" then
			Dev.scaleOwner:On("UI_SCALE_CHANGED", PrintScaleEvent)
			Dev.scaleOwner:On("DISPLAY_SIZE_CHANGED", PrintScaleEvent)
		end

		AUI:Print("scale: watch %s", word == "watch" and "on" or "off")

		return
	end

	local width, height = GetPhysicalScreenSize()
	local protected, explicit = UIParent:IsProtected()
	local events, pending = OwnerState(scale.owner)

	AUI:Print(
		"scale: target %.4f, UIParent %.4f, effective %.4f",
		scale.value,
		UIParent:GetScale(),
		UIParent:GetEffectiveScale()
	)
	AUI:Print(
		"UIParent: %.2f x %.2f units; screen %d x %d pixels",
		UIParent:GetWidth(),
		UIParent:GetHeight(),
		width,
		height
	)
	AUI:Print(
		"cvars: useUiScale %s, uiScale %s",
		tostring(C_CVar.GetCVar("useUiScale")),
		tostring(C_CVar.GetCVar("uiScale"))
	)
	AUI:Print(
		"lockdown: now %s, at login %s; UIParent protected %s, explicitly %s",
		tostring(InCombatLockdown()),
		tostring(Dev.loginLockdown),
		tostring(protected),
		tostring(explicit)
	)
	AUI:Print("owner: events %s, pending %d", events, pending)
end

---@param value number
---@return boolean whole within a hundredth of a whole number
local function IsWhole(value)
	return math.abs(value - AUI.Pixel:Round(value)) < 0.01
end

---Returns a region's rectangle in physical pixels from the screen's bottom left corner, or nothing for a region the
---client has not laid out.
---@param region ScriptRegion
---@return number? left
---@return number bottom
---@return number width
---@return number height
function Dev:PixelRect(region)
	---@type number?, number, number, number
	local left, bottom, width, height = region:GetScaledRect()

	if not left then
		return nil, 0, 0, 0
	end

	-- The client reports the rectangle on a screen 768 units tall.
	local _, screenHeight = AUI.Pixel:Screen()
	local factor = screenHeight / 768

	return left * factor, bottom * factor, width * factor, height * factor
end

---@param left number
---@param bottom number
---@param width number
---@param height number
---@return string `whole` when all four edges are on whole pixels, otherwise `FRACTIONAL`
function Dev:Wholeness(left, bottom, width, height)
	return IsWhole(left) and IsWhole(bottom) and IsWhole(left + width) and IsWhole(bottom + height) and "whole"
		or "FRACTIONAL"
end

---`place` prints the screen, `UIParent`'s effective scale and the size of one pixel in its units, then the test
---frame's rectangle in physical pixels from the screen's bottom left corner, twice: as computed from its settings,
---and as the client reports it, marked whole or FRACTIONAL. `place apply` first places the frame again. `place twin`
---first shows or hides two aids laid out in plain units with no rounding: a square 16 units wide in the screen's
---bottom left corner, and a bar of the frame's size above or below the frame.
---@param rest string
Dev.commands.place = function(rest)
	local word = rest:lower()
	local screenWidth, screenHeight = AUI.Pixel:Screen()

	AUI:Print(
		"place: screen %d x %d, UIParent effective %.8f, pixel %.8f units",
		screenWidth,
		screenHeight,
		UIParent:GetEffectiveScale(),
		AUI.Pixel:Size(UIParent)
	)

	if not Feature.running then
		AUI:Print("place: the test feature is off; turn it on with feature on")

		return
	end

	if word == "apply" then
		Feature:Place()
	elseif word == "twin" then
		local shown = not Feature.twin:IsShown()

		Feature.twin:SetShown(shown)
		Feature.gauge:SetShown(shown)
		AUI:Print("place: twin %s", shown and "on" or "off")
	end

	local db = Feature.db
	local left, bottom, width, height = AUI.Placement:Rect(db.position, db.width, HEIGHT, screenWidth, screenHeight)

	AUI:Print("place: computed left %d, bottom %d, %d x %d pixels", left, bottom, width, height)

	left, bottom, width, height = Dev:PixelRect(Feature.frame)

	if not left then
		AUI:Print("place: the frame has no rectangle")

		return
	end

	AUI:Print(
		"place: frame left %.3f, bottom %.3f, %.3f x %.3f pixels, %s",
		left,
		bottom,
		width,
		height,
		Dev:Wholeness(left, bottom, width, height)
	)
end

-- The styles `border` takes, by the word typed, and the lines of a border in the order it keeps them.
local BORDER_STYLES = { ["1"] = "LINE_1", ["2"] = "LINE_2", forever = "FOREVER", thin = "THIN", none = "NONE" }
local BORDER_SIDES = { "top", "bottom", "left", "right" }

---Reads a typed color: three or four numbers with commas between them.
---@param text string
---@return number[]?
local function ParseColor(text)
	local color = ParseValue(text)

	if type(color) ~= "table" or #color < 3 or #color > 4 then
		return
	end

	for _, part in ipairs(color) do
		if type(part) ~= "number" then
			return
		end
	end

	return color
end

---Prints a border: its style, the insets in units and in physical pixels and how many borders exist, and, while lines
---are shown, the frame's rectangle and each line's in physical pixels, marked whole or FRACTIONAL and inside or OUTSIDE
---the frame, and the lines' color. For an art style: the image's rectangle in physical pixels, how far it reaches past
---the frame's left edge, the region it is drawn in with its scale, and whether the masks are on.
---@param border AUIBorder
---@param frame Frame the border's owner
local function PrintBorder(border, frame)
	local inset = border:Insets()
	local lines = border.lines

	AUI:Print(
		"border: style %s, insets %.3f units, %.3f pixels, borders %d",
		border.style,
		inset,
		inset / AUI.Pixel:Size(frame),
		#AUI.Border.list
	)

	local rim = border.rim
	local frameLeft, frameBottom, frameWidth, frameHeight = Dev:PixelRect(frame)

	if not frameLeft then
		AUI:Print("border: the frame has no rectangle")

		return
	end

	if rim and rim:IsShown() then
		local left, bottom, width, height = Dev:PixelRect(rim)

		AUI:Print(
			"border: frame left %.3f, bottom %.3f, %.3f x %.3f pixels",
			frameLeft,
			frameBottom,
			frameWidth,
			frameHeight
		)

		if left then
			AUI:Print(
				"border: image left %.3f, bottom %.3f, %.3f x %.3f pixels, %.3f past the frame's left edge",
				left,
				bottom,
				width,
				height,
				frameLeft - left
			)
		end

		-- The client shrinks an image with more texels a side than its region has of these units.
		AUI:Print(
			"border: image region %.1f x %.1f of its own units, %.4f of the frame's each; masks on %s",
			rim:GetWidth(),
			rim:GetHeight(),
			rim:GetScale(),
			tostring(border.cutBy ~= nil)
		)

		return
	end

	if not lines or not lines[1]:IsShown() then
		AUI:Print("border: no lines shown")

		return
	end

	AUI:Print(
		"border: frame left %.3f, bottom %.3f, %.3f x %.3f pixels",
		frameLeft,
		frameBottom,
		frameWidth,
		frameHeight
	)

	for index, side in ipairs(BORDER_SIDES) do
		local left, bottom, width, height = Dev:PixelRect(lines[index])

		if left then
			local inside = left > frameLeft - 0.01
				and bottom > frameBottom - 0.01
				and left + width < frameLeft + frameWidth + 0.01
				and bottom + height < frameBottom + frameHeight + 0.01

			AUI:Print(
				"border: %s left %.3f, bottom %.3f, %.3f x %.3f pixels, %s, %s",
				side,
				left,
				bottom,
				width,
				height,
				Dev:Wholeness(left, bottom, width, height),
				inside and "inside" or "OUTSIDE"
			)
		else
			AUI:Print("border: %s has no rectangle", side)
		end
	end

	-- A texture the client has not drawn may report no color.
	---@type number?, number, number, number
	local r, g, b, a = lines[1]:GetVertexColor()

	if r then
		AUI:Print("border: color %.2f, %.2f, %.2f, %.2f", r, g, b, a)
	end
end

---`border 1`, `border 2`, `border forever`, `border thin` and `border none` apply a style to the test frame's border, in
---black or in a color typed after it (`border 2 1,0,0`), an art style in its own without one, and move the fill inside
---the insets the border reports.
---`border color 1,0,0` tints the border with no layout. Each, like `border` alone, then prints the border.
---@param rest string
Dev.commands.border = function(rest)
	if not Feature.running then
		AUI:Print("border: the test feature is off; turn it on with feature on")

		return
	end

	-- The pattern matches any string, so neither capture is nil.
	local word, text = rest:lower():match("^(%S*)%s*(.*)$")
	---@cast word -nil
	---@cast text -nil
	local border, frame = Feature.border, Feature.frame
	local style, color = BORDER_STYLES[word], ParseColor(text)

	if style and (color or text == "") then
		border:Apply(style, color, color)
		Feature:Inset()
	elseif word == "color" and color then
		border:SetColor(color[1], color[2], color[3], color[4] or 1)
	elseif word ~= "" then
		AUI:Print(
			"border: usage is border, border 1, border 2, border forever, border thin, border none, border 2 1,0,0"
				.. " or border color 1,0,0"
		)

		return
	end

	PrintBorder(border, frame)
end

---Prints a border's shadow: whether one was created and is shown and how many borders have one; the frame levels and
---strata of the owner and of the shadow's frame, and how many regions that frame holds; then the owner's rectangle and
---the glow's in physical pixels, the glow's marked whole or FRACTIONAL, how far the glow reaches past each side, and
---the glow's scale and color.
---@param border AUIBorder
---@param frame Frame the border's owner
local function PrintShadow(border, frame)
	local host = border.shadow
	local list = AUI.Border.list
	local shadows = 0

	for index = 1, #list do
		if list[index].shadow then
			shadows = shadows + 1
		end
	end

	if not host then
		AUI:Print("shadow: none created, shadows %d of %d borders", shadows, #list)

		return
	end

	AUI:Print("shadow: shown %s, shadows %d of %d borders", tostring(host:IsShown()), shadows, #list)
	AUI:Print(
		"shadow: level owner %d, shadow %d; strata owner %s, shadow %s; regions %d",
		frame:GetFrameLevel(),
		host:GetFrameLevel(),
		frame:GetFrameStrata(),
		host:GetFrameStrata(),
		select("#", host:GetRegions())
	)

	local glow = host:GetRegions() --[[@as Texture]]
	local frameLeft, frameBottom, frameWidth, frameHeight = Dev:PixelRect(frame)
	local left, bottom, width, height = Dev:PixelRect(glow)

	if not frameLeft or not left then
		AUI:Print("shadow: the frame or the glow has no rectangle")

		return
	end

	AUI:Print(
		"shadow: frame left %.3f, bottom %.3f, %.3f x %.3f pixels",
		frameLeft,
		frameBottom,
		frameWidth,
		frameHeight
	)
	AUI:Print(
		"shadow: glow left %.3f, bottom %.3f, %.3f x %.3f pixels, %s",
		left,
		bottom,
		width,
		height,
		Dev:Wholeness(left, bottom, width, height)
	)
	AUI:Print(
		"shadow: reach left %.3f, right %.3f, top %.3f, bottom %.3f pixels",
		frameLeft - left,
		left + width - frameLeft - frameWidth,
		bottom + height - frameBottom - frameHeight,
		frameBottom - bottom
	)

	-- A texture the client has not drawn may report no color.
	---@type number?, number, number, number
	local r, g, b, a = glow:GetVertexColor()

	if r then
		AUI:Print("shadow: glow scale %.4f, color %.2f, %.2f, %.2f, %.3f", glow:GetScale(), r, g, b, a)
	end
end

---Turns the glow opaque red, or back to its own color, so a gap between the glow and the frame shows on screen.
---@param border AUIBorder
local function ToggleLoud(border)
	local host = border.shadow

	if not host then
		AUI:Print("shadow: loud needs a shadow; create one with shadow on")

		return
	end

	local glow = host:GetRegions() --[[@as Texture]]
	local quiet = Dev.shadowQuiet

	if quiet then
		glow:SetVertexColor(quiet[1], quiet[2], quiet[3], quiet[4])
		Dev.shadowQuiet = nil
		AUI:Print("shadow: loud off")

		return
	end

	---@type number?, number, number, number
	local r, g, b, a = glow:GetVertexColor()

	if not r then
		AUI:Print("shadow: the glow reports no color")

		return
	end

	Dev.shadowQuiet = { r, g, b, a }
	glow:SetVertexColor(1, 0, 0, 1)
	AUI:Print("shadow: loud on")
end

---@param event string
---@param addon string
---@param call string
local function PrintBlocked(_, event, addon, call)
	AUI:Print("shadow: %s, addon %s, call %s", event, tostring(addon), tostring(call))
end

---`shadow secure` creates a protected frame with a border, out of combat. `shadow secure 1`, `2`, `forever`, `thin` and
---`none` apply a style to that border and `shadow secure on` and `off` show and hide its shadow, with no test for
---combat, so that in
---combat lockdown they show what the client refuses: a refused call prints a line when its event arrives. Each then
---prints lockdown, the frame's protection, the border and the shadow. The frame stays until the next reload.
---@param word string
local function Secure(word)
	local frame, border = Dev.secure, Dev.secureBorder

	if not frame or not border then
		if InCombatLockdown() then
			AUI:Print("shadow: create the protected frame out of combat first, with shadow secure")

			return
		end

		frame = CreateFrame("Button", "AeonUIDevSecure", UIParent, "SecureUnitButtonTemplate")
		AUI.Placement:Apply(frame, { "CENTER", "CENTER", 0, 4 * HEIGHT }, 120, HEIGHT)

		local fill = AUI.Pixel:Texture(frame)

		fill:SetAllPoints(frame)
		fill:SetColorTexture(0.5, 0.5, 0.5)
		border = AUI.Border:Create(frame)
		border:Mask(fill)
		Dev.secure, Dev.secureBorder = frame, border
		Dev.secureOwner = AUI.Events:Owner(Dev)
		Dev.secureOwner:On("ADDON_ACTION_BLOCKED", PrintBlocked)
		Dev.secureOwner:On("ADDON_ACTION_FORBIDDEN", PrintBlocked)
	end

	-- Both exist from here on: the block above creates them or returns.
	---@cast frame -nil
	---@cast border -nil

	local style = BORDER_STYLES[word]

	if style then
		border:Apply(style)
	elseif word == "on" or word == "off" then
		border:SetShadowShown(word == "on")
	elseif word ~= "" then
		AUI:Print("shadow: usage is shadow secure, shadow secure 1, 2, forever, thin or none, shadow secure on or off")

		return
	end

	local protected, explicitly = frame:IsProtected()

	AUI:Print(
		"shadow: secure frame, lockdown %s, protected %s, explicitly %s",
		tostring(InCombatLockdown()),
		tostring(protected),
		tostring(explicitly)
	)
	PrintBorder(border, frame)
	PrintShadow(border, frame)
end

---`shadow on` and `shadow off` show and hide the shadow of the test frame's border; each, like `shadow` alone, then
---prints the shadow. `shadow loud` turns the glow opaque red and back. `shadow secure` and the words after it run the
---same on a protected frame.
---@param rest string
Dev.commands.shadow = function(rest)
	-- The pattern matches any string, so neither capture is nil.
	local word, text = rest:lower():match("^(%S*)%s*(.*)$")
	---@cast word -nil
	---@cast text -nil

	if word == "secure" then
		Secure(text)

		return
	end

	if not Feature.running then
		AUI:Print("shadow: the test feature is off; turn it on with feature on")

		return
	end

	local border = Feature.border

	if word == "on" or word == "off" then
		border:SetShadowShown(word == "on")
	elseif word == "loud" then
		ToggleLoud(border)
	elseif word ~= "" then
		AUI:Print("shadow: usage is shadow, shadow on, shadow off, shadow loud or shadow secure")

		return
	end

	PrintShadow(border, Feature.frame)
end

---@param file string? a path as the client reports it
---@param path string
---@return boolean same whether both name one file, whatever the case and the slashes
local function SamePath(file, path)
	return type(file) == "string" and file:lower():gsub("/", "\\") == path:lower()
end

---`media` prints the paths of the shipped files, the two textures drawn in their lines, then what the media library
---holds: its version, how many fonts it lists and whose file its `Expressway` is, `ours` or the other path. With the
---test feature on it then prints the label's font as the client reports it, marked `Expressway` or `OTHER FONT`, and
---its text. `media plain` first swaps the label between Expressway and the client font, so the change of face shows
---on screen.
---@param rest string
Dev.commands.media = function(rest)
	local media = AUI.Media
	local library, version = LibStub("LibSharedMedia-3.0")
	local fetched = library:Fetch("font", "Expressway", true)
	local word = rest:lower()

	AUI:Print("media: font %s", media.font)
	AUI:Print("media: glow |T%s:16|t %s", media.glow, media.glow)
	AUI:Print("media: logo |T%s:16|t %s", media.logo, media.logo)
	AUI:Print(
		"media: library %d, fonts %d, Expressway %s",
		version,
		#library:List("font"),
		fetched == media.font and "ours" or tostring(fetched)
	)

	if not Feature.running then
		AUI:Print("media: the test feature is off; turn it on with feature on")

		return
	end

	local label = Feature.label

	if word == "plain" then
		local plain = Feature.plain

		if not plain then
			AUI:Print("media: the label was created without a client font")

			return
		end

		label:SetFont(SamePath(label:GetFont(), media.font) and plain or media.font, LABEL_SIZE, "")
	elseif word ~= "" then
		AUI:Print("media: usage is media or media plain")

		return
	end

	local file, size, flags = label:GetFont()

	AUI:Print(
		"label: font %s, size %.2f, flags %s, %s",
		tostring(file),
		size,
		flags == "" and "none" or flags,
		SamePath(file, media.font) and "Expressway" or "OTHER FONT"
	)
	AUI:Print("label: text %s, %.2f units wide, anchor %s", label:GetText(), label:GetStringWidth(), Feature.db.anchor)
end
