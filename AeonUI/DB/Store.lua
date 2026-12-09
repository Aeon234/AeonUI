local AUI = select(2, ...)

local Schema = AUI.Schema

local DEFAULT = "Default"

---@class AUISavedRoot
---@field version integer
---@field profiles table<string, table> what each profile changes against the defaults, by profile name
---@field chars table<string, table> by player GUID
---@field global table account scope
---@field bad any a saved root that was not a table of this version, kept as it was

---The profile store. Features read `AUI.db[group]` as a plain table and write through `Set`.
---@class AUIStore
---@field trees table<string, table> the declared groups, by id
---@field profile string the active profile's name
---@field root AUISavedRoot! the saved root, set by `Load`
local Store = { trees = {}, profile = DEFAULT }
AUI.Store = Store

AUI.db = {}

---Declares a group of settings as a tree and stamps each setting with its path. The group's resolved table is
---`AUI.db[id]`, built at login, or at once when the store has loaded.
---@param id string
---@param tree table settings and subgroups, by key
---@return table tree the same tree; its settings are what `Set` takes
function Store:Declare(id, tree)
	if self.trees[id] then
		error(("AeonUI: the settings group %s is already declared."):format(id), 2)
	end

	Schema:Stamp(id, tree)
	self.trees[id] = tree

	if self.root then
		AUI.db[id] = Schema:Resolve(tree, self.root.profiles[self.profile][id])
	end

	return tree
end

---Takes what the client loaded into the saved variable and resolves every declared group against the active
---profile. A value that is not a table of version 1 is kept under `bad` in a new root.
---@param saved any
---@return AUISavedRoot root the root to keep in the saved variable
function Store:Load(saved)
	local root = saved

	if type(root) ~= "table" or root.version ~= 1 then
		root = { version = 1, profiles = {}, chars = {}, global = {}, bad = saved }
	end

	-- The Default profile always exists, so there is always a profile to fall back on and to list.
	if type(root.profiles) ~= "table" then
		root.profiles = {}
	end

	if type(root.profiles[DEFAULT]) ~= "table" then
		root.profiles[DEFAULT] = {}
	end

	self.root = root

	local changes = root.profiles[self.profile]

	for id, tree in pairs(self.trees) do
		AUI.db[id] = Schema:Resolve(tree, changes[id])
	end

	return root
end

---Writes one setting: the resolved table, and the active profile's saved change, which is cleared when the value
---equals the default. A refused value changes nothing.
---@param setting AUISetting a setting of a declared tree
---@param value any
---@return boolean ok
---@return string? reason why the value was refused
function Store:Set(setting, value)
	local ok, reason = Schema:Check(setting, value)

	if not ok then
		return false, reason
	end

	local path = setting.path
	local last = #path
	local node = AUI.db

	for index = 1, last - 1 do
		node = node[path[index]]
	end

	node[path[last]] = Schema:Copy(value)
	Schema:Write(self.root.profiles[self.profile], setting, value)

	return true
end
