local AUI = select(2, ...)

---@alias AUICombatMethod fun(target: any, value: any)

---Runs work that must wait for combat lockdown to end. Out of combat a request runs at once; in combat the latest
---value per owner and method is kept and run when combat ends.
---@class AUICombat
---@field tables table<AUIEventOwner, table<AUICombatMethod, any>> one table per owner that has waited, kept for reuse
---@field pending table<AUIEventOwner, table<AUICombatMethod, any>> the owners with requests waiting, each with its table
---@field frame Frame? listens for the end of combat; created by the first request made in combat
local Combat = { tables = {}, pending = {} }
AUI.Combat = Combat

-- Stored in place of a nil value, which a table cannot hold.
local NONE = {}

---Removes one waiting request, and the owner's entry with its last one.
---@param owner AUIEventOwner
---@param values table<AUICombatMethod, any>
---@param method AUICombatMethod
local function Forget(owner, values, method)
	values[method] = nil

	if not next(values) then
		Combat.pending[owner] = nil
	end
end

---Runs what waited when combat ended. Every step starts `next` afresh, so a method run here may make a request or
---release any owner. The pass is bounded by the number of requests waiting when it starts. Each method runs under a
---protected call: an error goes to the client's error handler and the requests behind it still run.
---@param frame Frame
local function Flush(frame)
	local pending = Combat.pending
	local count = 0

	for _, values in pairs(pending) do
		for _ in pairs(values) do
			count = count + 1
		end
	end

	while count > 0 do
		local owner, values = next(pending)

		if not owner then
			break
		end

		-- A table in `pending` holds at least one request, so the key is not nil.
		local method, value = next(values)
		---@cast method -nil

		Forget(owner, values, method)
		count = count - 1

		if value == NONE then
			value = nil
		end

		xpcall(method, CallErrorHandler, owner.target, value)
	end

	if not next(pending) then
		frame:UnregisterEvent("PLAYER_REGEN_ENABLED")
	end
end

---Returns the frame that listens for the end of combat, created on first use.
---@return Frame
local function GetFrame()
	local frame = Combat.frame

	if not frame then
		frame = CreateFrame("Frame")
		frame:SetScript("OnEvent", Flush)
		Combat.frame = frame
	end

	return frame
end

---Runs `method(owner.target, value)` at once, or when combat ends if the client is in combat lockdown. A later
---request for the same owner and method replaces the value that waits.
---@param owner AUIEventOwner
---@param method AUICombatMethod
---@param value any
function Combat:Queue(owner, method, value)
	local pending = self.pending
	local values = pending[owner]

	if not InCombatLockdown() then
		-- A request that still waits is older than this one.
		if values and values[method] ~= nil then
			Forget(owner, values, method)
		end

		method(owner.target, value)

		return
	end

	if not values then
		if not next(pending) then
			GetFrame():RegisterEvent("PLAYER_REGEN_ENABLED")
		end

		values = self.tables[owner]

		if not values then
			values = {}
			self.tables[owner] = values
		end

		pending[owner] = values
	end

	if value == nil then
		value = NONE
	end

	values[method] = value
end

---Forgets every request `owner` has waiting.
---@param owner AUIEventOwner
function Combat:Drop(owner)
	local pending = self.pending
	local values = pending[owner]

	if values then
		wipe(values)
		pending[owner] = nil

		if not next(pending) then
			GetFrame():UnregisterEvent("PLAYER_REGEN_ENABLED")
		end
	end
end
