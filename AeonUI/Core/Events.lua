local AUI = select(2, ...)

---@alias AUIEventHandler fun(target: any, event: string, ...: any)

---@class AUIEvents
local Events = {}
AUI.Events = Events

---Holds every event registration, every mover and the part in test mode made on behalf of one target. The frame is
---created on the first event registration.
---@class AUIEventOwner
---@field target any passed as the first argument to every handler
---@field handlers table<string, AUIEventHandler> one handler per event
---@field movers AUIMoverSpec[] what edit mode makes a mover for
---@field test AUITestMethod? how the target enters and leaves test mode; nil for one that has none
---@field frame Frame?
local Owner = {}
local OwnerMeta = { __index = Owner }

---Creates an owner for `target`. Creates no frame.
---@param target any
---@return AUIEventOwner
function Events:Owner(target)
	return setmetatable({ target = target, handlers = {}, movers = {} }, OwnerMeta)
end

---Returns the owner's frame, created with its event script on first use.
---@param owner AUIEventOwner
---@return Frame
local function GetFrame(owner)
	local frame = owner.frame

	if not frame then
		local handlers, target = owner.handlers, owner.target

		frame = CreateFrame("Frame")
		frame:SetScript("OnEvent", function(_, event, ...)
			-- An owner released while an event is being delivered may still be called for it.
			local handler = handlers[event]

			if handler then
				handler(target, event, ...)
			end
		end)
		owner.frame = frame
	end

	return frame
end

---Raises an error, reported at the caller of `On` or `OnUnit`, when `event` already has a handler on the owner.
---@param owner AUIEventOwner
---@param event string
local function CheckFree(owner, event)
	if owner.handlers[event] then
		error(("AeonUI: %s is already registered on this owner."):format(event), 3)
	end
end

---Calls `method(target, event, ...)` whenever `event` fires.
---@param event string
---@param method AUIEventHandler
function Owner:On(event, method)
	CheckFree(self, event)
	GetFrame(self):RegisterEvent(event)
	self.handlers[event] = method
end

---Calls `method(target, event, unit, ...)` whenever `event` fires for one of the given units. The client filters the
---units, so the handler does not re-check them.
---@param event string
---@param method AUIEventHandler
---@param unit string
---@param ... string further units; the client accepts four in all
function Owner:OnUnit(event, method, unit, ...)
	CheckFree(self, event)
	GetFrame(self):RegisterUnitEvent(event, unit, ...)
	self.handlers[event] = method
end

---Stops listening to `event`.
---@param event string
function Owner:Off(event)
	if self.handlers[event] then
		self.handlers[event] = nil
		GetFrame(self):UnregisterEvent(event)
	end
end

---Calls `method(target, value)` at once, or when combat ends if the client is in combat lockdown. A later request
---for the same method replaces the value that waits.
---@param method AUICombatMethod
---@param value any?
function Owner:AfterCombat(method, value)
	AUI.Combat:Queue(self, method, value)
end

---Has edit mode offer a mover while this owner holds the registration. Creates no frame.
---@param spec AUIMoverSpec
function Owner:Mover(spec)
	self.movers[#self.movers + 1] = spec
end

---Has test mode include the target while this owner holds the registration: `method(target, on)` starts and ends it.
---@param method AUITestMethod
function Owner:Test(method)
	self.test = method
end

---Drops every registration this owner holds, its movers, its part in test mode, which ends for its target, and every
---request it has waiting for combat to end. The frame is kept for the next registration.
function Owner:Release()
	if self.test then
		AUI.Test:Drop(self)
		self.test = nil
	end

	if self.frame then
		self.frame:UnregisterAllEvents()
	end

	wipe(self.handlers)
	wipe(self.movers)
	AUI.Combat:Drop(self)
end
