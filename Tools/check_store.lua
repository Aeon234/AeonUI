-- Offline check of AeonUI/DB/Schema.lua and AeonUI/DB/Store.lua under plain Lua 5.1. Run from the repository root:
--   lua.exe Tools/check_store.lua

local FILES = { "AeonUI/Locale/enUS.lua", "AeonUI/DB/Schema.lua", "AeonUI/DB/Store.lua" }

---Loads the files into a new addon table, as the client does after a reload.
local function Fresh()
	local AUI = {}

	for _, file in ipairs(FILES) do
		assert(loadfile(file))("AeonUI", AUI)
	end

	return AUI
end

local function Tree()
	return {
		enabled = { kind = "boolean", default = true },
		width = { kind = "number", default = 369, min = 100, max = 800 },
		anchor = { kind = "choice", default = "LEFT", values = { "LEFT", "CENTER", "RIGHT" } },
		text = {
			name = { kind = "string", default = "Test", maxLength = 8 },
			color = { kind = "color", default = { 1, 1, 1 } },
		},
		position = { kind = "position", default = { "CENTER", "CENTER", 0, 0 } },
	}
end

local checks = 0

local function Check(name, got, want)
	if got ~= want then
		error(("%s: got %s, want %s"):format(name, tostring(got), tostring(want)), 2)
	end

	checks = checks + 1
end

local AUI = Fresh()
local Schema, Store = AUI.Schema, AUI.Store
local S = Store:Declare("test", Tree())

-- Stamping.
Check("path of a top setting", table.concat(S.width.path, "."), "test.width")
Check("path of a nested setting", table.concat(S.text.color.path, "."), "test.text.color")
Check("a subgroup gets no path", S.text.path, nil)
Check("declaring a group twice", pcall(Store.Declare, Store, "test", Tree()), false)
Check("unknown kind", pcall(Schema.Stamp, Schema, "x", { a = { kind = "list", default = 1 } }), false)
Check("default its setting refuses", pcall(Schema.Stamp, Schema, "x", { a = { kind = "number", default = 5, min = 10 } }), false)
Check("entry that is not a table", pcall(Schema.Stamp, Schema, "x", { a = 5 }), false)

-- Kind checks: each row is a setting, a value and whether it is accepted.
local huge = math.huge
local cases = {
	{ S.enabled, true, true }, { S.enabled, false, true }, { S.enabled, 1, false }, { S.enabled, nil, false },
	{ S.width, 100, true }, { S.width, 800, true }, { S.width, 400.5, true }, { S.width, 99, false },
	{ S.width, 801, false }, { S.width, "400", false }, { S.width, huge, false }, { S.width, -huge, false },
	{ S.width, 0 / 0, false }, { S.width, nil, false },
	{ S.anchor, "CENTER", true }, { S.anchor, "TOP", false }, { S.anchor, 1, false }, { S.anchor, nil, false },
	{ S.text.name, "", true }, { S.text.name, "12345678", true }, { S.text.name, "123456789", false },
	{ S.text.name, 5, false },
	{ S.text.color, { 0, 0.5, 1 }, true }, { S.text.color, { 0, 0.5, 1, 0 }, true },
	{ S.text.color, { 0, 0.5 }, false }, { S.text.color, { 0, 0.5, 1, 1, 1 }, false },
	{ S.text.color, { 0, 0.5, 1.1 }, false }, { S.text.color, { 0, -0.1, 1 }, false },
	{ S.text.color, { 0, 0.5, "1" }, false }, { S.text.color, { r = 0, g = 0.5, b = 1 }, false },
	{ S.text.color, { 0, 0.5, 1, a = 1 }, false }, { S.text.color, { 0, 0.5, 0 / 0 }, false },
	{ S.text.color, "red", false },
	{ S.position, { "TOPLEFT", "BOTTOMRIGHT", -12.5, 300 }, true },
	{ S.position, { "TOPLEFT", "BOTTOMRIGHT", 0 }, false }, { S.position, { "TOPLEFT", "MIDDLE", 0, 0 }, false },
	{ S.position, { "topleft", "CENTER", 0, 0 }, false }, { S.position, { "CENTER", "CENTER", huge, 0 }, false },
	{ S.position, { "CENTER", "CENTER", 0, 0, 0 }, false }, { S.position, { "CENTER", "CENTER", 0, "0" }, false },
	{ S.position, { "CENTER", "CENTER", 0, 0, relativeTo = "x" }, false }, { S.position, 5, false },
}

