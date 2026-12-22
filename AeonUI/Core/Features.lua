local AUI = select(2, ...)

local L = AUI.L
local Events = AUI.Events

---A feature: a singleton that owns one settings group and runs only while its `enabled` setting is on. Its file
---defines `Enable` and, where it needs them, `Available`, `Disable`, `Apply` and the methods its declarations name
---in `apply`.
---@class AUIFeature
---@field id string the feature's id, which is also the id of its settings group
---@field owner AUIEventOwner everything the feature registers goes through it
---@field db table! the feature's resolved settings, set when the store has loaded
---@field running boolean the registry's: `Enable` has run and the feature has not been turned off since
---@field enables integer the registry's: how often `Enable` has run
---@field failed boolean the registry's: a method raised an error, and the feature is off until a reload
---@field unavailable boolean the registry's: `Available` returned false when last asked
---@field Available? fun(self: AUIFeature): boolean asked before every `Enable`
---@field Enable? fun(self: AUIFeature) creates frames on its first call and registers through `owner`; required
---@field Disable? fun(self: AUIFeature) hides what `Enable` showed, after `owner` was released
---@field Apply? fun(self: AUIFeature) copies the settings into locals and applies all of them

---The feature registry. It starts the features that are on at login, and afterwards follows each write to a
---feature's setting and each profile switch.
---@class AUIFeatures
---@field list AUIFeature[] every feature, in registration order
---@field started integer how many features of the list have been started
---@field byId table<string, AUIFeature> the started features, by id
---@field owner AUIEventOwner! listens for the end of an addon's load while a feature registered after login waits
local Features = { list = {}, started = 0, byId = {} }
AUI.Features = Features

Features.owner = Events:Owner(Features)

---Calls the feature's method `name` under a protected call. An error goes to the client's error handler where it is
---raised. A method the feature lacks counts as done, unless it is required.
---@param feature AUIFeature
---@param name string
---@param required boolean?
---@return boolean ok
---@return any? result what the method returned
local function Call(feature, name, required)
	local method = feature[name]

	if method then
		return xpcall(method, CallErrorHandler, feature)
	elseif required then
		CallErrorHandler(("AeonUI: the feature %s has no method named %s."):format(feature.id, name))

		return false
	end

	return true
end

---Turns a feature off: releases everything its owner holds, then calls `Disable` when `Enable` has run. A request
---`Disable` makes for the end of combat is therefore kept. After a `Disable` that raised an error the owner is
---released once more.
---@param feature AUIFeature
---@return boolean ok false when `Disable` raised an error
local function Stop(feature)
	feature.owner:Release()

	if not feature.running then
		return true
	end

	feature.running = false

	if Call(feature, "Disable") then
		return true
	end

	feature.owner:Release()

	return false
end

---Marks a feature whose method raised an error as failed for the session, turns it off and names it in chat.
---@param feature AUIFeature
---@param stopped boolean? the feature has just been turned off
local function Fail(feature, stopped)
	feature.failed = true

	if not stopped then
		Stop(feature)
	end

	AUI:Print(L["The feature \"%s\" ran into an error and is off for this session."], feature.id)
end

---Brings one feature in line with its `enabled` setting: turns it on when it is available, turns it off, or leaves
---it as it is.
---@param feature AUIFeature
---@param apply boolean? apply every setting of a feature that stays on
local function Sync(feature, apply)
	if feature.failed then
		return
	end

	local on = feature.db.enabled

	if feature.running then
		if not on then
			if not Stop(feature) then
				Fail(feature, true)
			end
		elseif apply and not Call(feature, "Apply") then
			Fail(feature)
		end

		return
	elseif not on then
		return
	end

	if feature.Available then
		local ok, available = Call(feature, "Available")

		if not ok then
			Fail(feature)

			return
		end

		feature.unavailable = not available

		if not available then
			return
		end
	end

	feature.running = true
	feature.enables = feature.enables + 1

	if not (Call(feature, "Enable", true) and Call(feature, "Apply")) then
		Fail(feature)
	end
end

---Registers a feature and declares its settings group. The feature is turned on at login when its `enabled`
---setting is on. A feature registered after login is turned on when the addon that registered it has loaded.
---@param id string
---@param tree table the feature's settings and subgroups, by key; `enabled` is a boolean setting
---@return AUIFeature feature
function Features:New(id, tree)
	local enabled = tree.enabled

	if type(enabled) ~= "table" or enabled.kind ~= "boolean" then
		error(("AeonUI: the feature %s declares no boolean setting named enabled."):format(tostring(id)), 2)
	end

	AUI.Store:Declare(id, tree)

	local feature = { id = id, running = false, enables = 0, failed = false, unavailable = false }
	---@cast feature AUIFeature

	feature.owner = Events:Owner(feature)
	self.list[#self.list + 1] = feature

	if AUI.Store.root then
		feature.db = AUI.db[id]

		-- The feature's methods are defined after this call, so the start waits for the rest of the addon's files.
		if not self.owner.handlers.ADDON_LOADED then
			self.owner:On("ADDON_LOADED", self.Start)
		end
	end

	return feature
end

---Starts every feature registered since the last call, in registration order: gives it its resolved settings and
---turns it on when its `enabled` setting is on. Called at login once the store has loaded.
function Features:Start()
	local list = self.list

	-- A feature turned on here may load an addon that registers more.
	while self.started < #list do
		local index = self.started + 1
		local feature = list[index]

		self.started = index
		self.byId[feature.id] = feature
		feature.db = AUI.db[feature.id]
		Sync(feature)
	end

	self.owner:Off("ADDON_LOADED")
end

---Follows one written setting. `enabled` turns the feature on or off. Any other setting of a feature that is
---running is one call: the method its declaration names in `apply`, or `Apply`.
---@param setting AUISetting
function Features:Changed(setting)
	local path = setting.path
	local feature = self.byId[path[1]]

	if not feature or feature.failed then
		return
	end

	if path[2] == "enabled" and not path[3] then
		Sync(feature)
	elseif feature.running and not Call(feature, setting.apply or "Apply", setting.apply ~= nil) then
		Fail(feature)
	end
end

---Follows what reaches every feature: a profile switch, once the store has refilled the resolved tables, a display
---change, and a default that every frame follows. Every started feature is turned on, turned off, or has all its
---settings applied, in registration order. Edit mode follows them.
function Features:Refresh()
	local list = self.list

	for index = 1, self.started do
		Sync(list[index], true)
	end

	AUI.EditMode:Refresh()
end
