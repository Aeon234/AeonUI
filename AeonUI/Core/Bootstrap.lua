local AUI = select(2, ...)

---Runs the login sequence. `PLAYER_LOGIN` fires after every file of every enabled addon has loaded and after the
---saved variables have, so the handler may use modules that load after this file.
local Bootstrap = {}

function Bootstrap:OnLogin()
	AeonUIDB = AUI.Store:Load(AeonUIDB)
end

AUI.Events:Owner(Bootstrap):On("PLAYER_LOGIN", Bootstrap.OnLogin)
