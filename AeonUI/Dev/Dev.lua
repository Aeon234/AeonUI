local AUI = select(2, ...)

---@class AUIDev
---@field commands table<string, fun(rest: string)> self-tests by name, each added by the file it tests
---@field eventsOwner AUIEventOwner? the owner `events` registers through, created on first use
---@field combatOwner AUIEventOwner? the owner `combat` makes its requests through, created on first use
local Dev = { commands = {} }
AUI.Dev = Dev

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

-- The test group: one setting of each kind, two of them in a subgroup.
local settings = AUI.Store:Declare("dev", {
	enabled = { kind = "boolean", default = true },
	width = { kind = "number", default = 369, min = 100, max = 800 },
	anchor = { kind = "choice", default = "LEFT", values = { "LEFT", "CENTER", "RIGHT" } },
	text = {
		name = { kind = "string", default = "Test", maxLength = 16 },
		color = { kind = "color", default = { 1, 1, 1 } },
	},
	position = { kind = "position", default = { "CENTER", "CENTER", 0, 0 } },
})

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
