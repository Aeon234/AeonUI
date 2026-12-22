local AUI = select(2, ...)

local L = AUI.L
local Schema = AUI.Schema
local Features = AUI.Features

local DEFAULT = "Default"
local SECTIONS = { "profiles", "chars", "global" }

---@class AUISavedRoot
---@field version integer
---@field profiles table<string, table> what each profile changes against the defaults, by profile name
---@field chars table<string, table> by player GUID; `profile` names the active profile, `specs` each specialization's
---@field global table account scope
---@field bad any a saved root that was not a table of this version, kept as it was

---The profile store. Features read `AUI.db[group]` as a plain table and write through `Set`.
---@class AUIStore
---@field trees table<string, table> the declared groups, by id
---@field listeners table<string, fun(setting: AUISetting?)> the function a group is told its writes through, by group id
---@field profile string the active profile's name
---@field root AUISavedRoot! the saved root, set by `Load`
---@field guid string! the player's GUID, set by `Load`
---@field watcher fun(target: any)? the listener `Watch` was given
---@field watched any? what the listener is called with
local Store = { trees = {}, listeners = {}, profile = DEFAULT }
AUI.Store = Store

AUI.db = {}

---Resolves every declared group against the active profile. A group that is already resolved is refilled in place,
---so `AUI.db[id]` and its subgroups stay the same tables.
---@param self AUIStore
local function ResolveAll(self)
	local changes = self.root.profiles[self.profile]

	for id, tree in pairs(self.trees) do
		AUI.db[id] = Schema:Resolve(tree, changes[id], AUI.db[id])
	end
end

---Calls a group's function. An error it raises goes to the client's error handler and stops nothing here.
---@param onChange fun(setting: AUISetting?)
---@param setting AUISetting?
local function Tell(onChange, setting)
	xpcall(function()
		onChange(setting)
	end, CallErrorHandler)
end

---Tells every group with a function of its own that all its settings were resolved again.
---@param self AUIStore
local function TellAll(self)
	for _, onChange in pairs(self.listeners) do
		Tell(onChange)
	end
end

---Follows one written setting: the feature registry makes the one call that applies it, and a group with a function of
---its own is told.
---@param self AUIStore
---@param setting AUISetting
local function Changed(self, setting)
	local onChange = self.listeners[setting.path[1]]

	Features:Changed(setting)

	if onChange then
		Tell(onChange, setting)
	end
end

---Resolves every declared group against the active profile, tells the groups with a function of their own, has the
---feature registry follow and tells the listener.
---@param self AUIStore
local function Refill(self)
	ResolveAll(self)
	TellAll(self)
	Features:Refresh()

	if self.watcher then
		self.watcher(self.watched)
	end
end

---Makes an existing profile the character's active one, resolves every declared group against it and has the
---feature registry follow.
---@param self AUIStore
---@param name string
local function Activate(self, name)
	self:Entry().profile = name
	self.profile = name
	Refill(self)
end

---Returns the resolved table that holds a setting's value, and the value's key in it.
---@param setting AUISetting a setting of a declared tree
---@return table node
---@return string key
local function Locate(setting)
	local path = setting.path
	local last = #path
	local node = AUI.db

	for index = 1, last - 1 do
		node = node[path[index]]
	end

	return node, path[last]
end

---Whether a value can name a profile: text that is not empty and not spaces alone.
---@param name any
---@return boolean
local function IsName(name)
	return type(name) == "string" and name:find("%S") ~= nil
end

---Declares a group of settings as a tree and stamps each setting with its path. The group's resolved table is
---`AUI.db[id]`, built at login, or at once when the store has loaded. A group no feature owns may name a function: it is
---called with each of the group's settings that is written, after the write, and with nothing once the store has
---loaded and after every change that resolves all settings again, before the features follow it. A group declared
---after the store has loaded is not told of that.
---@param id string
---@param tree table settings and subgroups, by key
---@param onChange fun(setting: AUISetting?)?
---@return table tree the same tree; its settings are what `Set` takes
function Store:Declare(id, tree, onChange)
	if self.trees[id] then
		error(("AeonUI: the settings group %s is already declared."):format(id), 2)
	end

	Schema:Stamp(id, tree)
	self.trees[id] = tree
	self.listeners[id] = onChange

	if self.root then
		AUI.db[id] = Schema:Resolve(tree, self.root.profiles[self.profile][id])
	end

	return tree
end

