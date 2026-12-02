-- A stand-in for the game client in the offline checks. Loaded with
-- `assert(loadfile(root .. "Tools/stub_client.lua"))({ project = "retail" })` or `"forever"`, it installs the client's
-- globals and returns the controls a check uses.
--
-- Widgets follow the client's types. A method is added when addon code calls it, after checking it against both clones,
-- and sits on the type the API documentation names, so calling a method a type lacks fails as it does in game. A read of
-- a missing field gives nil, which capability guards rely on.
--
-- A check reads a widget's state from these fields, which its setters keep:
--   shown, points, width, height, alpha, alphaBoolean, scale, scaleCalls, level, parent, template,
--   scripts, mouse, mouseMotion, mouseClick, name, forbidden                              every frame or texture
--   kind, id, clipsChildren, strata, buffered, bufferCalls, attributes, events,
--   ignoreParentAlpha                                                                     frames
--   clicks, enabled, text                                                                 buttons
--   generator                                                                             dropdown buttons
--   checked                                                                               check buttons
--   file, atlas, masks, color, vertex, coords, desaturated, blend, gradient, rotation, snap,
--   bias                                                                                  textures
--   text, font, fontObject, textColor, justifyH, justifyV, wordWrap, shadowColor,
--   shadowOffset                                                                          font strings
--   font, fontObject                                                                      message frames
--   text, autoFocus, highlighted, focused, focusCleared                                   edit boxes
--   value, min, max, statusColor, reverseFill, statusTexture, timer, interpolation,
--   direction, snapped                                                                    status bars
--   backdrop                                                                              frames with BackdropTemplate
--   owner, padding, lines, shows, hides, refreshes, shouldRefreshData, tooltipType,
--   tooltipData                                                                           game tooltips
--   plays, playing, scripts, animation                                                    animation groups
--   reverse, drawEdge, drawSwipe, hideNumbers, swipe, swipeColor, duration                cooldowns
--   zoom                                                                                  minimaps
--   enabled, flowAnchor, flowGrowth, flowLineSize, auraGroups                             aura containers
--   cancelButtons, tooltipAnchor, durationCooldown, icon, countText, durationText, dispelTextures  aura buttons
-- `points` holds each anchor's SetPoint arguments, one entry per anchor. Size reads 0 until set, as an unsized frame's
-- does. `left`, `right`, `top` and `bottom` are a check's fixtures: the screen edges read nil until it sets them. So are
-- `effectiveScale`, which reads 1 until set, `mouseOver`, which reads false until set, a minimap's `zoomLevels`, which
-- reads nil until set, a font string's `stringWidth` and `stringHeight`, which read 0 until set, and a game tooltip's
-- `tooltipType` and `tooltipData`, which read nil until set. A game tooltip's `lines` holds what it was given, one
-- `{ left, right, label, color }` per line, and a check may hand several tooltips one list.
--
-- Time is virtual. `client.now` is what `GetTime` answers; `client.timers` holds what `C_Timer` has pending, and an entry
-- from `NewTimer` carries `seconds`, `cancelled` and `Cancel`.

local options = ...
local project = assert(options and options.project, "stub_client: no project")

assert(project == "retail" or project == "forever", "stub_client: unknown project")

---@class AUIStubClient
---@field checks integer the assertions made so far
---@field calls integer state-changing widget calls made; a check may reset it
---@field hooks integer `hooksecurefunc` calls made; a check may reset it
---@field framesMade integer frames created; a check may reset it
---@field texturesMade integer textures created; a check may reset it
---@field combat boolean what `InCombatLockdown` answers
---@field frames table[] every frame created, in order
---@field now number what `GetTime` answers
---@field timers table[] what `C_Timer` has pending, in order
---@field atlasSizes table<string, number[]> a check's fixtures: each atlas's width and height, which `SetAtlas` with
---`useAtlasSize` gives the texture; an atlas not listed leaves the size unset
local client = {
	checks = 0,
	calls = 0,
	hooks = 0,
	framesMade = 0,
	texturesMade = 0,
	combat = false,
	frames = {},
	now = 0,
	timers = {},
	atlasSizes = {},
}

