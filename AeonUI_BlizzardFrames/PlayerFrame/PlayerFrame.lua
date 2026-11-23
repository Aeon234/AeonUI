local AUI = select(2, ...)

local Options = AUI.BlizzardPlayerOptions

---Changes to Blizzard's player frame (Forever): the name centered in its banner, each text's font, class-colored health
---and the health texts' position. Blizzard keeps
---the frame; hooks on its `PlayerFrame_*` functions reapply the changes after Blizzard's own updates.
---@class AUIBlizzardPlayerFrame
---@field active boolean started
---@field standDown boolean the oUF player frame replaces Blizzard's this session
---@field fonts table<FontString, Font> each restyled text's Blizzard font object, until restored
---@field tinted boolean the health fill is desaturated and class-colored
---@field textMoved boolean the health texts sit away from Blizzard's middle anchors
local BlizzardPlayer = {
	active = false,
	standDown = false,
	fonts = {},
	tinted = false,
	textMoved = false,
}
AUI.BlizzardPlayerFrame = BlizzardPlayer

---@return boolean player Blizzard's frame shows the player, not a vehicle, and AeonUI may change it
function BlizzardPlayer:Owns()
	return self.active and not self.standDown and PlayerFrame.state ~= "vehicle"
end

---@param text string a `Options.TEXTS` key
---@return FontString[] strings
local function Strings(text)
	if text == "name" then
		return { PlayerName }
	end

	local owner = text == "health" and PlayerFrame_GetHealthBarContainer() or PlayerFrame_GetManaBar()
	local center = text == "health" and owner.HealthBarText or owner.ManaBarText

	return { center, owner.LeftText, owner.RightText }
end

function BlizzardPlayer:ApplyName()
	if not self:Owns() or AUI.Profile:Get(Options.CENTER_NAME_PATH) ~= true then
		return
	end

	local banner, main = Options.NAME_BANNER, PlayerFrame.PlayerFrameContent.PlayerFrameContentMain

	PlayerName:ClearAllPoints()
	PlayerName:SetPoint("TOPLEFT", main, "TOPLEFT", banner.left, banner.top)
	PlayerName:SetPoint("BOTTOMRIGHT", main, "TOPLEFT", banner.right, banner.bottom)
	PlayerName:SetJustifyH("CENTER")
	PlayerName:SetJustifyV("MIDDLE")
end

---@param text string a `Options.TEXTS` key
function BlizzardPlayer:ApplyFont(text)
	local Profile, Media = AUI.Profile, AUI.Media
	local custom = self:Owns() and Profile:Get(Options:TextPath(text, "custom")) == true

	for _, label in ipairs(Strings(text)) do
		if custom then
			self.fonts[label] = self.fonts[label] or label:GetFontObject()
			label:SetFont(Media:Font(Profile:Get(Options:TextPath(text, "font"))),
				Profile:Get(Options:TextPath(text, "size")), Media:FontFlags(Profile:Get(Options:TextPath(text, "outline"))))
		elseif self.fonts[label] then
			label:SetFontObject(self.fonts[label])
			self.fonts[label] = nil
		end
	end
end

---Tints the health bar's desaturated fill with the player's class color, or gives back Blizzard's fill.
function BlizzardPlayer:ApplyClassColor()
	local healthBar = PlayerFrame_GetHealthBar()
	local color

	if self:Owns() and AUI.Profile:Get(Options.CLASS_COLOR_PATH) == true then
		local _, class = UnitClass("player")

		color = class and C_ClassColor.GetClassColor(class)
	end

	if color then
		healthBar:GetStatusBarTexture():SetDesaturated(true)
		healthBar:SetStatusBarColor(color:GetRGB())
		self.tinted = true
	elseif self.tinted then
		healthBar:GetStatusBarTexture():SetDesaturated(false)
		healthBar:SetStatusBarColor(1, 1, 1)
		self.tinted = false
	end
end

---Anchors the health texts to the bar's top, middle or bottom; MIDDLE is Blizzard's own.
function BlizzardPlayer:ApplyHealthText()
	local position = self:Owns() and AUI.Profile:Get(Options.HEALTH_TEXT_PATH) or "MIDDLE"

	if position == "MIDDLE" and not self.textMoved then
		return
	end

	local container = PlayerFrame_GetHealthBarContainer()

	for key, anchor in pairs(Options.HEALTH_TEXT_ANCHORS[position]) do
		container[key]:ClearAllPoints()
		container[key]:SetPoint(anchor[1], container, anchor[1], anchor[2], anchor[3])
	end
	self.textMoved = position ~= "MIDDLE"
end

---Brings the frame in line with the settings, putting back Blizzard's look for anything turned off.
function BlizzardPlayer:Apply()
	-- Blizzard's own anchor first, so a name no longer centered returns to it.
	PlayerName:ClearAllPoints()
	PlayerFrame_UpdatePlayerNameTextAnchor()

	for _, text in ipairs(Options.TEXTS) do
		self:ApplyFont(text)
	end

	self:ApplyClassColor()
	self:ApplyHealthText()
end

function BlizzardPlayer:Hook()
	hooksecurefunc("PlayerFrame_UpdatePlayerNameTextAnchor", function()
		BlizzardPlayer:ApplyName()
	end)
	hooksecurefunc("PlayerFrame_ToVehicleArt", function()
		BlizzardPlayer:Apply()
	end)
	hooksecurefunc("PlayerFrame_ToPlayerArt", function()
		BlizzardPlayer:Apply()
	end)
end

---@param path string? the changed setting; nil when the whole profile changed
function BlizzardPlayer:OnProfileChanged(path)
	if path == nil or path:sub(1, 22) == "blizzardFrames.player." then
		AUI.Events:Coalesce("blizzardPlayerApply", function()
			BlizzardPlayer:Apply()
		end)
	end
end

function BlizzardPlayer:Start()
	if self.active then
		return
	end

	self.active = true
	-- oUF hides Blizzard's player frame as it spawns its own, and switching it takes a reload.
	self.standDown = C_AddOns.IsAddOnLoaded("AeonUI_UnitFrames") and AUI.Profile:Get(Options.OUF_PLAYER_PATH) == true

	if self.standDown then
		return
	end

	self:Hook()
	AUI.Callbacks:Register("Profile", self, self.OnProfileChanged)
	self:Apply()
end
