local AUI = select(2, ...)

---Writes a fade's value, from 0 to 1, to the frame's alpha. At 1 it leaves the frame at full alpha.
---@alias AUIFadeSink fun(frame: any, value: number)

---A frame's fade, made once and kept. The value is the engine's own: the frame's alpha is secret once a sink has
---written a secret, so it is never read.
---@class AUIFadeEntry
---@field frame Frame
---@field value number the value last written
---@field sink AUIFadeSink? writes the value; plain `SetAlpha` when nil
---@field moving boolean
---@field from number where the fade in progress started
---@field goal number where it ends
---@field began number when it started
---@field seconds number how long it takes
---@field holdEnd number? when the hold ends; nil while nothing is held
---@field heldGoal number the fade that starts then
---@field heldSeconds number
---@field waiting boolean a hold timer has yet to fire
---@field OnTimer fun() the hold timer's callback

---Moves frames' alpha. It knows no unit and no condition: a feature decides and asks. Its one `OnUpdate` runs only
---while an entry is moving.
---@class AUIFade
---@field entries table<Frame, AUIFadeEntry>
---@field moving integer how many entries are moving
---@field driver Frame! runs the `OnUpdate` while shown, created by the first fade
local Fade = { entries = {}, moving = 0 }
AUI.Fade = Fade

---@param entry AUIFadeEntry
local function Stop(entry)
	if entry.moving then
		entry.moving = false
		Fade.moving = Fade.moving - 1

		if Fade.moving == 0 then
			Fade.driver:Hide()
		end
	end
end

---@param entry AUIFadeEntry
---@param value number
local function Write(entry, value)
	entry.value = value

	if entry.sink then
		entry.sink(entry.frame, value)
	else
		entry.frame:SetAlpha(value)
	end
end

---Writes one step of every entry that is moving. An entry stops before its last write, so an error in a sink ends
---with the fade.
local function Step()
	local now = GetTime()

	for _, entry in pairs(Fade.entries) do
		if entry.moving then
			local share = (now - entry.began) / entry.seconds

			if share < 1 then
				Write(entry, entry.from + (entry.goal - entry.from) * share)
			else
				Stop(entry)
				Write(entry, entry.goal)
			end
		end
	end
end

---Starts a fade from the entry's current value, in place of one in progress.
---@param entry AUIFadeEntry
---@param goal number
---@param seconds number
local function Start(entry, goal, seconds)
	if entry.value == goal then
		Stop(entry)

		return
	end

	entry.from, entry.goal, entry.began, entry.seconds = entry.value, goal, GetTime(), seconds

	if entry.moving then
		return
	end

	local driver = Fade.driver

	if not driver then
		driver = CreateFrame("Frame")
		driver:SetScript("OnUpdate", Step)
		Fade.driver = driver
	end

	entry.moving = true
	Fade.moving = Fade.moving + 1
	driver:Show()
end

---Runs when an entry's timer fires. `C_Timer.After` gives nothing to cancel, so the hold may have been dropped or
---moved since it was set.
---@param entry AUIFadeEntry
local function EndHold(entry)
	entry.waiting = false

	local holdEnd = entry.holdEnd

	if not holdEnd then
		return
	end

	local rest = holdEnd - GetTime()

	if rest > 0 then
		entry.waiting = true
		C_Timer.After(rest, entry.OnTimer)
	else
		entry.holdEnd = nil
		Start(entry, entry.heldGoal, entry.heldSeconds)
	end
end

---Returns the frame's entry, made on its first request. A frame is taken to be at full alpha until then.
---@param frame Frame
---@return AUIFadeEntry
local function GetEntry(frame)
	local entry = Fade.entries[frame]

	if not entry then
		entry = { frame = frame, value = 1, moving = false, waiting = false } --[[@as AUIFadeEntry]]
		entry.OnTimer = function()
			EndHold(entry)
		end
		Fade.entries[frame] = entry
	end

	return entry
end

---Writes a value at once. It ends a fade in progress and a hold.
---@param frame Frame
---@param value number from 0 to 1
function Fade:Set(frame, value)
	local entry = GetEntry(frame)

	entry.holdEnd = nil
	Stop(entry)
	Write(entry, value)
end

---Moves to a value from the current one, in place of any earlier request. With a hold the move starts when it ends,
---and a fade in progress is finished meanwhile. One timer serves all of a frame's holds, so they are of one length.
---@param frame Frame
---@param value number from 0 to 1
---@param seconds number above zero
---@param hold number? in seconds
function Fade:To(frame, value, seconds, hold)
	local entry = GetEntry(frame)

	if not hold then
		entry.holdEnd = nil
		Start(entry, value, seconds)

		return
	end

	entry.heldGoal, entry.heldSeconds, entry.holdEnd = value, seconds, GetTime() + hold

	if not entry.waiting then
		entry.waiting = true
		C_Timer.After(hold, entry.OnTimer)
	end
end

---Has `method(frame, value)` write the frame's alpha from the next write on.
---@param frame Frame
---@param method AUIFadeSink
function Fade:Sink(frame, method)
	GetEntry(frame).sink = method
end

---Ends the frame's fade and hold and leaves it at full alpha. Its sink is kept for the next request.
---@param frame Frame
function Fade:Drop(frame)
	self:Set(frame, 1)
end