---Fails the check at once when a value differs from the one expected.
---@param label string
---@param got any
---@param want any
function client.Equal(label, got, want)
	client.checks = client.checks + 1

	if got ~= want then
		io.stderr:write(("FAIL: %s: expected %s, got %s\n"):format(label, tostring(want), tostring(got)))
		os.exit(1)
	end
end

---Delivers an event to every frame registered for it, through its `OnEvent` script.
---@param event string
---@param ... any the event's payload
function client:Fire(event, ...)
	for _, frame in ipairs(self.frames) do
		if frame.events[event] and frame.scripts.OnEvent then
			frame.scripts.OnEvent(frame, event, ...)
		end
	end
end

---@param timer table
local function RunTimer(timer)
	if not timer.cancelled then
		timer.callback(timer)
	end
end

---Moves the clock on and runs what falls due, in order. A timer a callback starts waits for the next call.
---@param seconds number
function client:Advance(seconds)
	local pending = self.timers

	self.now = self.now + seconds
	self.timers = {}

	for _, timer in ipairs(pending) do
		if timer.due <= self.now then
			RunTimer(timer)
		else
			self.timers[#self.timers + 1] = timer
		end
	end
end

---Runs everything pending once, whatever its delay, without moving the clock.
function client:RunTimers()
	local pending = self.timers

	self.timers = {}

	for _, timer in ipairs(pending) do
		RunTimer(timer)
	end
end

---@return number now
function GetTime()
	return client.now
end

---@param seconds number
---@param callback function
---@return table timer
local function AddTimer(seconds, callback)
	local timer = { seconds = seconds, due = client.now + seconds, callback = callback }

	client.timers[#client.timers + 1] = timer

	return timer
end

C_Timer = {
	After = function(seconds, callback)
		AddTimer(seconds, callback)
	end,
	NewTimer = function(seconds, callback)
		local timer = AddTimer(seconds, callback)

		timer.Cancel = function(self)
			self.cancelled = true
		end

		return timer
	end,
}

---Sets what `InCombatLockdown` answers. Fires no events: a check fires them itself, in the order under test.
---@param on boolean
function client:SetCombat(on)
	self.combat = on
end

---@return boolean combat
function InCombatLockdown()
	return client.combat
end

-- Secret values: opaque, raising an error on comparison or arithmetic, secret through concatenation and formatting.
local SECRET = {}

local function Forbidden()
	error("operation on a secret value", 2)
end

SECRET.__lt, SECRET.__le, SECRET.__add, SECRET.__sub, SECRET.__mul, SECRET.__div = Forbidden, Forbidden, Forbidden,
	Forbidden, Forbidden, Forbidden

---@return table secret an opaque value `issecretvalue` recognizes
function client.Secret()
	return setmetatable({}, SECRET)
end

SECRET.__concat = client.Secret

---@param value any
---@return boolean secret
function issecretvalue(value)
	return type(value) == "table" and getmetatable(value) == SECRET
end

-- The client's xpcall forwards extra arguments to the function, as Lua 5.2 does; Lua 5.1's does not.
local luaXpcall = xpcall

function xpcall(fn, handler, ...)
	local count, args = select("#", ...), { ... }

	return luaXpcall(function()
		return fn(unpack(args, 1, count))
	end, handler)
end

---@param object table|string the object, or the name of a global function
---@param method string|function the method, or the hook when `object` names a global function
---@param hook function?
function hooksecurefunc(object, method, hook)
	if type(object) == "string" then
		object, method, hook = _G, object, method
	end

	client.hooks = client.hooks + 1

	local original = object[method]

	object[method] = function(...)
		local results = { original(...) }

		hook(...)

		return unpack(results)
	end
end

local luaFormat = string.format

function string.format(pattern, ...)
	for index = 1, select("#", ...) do
		if issecretvalue((select(index, ...))) then
			return client.Secret()
		end
	end

	return luaFormat(pattern, ...)
end

---A method that changes a widget's state, counted in `client.calls`.
---@param body function?
---@return function method
local function State(body)
	return function(self, ...)
		client.calls = client.calls + 1

		if body then
			return body(self, ...)
		end
	end
end

---A widget type: its own methods, then those of the type it derives from.
---@param base table?
---@param methods table
---@return table type
local function Type(base, methods)
	methods.__index = methods

	return setmetatable(methods, base)
end

---@param self table
---@param anchor string
---@param ... any the rest of the anchor's SetPoint arguments
local function SetAnchor(self, anchor, ...)
	for index, entry in ipairs(self.points) do
		if entry[1] == anchor then
			self.points[index] = { anchor, ... }

			return
		end
	end

	self.points[#self.points + 1] = { anchor, ... }
end

local Animation = Type(nil, {
	SetDuration = function(self, duration)
		self.duration = duration
	end,
	SetFlipBookRows = function(self, rows)
		self.rows = rows
	end,
	SetFlipBookColumns = function(self, columns)
		self.columns = columns
	end,
	SetFlipBookFrames = function(self, frames)
		self.frames = frames
	end,
	SetFlipBookFrameWidth = function(self, width)
		self.frameWidth = width
	end,
	SetFlipBookFrameHeight = function(self, height)
		self.frameHeight = height
	end,
	SetFromAlpha = function(self, alpha)
		self.fromAlpha = alpha
	end,
	SetToAlpha = function(self, alpha)
		self.toAlpha = alpha
	end,
})

-- `CreateAnimation` builds only the animation kinds addon code asks for.
local ANIMATION_KINDS = { FlipBook = true, Alpha = true }

local AnimationGroup = Type(nil, {
	CreateAnimation = function(self, kind)
		assert(ANIMATION_KINDS[kind], "stub_client: no animation kind " .. tostring(kind))

		self.animation = setmetatable({ group = self, kind = kind }, Animation)

		return self.animation
	end,
	SetLooping = function(self, looping)
		self.looping = looping
	end,
	SetScript = function(self, name, script)
		self.scripts[name] = script
	end,
	Play = function(self)
		self.plays, self.playing = self.plays + 1, true
	end,
	Stop = function(self)
		self.playing = false
	end,
})

local ScriptObject = Type(nil, {
	GetName = function(self)
		return self.name
	end,
	IsForbidden = function(self)
		return self.forbidden == true
	end,
})

local ScriptRegion = Type(ScriptObject, {
	CreateAnimationGroup = function(self)
		return setmetatable({ owner = self, plays = 0, scripts = {} }, AnimationGroup)
	end,
	SetPoint = State(function(self, ...)
		SetAnchor(self, ...)
	end),
	SetAllPoints = State(function(self, relative)
		self.points = {}
		SetAnchor(self, "TOPLEFT", relative or self.parent, "TOPLEFT")
		SetAnchor(self, "BOTTOMRIGHT", relative or self.parent, "BOTTOMRIGHT")
	end),
	ClearAllPoints = State(function(self)
		self.points = {}
	end),
	SetShown = State(function(self, shown)
		self.shown = not not shown
	end),
	Show = State(function(self)
		self.shown = true
	end),
	Hide = State(function(self)
		self.shown = false
	end),
	IsShown = function(self)
		return self.shown
	end,
	IsVisible = function(self)
		local region = self

		while region do
			if not region.shown then
				return false
			end

			region = region.parent
		end

		return true
	end,
	EnableMouse = State(function(self, enabled)
		self.mouse = enabled
	end),
	SetMouseMotionEnabled = State(function(self, enabled)
		self.mouseMotion = enabled
	end),
	SetMouseClickEnabled = State(function(self, enabled)
		self.mouseClick = enabled
	end),
	SetParent = State(function(self, parent)
		self.parent = parent
	end),
	SetSize = State(function(self, width, height)
		self.width, self.height = width, height
	end),
	SetWidth = State(function(self, width)
		self.width = width
	end),
	SetHeight = State(function(self, height)
		self.height = height
	end),
	GetSize = function(self)
		return self.width or 0, self.height or 0
	end,
	GetWidth = function(self)
		return self.width or 0
	end,
	GetHeight = function(self)
		return self.height or 0
	end,
	GetLeft = function(self)
		return self.left
	end,
	GetRight = function(self)
		return self.right
	end,
	GetTop = function(self)
		return self.top
	end,
	GetBottom = function(self)
		return self.bottom
	end,
	SetScript = State(function(self, name, script)
		self.scripts[name] = script
	end),
	GetScript = function(self, name)
		return self.scripts[name]
	end,
	HookScript = State(function(self, name, hook)
		local original = self.scripts[name]

		self.scripts[name] = original and function(...)
			original(...)
			hook(...)
		end or hook
	end),
	IsMouseEnabled = function(self)
		return self.mouse
	end,
	IsMouseOver = function(self)
		return self.mouseOver == true
	end,
	GetParent = function(self)
		return self.parent
	end,
	GetPoint = function(self, index)
		local entry = self.points[index or 1]

		if entry then
			return unpack(entry, 1, 5)
		end
	end,
	GetNumPoints = function(self)
		return #self.points
	end,
})

local SetAlpha = State(function(self, alpha)
	self.alpha = alpha
end)
-- The flag may be secret, which Lua cannot test: only an ordinary one moves `alpha`.
local SetAlphaFromBoolean = State(function(self, flag, shown, hidden)
	self.alphaBoolean = { flag, shown, hidden }

	if not issecretvalue(flag) then
		self.alpha = flag and shown or hidden
	end
end)
local GetEffectiveScale = function(self)
	return self.effectiveScale or 1
end
local GetAlpha = function(self)
	return self.alpha or 1
end
local SetScale = State(function(self, scale)
	self.scale = scale
	self.scaleCalls = (self.scaleCalls or 0) + 1
end)
local GetScale = function(self)
	return self.scale or 1
end

local Region = Type(ScriptRegion, {
	SetAlpha = SetAlpha,
	SetAlphaFromBoolean = SetAlphaFromBoolean,
	GetAlpha = GetAlpha,
	GetEffectiveScale = GetEffectiveScale,
	SetScale = SetScale,
	GetScale = GetScale,
	SetDrawLayer = State(),
	SetVertexColor = State(function(self, ...)
		self.vertex = { ... }
	end),
})

local Texture = Type(Region, {
	SetSnapToPixelGrid = State(function(self, snap)
		self.snap = snap
	end),
	SetTexelSnappingBias = State(function(self, bias)
		self.bias = bias
	end),
	SetTexture = State(function(self, file)
		self.file = file
	end),
	SetColorTexture = State(function(self, ...)
		self.color = { ... }
	end),
	SetTexCoord = State(function(self, ...)
		self.coords = { ... }
	end),
	GetTexCoord = function(self)
		return unpack(self.coords)
	end,
	SetDesaturated = State(function(self, desaturated)
		self.desaturated = desaturated
	end),
	SetHorizTile = State(),
	SetVertTile = State(),
	SetAtlas = State(function(self, atlas, useAtlasSize)
		local size = useAtlasSize and client.atlasSizes[atlas]

		self.atlas = atlas

		if size then
			self.width, self.height = size[1], size[2]
		end
	end),
	AddMaskTexture = State(function(self, mask)
		self.masks = self.masks or {}
		self.masks[#self.masks + 1] = mask
	end),
	SetBlendMode = State(function(self, blend)
		self.blend = blend
	end),
	SetGradient = State(function(self, ...)
		self.gradient = { ... }
	end),
	SetRotation = State(function(self, rotation)
		self.rotation = rotation
	end),
	GetTexture = function(self)
		return self.file
	end,
	GetAtlas = function(self)
		return self.atlas
	end,
})

local MaskTexture = Type(Region, {
	SetTexture = State(function(self, file, wrapH, wrapV)
		self.file, self.wrap = file, { wrapH, wrapV }
	end),
})

local SetFont = State(function(self, ...)
	self.font = { ... }
end)
local SetFontObject = State(function(self, fontObject)
	self.fontObject, self.font = fontObject, { fontObject:GetFont() }
end)

local FontString = Type(Region, {
	SetFont = SetFont,
	GetFont = function(self)
		return unpack(self.font or {})
	end,
	SetFontObject = SetFontObject,
	GetFontObject = function(self)
		return self.fontObject
	end,
	GetText = function(self)
		return self.text
	end,
	SetText = State(function(self, text)
		assert(self.font, "FontString:SetText(): Font not set")
		self.text = text
	end),
	SetFormattedText = State(function(self, pattern, ...)
		self.text = pattern:format(...)
	end),
	SetShadowColor = State(function(self, ...)
		self.shadowColor = { ... }
	end),
	SetShadowOffset = State(function(self, ...)
		self.shadowOffset = { ... }
	end),
	SetTextColor = State(function(self, ...)
		self.textColor = { ... }
	end),
	GetTextColor = function(self)
		return unpack(self.textColor)
	end,
	SetJustifyH = State(function(self, justify)
		self.justifyH = justify
	end),
	SetJustifyV = State(function(self, justify)
		self.justifyV = justify
	end),
	SetWordWrap = State(function(self, wrap)
		self.wordWrap = wrap
	end),
	GetUnboundedStringWidth = function(self)
		return self.stringWidth or 0
	end,
	GetStringWidth = function(self)
		return self.stringWidth or 0
	end,
	GetStringHeight = function(self)
		return self.stringHeight or 0
	end,
})

local Frame = Type(ScriptRegion, {
	SetAlpha = SetAlpha,
	SetAlphaFromBoolean = SetAlphaFromBoolean,
	GetAlpha = GetAlpha,
	GetEffectiveScale = GetEffectiveScale,
	RegisterEvent = State(function(self, event)
		self.events[event] = true
	end),
	UnregisterEvent = State(function(self, event)
		self.events[event] = nil
	end),
	SetFrameStrata = State(function(self, strata)
		self.strata = strata
	end),
	SetClampedToScreen = State(),
	SetIsFrameBuffer = State(function(self, buffered)
		self.buffered = buffered
		self.bufferCalls = (self.bufferCalls or 0) + 1
	end),
	SetAttribute = State(function(self, name, value)
		self.attributes = self.attributes or {}
		self.attributes[name] = value
	end),
	GetAttribute = function(self, name)
		return self.attributes and self.attributes[name]
	end,
	IsEventRegistered = function(self, event)
		return self.events[event] == true
	end,
	GetID = function(self)
		return self.id
	end,
	SetID = State(function(self, id)
		self.id = id
	end),
	SetClipsChildren = State(function(self, clips)
		self.clipsChildren = clips
	end),
	SetIgnoreParentAlpha = State(function(self, ignore)
		self.ignoreParentAlpha = ignore
	end),
	SetScale = SetScale,
	GetScale = GetScale,
	SetFrameLevel = State(function(self, level)
		self.level = level
	end),
	GetFrameLevel = function(self)
		return self.level
	end,
	CreateTexture = function(self)
		local texture = setmetatable({ parent = self, shown = true, alpha = 1, points = {}, scripts = {} }, Texture)

		client.texturesMade = client.texturesMade + 1
		self.regions = self.regions or {}
		self.regions[#self.regions + 1] = texture

		return texture
	end,
	CreateMaskTexture = function(self)
		return setmetatable({ parent = self, shown = true, alpha = 1, points = {}, scripts = {} }, MaskTexture)
	end,
	GetRegions = function(self)
		return unpack(self.regions or {})
	end,
	CreateFontString = function(self, _, _, template)
		return setmetatable({
			parent = self,
			template = template,
			font = template and { template } or nil,
			alpha = 1,
			shown = true,
			points = {},
			scripts = {},
		}, FontString)
	end,
})

local Button = Type(Frame, {
	GetNormalTexture = function(self)
		return self.normalTexture
	end,
	RegisterForClicks = State(function(self, ...)
		self.clicks = { ... }
	end),
	Enable = State(function(self)
		self.enabled = true
	end),
	Disable = State(function(self)
		self.enabled = false
	end),
	SetEnabled = State(function(self, enabled)
		self.enabled = enabled
	end),
	IsEnabled = function(self)
		return self.enabled ~= false
	end,
	SetText = State(function(self, text)
		self.text = text
	end),
})

local DropdownButton = Type(Button, {
	SetupMenu = State(function(self, generator)
		self.generator = generator
	end),
})

local CheckButton = Type(Button, {
	SetChecked = State(function(self, checked)
		self.checked = checked
	end),
	GetChecked = function(self)
		return self.checked
	end,
})

local MessageFrame = Type(Frame, {
	SetFont = SetFont,
	SetFontObject = SetFontObject,
})

local EditBox = Type(Frame, {
	SetText = State(function(self, text)
		self.text = text
	end),
	GetText = function(self)
		return self.text
	end,
	SetAutoFocus = State(function(self, autoFocus)
		self.autoFocus = autoFocus
	end),
	HighlightText = State(function(self)
		self.highlighted = true
	end),
	SetFocus = State(function(self)
		self.focused = true
	end),
	ClearFocus = State(function(self)
		self.focused, self.focusCleared = false, true
	end),
})

local GameTooltip = Type(Frame, {
	SetOwner = State(function(self, owner)
		self.owner = owner
	end),
	AddLine = State(function(self, text, r, g, b)
		self.lines = self.lines or {}
		self.lines[#self.lines + 1] = { left = text, color = { r, g, b } }
	end),
	AddDoubleLine = State(function(self, left, right, leftR, leftG, leftB, rightR, rightG, rightB)
		self.lines = self.lines or {}
		self.lines[#self.lines + 1] = {
			left = left,
			right = right,
			label = { leftR, leftG, leftB },
			color = { rightR, rightG, rightB },
		}
	end),
	ClearLines = State(function(self)
		for index = #(self.lines or {}), 1, -1 do
			self.lines[index] = nil
		end
	end),
	NumLines = function(self)
		return #(self.lines or {})
	end,
	GetPadding = function(self)
		local padding = self.padding or {}

		return padding.right or 0, padding.bottom or 0, padding.left or 0, padding.top or 0
	end,
	SetPadding = State(function(self, right, bottom, left, top)
		self.padding = { right = right, bottom = bottom, left = left or 0, top = top or 0 }
	end),
	FadeOut = State(),
	SetItemByID = State(function(self, id)
		self.tooltipType, self.tooltipData = "item", id
	end),
	SetSpellByID = State(function(self, id)
		self.tooltipType, self.tooltipData = "spell", id
	end),
	Show = State(function(self)
		self.shown, self.shows = true, (self.shows or 0) + 1
	end),
	Hide = State(function(self)
		self.shown, self.hides = false, (self.hides or 0) + 1
	end),
})

local Cooldown = Type(Frame, {
	SetReverse = State(function(self, reverse)
		self.reverse = reverse
	end),
	SetDrawEdge = State(function(self, drawEdge)
		self.drawEdge = drawEdge
	end),
	SetDrawSwipe = State(function(self, drawSwipe)
		self.drawSwipe = drawSwipe
	end),
	SetHideCountdownNumbers = State(function(self, hide)
		self.hideNumbers = hide
	end),
	SetDrawBling = State(),
	SetUseCircularEdge = State(),
	SetSwipeTexture = State(function(self, file, r, g, b, a)
		self.swipe, self.swipeColor = file, { r, g, b, a }
	end),
	SetCooldownFromDurationObject = State(function(self, duration)
		self.duration = duration
	end),
	SetCooldown = State(function(self, _, seconds)
		self.duration = seconds
	end),
	Clear = State(function(self)
		self.duration = nil
	end),
})

local AuraContainer = Type(Frame, {
	SetEnabled = State(function(self, enabled)
		self.enabled = enabled
	end),
	SetFlowLayoutAnchorPoint = State(function(self, anchor)
		self.flowAnchor = anchor
	end),
	SetFlowLayoutGrowthDirection = State(function(self, ...)
		self.flowGrowth = { ... }
	end),
	SetFlowLayoutMaximumLineSize = State(function(self, size)
		self.flowLineSize = size
	end),
})

local AuraButton = Type(Button, {
	SetCancelAuraButtons = State(function(self, buttons)
		self.cancelButtons = buttons
	end),
	SetTooltipAnchorPoint = State(function(self, ...)
		self.tooltipAnchor = { ... }
	end),
})

---A setter for one field of an aura group, kept per group in `auraGroups`.
---@param field string
---@return function method
local function AuraGroupField(field)
	return State(function(self, group, value)
		self.auraGroups = self.auraGroups or {}
		self.auraGroups[group] = self.auraGroups[group] or {}
		self.auraGroups[group][field] = value
	end)
end

local PlayerModel = Type(Frame, {
	SetUnit = State(function(self, unit)
		self.modelUnit = unit
	end),
})

local Minimap = Type(Frame, {
	GetZoom = function(self)
		return self.zoom or 0
	end,
	SetZoom = State(function(self, zoom)
		self.zoom = zoom
	end),
	GetZoomLevels = function(self)
		return self.zoomLevels
	end,
	SetMaskTexture = State(function(self, mask)
		self.mask = mask
	end),
	SetArchBlobRingScalar = State(),
	SetQuestBlobRingScalar = State(),
	SetTaskBlobRingScalar = State(),
})

local StatusBar = Type(Frame, {
	SetMinMaxValues = State(function(self, min, max)
		self.min, self.max, self.timer = min, max, nil
	end),
	GetMinMaxValues = function(self)
		return self.min or 0, self.max or 0
	end,
	SetValue = State(function(self, value)
		self.value = value
	end),
	GetValue = function(self)
		return self.value or 0
	end,
	SetStatusBarColor = State(function(self, ...)
		self.statusColor = { ... }
	end),
	SetReverseFill = State(function(self, reverse)
		self.reverseFill = reverse
	end),
	SetTimerDuration = State(function(self, duration, interpolation, direction)
		self.timer, self.interpolation, self.direction, self.snapped = duration, interpolation, direction, false
	end),
	SetToTargetValue = State(function(self)
		self.snapped = true
	end),
	SetStatusBarTexture = State(function(self, asset)
		self.statusTexture = self.statusTexture or self:CreateTexture()
		self.statusTexture.file = asset
	end),
	GetStatusBarTexture = function(self)
		self.statusTexture = self.statusTexture or self:CreateTexture()

		return self.statusTexture
	end,
})

-- The frame types `CreateFrame` knows, and what each XML template adds to a frame.
local FRAME_TYPES = {
	Frame = Frame,
	Button = Button,
	DropdownButton = DropdownButton,
	CheckButton = CheckButton,
	MessageFrame = MessageFrame,
	EditBox = EditBox,
	GameTooltip = GameTooltip,
	StatusBar = StatusBar,
	Cooldown = Cooldown,
	PlayerModel = PlayerModel,
	Minimap = Minimap,
	AuraContainer = AuraContainer,
	AuraButton = AuraButton,
	EventFrame = Frame,
}
-- A template's methods are copied onto each frame made from it; `build`, when present, then adds its child regions.
local TEMPLATES = {
	CooldownFrameTemplate = {},
	MinimalScrollBar = {},
	WowScrollBoxList = {
		SetDataProvider = State(function(self, provider, retain)
			self.dataProvider, self.retained = provider, retain
		end),
		GetDataProvider = function(self)
			return self.dataProvider
		end,
		RegisterCallback = State(function(self, event, callback, owner)
			self.callbacks = self.callbacks or {}
			self.callbacks[event] = { callback = callback, owner = owner }
		end),
		SetEdgeFadeLength = State(function(self, length)
			self.edgeFade = length
		end),
	},
	CharacterStatFrameCategoryTemplate = {
		build = function(self)
			self.Background = self:CreateTexture()
			self.Title = self:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
		end,
	},
	SecureActionButtonTemplate = {},
	SearchBoxTemplate = {},
	GameTooltipTemplate = {
		RefreshData = State(function(self)
			self.shouldRefreshData = false
			self.refreshes = (self.refreshes or 0) + 1
		end),
		IsTooltipType = function(self, kind)
			return self.tooltipType == kind
		end,
		GetPrimaryTooltipData = function(self)
			return self.tooltipData
		end,
	},
	WowStyle1DropdownTemplate = {
		OverrideText = State(function(self, text)
			self.text = text
		end),
	},
	CustomAuraContainerTemplate = {
		SetAuraGroupFilterString = AuraGroupField("filter"),
		SetAuraGroupCandidateFilters = AuraGroupField("candidates"),
		SetAuraGroupMaxFrameCount = AuraGroupField("limit"),
		SetAuraGroupLayout = AuraGroupField("layout"),
		SetAuraGroupSortMethod = State(function(self, group, method, direction)
			self.auraGroups = self.auraGroups or {}
			self.auraGroups[group] = self.auraGroups[group] or {}
			self.auraGroups[group].sortMethod, self.auraGroups[group].sortDirection = method, direction
		end),
	},
	CustomAuraButtonTemplate = {
		SetDurationCooldown = State(function(self, cooldown)
			self.durationCooldown = cooldown
		end),
		SetIcon = State(function(self, texture)
			self.icon = texture
		end),
		SetApplicationCount = State(function(self, fontString)
			self.countText = fontString
		end),
		SetDurationText = State(function(self, fontString)
			self.durationText = fontString
		end),
		AddDispelTypeTexture = State(function(self, texture, options)
			self.dispelTextures = self.dispelTextures or {}
			self.dispelTextures[#self.dispelTextures + 1] = { texture = texture, options = options }
		end),
	},
	BackdropTemplate = {
		-- Blizzard's template makes the pieces it draws, so they are not counted in `client.texturesMade`.
		SetBackdrop = State(function(self, backdrop)
			self.backdrop = backdrop

			for _, piece in ipairs({ "Center", "TopLeftCorner", "BottomRightCorner" }) do
				self[piece] = self[piece]
					or setmetatable({ parent = self, shown = true, alpha = 1, points = {}, scripts = {} }, Texture)
			end
		end),
		SetBackdropColor = State(function(self, ...)
			self.backdropColor = { ... }
		end),
		SetBackdropBorderColor = State(function(self, ...)
			self.backdropBorderColor = { ... }
		end),
	},
}

---@param kind string
---@param name string?
---@param parent table?
---@param template string?
---@return table frame
function CreateFrame(kind, name, parent, template)
	local frameType = assert(FRAME_TYPES[kind], "stub_client: no frame type " .. tostring(kind))
	local frame = setmetatable({
		kind = kind,
		name = name,
		parent = parent,
		template = template,
		events = {},
		alpha = 1,
		shown = true,
		points = {},
		scripts = {},
		level = parent and parent.level + 1 or 1,
	}, frameType)

	client.framesMade = client.framesMade + 1
	client.frames[#client.frames + 1] = frame

	if template then
		local methods = assert(TEMPLATES[template], "stub_client: no template " .. template)

		for method, body in pairs(methods) do
			if method ~= "build" then
				frame[method] = body
			end
		end
		if methods.build then
			methods.build(frame)
		end
	end

	if name then
		_G[name] = frame
	end

	return frame
end

---@param object table
---@param ... table the mixins
---@return table object
function Mixin(object, ...)
	for index = 1, select("#", ...) do
		for key, value in pairs((select(index, ...))) do
			object[key] = value
		end
	end

	return object
end

WOW_PROJECT_MAINLINE = 1
WOW_PROJECT_CAMELOT = project == "forever" and 18 or nil
WOW_PROJECT_ID = project == "forever" and WOW_PROJECT_CAMELOT or WOW_PROJECT_MAINLINE

UIParent = CreateFrame("Frame", "UIParent")
client.framesMade = 0

return client
