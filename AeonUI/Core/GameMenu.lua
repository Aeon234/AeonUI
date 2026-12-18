local AUI = select(2, ...)

---The button in the game menu that opens the settings window. The client builds the menu's own buttons again each time
---the menu shows and has no place for an addon's, so this one is placed after each layout of the menu.
---@class AUIGameMenu
---@field button Button! created by `Start`
local GameMenu = {}
AUI.GameMenu = GameMenu

---Puts the button directly under Macros, moves the menu's buttons below that down by the button's height and makes the
---menu as much taller. The layout that has just run placed every button of the menu and set the menu's height afresh.
---@param menu GameMenuFrame
local function Place(menu)
	local button = GameMenu.button
	local pool = menu.buttonPool
	local macros

	for candidate in pool:EnumerateActive() do
		if candidate:GetText() == MACROS then
			macros = candidate
		end
	end

	-- A game rule can leave the menu without Macros.
	if not macros then
		button:Hide()

		return
	end

	local height = button:GetHeight()

	for other in pool:EnumerateActive() do
		if other.layoutIndex > macros.layoutIndex then
			local point, relativeTo, relativePoint, x, y = other:GetPoint()

			other:SetPoint(point, relativeTo, relativePoint, x, y - height)
		end
	end

	button:SetPoint("TOPLEFT", macros, "BOTTOMLEFT")
	button:Show()
	menu:SetHeight(menu:GetHeight() + height)
end

---Opens the settings window and closes the menu. In combat the launcher says in chat that it cannot, and the menu stays.
local function OnClick()
	PlaySound(SOUNDKIT.IG_MAINMENU_OPTION)

	if not InCombatLockdown() then
		HideUIPanel(GameMenuFrame)
	end

	AUI.Launcher:Toggle()
end

---Creates the button and has it placed with every layout of the game menu. Runs once, at login.
function GameMenu:Start()
	local button = CreateFrame("Button", "AeonUIGameMenuButton", GameMenuFrame, "MainMenuFrameButtonTemplate")

	button:SetText(AUI.brand)
	button:SetScript("OnClick", OnClick)
	self.button = button
	hooksecurefunc(GameMenuFrame, "Layout", Place)
end
