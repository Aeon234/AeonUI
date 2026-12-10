local AUI = select(2, ...)

---@class AUIDev
---@field commands table<string, fun(rest: string)> self-tests by name, each added by the file it tests
---@field eventsOwner AUIEventOwner? the owner `events` registers through, created on first use
---@field combatOwner AUIEventOwner? the owner `combat` makes its requests through, created on first use
---@field late AUIFeature? the feature `feature late` registers after login
---@field loginLockdown boolean? what `InCombatLockdown()` read at `PLAYER_LOGIN`
---@field scaleOwner AUIEventOwner? the owner `scale watch` listens through, created on first use
local Dev = { commands = {} }
AUI.Dev = Dev

-- Read for `scale`: whether a login or reload in combat starts in combat lockdown.
AUI.Events:Owner(Dev):On("PLAYER_LOGIN", function()
	Dev.loginLockdown = InCombatLockdown()
end)

---Runs the named self-test, or lists the names when there is no such test. The client build is printed first, so a
---pasted result carries it.
---@param message string the text after `/aui dev`
function Dev:Command(message)
	-- The pattern matches any string, so neither capture is nil.
	local name, rest = message:match("^(%S*)%s*(.*)$")
	---@cast name -nil
	---@cast rest -nil
	local command = self.commands[name:lower()]
	local version, build, _, interface = GetBuildInfo()

	AUI:Print("%s.%s, interface %d", version, build, interface)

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
	width = { kind = "number", default = 369, min = 100, max = 800, apply = "Resize" },
	anchor = { kind = "choice", default = "LEFT", values = { "LEFT", "CENTER", "RIGHT" } },
	text = {
		name = { kind = "string", default = "Test", maxLength = 16 },
		color = { kind = "color", default = { 1, 1, 1 } },
	},
	position = { kind = "position", default = { "CENTER", "CENTER", 0, 0 } },
	fail = { kind = "choice", default = "none", values = { "none", "available", "enable", "disable", "apply" } },
}

---The test feature: a colored bar in the middle of the screen that prints a line per target change.
---@class AUIDevFeature : AUIFeature
---@field frame Frame! the root frame, created by the first `Enable`
---@field fill Texture! the frame's color
local Feature = AUI.Features:New("dev", settings)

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
		frame:SetPoint("CENTER")
		frame:SetHeight(32)
		self.fill = frame:CreateTexture()
		self.fill:SetAllPoints()
		self.frame = frame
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

	local color = self.db.text.color

	self.fill:SetColorTexture(color[1], color[2], color[3], color[4] or 1)
	self:Resize()
	AUI:Print("feature: Apply")
end

---Sets the width through the combat queue, as a protected frame's feature would.
function Feature:Resize()
	self.owner:AfterCombat(self.SetWidth, self.db.width)
end

---@param width number
function Feature:SetWidth(width)
	self.frame:SetWidth(width)
	AUI:Print("feature: width %d (lockdown %s)", width, tostring(InCombatLockdown()))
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

---`set <path> <value>` writes one setting of the test group, for example `set width 400` or `set text.color 1,0,0`,
---then prints what `db` prints. A refused value prints the reason.
---@param rest string
Dev.commands.set = function(rest)
	local path, text = rest:match("^(%S+)%s+(.+)$")
	---@type any
	local setting = settings

	for key in (path or ""):gmatch("[^.]+") do
		setting = type(setting) == "table" and setting[key] or nil
	end

	if not path or type(setting) ~= "table" or not setting.path then
		AUI:Print("set: usage is set <path> <value>, for example set width 400 or set text.color 1,0,0")

		return
	end

	local ok, reason = AUI.Store:Set(setting, ParseValue(text))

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
local function FeatureLine(feature)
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

		AUI:Print("%s", FeatureLine(Dev.late))

		return
	elseif word == "on" or word == "off" then
		AUI.Store:Set(settings.enabled, word == "on")
	end

	AUI:Print("%s", FeatureLine(Feature))
end

---`zero` prints a line per registered feature, then every global whose name starts with `AeonUI` and holds a
---frame, shown or hidden, and what the walk over the globals cost. A feature that is off has no events, nothing
---pending and no frame shown.
Dev.commands.zero = function()
	for _, feature in ipairs(AUI.Features.list) do
		AUI:Print("%s", FeatureLine(feature))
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
