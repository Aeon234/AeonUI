local AUI = select(2, ...)

local L = AUI.L

---@alias AUISettingKind "boolean"|"number"|"choice"|"string"|"color"|"position"

---One declared setting. Inside a declared tree, a table with a `kind` is a setting and a table without one is a
---subgroup.
---@class AUISetting
---@field kind AUISettingKind
---@field default any
---@field min number? the lowest number accepted
---@field max number? the highest number accepted
---@field step number? from one number a slider offers to the next; not part of the check
---@field label string? the name beside the setting's control
---@field tip string? what the setting does, where its label does not say enough: its row's tooltip, which search reads
---@field keywords string? more words search finds the setting by
---@field layout boolean? a layout template writes this setting: a position, a size or what is shown
---@field values string[]? a choice's values, in display order
---@field names table<string, string>? what a choice's values are called in its list; a value without a name is its own
---@field off (fun(): boolean)? whether the setting does nothing as things are, so its row is grayed
---@field list (fun(): string[])? what a string's row offers, read each time its list opens; any text is still accepted
---@field face (fun(choice: string): string)? the font file a choice of that list is shown in
---@field sample (fun(choice: string): (string|number)?, boolean?)? the texture a choice of that list is shown over: a
---file, or an atlas with true; nothing for a choice without one
---@field picture (fun(value: string): string|number, boolean, number[]?)? the square picture before a choice's name in
---its list: a file, or an atlas with true, and the part of a file
---@field maxLength integer? the longest string accepted
---@field valid (fun(value: any): boolean)? a further test of a value its kind accepts; false refuses it
---@field apply string? the feature method that applies this setting; the feature's `Apply` when absent
---@field path string[] the keys from the group id down to this setting, set when the tree is declared

---The pure functions over declarations: the kind checks, the resolved table and the sparse saved write. Plain Lua,
---so the offline check loads this file as it is.
---@class AUISchema
local Schema = {}
AUI.Schema = Schema

local POINTS = {
	TOPLEFT = true,
	TOP = true,
	TOPRIGHT = true,
	LEFT = true,
	CENTER = true,
	RIGHT = true,
	BOTTOMLEFT = true,
	BOTTOM = true,
	BOTTOMRIGHT = true,
}

---@param value any
---@return boolean
local function IsFinite(value)
	return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

---@param value table
---@return integer count the number of keys
local function CountKeys(value)
	local count = 0

	for _ in pairs(value) do
		count = count + 1
	end

	return count
end

---One function per kind. Each returns why `value` is refused, or nil when it is accepted.
---@type table<string, fun(setting: AUISetting, value: any): string?>
local REFUSALS = {}

REFUSALS.boolean = function(_, value)
	return type(value) ~= "boolean" and L["Must be true or false."] or nil
end

REFUSALS.number = function(setting, value)
	if not IsFinite(value) then
		return L["Must be a number."]
	elseif setting.min and value < setting.min then
		return L["Must be at least %s."]:format(setting.min)
	elseif setting.max and value > setting.max then
		return L["Must be at most %s."]:format(setting.max)
	end

	return nil
end

REFUSALS.choice = function(setting, value)
	for _, choice in ipairs(setting.values) do
		if value == choice then
			return nil
		end
	end

	return L["Must be one of: %s."]:format(table.concat(setting.values, ", "))
end

REFUSALS.string = function(setting, value)
	if type(value) ~= "string" then
		return L["Must be text."]
	-- shortcut: counts bytes, so text outside ASCII reaches the limit early; count characters when a text box needs it
	elseif setting.maxLength and #value > setting.maxLength then
		return L["Must be at most %d characters."]:format(setting.maxLength)
	end

	return nil
end

-- `{ r, g, b }` or `{ r, g, b, a }`, each from 0 to 1. With three or four keys in all, finding 1 to that count
-- leaves no room for any other key.
REFUSALS.color = function(_, value)
	local count = type(value) == "table" and CountKeys(value) or 0

	if count ~= 3 and count ~= 4 then
		return L["Must be a color."]
	end

	for index = 1, count do
		local part = value[index]

		if not IsFinite(part) or part < 0 or part > 1 then
			return L["Must be a color."]
		end
	end

	return nil
end

-- `{ point, relativePoint, x, y }` and no other key.
REFUSALS.position = function(_, value)
	if
		type(value) == "table"
		and CountKeys(value) == 4
		and POINTS[value[1]]
		and POINTS[value[2]]
		and IsFinite(value[3])
		and IsFinite(value[4])
	then
		return nil
	end

	return L["Must be a position."]
end

---Whether `value` is one the setting accepts.
---@param setting AUISetting
---@param value any
---@return boolean ok
---@return string? reason why the value is refused
function Schema:Check(setting, value)
	local reason = REFUSALS[setting.kind](setting, value)

	if not reason and setting.valid and not setting.valid(value) then
		reason = L["Not a value this setting accepts."]
	end

	if reason then
		return false, reason
	end

	return true
end

