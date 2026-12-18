local AUI = select(2, ...)

local L = AUI.L

-- The addon that holds the settings window, loaded when the window first opens.
local OPTIONS = "AeonUI_Options"

-- The name of the LibDataBroker launcher, by which LibDBIcon knows the minimap button.
local LAUNCHER = "AeonUI"

---Opens the settings window. Every way in calls `Toggle`. At login it creates the launcher, the minimap button and the
---addon compartment entry.
---@class AUILauncher
local Launcher = {}
AUI.Launcher = Launcher

---A left click is the settings window, a right click edit mode.
---@param _ any the minimap button; nil from the compartment
---@param button string the mouse button
local function OnClick(_, button)
	if button == "RightButton" then
		AUI.EditMode:Toggle()
	else
		Launcher:Toggle()
	end
end

---Fills a tooltip with the brand and what each click opens.
---@param tooltip GameTooltip
local function FillTooltip(tooltip)
	tooltip:AddLine(AUI.brand)
	tooltip:AddDoubleLine(L["Left Click"], SETTINGS, 1, 1, 1, 1, 1, 1)
	tooltip:AddDoubleLine(L["Right Click"], HUD_EDIT_MODE_MENU, 1, 1, 1, 1, 1, 1)
end

---Creates the launcher, the minimap button and the addon compartment entry. Runs once, at login, when the store has
---loaded: the button's place and whether it is hidden are kept in the saved root's account scope.
function Launcher:Start()
	local global = AUI.Store.root.global
	local state = global.minimap

	if type(state) ~= "table" then
		state = {}
		global.minimap = state
	end

	-- While this is set, LibDBIcon adds a compartment entry under the launcher's plain name. The one below has the brand.
	state.showInCompartment = nil

	local launcher = LibStub("LibDataBroker-1.1"):NewDataObject(LAUNCHER, {
		type = "launcher",
		icon = AUI.Media.logo,
		OnClick = OnClick,
		OnTooltipShow = FillTooltip,
	})

	LibStub("LibDBIcon-1.0"):Register(LAUNCHER, launcher, state)

	if AddonCompartmentFrame then
		AddonCompartmentFrame:RegisterAddon({
			text = AUI.brand,
			icon = AUI.Media.logo,
			func = function(_, input)
				OnClick(nil, input.buttonName)
			end,
			funcOnEnter = function(button)
				GameTooltip:SetOwner(button, "ANCHOR_LEFT")
				FillTooltip(GameTooltip)
				GameTooltip:Show()
			end,
			funcOnLeave = GameTooltip_Hide,
		})
	end
end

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
