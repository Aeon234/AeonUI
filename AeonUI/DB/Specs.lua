local AUI = select(2, ...)

local Store = AUI.Store

local EVENT = "PLAYER_SPECIALIZATION_CHANGED"

---A profile per specialization, for this character. The file loads on Retail only: where it does not, `AUI.Specs` is
---nil. The character's assignments are `chars[guid].specs`, a profile's name by specialization index, and the table is
---absent while this is switched off.
---@class AUISpecs
---@field owner AUIEventOwner listens for a change of specialization while the character has this switched on
local Specs = {}
AUI.Specs = Specs

Specs.owner = AUI.Events:Owner(Specs)

---Returns the character's assignments, or nil while it has none.
---@return table<integer, string>?
local function GetAssignments()
	local entry = Store.root.chars[Store.guid]
	local specs = type(entry) == "table" and entry.specs

	return type(specs) == "table" and specs or nil
end

---Whether this is switched on for the character.
---@return boolean
function Specs:IsOn()
	return GetAssignments() ~= nil
end

---Whether the character's specialization picks its profile: this is switched on and the character has a
---specialization, which is one that is assigned a profile.
---@return boolean
function Specs:Picks()
	local specs = GetAssignments()

	return specs ~= nil and specs[C_SpecializationInfo.GetSpecialization()] ~= nil
end

---Returns how many specializations the character's class has.
---@return integer
function Specs:Count()
	local _, classID = UnitClassBase("player")

	return classID and C_SpecializationInfo.GetNumSpecializationsForClassID(classID) or 0
end

---Returns a specialization's name, as the client names it.
---@param index integer
---@return string
function Specs:GetName(index)
	local _, name = C_SpecializationInfo.GetSpecializationInfo(index)

	return name or UNKNOWN
end

---Returns the profile a specialization is assigned, or nil while this is switched off.
---@param index integer
---@return string?
function Specs:Get(index)
	local specs = GetAssignments()

	return specs and specs[index]
end

---Switches to the profile of the current specialization, and gives the active profile to every specialization whose
---own is gone. A character without a specialization has an index that is assigned none, and stays as it is.
function Specs:Follow()
	local specs = GetAssignments()

	if not specs then
		return
	end

	local name = specs[C_SpecializationInfo.GetSpecialization()]

	-- The store refuses a profile that is gone.
	if name ~= nil then
		Store:Switch(name)
	end

	local profiles = Store.root.profiles

	for index, assigned in pairs(specs) do
		if not profiles[assigned] then
			specs[index] = Store.profile
		end
	end
end

---Switches this on or off for the character. On, every specialization of its class gets the active profile. Off, the
---assignments are removed and the active profile stays.
---@param on boolean
function Specs:SetOn(on)
	self.owner:Off(EVENT)

	if not on then
		local entry = Store.root.chars[Store.guid]

		if type(entry) == "table" then
			entry.specs = nil
		end

		return
	end

	local specs = {}

	for index = 1, self:Count() do
		specs[index] = Store.profile
	end

	-- A character that never switched its profile gets its entry here.
	Store:Entry().specs = specs
	self.owner:OnUnit(EVENT, self.Follow, "player")
end

---Assigns a profile to a specialization, and switches to it at once when that is the current one. Does nothing while
---this is switched off.
---@param index integer
---@param name string a profile's name
function Specs:Set(index, name)
	local specs = GetAssignments()

	if specs then
		specs[index] = name
		self:Follow()
	end
end

---Assigns the active profile to the current specialization, so that a profile just made stays when the
---specialization is next looked at. Does nothing while this is switched off, or for a character without a
---specialization.
function Specs:Keep()
	local specs = GetAssignments()
	local index = C_SpecializationInfo.GetSpecialization()

	if specs and specs[index] ~= nil then
		specs[index] = Store.profile
	end
end

---Called at login, once the store has loaded and before the features start: a character that has this switched on is
---listened for and switched to its specialization's profile.
function Specs:Start()
	if self:IsOn() then
		self.owner:OnUnit(EVENT, self.Follow, "player")
		self:Follow()
	end
end
