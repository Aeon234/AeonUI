local AUI = select(2, ...)

local Options = AUI.UnitFrameOptions

-- The keys of the player's resources' settings.
local KEYS = { resources = true }

for _, spec in ipairs(Options.RESOURCES) do
	KEYS[spec.key] = true
end

---Owns the player's resource frames: spawns them the first time they are turned on, applies the active profile, and holds
---back changes to their secure frames until combat ends, keeping only the latest. They stand beside whatever shows the
---player: oUF would hide Blizzard's player frame as it spawns another frame for the unit, so that step is skipped for
---them. While they are off, this only listens for them being turned on.
---@class AUIResources
---@field objects table<string, table> the frames spawned this session, by key
---@field started boolean? the styles and tags are registered and the frames' events followed
---@field watching boolean? settings changes are followed
---@field layoutPending boolean a layout change or a spawn waits for combat to end
local Resources = {
	objects = {},
	layoutPending = false,
}
AUI.Resources = Resources

function Resources:Start()
	if not self.watching then
		self.watching = true
		AUI.Callbacks:Register("Profile", self, self.OnProfileChanged)
	end

	self:Spawn()
end

---Spawns the frames once they are turned on; in combat, waits for combat to end.
function Resources:Spawn()
	if not Options:ResourcesOn() then
		return
	end

	if InCombatLockdown() then
		self.layoutPending = true
		AUI.Events:Register("PLAYER_REGEN_ENABLED", self, self.OnCombatEnded)

		return
	end

	local oUF = AUI.oUF
	local first = not self.started

	if first then
		self.started = true
		AUI.Tags:Register()
		oUF:RegisterStyle("AeonUIPlayerPower", AUI.PlayerPower.Style)
		oUF:RegisterStyle("AeonUIClassPower", AUI.ClassPower.Style)
		AUI.Events:Register("PLAYER_REGEN_ENABLED", self, self.OnCombatEnded)
		AUI.Events:Register("UI_SCALE_CHANGED", self, self.OnScaleChanged)

		local media = LibStub("LibSharedMedia-3.0") --[[@as table]]

		media.RegisterCallback(self, "LibSharedMedia_Registered", "OnMediaRegistered")
	end

	for _, spec in ipairs(Options.RESOURCES) do
		if not self.objects[spec.key] then
			local disable = oUF.DisableBlizzard

			oUF.DisableBlizzard = function() end
			oUF:SetActiveStyle(spec.style)
			self.objects[spec.key] = oUF:Spawn(spec.unit, spec.name)
			oUF.DisableBlizzard = disable
			AUI.Fading:Add(self.objects[spec.key])
		end
	end

	self:ApplyAll(true)

	if first then
		AUI.Fading:Start()
	end
end

---@param layout boolean also apply size and position
function Resources:ApplyAll(layout)
	if layout and InCombatLockdown() then
		self.layoutPending = true
		layout = false
	end

	for _, frame in pairs(self.objects) do
		if layout then
			frame:ApplyLayout()
		end

		frame:ApplyAppearance()
	end
end

---@param path string? the changed setting, or nil when the whole profile may differ
function Resources:OnProfileChanged(path)
	if not path then
		self:Spawn()
		self:ApplyAll(true)

		return
	end

	local key, setting = path:match("^frames%.(%a+)%.([^.]+)")

	-- The class resource stands on the power bar, so a change to one can move the other; both follow All Frames.
	if key and KEYS[key] then
		self:Spawn()
		self:ApplyAll(Options.LAYOUT[setting] == true)
	elseif key == "all" then
		self:ApplyAll(Options.LAYOUT[setting] == true)
	end
end

function Resources:OnCombatEnded()
	if self.layoutPending then
		self.layoutPending = false
		self:Spawn()
		self:ApplyAll(true)
	end
end

---A border or bar texture another addon registers after login can be the one a frame's setting names.
---@param _ string the callback's name
---@param kind string
function Resources:OnMediaRegistered(_, kind)
	if kind == "border" or kind == "statusbar" then
		AUI.Events:Coalesce("playerResourcesMedia", function()
			self:ApplyAll(false)
		end)
	end
end

function Resources:OnScaleChanged()
	self:ApplyAll(true)
end
