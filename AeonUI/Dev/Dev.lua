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
