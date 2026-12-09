local AUI = select(2, ...)

---@class AUIDev
---@field commands table<string, fun(rest: string)> self-tests by name, each added by the file it tests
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
