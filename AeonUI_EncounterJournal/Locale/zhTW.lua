if GetLocale() ~= "zhTW" then
	return
end

local L = select(2, ...).L

-- Window, page and key binding (Encounter Journal)
L["Encounter Journal"] = "地城導覽"
L["Enable Encounter Journal"] = "啟用地城導覽"
L["Or type /aui journal."] = "或輸入 /aui journal。"

-- Chat (Encounter Journal)
L["The Encounter Journal is off. Turn it on in AeonUI's settings."] = "地城導覽已關閉。請在 AeonUI 設定中開啟。"