for index, case in ipairs(cases) do
	local ok, reason = Schema:Check(case[1], case[2])
	local name = ("case %d (%s)"):format(index, table.concat(case[1].path, "."))

	Check(name, ok, case[3])
	Check(name .. " reason", type(reason), ok and "nil" or "string")
end

Check("reason names the bound", select(2, Schema:Check(S.width, 99)), "Must be at least 100.")
Check("reason lists the choices", select(2, Schema:Check(S.anchor, "TOP")), "Must be one of: LEFT, CENTER, RIGHT.")

-- Table equality.
Check("equal scalars", Schema:Equal(1, 1), true)
Check("unequal scalars", Schema:Equal(1, 2), false)
Check("equal tables", Schema:Equal({ 1, { a = 2 } }, { 1, { a = 2 } }), true)
Check("nested difference", Schema:Equal({ 1, { a = 2 } }, { 1, { a = 3 } }), false)
Check("extra key on the right", Schema:Equal({ 1 }, { 1, 2 }), false)
Check("extra key on the left", Schema:Equal({ 1, 2 }, { 1 }), false)
Check("table against scalar", Schema:Equal({}, 1), false)

-- A first login: no saved root.
local root = Store:Load(nil)
local db = AUI.db.test

Check("new root version", root.version, 1)
Check("new root has Default", type(root.profiles.Default), "table")
Check("new root keeps nothing bad", root.bad, nil)
Check("default boolean", db.enabled, true)
Check("default number", db.width, 369)
Check("default nested string", db.text.name, "Test")
Check("default color is a copy", db.text.color ~= S.text.color.default and Schema:Equal(db.text.color, { 1, 1, 1 }), true)

-- A checked write.
Check("write accepted", Store:Set(S.width, 400), true)
Check("resolved after write", db.width, 400)
Check("saved after write", root.profiles.Default.test.width, 400)

local ok, reason = Store:Set(S.width, 5000)

Check("write refused", ok, false)
Check("refusal has a reason", reason, "Must be at most 800.")
Check("resolved unchanged by a refusal", db.width, 400)
Check("saved unchanged by a refusal", root.profiles.Default.test.width, 400)

-- A false value is a change like any other.
Store:Set(S.enabled, false)
Check("false resolved", db.enabled, false)
Check("false saved", root.profiles.Default.test.enabled, false)

-- Nested writes, and tables copied on the way in.
local color = { 1, 0, 0 }

Store:Set(S.text.color, color)
Store:Set(S.text.name, "Two")
color[1] = 0
Check("resolved color is a copy", db.text.color[1], 1)
Check("saved color is a copy", root.profiles.Default.test.text.color[1], 1)
Check("resolved and saved colors are separate", db.text.color ~= root.profiles.Default.test.text.color, true)

-- A reload: the same root, loaded by a new copy of the files.
local AUI2 = Fresh()
local S2 = AUI2.Store:Declare("test", Tree())

Check("root is reused", AUI2.Store:Load(root), root)
Check("number survives", AUI2.db.test.width, 400)
Check("false survives", AUI2.db.test.enabled, false)
Check("nested string survives", AUI2.db.test.text.name, "Two")
Check("color survives", Schema:Equal(AUI2.db.test.text.color, { 1, 0, 0 }), true)
Check("untouched setting keeps its default", AUI2.db.test.anchor, "LEFT")

