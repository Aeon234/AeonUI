local AUI = select(2, ...)

---AeonUI's own edit mode: a mover over every frame a running feature has registered one for. Nothing is created until it
---first opens.
---@class AUIEditMode
---@field root Frame? covers the screen and holds the movers; shown while edit mode is open
---@field movers table<AUISetting, AUIMover> every mover made, by the position setting it edits
local EditMode = { movers = {} }
AUI.EditMode = EditMode

---@return Frame
local function CreateRoot()
	local root = CreateFrame("Frame", "AeonUIEditMode", UIParent)

	root:Hide()
	root:SetFrameStrata("BACKGROUND")
	root:SetAllPoints(UIParent)

	return root
end

---Shows a mover for each one registered whose frame can be moved now, and hides the rest. A feature that is off has none
---registered.
---@param self AUIEditMode
---@param root Frame
local function ShowMovers(self, root)
	local movers = self.movers

	for _, mover in pairs(movers) do
		mover:Hide()
	end

	for _, feature in ipairs(AUI.Features.list) do
		for _, spec in ipairs(feature.owner.movers) do
			local frame = spec.GetFrame()

			if frame then
				local mover = movers[spec.position]

				if not mover then
					mover = Mixin(CreateFrame("Frame", nil, root), AUI.MoverMixin) --[[@as AUIMover]]
					mover:Init()
					movers[spec.position] = mover
				end

				mover:Attach(spec, frame)
			end
		end
	end
end

---@return boolean
function EditMode:IsOpen()
	return self.root ~= nil and self.root:IsShown()
end

---Opens edit mode, or says in chat that it cannot be opened in combat.
function EditMode:Open()
	if InCombatLockdown() then
		AUI:Print("%s", ERR_NOT_IN_COMBAT)

		return
	end

	local root = self.root or CreateRoot()

	self.root = root
	ShowMovers(self, root)
	root:Show()
end

function EditMode:Close()
	if self.root then
		self.root:Hide()
	end
end

function EditMode:Toggle()
	if self:IsOpen() then
		self:Close()
	else
		self:Open()
	end
end
