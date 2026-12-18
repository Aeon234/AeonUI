local AUI = select(2, ...)

local L = AUI.L

---Runs the login sequence. `PLAYER_LOGIN` fires after every file of every enabled addon has loaded and after the
---saved variables have, so the handler may use modules that load after this file.
local Bootstrap = {}

function Bootstrap:OnLogin()
	local guid = UnitGUID("player")

	-- The GUID keys the character's saved entry. Without one nothing loads, and the saved variable stays as it is.
	if issecretvalue(guid) or type(guid) ~= "string" or guid == "" then
		AUI:Print(L["Your character could not be identified, so AeonUI is off for this session."])

		return
	end

	local root, setAside = AUI.Store:Load(AeonUIDB, guid)

	AeonUIDB = root

	if setAside then
		AUI:Print(L["Saved settings could not be used and were set aside. AeonUI is using default settings."])
	end

	-- The character's specialization may name another profile, which the features then start on.
	if AUI.Specs then
		AUI.Specs:Start()
	end

	AUI.Scale:Start()
	AUI.Features:Start()
	AUI.Launcher:Start()
	AUI.GameMenu:Start()
end

AUI.Events:Owner(Bootstrap):On("PLAYER_LOGIN", Bootstrap.OnLogin)
