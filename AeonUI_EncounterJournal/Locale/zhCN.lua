if GetLocale() ~= "zhCN" then
	return
end

local L = select(2, ...).L

-- Window, page and key binding (Encounter Journal)
L["Encounter Journal"] = "地下城手册"
L["Enable Encounter Journal"] = "启用地下城手册"
L["Or type /aui journal."] = "或输入 /aui journal。"

-- Chat (Encounter Journal)
L["The Encounter Journal is off. Turn it on in AeonUI's settings."] = "地下城手册已关闭。请在 AeonUI 设置中开启。"
