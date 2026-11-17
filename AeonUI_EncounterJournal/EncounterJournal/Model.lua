local AUI = select(2, ...)

local Options = AUI.EncounterJournalOptions

local CAMERA_TYPE = "OrbitCamera"
local DEFAULT_BACKGROUND = "Interface/EncounterJournal/UI-EJ-BACKGROUND-Default"
-- The orbit camera's own facing, from in front of the model.
local CAMERA_YAW = math.pi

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

	local targetZ, zoom, minZoom, maxZoom = Options.CameraFit({ x1, y1, z1 }, { x2, y2, z2 })

	camera:SetTarget(0, 0, targetZ)
	camera:SetMaxZoomDistance(maxZoom)
	camera:SetMinZoomDistance(minZoom)
	camera:SetZoomDistance(zoom)
	camera:SetYaw(CAMERA_YAW)
	camera:SetPitch(0)
	camera:SnapAllInterpolatedValues()
	camera:UpdateCameraOrientationAndPosition()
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
		actor = scene:AcquireActor() --[[@as table]]
		actor:SetOnModelLoadedCallback(Fit)
		self.actor = actor
		self.camera = scene:AddCamera(CameraRegistry:CreateCameraByType(CAMERA_TYPE))
	end

	self.displayID = boss.model
	actor:SetModelByCreatureDisplayID(boss.model)
end

---@param shown boolean the Model tab shows
function Model:SetShown(shown)
	(self.scene --[[@as AUIEncounterModelScene]]):SetShown(shown);
	(self.button --[[@as AUIEncounterCreatureButton]]):SetShown(shown)
end
