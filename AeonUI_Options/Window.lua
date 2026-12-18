---@class AUIOptions
---@field Window AUIOptionsWindow

---@type AUI, AUIOptions
local AUI, Options = AeonUI, select(2, ...)

local L = AUI.L

-- The window's size, in units, and its place: centered across, its middle 200 layout pixels above the screen's.
local WIDTH = 920
local HEIGHT = 724
local POSITION = { "CENTER", "CENTER", 0, 200 }

-- How tall the strip over the title is that drags the window, in units.
local TITLE_HEIGHT = 22

---The settings window. Nothing of it exists until it first opens.
---@class AUIOptionsWindow
---@field owner AUIEventOwner! listens for the start of combat while the window shows
---@field frame Frame? created by the first `Open`
local Window = {}
Options.Window = Window
AUI.Options = Window

Window.owner = AUI.Events:Owner(Window)

---Creates the window, hidden, at its default place. Runs once, when the window first opens.
---@param self AUIOptionsWindow
---@return Frame
local function Create(self)
	local frame = CreateFrame("Frame", "AeonUIOptions", UIParent, "SettingsFrameTemplate")

	frame:Hide()
	frame:SetFrameStrata("HIGH")
	frame:EnableMouse(true)
	frame:SetMovable(true)
	frame:SetClampedToScreen(true)
	AUI.Placement:Apply(frame, POSITION, WIDTH, HEIGHT)
	AUI.Controls:Handle(frame, TITLE_HEIGHT)
	frame.NineSlice.Text:SetText("AeonUI")
	-- The template's own click hides the window as one of the client's panels.
	frame.ClosePanelButton:SetScript("OnClick", function()
		frame:Hide()
	end)
	frame:SetScript("OnShow", function()
		self.owner:On("PLAYER_REGEN_DISABLED", self.OnCombat)
	end)
	-- Escape hides the frame itself, so what closing does is done here.
	frame:SetScript("OnHide", function()
		self.owner:Release()
	end)
	tinsert(UISpecialFrames, "AeonUIOptions")

	return frame
end

---Whether the window is on screen.
---@return boolean
function Window:IsOpen()
	return self.frame ~= nil and self.frame:IsShown()
end

---Shows the window. The first call creates it.
function Window:Open()
	local frame = self.frame or Create(self)

	self.frame = frame
	frame:Show()
end

---Hides the window. It has been opened before.
function Window:Close()
	local frame = self.frame
	---@cast frame -nil

	frame:Hide()
end

---Closes the window as combat starts. It does not come back.
function Window:OnCombat()
	self:Close()
	AUI:Print(L["The settings window closed for combat."])
end