---Takes what the client loaded into the saved variable and resolves every declared group against the character's
---profile. A value that is not a table of version 1 is kept under `bad` in a new root. A character with no entry,
---or whose entry names a profile that does not exist, is on the Default profile.
---@param saved any
---@param guid string the player's GUID
---@return AUISavedRoot root the root to keep in the saved variable
---@return boolean setAside whether `saved` held something that is now under `bad`
function Store:Load(saved, guid)
	local root = saved
	local setAside = false

	if type(root) ~= "table" or root.version ~= 1 then
		root = { version = 1, profiles = {}, chars = {}, global = {}, bad = saved }
		setAside = saved ~= nil
	end

	for _, section in ipairs(SECTIONS) do
		if type(root[section]) ~= "table" then
			root[section] = {}
		end
	end

	local profiles = root.profiles

	-- A profile is a table; anything else under a profile's name holds no settings.
	for name, changes in pairs(profiles) do
		if type(changes) ~= "table" then
			profiles[name] = nil
		end
	end

	-- The Default profile always exists, so there is always a profile to fall back on and to list.
	profiles[DEFAULT] = profiles[DEFAULT] or {}

	local entry = root.chars[guid]
	local name = type(entry) == "table" and entry.profile or DEFAULT

	if not profiles[name] then
		entry.profile = nil
		name = DEFAULT
	end

	self.root = root
	self.guid = guid
	self.profile = name
	ResolveAll(self)
	TellAll(self)

	return root, setAside
end

---Returns the character's entry in the saved root, made when it has none or one that is no table.
---@return table
function Store:Entry()
	local chars = self.root.chars
	local entry = chars[self.guid]

	if type(entry) ~= "table" then
		entry = {}
		chars[self.guid] = entry
	end

	return entry
end

---Has `method(target)` called after every change that refills the resolved tables, once the feature registry has
---followed it. There is one listener: a call replaces the last, and one without a method ends it.
---@param method fun(target: any)?
---@param target any?
function Store:Watch(method, target)
	self.watcher, self.watched = method, target
end

---Returns a setting's resolved value. A table is the resolved one itself, for reading only.
---@param setting AUISetting a setting of a declared tree
---@return any
function Store:Get(setting)
	local node, key = Locate(setting)

	return node[key]
end

---Returns what the active profile holds for a setting, whatever the resolved value is: its saved change, when there is
---one the setting accepts, or the default. A table is the profile's own or the declaration's, for reading only.
---@param setting AUISetting a setting of a declared tree
---@return any
function Store:Saved(setting)
	local value = self.root.profiles[self.profile]

	for _, key in ipairs(setting.path) do
		if type(value) ~= "table" then
			return setting.default
		end

		value = value[key]
	end

	if value == nil or not Schema:Check(setting, value) then
		return setting.default
	end

	return value
end

---Writes one setting's resolved value and has the feature registry make the one call that applies it. The profile keeps
---what it holds, so the value is gone with a reload or a profile switch. A refused value changes nothing.
---@param setting AUISetting a setting of a declared tree
---@param value any
---@return boolean ok
---@return string? reason why the value was refused
function Store:Preview(setting, value)
	local ok, reason = Schema:Check(setting, value)

	if not ok then
		return false, reason
	end

	local node, key = Locate(setting)

	node[key] = Schema:Copy(value)
	Changed(self, setting)

	return true
end

---Writes one setting: the resolved table, and the active profile's saved change, which is cleared when the value
---equals the default. The feature registry then makes the one call that applies it. A refused value changes
---nothing.
---@param setting AUISetting a setting of a declared tree
---@param value any
---@return boolean ok
---@return string? reason why the value was refused
function Store:Set(setting, value)
	local ok, reason = Schema:Check(setting, value)

	if not ok then
		return false, reason
	end

	local node, key = Locate(setting)

	node[key] = Schema:Copy(value)
	Schema:Write(self.root.profiles[self.profile], setting, value)
	Changed(self, setting)

	return true
end

