local AUI = select(2, ...)

-- The addon that holds the settings window, loaded when the window first opens.
local OPTIONS = "AeonUI_Options"

---Opens the settings window. Every way in calls `Toggle`.
---@class AUILauncher
local Launcher = {}
AUI.Launcher = Launcher

---Opens the settings window, or closes one that is open. In combat it says in chat that it cannot. The first call loads
---the window's addon, and says in chat why when that fails.
function Launcher:Toggle()
	if InCombatLockdown() then
		AUI:Print("%s", ERR_NOT_IN_COMBAT)

		return
	end

	if not AUI.Options then
		local loaded, reason = C_AddOns.LoadAddOn(OPTIONS)

		if not loaded then
			AUI:Print(ADDON_LOAD_FAILED, OPTIONS, reason and _G["ADDON_" .. reason] or UNKNOWN)

			return
		end
	end

	-- Set by the addon's own file.
	local window = AUI.Options
	---@cast window -nil

	if window:IsOpen() then
		window:Close()
	else
		window:Open()
	end
end
