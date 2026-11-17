local AUI = select(2, ...)

local Options = AUI.EncounterJournalOptions

local CAMERA_TYPE = "OrbitCamera"
local DEFAULT_BACKGROUND = "Interface/EncounterJournal/UI-EJ-BACKGROUND-Default"
-- The orbit camera's own facing, from in front of the model.
local CAMERA_YAW = math.pi
-- The orbit camera's own target height and zoom range, used until a model has loaded and can be measured.
local DEFAULT_TARGET_Z, DEFAULT_ZOOM, DEFAULT_MIN_ZOOM, DEFAULT_MAX_ZOOM = 0, 8, 6, 10

---A camera description shaped as the client's `UIModelSceneCameraInfo`, so the orbit camera takes it as it takes a
---model scene's own.
---@param targetZ number
---@param zoom number
---@param minZoom number
---@param maxZoom number
---@return table
local function CameraInfo(targetZ, zoom, minZoom, maxZoom)
	return {
		modelSceneCameraID = 0,
		scriptTag = "primary",
		cameraType = CAMERA_TYPE,
		target = CreateVector3D(0, 0, targetZ),
		yaw = CAMERA_YAW,
		pitch = 0,
		roll = 0,
		zoomDistance = zoom,
		minZoomDistance = minZoom,
		maxZoomDistance = maxZoom,
		zoomedTargetOffset = CreateVector3D(0, 0, 0),
		zoomedYawOffset = 0,
		zoomedPitchOffset = 0,
		zoomedRollOffset = 0,
		flags = 0,
	}
end

---An actor description shaped as the client's `UIModelSceneActorInfo`: the creature standing at the scene's origin,
---facing the camera, as a model scene's own creature actor is placed.
---@return table
local function ActorInfo()
	return {
		modelActorID = 0,
		scriptTag = "creature",
		position = CreateVector3D(0, 0, 0),
		yaw = 0,
		pitch = 0,
		roll = 0,
		useCenterForOriginX = false,
		useCenterForOriginY = false,
		useCenterForOriginZ = false,
	}
end

---@param camera table an orbit camera
---@param info table from `CameraInfo`
local function Apply(camera, info)
	camera:ApplyFromModelSceneCameraInfo(info, CAMERA_TRANSITION_TYPE_IMMEDIATE, CAMERA_MODIFICATION_TYPE_DISCARD)
end

---@class AUIEncounterModelScene : ModelScene, ModelSceneMixin
---@field dungeonBG Texture
---@field imageTitle FontString

---@class AUIEncounterCreatureButton : Button
---@field creature Texture
---@field name string? the creature's name, for its tooltip

---The Model tab: the boss's creature in Retail's model scene with the orbit camera Retail's journal uses (left-drag
---turns it, the wheel zooms). The data has no camera settings, so each model is framed from its bounding box once it
---loads. Built on the first boss shown; a model already shown is not reloaded.
---@class AUIEncounterModel
---@field scene AUIEncounterModelScene? the model scene, set up on first use
---@field button AUIEncounterCreatureButton? the creature's button beside the scene
---@field actor table? the scene's actor
---@field camera table? the scene's orbit camera
---@field displayID number? the creature display ID shown
local Model = {}
AUI.EncounterJournalModel = Model

---Frames the camera on a model that has finished loading.
---@param actor table
local function Fit(actor)
	local camera = Model.camera

	if not camera then
		return
	end

	-- The two corners arrive as six numbers: the low x, y, z, then the high x, y, z.
	local x1, y1, z1, x2, y2, z2 = actor:GetActiveBoundingBox()

	if not z2 then
		return
	end

	Apply(camera, CameraInfo(Options.CameraFit({ x1, y1, z1 }, { x2, y2, z2 })))
end

---@param button AUIEncounterCreatureButton
local function OnButtonEnter(button)
	if button.name then
		GameTooltip:SetOwner(button, "ANCHOR_RIGHT")
		GameTooltip:SetText(button.name, 1, 1, 1)
		GameTooltip:Show()
	end
end

---@param scene AUIEncounterModelScene
---@param button AUIEncounterCreatureButton
function Model:Setup(scene, button)
	self.scene, self.button = scene, button
	button:SetScript("OnEnter", OnButtonEnter)
	button:SetScript("OnLeave", GameTooltip_Hide)
	-- Above the scene and its paper frame, as Retail's button lifts itself two levels over their shared parent.
	button:SetScript("OnShow", function()
		button:SetFrameLevel(scene:GetFrameLevel() + 1)
	end)
	button:Disable()
end

---@param instance table
function Model:SetBackground(instance)
	(self.scene --[[@as AUIEncounterModelScene]]).dungeonBG:SetTexture(instance.background or DEFAULT_BACKGROUND)
end

---Puts a boss's creature in the scene and on its button.
---@param boss table a boss with a `model` display ID
function Model:Show(boss)
	local scene, button = self.scene --[[@as AUIEncounterModelScene]], self.button --[[@as AUIEncounterCreatureButton]]
	local name = Options.BossName(AUI.JournalData, boss)

	scene.imageTitle:SetText(name)
	button.name = name
	SetPortraitTextureFromCreatureDisplayID(button.creature, boss.model)

	if self.displayID == boss.model then
		return
	end

	local actor = self.actor

	if not actor then
		-- As the client's own scene actors are made: placed and shown from their description, then given a model.
		actor = scene:AcquireActor() --[[@as table]]
		scene:InitializeActor(actor, ActorInfo())
		actor:SetOnModelLoadedCallback(Fit)
		self.actor = actor
		local camera = CameraRegistry:CreateCameraByType(CAMERA_TYPE)

		-- As the client's own scene cameras are made: added, then given their description at once.
		scene:AddCamera(camera)
		Apply(camera, CameraInfo(DEFAULT_TARGET_Z, DEFAULT_ZOOM, DEFAULT_MIN_ZOOM, DEFAULT_MAX_ZOOM))
		self.camera = camera
	end

	self.displayID = boss.model
	actor:SetModelByCreatureDisplayID(boss.model)
end

---@param shown boolean the Model tab shows
function Model:SetShown(shown)
	(self.scene --[[@as AUIEncounterModelScene]]):SetShown(shown);
	(self.button --[[@as AUIEncounterCreatureButton]]):SetShown(shown)
end
