local AUI = select(2, ...)

---Switches oUF elements on a frame. AeonUI_UnitFrames' `AUI.Indicators` reads through to this.
---@class AUIElements
local Indicators = {}
AUI.Indicators = Indicators

---Runs or stops an element. oUF draws nothing as it enables an element, so one turned back on is updated here.
---@param frame table
---@param element string
---@param on boolean
---@param widget table the element's widget, or its list of widgets
function Indicators:SetElement(frame, element, on, widget)
	if on then
		if not frame:IsElementEnabled(element) then
			frame:EnableElement(element)

			if widget.ForceUpdate then
				widget:ForceUpdate()
			end
		end
	else
		frame:DisableElement(element)

		if widget.Hide then
			widget:Hide()
		end
	end
end
