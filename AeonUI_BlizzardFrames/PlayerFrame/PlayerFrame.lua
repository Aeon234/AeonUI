local AUI = select(2, ...)

local Options = AUI.BlizzardPlayerOptions

---Changes to Blizzard's player frame (Forever): the name centered in its banner, each text's font, the bars' textures,
---class-colored health, the bar texts' position and inset and health grown over the hidden power bar. Blizzard keeps
---the frame; hooks on its `PlayerFrame_*` functions reapply the changes after Blizzard's own updates.
---@class AUIBlizzardPlayerFrame
---@field active boolean started
---@field standDown boolean the oUF player frame replaces Blizzard's this session
---@field fonts table<FontString, Font> each restyled text's Blizzard font object, until restored
---@field tinted boolean the health fill is recolored
---@field textured table<string, boolean> each `Options.BARS` key whose bar shows a texture other than Blizzard's
---@field textMoved table<string, boolean> each `Options.BARS` key whose texts sit away from Blizzard's anchors
---@field layout AUIBlizzardLayoutKey? the Hide Resource layout applied
---@field waiting boolean a layout change waits for combat to end
local BlizzardPlayer = {
	active = false,
	standDown = false,
	fonts = {},
	tinted = false,
	textured = {},
	textMoved = {},
	waiting = false,
}
AUI.BlizzardPlayerFrame = BlizzardPlayer

-- Each bar's center text.
local CENTER_TEXT = { health = "HealthBarText", power = "ManaBarText" }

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

---The text's font from the settings while AeonUI owns the frame; Blizzard's font object otherwise.
---@param text string a `Options.TEXTS` key
function BlizzardPlayer:ApplyFont(text)
	local Profile, Media = AUI.Profile, AUI.Media
	local owned = self:Owns()

	for _, label in ipairs(Strings(text)) do
		if owned then
			self.fonts[label] = self.fonts[label] or label:GetFontObject()
			label:SetFont(Media:Font(Profile:Get(Options:TextPath(text, "font"))),
				Profile:Get(Options:TextPath(text, "size")), Media:FontFlags(Profile:Get(Options:TextPath(text, "outline"))))
		elseif self.fonts[label] then
			label:SetFontObject(self.fonts[label])
			-- Setting the same font object again keeps the explicit font, so its values are set too.
			label:SetFont(self.fonts[label]:GetFont())
			self.fonts[label] = nil
		end
	end
end

---@param bar string an `Options.BARS` key
---@return string|false texture the bar's texture choice, or false for Blizzard's fill
function BlizzardPlayer:Texture(bar)
	local choice = self:Owns() and AUI.Profile:Get(Options:TextPath(bar, "texture"))

	return choice ~= Options.BLIZZARD_TEXTURE and choice or false
end

---Gives the health bar its texture and its class or plain color, or gives back Blizzard's fill. An atlas keeps its
---own color unless class-colored.
function BlizzardPlayer:ApplyHealthFill()
	local healthBar = PlayerFrame_GetHealthBar()
	local texture = self:Texture("health")
	local atlas, color = false, nil

	if self:Owns() and AUI.Profile:Get(Options.CLASS_COLOR_PATH) == true then
		local _, class = UnitClass("player")

		color = class and C_ClassColor.GetClassColor(class)
	end

	if texture then
		atlas = AUI.Media:SetBarTexture(healthBar, texture)
	elseif self.textured.health then
		healthBar:SetStatusBarTexture(Options.BAR_ATLASES.health)
	end
	self.textured.health = texture and true or false

	local fill = healthBar:GetStatusBarTexture()

	if color then
		fill:SetDesaturated(true)
		healthBar:SetStatusBarColor(color:GetRGB())
		self.tinted = true
	elseif texture and not atlas then
		fill:SetDesaturated(false)
		healthBar:SetStatusBarColor(unpack(Options.HEALTH_COLOR))
		self.tinted = true
	elseif self.tinted then
		fill:SetDesaturated(false)
		healthBar:SetStatusBarColor(1, 1, 1)
		self.tinted = false
	end
end

---Gives the power bar its texture, a bar texture in its power type's color or an atlas in its own, or gives back
---Blizzard's fill.
function BlizzardPlayer:ApplyPowerFill()
	local manaBar = PlayerFrame_GetManaBar()
	local texture = self:Texture("power")

	if texture then
		self.textured.power = true

		if AUI.Media:SetBarTexture(manaBar, texture) then
			manaBar:SetStatusBarColor(1, 1, 1)
		else
			local powerType, powerToken = UnitPowerType("player")
			local info = PowerBarColor[powerToken] or PowerBarColor[powerType] or PowerBarColor.MANA

			manaBar:SetStatusBarColor(info.r, info.g, info.b)
		end
	elseif self.textured.power then
		self.textured.power = false
		-- Blizzard's update sets its atlas and color for the current power type.
		UnitFrameManaBar_UpdateType(manaBar)
	end
end

