if GetLocale() ~= "ruRU" then
	return
end

local L = select(2, ...).L

-- Window, page and key binding (Encounter Journal)
L["Encounter Journal"] = "Путеводитель по подземельям"
L["Enable Encounter Journal"] = "Включить путеводитель по подземельям"
L["Or type /aui journal."] = "Или введите /aui journal."

-- Chat (Encounter Journal)
L["The Encounter Journal is off. Turn it on in AeonUI's settings."] = "Путеводитель по подземельям отключен. Включите его в настройках AeonUI."