-- Setting the default clears the change and prunes what that empties.
AUI2.Store:Set(S2.text.name, "Test")
Check("one of two cleared", root.profiles.Default.test.text.name, nil)
Check("its sibling stays", Schema:Equal(root.profiles.Default.test.text.color, { 1, 0, 0 }), true)
AUI2.Store:Set(S2.text.color, { 1, 1, 1 })
Check("emptied subgroup pruned", root.profiles.Default.test.text, nil)
Check("resolved holds the default again", Schema:Equal(AUI2.db.test.text.color, { 1, 1, 1 }), true)
AUI2.Store:Set(S2.width, 369)
AUI2.Store:Set(S2.enabled, true)
Check("emptied group pruned", root.profiles.Default.test, nil)
Check("the profile's table stays", type(root.profiles.Default), "table")
AUI2.Store:Set(S2.width, 369)
Check("clearing what is not saved is harmless", next(root.profiles.Default), nil)

-- Saved data the loaded files do not declare is left alone.
root.profiles.Default.other = { size = 3 }
root.profiles.Default.test = { gone = 1, width = 500 }
root.profiles.Two = { test = { width = 700 } }

local AUI3 = Fresh()
local S3 = AUI3.Store:Declare("test", Tree())

AUI3.Store:Load(root)
Check("declared key resolves", AUI3.db.test.width, 500)
Check("undeclared key is not resolved", AUI3.db.test.gone, nil)
AUI3.Store:Set(S3.width, 369)
Check("undeclared key in the group stays", root.profiles.Default.test.gone, 1)
Check("another addon's group stays", root.profiles.Default.other.size, 3)
Check("another profile stays", root.profiles.Two.test.width, 700)

-- Saved values that fail the check resolve to the default and stay saved.
root.profiles.Default.test = { width = 5000, enabled = "yes", text = "broken", anchor = "TOP" }

local AUI4 = Fresh()
local S4 = AUI4.Store:Declare("test", Tree())

AUI4.Store:Load(root)
Check("bad number resolves to the default", AUI4.db.test.width, 369)
Check("bad boolean resolves to the default", AUI4.db.test.enabled, true)
Check("bad choice resolves to the default", AUI4.db.test.anchor, "LEFT")
Check("subgroup saved as a string resolves to defaults", AUI4.db.test.text.name, "Test")
Check("bad value stays saved", root.profiles.Default.test.width, 5000)
AUI4.Store:Set(S4.text.name, "New")
Check("a write replaces a damaged subgroup", root.profiles.Default.test.text.name, "New")

-- A root that is not version 1 is kept whole under `bad`.
local old = { profilesByID = { p00000001 = { name = "Default" } }, schemaVersion = 1 }
local AUI5 = Fresh()

AUI5.Store:Declare("test", Tree())

local replaced = AUI5.Store:Load(old)

Check("old root is replaced", replaced ~= old, true)
Check("old root is kept", replaced.bad, old)
Check("old root is untouched", old.version == nil and old.profiles == nil and old.schemaVersion == 1, true)
Check("defaults load", AUI5.db.test.width, 369)
Check("a string root is kept", Fresh().Store:Load("text").bad, "text")
Check("a newer version is kept", Fresh().Store:Load({ version = 2 }).bad.version, 2)

-- The Default profile always exists.
local emptied = { version = 1, profiles = {}, chars = {}, global = {} }
local AUI6 = Fresh()
local S6 = AUI6.Store:Declare("test", Tree())

Check("valid root is kept", AUI6.Store:Load(emptied), emptied)
Check("Default is made when every profile is gone", type(emptied.profiles.Default), "table")
Check("no bad data from a valid root", emptied.bad, nil)
Check("a write lands in it", AUI6.Store:Set(S6.width, 200) and emptied.profiles.Default.test.width, 200)
Check("Default that is not a table is replaced", type(Fresh().Store:Load({ version = 1, profiles = { Default = 5 } }).profiles.Default), "table")
Check("profiles that is not a table is replaced", type(Fresh().Store:Load({ version = 1, profiles = 5 }).profiles.Default), "table")

-- A group declared after the load resolves at once.
AUI6.Store:Declare("late", { size = { kind = "number", default = 7 } })
Check("late group resolves", AUI6.db.late.size, 7)

print(("check_store: %d checks passed"):format(checks))