---Anchors a bar's texts: health's to the bar's top, middle or bottom, and the left and right texts `inset` in from the
---bar's ends. Blizzard's anchors stay untouched until moved.
---@param bar string an `Options.BARS` key
function BlizzardPlayer:ApplyBarText(bar)
	local Profile = AUI.Profile
	local owns = self:Owns()
	local position = owns and bar == "health" and Profile:Get(Options.HEALTH_TEXT_PATH) or "MIDDLE"
	local inset = owns and Profile:Get(Options:TextPath(bar, "inset")) or 0
	local moved = position ~= "MIDDLE" or inset ~= 0

	if not moved and not self.textMoved[bar] then
		return
	end

	local owner = bar == "health" and PlayerFrame_GetHealthBarContainer() or PlayerFrame_GetManaBar()

	for key, anchor in pairs(Options:TextAnchors(position, inset)) do
		local label = owner[key == "HealthBarText" and CENTER_TEXT[bar] or key]

		label:ClearAllPoints()
		label:SetPoint(anchor[1], owner, anchor[1], anchor[2], anchor[3])
	end
	self.textMoved[bar] = moved
end

---Puts back what a layout changed outside Blizzard's bar geometry: the art's atlas and the power bar's alpha. Blizzard's
---art swaps reset the geometry themselves.
function BlizzardPlayer:ForgetLayout()
	if not self.layout then
		return
	end

	local layout = Options.LAYOUTS[self.layout]

	PlayerFrame.PlayerFrameContainer[layout.art]:SetAtlas(layout.atlas, TextureKitConstants.UseAtlasSize)
	PlayerFrame_GetManaBar():SetAlpha(1)
	self.layout = nil
end

---@param key AUIBlizzardLayoutKey
function BlizzardPlayer:SetLayout(key)
	local layout, merged = Options.LAYOUTS[key], Options.HEALTH_MERGED
	local container, bar = PlayerFrame_GetHealthBarContainer(), PlayerFrame_GetHealthBar()
	local art = PlayerFrame.PlayerFrameContainer[layout.art]

	container:SetHeight(merged.container)
	bar:SetPoint("TOPLEFT", container, "TOPLEFT", 0, merged.barTop)
	bar:SetHeight(merged.bar)
	container.HealthBarMask:SetPoint("TOPLEFT", bar, "TOPLEFT", -2, merged.maskTop)
	container.HealthBarMask:SetHeight(merged.mask)
	art:SetTexture(layout.texture)
	art:SetTexCoord(0, 1, 0, 1)
	PlayerFrame_GetManaBar():SetAlpha(0)
	self.layout = key
end

---Grows health into the power bar's row while Hide Resource is on. The bars are protected, so a change in combat
---waits for it to end; until then Blizzard's own layout shows.
function BlizzardPlayer:ApplyLayout()
	local hide = self:Owns() and AUI.Profile:Get(Options.HIDE_RESOURCE_PATH) == true
	local wanted = Options:Layout(hide, PlayerFrame_GetAlternatePowerBar() ~= nil)

	if wanted == self.layout then
		return
	end

	if InCombatLockdown() then
		if not self.waiting then
			self.waiting = true
			AUI.Events:Register("PLAYER_REGEN_ENABLED", self, self.OnCombatEnded)
		end

		return
	end

	if self.layout then
		self:ForgetLayout()
		PlayerFrame_UpdateHealthBarVisuals()
	end

	if wanted then
		self:SetLayout(wanted)
	end
end

function BlizzardPlayer:OnCombatEnded()
	self.waiting = false
	AUI.Events:Unregister("PLAYER_REGEN_ENABLED", self)
	self:ApplyLayout()
end

---Brings the frame in line with the settings, putting back Blizzard's look for anything turned off.
function BlizzardPlayer:Apply()
	-- Blizzard's own anchor first, so a name no longer centered returns to it.
	PlayerName:ClearAllPoints()
	PlayerFrame_UpdatePlayerNameTextAnchor()

	for _, text in ipairs(Options.TEXTS) do
		self:ApplyFont(text)
	end

	self:ApplyHealthFill()
	self:ApplyPowerFill()

	for _, bar in ipairs(Options.BARS) do
		self:ApplyBarText(bar)
	end

	self:ApplyLayout()
	AUI.BlizzardTray:Apply()
	AUI.BlizzardAmmo:Apply()
end

---After Blizzard's art swap, which resets the bars' geometry.
function BlizzardPlayer:OnArtChanged()
	self:ForgetLayout()
	self:Apply()
end

function BlizzardPlayer:Hook()
	hooksecurefunc("PlayerFrame_UpdatePlayerNameTextAnchor", function()
		BlizzardPlayer:ApplyName()
	end)
	hooksecurefunc("PlayerFrame_ToVehicleArt", function()
		BlizzardPlayer:OnArtChanged()
	end)
	hooksecurefunc("PlayerFrame_ToPlayerArt", function()
		BlizzardPlayer:OnArtChanged()
	end)
	-- Blizzard sets the power bar's atlas again whenever the power type may have changed.
	hooksecurefunc("UnitFrameManaBar_UpdateType", function(manaBar)
		if manaBar == PlayerFrame_GetManaBar() and BlizzardPlayer.textured.power then
			BlizzardPlayer:ApplyPowerFill()
		end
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
