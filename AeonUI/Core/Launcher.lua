local AUI = select(2, ...)

-- The addon that holds the settings window, loaded when the window first opens.
local OPTIONS = "AeonUI_Options"

---Opens the settings window. Every way in calls `Toggle`.
---@class AUILauncher
local Launcher = {}
AUI.Launcher = Launcher

---Opens the settings window on a page, or on the page last shown. Without a page it closes a window that is open. In
---combat it says in chat that it cannot. An open edit mode is left first, which asks about unsaved moves, and the window
---opens when it has left. The first call loads the window's addon, and says in chat why when that fails.
---@param page string? a page's id
---@param tab string? the id of one of that page's tabs
function Launcher:Toggle(page, tab)
	if InCombatLockdown() then
		AUI:Print("%s", ERR_NOT_IN_COMBAT)

		return
	end

	if AUI.EditMode:IsOpen() then
		AUI.EditMode:Close(function()
			self:Toggle(page, tab)
		end)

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

	if not page and window:IsOpen() then
		window:Close()
	else
		window:Open(page, tab)
	end
end