---Returns the name of every profile: Default first, then the others by name, without regard to case.
---@return string[]
function Store:List()
	local names = {}

	-- A saved file may hold a key that is no name.
	for name in pairs(self.root.profiles) do
		if type(name) == "string" and name ~= DEFAULT then
			names[#names + 1] = name
		end
	end

	table.sort(names, function(left, right)
		local lowerLeft, lowerRight = left:lower(), right:lower()

		if lowerLeft ~= lowerRight then
			return lowerLeft < lowerRight
		end

		return left < right
	end)
	table.insert(names, 1, DEFAULT)

	return names
end

---Returns the active profile to the defaults: its saved changes are emptied in place, every declared group is resolved
---again and the feature registry follows. The character's entry stays as it is.
function Store:Reset()
	local changes = self.root.profiles[self.profile]

	for key in pairs(changes) do
		changes[key] = nil
	end

	Refill(self)
end

---Clears a profile's saved change of every setting under `node` that a layout template writes.
---@param changes table a profile's saved changes
---@param node table a declared group or subgroup
local function ClearLayout(changes, node)
	for _, child in pairs(node) do
		if type(child.kind) ~= "string" then
			ClearLayout(changes, child)
		elseif child.layout then
			Schema:Write(changes, child, child.default)
		end
	end
end

---Applies the Tank/DPS layout template to the active profile. Its values are the defaults, so every layout setting of a
---declared group loses its saved change. Every declared group is then resolved again and the feature registry follows.
function Store:ApplyTemplate()
	local changes = self.root.profiles[self.profile]

	for _, tree in pairs(self.trees) do
		ClearLayout(changes, tree)
	end

	Refill(self)
end

---Switches the character to an existing profile and resolves every declared group against it. Switching to the
---active profile does nothing.
---@param name string
---@return boolean ok
---@return string? reason why the switch was refused
function Store:Switch(name)
	if not self.root.profiles[name] then
		return false, L["There is no profile named \"%s\"."]:format(tostring(name))
	end

	if name ~= self.profile then
		Activate(self, name)
	end

	return true
end

---Makes a profile and switches to it. Without a source the profile starts empty, and a name that already has a
---profile only switches to it. With a source the profile becomes a copy of the source's changes, which replaces a
---profile that already has the name.
---@param name string
---@param source string? the name of the profile to copy
---@return boolean ok
---@return string? reason why the profile was refused
function Store:Create(name, source)
	local profiles = self.root.profiles

	if not IsName(name) then
		return false, L["A profile needs a name."]
	end

	if source == nil then
		profiles[name] = profiles[name] or {}

		return self:Switch(name)
	end

	if not profiles[source] then
		return false, L["There is no profile named \"%s\"."]:format(tostring(source))
	end

	-- The copy may have replaced the active profile, so the groups are resolved even when the name is unchanged.
	profiles[name] = Schema:Copy(profiles[source])
	Activate(self, name)

	return true
end

---Removes a profile. The active profile stays as it is. A specialization of this character that named the profile
---gets the active one; another character that used it is on Default at its next login.
---@param name string
---@return boolean ok
---@return string? reason why the profile was not removed
function Store:Delete(name)
	local profiles = self.root.profiles

	if name == DEFAULT then
		return false, L["The Default profile cannot be deleted."]
	elseif name == self.profile then
		return false, L["The active profile cannot be deleted."]
	elseif not profiles[name] then
		return false, L["There is no profile named \"%s\"."]:format(tostring(name))
	end

	profiles[name] = nil

	local entry = self.root.chars[self.guid]
	local specs = type(entry) == "table" and entry.specs

	if type(specs) == "table" then
		for index, profile in pairs(specs) do
			if profile == name then
				specs[index] = self.profile
			end
		end
	end

	return true
end

---Gives a profile another name. Every character's entry that names it, for the character or for one of its
---specializations, follows. Nothing is resolved again: the active profile keeps its values under its new name.
---@param old string
---@param new string
---@return boolean ok
---@return string? reason why the profile was not renamed
function Store:Rename(old, new)
	local profiles = self.root.profiles

	if old == DEFAULT then
		return false, L["The Default profile cannot be renamed."]
	elseif not profiles[old] then
		return false, L["There is no profile named \"%s\"."]:format(tostring(old))
	elseif not IsName(new) then
		return false, L["A profile needs a name."]
	elseif profiles[new] then
		return false, L["There is already a profile named \"%s\"."]:format(new)
	end

	profiles[new], profiles[old] = profiles[old], nil

	-- A saved file may hold an entry that is no table.
	for _, entry in pairs(self.root.chars) do
		if type(entry) == "table" then
			if entry.profile == old then
				entry.profile = new
			end

			if type(entry.specs) == "table" then
				for index, profile in pairs(entry.specs) do
					if profile == old then
						entry.specs[index] = new
					end
				end
			end
		end
	end

	if self.profile == old then
		self.profile = new
	end

	return true
end

---Stores saved changes as a profile, which replaces a profile that has the name, the active one included, and switches
---to it. The store keeps the table it is given.
---@param name string
---@param changes table a profile's saved changes, as `Schema:Clean` leaves them
---@return boolean ok
---@return string? reason why the profile was refused
function Store:Import(name, changes)
	if not IsName(name) then
		return false, L["A profile needs a name."]
	end

	self.root.profiles[name] = changes
	Activate(self, name)

	return true
end