---Whether two values are equal, comparing tables by their contents.
---@param a any
---@param b any
---@return boolean
function Schema:Equal(a, b)
	if a == b then
		return true
	elseif type(a) ~= "table" or type(b) ~= "table" then
		return false
	end

	for key, value in pairs(a) do
		if not self:Equal(value, b[key]) then
			return false
		end
	end

	for key in pairs(b) do
		if a[key] == nil then
			return false
		end
	end

	return true
end

---Returns `value`, or a copy of it at every depth when it is a table.
---@generic T
---@param value T
---@return T
function Schema:Copy(value)
	if type(value) ~= "table" then
		return value
	end

	local copy = {}

	for key, item in pairs(value) do
		copy[key] = self:Copy(item)
	end

	return copy
end

---@param node table a group or subgroup
---@param path string[] the keys that lead to `node`
local function StampNode(node, path)
	for key, child in pairs(node) do
		local childPath = { unpack(path) }
		childPath[#childPath + 1] = key

		local name = table.concat(childPath, ".")

		if type(child) ~= "table" then
			error(("AeonUI: %s is neither a setting nor a subgroup."):format(name))
		elseif type(child.kind) ~= "string" then
			StampNode(child, childPath)
		elseif not REFUSALS[child.kind] then
			error(("AeonUI: %s has the unknown kind %s."):format(name, child.kind))
		else
			child.path = childPath

			local reason = REFUSALS[child.kind](child, child.default)

			if reason then
				error(("AeonUI: the default of %s is refused: %s"):format(name, reason))
			end
		end
	end
end

---Stamps every setting of a declared tree with its path. Raises an error for an entry that is neither a setting nor
---a subgroup, an unknown kind, or a default its own setting refuses.
---@param id string the group id, the first key of every path
---@param tree table
function Schema:Stamp(id, tree)
	StampNode(tree, { id })
end

---Builds the resolved table of a stamped tree or subgroup: every default, with the saved change laid over it where
---one exists and passes the setting's check. Tables are copied, so the result shares nothing with the declaration or
---with saved data. Saved keys the tree does not declare are ignored.
---@param tree table
---@param saved any the saved changes for this tree; anything but a table counts as none
---@param resolved table? an earlier result for this tree to refill in place, subgroups included
---@return table resolved
function Schema:Resolve(tree, saved, resolved)
	resolved = resolved or {}

	for key, node in pairs(tree) do
		local value

		if type(saved) == "table" then
			value = saved[key]
		end

		if type(node.kind) ~= "string" then
			resolved[key] = self:Resolve(node, value, resolved[key])
		elseif value == nil or not self:Check(node, value) then
			resolved[key] = self:Copy(node.default)
		else
			resolved[key] = self:Copy(value)
		end
	end

	return resolved
end

---Removes from saved changes every value that its declared setting refuses, and everything but a table where a group
---or a subgroup is declared. What no tree declares is left as it is: it is checked when its group is resolved.
---@param tree table a stamped tree or subgroup
---@param saved table the saved changes for this tree
---@return integer dropped how many values were removed
local function CleanNode(tree, saved)
	local dropped = 0

	for key, node in pairs(tree) do
		local value = saved[key]

		if value == nil then
			-- Nothing is saved for this setting or subgroup.
		elseif type(node.kind) == "string" then
			if not Schema:Check(node, value) then
				saved[key] = nil
				dropped = dropped + 1
			end
		elseif type(value) == "table" then
			dropped = dropped + CleanNode(node, value)
		else
			saved[key] = nil
			dropped = dropped + 1
		end
	end

	return dropped
end

---Removes from a profile's saved changes, in place, every value that a declared setting refuses, as an import needs
---before the profile is stored. A group no addon has declared is kept as it is.
---@param trees table<string, table> the declared groups, by id
---@param changes table a profile's saved changes
---@return integer dropped how many values were removed
function Schema:Clean(trees, changes)
	return CleanNode(trees, changes)
end

---Removes the entry at `path` under `node`, then each table on the way that this leaves empty.
---@param node table
---@param path string[]
---@param index integer the position in `path` of the key to follow from `node`
local function Clear(node, path, index)
	local key = path[index]

	if index == #path then
		node[key] = nil

		return
	end

	local child = node[key]

	if type(child) == "table" then
		Clear(child, path, index + 1)

		if next(child) == nil then
			node[key] = nil
		end
	end
end

---Records `value` as the profile's change for `setting`. A value equal to the default clears the change instead,
---with every table that leaves empty; the profile's own table stays. Nothing else in the profile is touched.
---@param changes table a profile's saved changes
---@param setting AUISetting
---@param value any a value the setting accepts
function Schema:Write(changes, setting, value)
	local path = setting.path

	if self:Equal(value, setting.default) then
		Clear(changes, path, 1)

		return
	end

	local last = #path
	local node = changes

	for index = 1, last - 1 do
		local child = node[path[index]]

		if type(child) ~= "table" then
			child = {}
			node[path[index]] = child
		end

		node = child
	end

	node[path[last]] = self:Copy(value)
end
