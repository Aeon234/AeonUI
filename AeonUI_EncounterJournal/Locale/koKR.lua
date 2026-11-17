if GetLocale() ~= "koKR" then
	return
end

local L = select(2, ...).L

-- Window, page and key binding (Encounter Journal)
L["Encounter Journal"] = "던전 도감"
L["Enable Encounter Journal"] = "던전 도감 사용"
L["Or type /aui journal."] = "또는 /aui journal을 입력하세요."

-- Chat (Encounter Journal)
L["The Encounter Journal is off. Turn it on in AeonUI's settings."] = "던전 도감이 꺼져 있습니다. AeonUI 설정에서 켜세요."
