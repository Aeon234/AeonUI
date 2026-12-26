-- Offline check of AeonUI/DB/Schema.lua and AeonUI/DB/Store.lua under plain Lua 5.1. Run from the repository root:
--   lua.exe Tools/check_store.lua

local FILES = { "AeonUI/Locale/enUS.lua", "AeonUI/DB/Schema.lua", "AeonUI/DB/Store.lua" }
local GUID, OTHER_GUID = "Player-1-00000001", "Player-1-00000002"

---Loads the files into a new addon table, as the client does after a reload. `AUI.Features` stands in for the
---feature registry: it records each write and counts each pass the store asks for.
local function Fresh()
	local AUI = { Features = { changed = {}, passes = 0 } }

	function AUI.Features:Changed(setting)
		self.changed[#self.changed + 1] = setting
	end

	function AUI.Features:Refresh()
		self.passes = self.passes + 1
	end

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
			code = {
				kind = "string",
				default = "a",
				valid = function(value)
					return value ~= "bad"
				end,
			},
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
	{ S.text.code, "good", true }, { S.text.code, "bad", false }, { S.text.code, 5, false },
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
local root = Store:Load(nil, GUID)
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
Check("get reads a top setting", Store:Get(S.width), 400)
Check("get reads a nested setting", Store:Get(S.text.color), db.text.color)
Check("saved after write", root.profiles.Default.test.width, 400)
Check("the registry is told of the write", #AUI.Features.changed == 1 and AUI.Features.changed[1], S.width)

local ok, reason = Store:Set(S.width, 5000)

Check("write refused", ok, false)
Check("refusal has a reason", reason, "Must be at most 800.")
Check("resolved unchanged by a refusal", db.width, 400)
Check("saved unchanged by a refusal", root.profiles.Default.test.width, 400)
Check("the registry is not told of a refusal", #AUI.Features.changed, 1)
Check("a value the setting's own test refuses", select(2, Store:Set(S.text.code, "bad")), "Not a value this setting accepts.")
Check("resolved unchanged by that refusal", db.text.code, "a")
Check("a saved value that test refuses resolves to the default", Schema:Resolve(S, { text = { code = "bad" } }).text.code, "a")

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

Check("root is reused", AUI2.Store:Load(root, GUID), root)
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

AUI3.Store:Load(root, GUID)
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

AUI4.Store:Load(root, GUID)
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

local replaced = AUI5.Store:Load(old, GUID)

Check("old root is replaced", replaced ~= old, true)
Check("old root is kept", replaced.bad, old)
Check("old root is untouched", old.version == nil and old.profiles == nil and old.schemaVersion == 1, true)
Check("defaults load", AUI5.db.test.width, 369)
Check("a string root is kept", Fresh().Store:Load("text", GUID).bad, "text")
Check("a newer version is kept", Fresh().Store:Load({ version = 2 }, GUID).bad.version, 2)

-- The Default profile always exists.
local emptied = { version = 1, profiles = {}, chars = {}, global = {} }
local AUI6 = Fresh()
local S6 = AUI6.Store:Declare("test", Tree())

Check("valid root is kept", AUI6.Store:Load(emptied, GUID), emptied)
Check("Default is made when every profile is gone", type(emptied.profiles.Default), "table")
Check("no bad data from a valid root", emptied.bad, nil)
Check("a write lands in it", AUI6.Store:Set(S6.width, 200) and emptied.profiles.Default.test.width, 200)
Check("Default that is not a table is replaced", type(Fresh().Store:Load({ version = 1, profiles = { Default = 5 } }, GUID).profiles.Default), "table")
Check("profiles that is not a table is replaced", type(Fresh().Store:Load({ version = 1, profiles = 5 }, GUID).profiles.Default), "table")

-- A group declared after the load resolves at once.
AUI6.Store:Declare("late", { size = { kind = "number", default = 7 } })
Check("late group resolves", AUI6.db.late.size, 7)

-- Whether a load set something aside.
Check("nothing saved sets nothing aside", select(2, Fresh().Store:Load(nil, GUID)), false)
Check("a version 1 root sets nothing aside", select(2, Fresh().Store:Load({ version = 1 }, GUID)), false)
Check("an old root is set aside", select(2, Fresh().Store:Load({ schemaVersion = 1 }, GUID)), true)
Check("a string root is set aside", select(2, Fresh().Store:Load("text", GUID)), true)
Check("a false root is set aside", select(2, Fresh().Store:Load(false, GUID)), true)

-- A second bad root carries the first inside it.
local first = { schemaVersion = 1 }
local second = Fresh().Store:Load(first, GUID)

second.version = 2

local third = Fresh().Store:Load(second, GUID)

Check("the second bad root is kept", third.bad, second)
Check("with the first inside it", third.bad.bad, first)

-- Damaged pieces of a version 1 root are repaired, and the root stays.
local damaged = {
	version = 1,
	profiles = { Default = { test = { width = 500 } }, Two = "text", Three = 5 },
	chars = "text",
	global = 7,
}
local AUI7 = Fresh()

AUI7.Store:Declare("test", Tree())

local kept, aside = AUI7.Store:Load(damaged, GUID)

Check("a damaged root is kept", kept, damaged)
Check("and nothing is set aside", aside, false)
Check("a profile that is a string is dropped", damaged.profiles.Two, nil)
Check("a profile that is a number is dropped", damaged.profiles.Three, nil)
Check("a good profile beside them resolves", AUI7.db.test.width, 500)
Check("chars that is not a table is replaced", type(damaged.chars), "table")
Check("global that is not a table is replaced", type(damaged.global), "table")

-- Profiles. A character with no entry is on Default, and a login writes none.
local saved = {
	version = 1,
	profiles = { Default = { test = { width = 500, text = { name = "Def" } }, other = { size = 3 } } },
}
local P = Fresh()
local SP = P.Store:Declare("test", Tree())

P.Store:Load(saved, GUID)

local pdb, ptext = P.db.test, P.db.test.text

Check("starts on Default", P.Store.profile, "Default")
Check("a login writes no entry", next(saved.chars), nil)
Check("a login asks for no pass", P.Features.passes, 0)

-- A name that is refused.
for index, name in ipairs({ "", "   ", 5, false }) do
	Check(("refused name %d"):format(index), P.Store:Create(name), false)
end

Check("a nil name is refused", P.Store:Create(nil), false)
Check("the refusal has a reason", select(2, P.Store:Create("")), "A profile needs a name.")
Check("a refusal makes no profile", saved.profiles[""], nil)
Check("a refusal keeps the profile", P.Store.profile, "Default")
Check("a refused name asks for no pass", P.Features.passes, 0)

-- Create makes an empty profile and switches to it; the resolved tables are refilled, not replaced.
Check("create", P.Store:Create("Two"), true)
Check("the new profile is active", P.Store.profile, "Two")
Check("the entry names it", saved.chars[GUID].profile, "Two")
Check("it starts empty", next(saved.profiles.Two), nil)
Check("values follow the profile", pdb.width, 369)
Check("nested values follow", ptext.name, "Test")
Check("the group is the same table", P.db.test, pdb)
Check("the subgroup is the same table", P.db.test.text, ptext)
Check("create asks for one pass", P.Features.passes, 1)

-- A write lands in the active profile only.
P.Store:Set(SP.width, 700)
Check("written to the active profile", saved.profiles.Two.test.width, 700)
Check("the other profile is untouched", saved.profiles.Default.test.width, 500)

-- Switch.
Check("switch back", P.Store:Switch("Default"), true)
Check("values follow back", pdb.width, 500)
Check("nested values follow back", ptext.name, "Def")
Check("the entry names Default", saved.chars[GUID].profile, "Default")
Check("switch asks for one pass", P.Features.passes, 2)

local ok2, reason2 = P.Store:Switch("Nope")

Check("a missing profile is refused", ok2, false)
Check("with a reason", reason2, 'There is no profile named "Nope".')
Check("and is not made", saved.profiles.Nope, nil)
Check("and the profile stays", P.Store.profile, "Default")
Check("a nil name is refused by switch", P.Store:Switch(nil), false)
Check("a refused switch asks for no pass", P.Features.passes, 2)

-- Switching to the active profile resolves nothing: a value changed behind the store's back stays.
pdb.width = 1
Check("switch to the active profile", P.Store:Switch("Default"), true)
Check("nothing was resolved", pdb.width, 1)
Check("and no pass was asked for", P.Features.passes, 2)
pdb.width = 500

-- A name that has a profile, without a source, only switches.
Check("create with an existing name", P.Store:Create("Two"), true)
Check("the profile keeps its changes", saved.profiles.Two.test.width, 700)
Check("and is active", pdb.width, 700)

-- Names that differ by case are different profiles.
Check("create with another case", P.Store:Create("two"), true)
Check("is a profile of its own", saved.profiles.two ~= saved.profiles.Two and next(saved.profiles.two), nil)
Check("with defaults", pdb.width, 369)

-- With a source the profile is a copy of it at every depth, groups of unloaded addons included.
Check("create from a source", P.Store:Create("Three", "Default"), true)
Check("the copy is active", P.Store.profile, "Three")
Check("the copy resolves", pdb.width, 500)
Check("the copy equals the source", P.Schema:Equal(saved.profiles.Three, saved.profiles.Default), true)
Check("the copy is another table", saved.profiles.Three ~= saved.profiles.Default, true)
Check("at every depth", saved.profiles.Three.test.text ~= saved.profiles.Default.test.text, true)
Check("an undeclared group is copied", saved.profiles.Three.other.size, 3)
P.Store:Set(SP.width, 600)
Check("a write to the copy leaves the source", saved.profiles.Default.test.width, 500)

local ok3, reason3 = P.Store:Create("Four", "Nope")

Check("a missing source is refused", ok3, false)
Check("with a reason", reason3, 'There is no profile named "Nope".')
Check("and nothing is made", saved.profiles.Four, nil)
Check("and the profile stays", P.Store.profile, "Three")
Check("a refused source asks for no pass", P.Features.passes, 5)

-- A source replaces a profile that already has the name, the active one included.
Check("copy over an existing profile", P.Store:Create("Two", "Three"), true)
Check("the profile is replaced", saved.profiles.Two.test.width, 600)
Check("and active", P.Store.profile, "Two")
Check("copy over the active profile", P.Store:Create("Two", "Default"), true)
Check("the resolved values follow", pdb.width, 500)
Check("a copy over the active profile asks for a pass", P.Features.passes, 7)
Check("a profile copied onto itself", P.Store:Create("Two", "Two"), true)
Check("is unchanged", P.Schema:Equal(saved.profiles.Two, saved.profiles.Default), true)

-- A reload: the character's profile is read back; another character is on Default and gets no entry.
P.Store:Set(SP.width, 650)
saved.profiles.Two.late = { size = 9 }

local P2 = Fresh()

P2.Store:Declare("test", Tree())
Check("no bad data from this root", select(2, P2.Store:Load(saved, GUID)), false)
Check("the profile survives", P2.Store.profile, "Two")
Check("its values resolve", P2.db.test.width, 650)
P2.Store:Declare("late", { size = { kind = "number", default = 7 } })
Check("a late group resolves against the active profile", P2.db.late.size, 9)

local P3 = Fresh()

P3.Store:Declare("test", Tree())
P3.Store:Load(saved, OTHER_GUID)
Check("another character is on Default", P3.Store.profile, "Default")
Check("with Default's values", P3.db.test.width, 500)
Check("and no entry", saved.chars[OTHER_GUID], nil)

-- An entry that names a profile that is gone: Default, and the name is cleared.
saved.chars[GUID].profile = "Gone"

local P4 = Fresh()

P4.Store:Declare("test", Tree())
Check("a missing profile sets nothing aside", select(2, P4.Store:Load(saved, GUID)), false)
Check("falls back to Default", P4.Store.profile, "Default")
Check("resolves Default", P4.db.test.width, 500)
Check("the name is cleared", saved.chars[GUID].profile, nil)
Check("the profile is not remade", saved.profiles.Gone, nil)

-- The same for a name whose profile was not a table.
saved.profiles.Broken = "text"
saved.chars[GUID].profile = "Broken"

local P5 = Fresh()

P5.Store:Load(saved, GUID)
Check("a profile that is not a table counts as gone", P5.Store.profile, "Default")
Check("its name is cleared", saved.chars[GUID].profile, nil)

-- An entry that is not a table counts as none, and a switch replaces it.
saved.chars[GUID] = "Two"

local P6 = Fresh()

P6.Store:Load(saved, GUID)
Check("an entry that is not a table is ignored", P6.Store.profile, "Default")
Check("and left alone at login", saved.chars[GUID], "Two")
Check("a switch from it", P6.Store:Switch("Two"), true)
Check("replaces it", saved.chars[GUID].profile, "Two")

-- Previews: the resolved value changes and the registry is told; the profile keeps what it holds.
local V = Fresh()
local SV = V.Store:Declare("test", Tree())
local previewed = V.Store:Load(nil, GUID)
local changes = previewed.profiles.Default

Check("nothing saved reads as the default", V.Store:Saved(SV.position), SV.position.default)
Check("a preview is accepted", V.Store:Preview(SV.position, { "TOP", "TOP", 0, -5 }), true)
Check("it is resolved", V.db.test.position[4], -5)
Check("the registry is told", V.Features.changed[1], SV.position)
Check("nothing is saved", next(changes), nil)
Check("and the default still reads as saved", V.Store:Saved(SV.position), SV.position.default)

local refused, why = V.Store:Preview(SV.width, 5000)

Check("a preview out of bounds is refused", refused, false)
Check("with a reason", type(why), "string")
Check("and is not resolved", V.db.test.width, 369)
Check("nor told", #V.Features.changed, 1)

V.Store:Set(SV.enabled, false)
V.Store:Preview(SV.enabled, true)
Check("a saved false is read as false", V.Store:Saved(SV.enabled), false)
Check("beside the previewed true", V.Store:Get(SV.enabled), true)
Check("another write saves no preview", changes.test.position, nil)

V.Store:Set(SV.width, 500)
V.Store:Preview(SV.width, 600)
V.Store:Preview(SV.width, V.Store:Saved(SV.width))
Check("back to what is saved", V.db.test.width, 500)
V.Store:Set(SV.position, V.Store:Get(SV.position))
Check("a preview is saved from its resolved value", changes.test.position[4], -5)
Check("as a copy", changes.test.position ~= V.db.test.position, true)
changes.test.width = "wide"
Check("a saved value the setting refuses reads as the default", V.Store:Saved(SV.width), 369)
changes.test.text = "text"
Check("so does one under something that is not a table", V.Store:Saved(SV.text.color), SV.text.color.default)
V.Store:Preview(SV.position, { "LEFT", "LEFT", 7, 0 })
V.Store:Create("Other")
Check("a profile switch drops a preview", V.db.test.position[1], "CENTER")

-- Watch: one listener, told after the feature registry, for every change that refills the resolved tables.
local W = Fresh()
local SW = W.Store:Declare("test", Tree())
local calls, seenTarget, seenPasses, seenWidth = 0, nil, nil, nil
local target = {}

W.Store:Load(nil, GUID)
W.Store:Watch(function(given)
	calls = calls + 1
	seenTarget, seenPasses, seenWidth = given, W.Features.passes, W.db.test.width
end, target)
W.Store:Set(SW.width, 500)
Check("a write is not reported", calls, 0)
W.Store:Preview(SW.width, 510)
Check("nor is a preview", calls, 0)
W.Store:Switch("Default")
Check("nor a switch to the active profile", calls, 0)
W.Store:Switch("Missing")
Check("nor a refused switch", calls, 0)
W.Store:Create("Second")
Check("a new profile is reported", calls, 1)
Check("with the target", seenTarget, target)
Check("after the feature registry's pass", seenPasses, 1)
Check("and after the tables were refilled", seenWidth, 369)
W.Store:Switch("Default")
Check("a switch is reported", calls, 2)
Check("with the profile's values", seenWidth, 500)
W.Store:Create("Default", "Second")
Check("a copy over the active profile is reported", calls, 3)
W.Store:Watch(function()
	calls = calls + 10
end)
W.Store:Switch("Second")
Check("a second listener replaces the first", calls, 13)
W.Store:Watch(nil)
W.Store:Switch("Default")
Check("and none is told once it has ended", calls, 13)

-- List: Default first, then by name, without regard to case; a key that is no name is left out.
local P = Fresh()
local SP = P.Store:Declare("test", Tree())
local rootP = P.Store:Load({ version = 1, profiles = { Zeta = {}, alpha = {}, Beta = { test = { width = 400 } }, beta = {}, [7] = {} } }, GUID)

Check("the list", table.concat(P.Store:List(), ","), "Default,alpha,Beta,beta,Zeta")
Check("a profile made later is listed", P.Store:Create("Mid") and table.concat(P.Store:List(), ","), "Default,alpha,Beta,beta,Mid,Zeta")
Check("the list is a new table each time", P.Store:List() ~= P.Store:List(), true)

-- Reset: the active profile's changes go, in place; the tables are refilled; the registry and the listener follow.
P.Store:Switch("Beta")

local changesP, resolvedP, textP = rootP.profiles.Beta, P.db.test, P.db.test.text
local resets = 0

P.Store:Set(SP.text.name, "Named")
P.Store:Preview(SP.anchor, "RIGHT")
P.Store:Watch(function()
	resets = resets + 1
end)
P.Features.passes = 0
P.Store:Reset()
Check("reset empties the changes", next(changesP), nil)
Check("in the profile's own table", rootP.profiles.Beta, changesP)
Check("a saved value is back at its default", P.db.test.width, 369)
Check("a nested one too", P.db.test.text.name, "Test")
Check("a previewed one too", P.db.test.anchor, "LEFT")
Check("the resolved table is the same table", P.db.test, resolvedP)
Check("and its subgroup", P.db.test.text, textP)
Check("the registry follows once", P.Features.passes, 1)
Check("the listener is told once", resets, 1)
Check("the profile stays active", P.Store.profile, "Beta")
Check("the character's entry stays", rootP.chars[GUID].profile, "Beta")
Check("another profile keeps its changes", rootP.profiles.Mid ~= nil and next(rootP.profiles.alpha) == nil, true)
P.Store:Set(SP.width, 410)
Check("the profile takes writes after a reset", changesP.test.width, 410)

-- Reset on a character with no entry writes none.
local Q = Fresh()

Q.Store:Declare("test", Tree())

local rootQ = Q.Store:Load(nil, OTHER_GUID)

Q.Store:Reset()
Check("a reset writes no entry for the character", rootQ.chars[OTHER_GUID], nil)
Check("and Default is still listed alone", table.concat(Q.Store:List(), ","), "Default")

-- Delete: the active profile and Default are refused; another profile goes, and nothing is resolved again.
local D = Fresh()
local SD = D.Store:Declare("test", Tree())
local rootD = D.Store:Load({
	version = 1,
	profiles = { Default = {}, One = { test = { width = 410 } }, Two = { test = { width = 420 } }, Three = {} },
	chars = {
		[GUID] = { profile = "One", specs = { "Two", "One", "Three" } },
		[OTHER_GUID] = { profile = "Two", specs = { "Two", "Default" } },
		broken = "text",
	},
}, GUID)
local deletes = 0

D.Store:Watch(function()
	deletes = deletes + 1
end)

for _, case in ipairs({
	{ "Default", "The Default profile cannot be deleted." },
	{ "One", "The active profile cannot be deleted." },
	{ "Nope", 'There is no profile named "Nope".' },
	{ nil, 'There is no profile named "nil".' },
}) do
	local deleted, why = D.Store:Delete(case[1])

	Check(("delete of %s is refused"):format(tostring(case[1])), deleted, false)
	Check(("delete of %s has its reason"):format(tostring(case[1])), why, case[2])
end

Check("a refused delete removes nothing", table.concat(D.Store:List(), ","), "Default,One,Three,Two")
D.Store:Preview(SD.width, 415)
Check("delete", D.Store:Delete("Two"), true)
Check("the profile is gone", rootD.profiles.Two, nil)
Check("and no longer listed", table.concat(D.Store:List(), ","), "Default,One,Three")
Check("the active profile stays", D.Store.profile, "One")
Check("nothing is resolved again", D.db.test.width, 415)
Check("the registry makes no pass", D.Features.passes, 0)
Check("the listener is not told", deletes, 0)
Check("this character's specialization gets the active profile", table.concat(rootD.chars[GUID].specs, ","), "One,One,Three")
Check("another character keeps its entry", rootD.chars[OTHER_GUID].profile, "Two")
Check("and its specializations", table.concat(rootD.chars[OTHER_GUID].specs, ","), "Two,Default")
Check("an entry that is no table is left alone", rootD.chars.broken, "text")
Check("a deleted profile cannot be switched to", D.Store:Switch("Two"), false)

local D2 = Fresh()

D2.Store:Load(rootD, OTHER_GUID)
Check("a character whose profile was deleted is on Default", D2.Store.profile, "Default")

-- Delete for a character with no entry, and for one whose specializations are no table.
local D3 = Fresh()
local rootD3 = D3.Store:Load({ version = 1, profiles = { Gone = {} } }, GUID)

Check("delete without an entry", D3.Store:Delete("Gone"), true)
Check("writes none", rootD3.chars[GUID], nil)
rootD3.profiles.Gone = {}
rootD3.chars[GUID] = { specs = "text" }
Check("delete beside specializations that are no table", D3.Store:Delete("Gone"), true)

-- Rename: the table moves to the new key, every entry that names it follows, and nothing is resolved again.
local R = Fresh()
local SR = R.Store:Declare("test", Tree())
local rootR = R.Store:Load({
	version = 1,
	profiles = { Default = {}, One = { test = { width = 410 } }, Two = { test = { width = 420 } } },
	chars = {
		[GUID] = { profile = "One", specs = { "Two", "One" } },
		[OTHER_GUID] = { profile = "One", specs = { "One", "Default" } },
		broken = "text",
		plain = { profile = "Two", specs = "text" },
	},
}, GUID)
local changesR, resolvedR = rootR.profiles.One, R.db.test

for _, case in ipairs({
	{ "Default", "New", "The Default profile cannot be renamed." },
	{ "Nope", "New", 'There is no profile named "Nope".' },
	{ "One", "", "A profile needs a name." },
	{ "One", "  ", "A profile needs a name." },
	{ "One", nil, "A profile needs a name." },
	{ "One", 5, "A profile needs a name." },
	{ "One", "Two", 'There is already a profile named "Two".' },
	{ "One", "One", 'There is already a profile named "One".' },
	{ "One", "Default", 'There is already a profile named "Default".' },
}) do
	local renamed, why = R.Store:Rename(case[1], case[2])
	local name = ("rename of %s to %s"):format(case[1], tostring(case[2]))

	Check(name .. " is refused", renamed, false)
	Check(name .. " has its reason", why, case[3])
end

Check("a refused rename changes no profile", table.concat(R.Store:List(), ","), "Default,One,Two")
Check("nor an entry", rootR.chars[GUID].profile, "One")
R.Store:Preview(SR.width, 415)
Check("rename the active profile", R.Store:Rename("One", "Uno"), true)
Check("the old name has no profile", rootR.profiles.One, nil)
Check("the new name has the same table", rootR.profiles.Uno, changesR)
Check("the active profile has the new name", R.Store.profile, "Uno")
Check("the character's entry follows", rootR.chars[GUID].profile, "Uno")
Check("its specializations follow", table.concat(rootR.chars[GUID].specs, ","), "Two,Uno")
Check("another character's entry follows", rootR.chars[OTHER_GUID].profile, "Uno")
Check("and its specializations", table.concat(rootR.chars[OTHER_GUID].specs, ","), "Uno,Default")
Check("an entry that is no table is left alone by a rename", rootR.chars.broken, "text")
Check("the resolved table is the same table", R.db.test, resolvedR)
Check("with its values, a preview included", R.db.test.width, 415)
Check("a rename asks for no pass", R.Features.passes, 0)
R.Store:Set(SR.width, 430)
Check("a write lands under the new name", rootR.profiles.Uno.test.width, 430)
Check("rename another profile", R.Store:Rename("Two", "Dos"), true)
Check("the active profile stays", R.Store.profile, "Uno")
Check("an entry beside specializations that are no table follows", rootR.chars.plain.profile, "Dos")
Check("a specialization that named it follows", rootR.chars[GUID].specs[1], "Dos")
Check("the list has the new names", table.concat(R.Store:List(), ","), "Default,Dos,Uno")
Check("the old name is free again", R.Store:Rename("Dos", "One"), true)

local R2 = Fresh()

R2.Store:Declare("test", Tree())
R2.Store:Load(rootR, OTHER_GUID)
Check("another character logs in on the renamed profile", R2.Store.profile, "Uno")
Check("with its values", R2.db.test.width, 430)

-- ApplyTemplate: every layout setting of a declared group loses its saved change; the rest of the profile stays.
local function LayoutTree()
	return {
		enabled = { kind = "boolean", default = true, layout = true },
		width = { kind = "number", default = 280, layout = true },
		alpha = { kind = "number", default = 1 },
		bar = {
			enabled = { kind = "boolean", default = true, layout = true },
			position = { kind = "position", default = { "CENTER", "CENTER", 0, 0 }, layout = true },
			name = { kind = "string", default = "Bar" },
		},
		strip = { height = { kind = "number", default = 5, layout = true } },
	}
end

local T = Fresh()
local ST = T.Store:Declare("frame", LayoutTree())
local SO = T.Store:Declare("test", Tree())
local rootT = T.Store:Load({
	version = 1,
	profiles = {
		Default = { frame = { width = 300 } },
		Laid = {
			frame = {
				enabled = false,
				width = 320,
				alpha = 0.5,
				bar = { enabled = false, position = { "TOP", "TOP", 0, -10 }, name = "Named" },
				strip = { height = 9 },
			},
			test = { width = 500 },
			other = { size = 3 },
			broken = "text",
		},
	},
	chars = { [GUID] = { profile = "Laid" } },
}, GUID)
local changesT, resolvedT, barT = rootT.profiles.Laid, T.db.frame, T.db.frame.bar
local applied = 0

T.Store:Watch(function()
	applied = applied + 1
end)
T.Store:Preview(ST.alpha, 0.7)
T.Store:ApplyTemplate()
Check("a layout setting loses its change", changesT.frame.width, nil)
Check("a layout boolean too", changesT.frame.enabled, nil)
Check("and one in a subgroup", changesT.frame.bar.enabled, nil)
Check("and a position", changesT.frame.bar.position, nil)
Check("a subgroup that leaves empty is pruned", changesT.frame.strip, nil)
Check("a setting that is no layout keeps its change", changesT.frame.alpha, 0.5)
Check("in a subgroup too", changesT.frame.bar.name, "Named")
Check("a group with no layout setting is untouched", changesT.test.width, 500)
Check("an undeclared group is left alone", changesT.other.size, 3)
Check("so is a group that is no table", changesT.broken, "text")
Check("the profile's table is the same", rootT.profiles.Laid, changesT)
Check("the resolved width is the default", T.db.frame.width, 280)
Check("the resolved boolean is the default", T.db.frame.enabled, true)
Check("the resolved position is the default", T.db.frame.bar.position[1], "CENTER")
Check("a saved value that is no layout resolves, and its preview is dropped", T.db.frame.alpha, 0.5)
Check("the resolved table is the same table", T.db.frame == resolvedT and T.db.frame.bar == barT, true)
Check("the registry follows once", T.Features.passes, 1)
Check("the listener is told once", applied, 1)
Check("the profile stays active", T.Store.profile, "Laid")
Check("another profile keeps its changes", rootT.profiles.Default.frame.width, 300)
T.Store:Set(SO.width, 369)
T.Store:Set(ST.alpha, 1)
T.Store:Set(ST.bar.name, "Bar")
T.Store:ApplyTemplate()
Check("a template over a profile with nothing to clear", next(changesT.other) ~= nil and changesT.frame == nil, true)
rootT.profiles.Laid.frame = "text"
Check("a declared group saved as text does not stop it", pcall(T.Store.ApplyTemplate, T.Store), true)
Check("and is left as it is", rootT.profiles.Laid.frame, "text")

-- Clean: what an import holds, before it is stored. Every value a declared setting refuses goes, and is counted.
local C = Fresh()
local SC = C.Store:Declare("test", Tree())

C.Store:Declare("frame", LayoutTree())

local rootC = C.Store:Load(nil, GUID)
local good = {
	test = { width = 400, enabled = false, text = { name = "Named", color = { 1, 0, 0 } }, position = { "TOP", "TOP", 0, -5 } },
	frame = { bar = { name = "Bar two" } },
	other = { size = 3, deep = { 1, 2 } },
}
local goodCopy = C.Schema:Copy(good)

Check("a clean profile loses nothing", C.Schema:Clean(C.Store.trees, good), 0)
Check("and is unchanged", C.Schema:Equal(good, goodCopy), true)
Check("an empty profile loses nothing", C.Schema:Clean(C.Store.trees, {}), 0)

local dirty = {
	test = {
		width = 5000,
		enabled = "yes",
		anchor = "TOP",
		text = { name = "123456789", color = { 1, 0, 0 } },
		position = { "TOP", "TOP", 0 },
		gone = "kept",
	},
	frame = { enabled = true, width = "wide", bar = "text", strip = { height = 9, extra = { 1 } } },
	other = "kept too",
	[5] = "a key that is no name",
}

Check("each refused value is counted", C.Schema:Clean(C.Store.trees, dirty), 7)
Check("a number out of bounds goes", dirty.test.width, nil)
Check("a boolean that is text goes", dirty.test.enabled, nil)
Check("a choice that is not offered goes", dirty.test.anchor, nil)
Check("a text that is too long goes", dirty.test.text.name, nil)
Check("its sibling stays", dirty.test.text.color[1], 1)
Check("a position that is short goes", dirty.test.position, nil)
Check("a key the group does not declare stays", dirty.test.gone, "kept")
Check("a good value stays", dirty.frame.enabled, true)
Check("a number that is text goes", dirty.frame.width, nil)
Check("a subgroup that is no table goes", dirty.frame.bar, nil)
Check("a good value in a subgroup stays", dirty.frame.strip.height, 9)
Check("with a key the subgroup does not declare", dirty.frame.strip.extra[1], 1)
Check("a group no addon has declared is kept as it is", dirty.other, "kept too")
Check("so is a key that is no name", dirty[5], "a key that is no name")
Check("a second pass finds nothing", C.Schema:Clean(C.Store.trees, dirty), 0)
Check("a declared group that is no table goes", C.Schema:Clean(C.Store.trees, { test = 5, frame = false }), 2)

-- Import: the changes become the profile, which is switched to.
local imports = 0

C.Store:Watch(function()
	imports = imports + 1
end)

for index, name in ipairs({ "", "  ", 5 }) do
	Check(("import under refused name %d"):format(index), C.Store:Import(name, {}), false)
end

Check("a nil name is refused", C.Store:Import(nil, {}), false)
Check("with a reason", select(2, C.Store:Import("", {})), "A profile needs a name.")
Check("a refused import stores nothing", table.concat(C.Store:List(), ","), "Default")
Check("import", C.Store:Import("In", good), true)
Check("the profile holds the changes", rootC.profiles.In, good)
Check("and is active", C.Store.profile, "In")
Check("the entry names it", rootC.chars[GUID].profile, "In")
Check("its values resolve", C.db.test.width, 400)
Check("nested ones too", C.db.test.text.name, "Named")
Check("the registry follows once", C.Features.passes, 1)
Check("the listener is told once", imports, 1)
Check("an undeclared group comes along", rootC.profiles.In.other.size, 3)
C.Store:Set(SC.width, 410)
Check("an import over the active profile's name", C.Store:Import("In", { test = { width = 420 } }), true)
Check("replaces it", rootC.profiles.In.test.enabled, nil)
Check("and applies it", C.db.test.width == 420 and C.db.test.enabled, true)
Check("with a pass", C.Features.passes, 2)
Check("an import over another profile's name", C.Store:Import("Default", dirty), true)
Check("replaces that one and switches to it", C.Store.profile == "Default" and rootC.profiles.Default, dirty)
Check("a value the cleaning kept resolves", C.db.frame.strip.height, 9)
Check("the profile before is kept", rootC.profiles.In.test.width, 420)

-- An import that was not cleaned resolves as damaged saved data does.
C.Store:Import("Raw", { test = { width = "wide", text = 5 }, frame = "text" })
Check("a refused value resolves to the default", C.db.test.width, 369)
Check("a subgroup that is no table resolves to defaults", C.db.test.text.name, "Test")
Check("a group that is no table resolves to defaults", C.db.frame.width, 280)

-- A group's own function: told once the store has loaded, of each write to the group, and when all were resolved again.
local D = Fresh()
local told, passesThen, sizeThen = {}, nil, nil
local raised = {}

-- The client's, which an error of a group's function goes to.
function CallErrorHandler(problem)
	raised[#raised + 1] = problem
end

local SD = D.Store:Declare("own", { size = { kind = "number", default = 7 } }, function(setting)
	told[#told + 1] = setting or "all"
	passesThen = D.Features.passes
	sizeThen = D.db.own.size
end)
local ST = D.Store:Declare("test", Tree())

Check("a group's function is not told when it is declared", #told, 0)
D.Store:Load(nil, GUID)
Check("it is told once the store has loaded", #told == 1 and told[1], "all")
D.Store:Set(SD.size, 9)
Check("and of a write, with the setting", #told == 2 and told[2], SD.size)
Check("after the value is in place", sizeThen, 9)
D.Store:Preview(SD.size, 10)
Check("and of a preview", #told == 3 and told[3], SD.size)
D.Store:Set(ST.width, 400)
Check("not of a write to another group", #told, 3)
Check("a refused value tells nothing", D.Store:Set(SD.size, "wide") == false and #told, 3)
D.Store:Create("Other")
Check("it is told when all settings were resolved again", #told == 4 and told[4], "all")
Check("before the features follow", passesThen, D.Features.passes - 1)
Check("with the new profile's values in place", sizeThen, 7)
D.Store:Set(SD.size, 11)
D.Store:Reset()
Check("a reset tells it too", #told == 6 and told[6], "all")
Check("with the defaults in place", sizeThen, 7)
D.Store:Declare("late", { size = { kind = "number", default = 7 } }, function()
	told[#told + 1] = "late"
end)
Check("a group declared after the load is not told of it", #told, 6)

-- A function that raises an error stops neither the load nor the features.
local E = Fresh()

E.Store:Declare("own", { size = { kind = "number", default = 7 } }, function()
	error("raised on purpose")
end)
Check("a load whose group raises an error still returns its root", type(E.Store:Load(nil, GUID)), "table")
Check("the error goes to the client's handler", #raised, 1)
E.Store:Create("Other")
Check("a refill still has the features follow", E.Features.passes, 1)

print(("check_store: %d checks passed"):format(checks))
