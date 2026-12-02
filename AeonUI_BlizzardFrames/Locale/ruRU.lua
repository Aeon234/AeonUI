if GetLocale() ~= "ruRU" then
	return
end

local L = select(2, ...).L

-- Player Frame page (Settings)
L["Blizzard Player Frame"] = "Рамка игрока Blizzard"
L["Center Name"] = "Имя по центру"
L["Class-Colored Health"] = "Здоровье цветом класса"
L["Hide Resource"] = "Скрыть ресурс"
L["Blizzard Health"] = "Здоровье Blizzard"
L["Blizzard Power"] = "Ресурс Blizzard"
L["Health fills the power bar's row; a druid's mana keeps its own row in an animal form."] = "Здоровье занимает строку полосы ресурса; мана друида в облике зверя сохраняет свою строку."
L["Position"] = "Положение"
L["Top"] = "Сверху"
L["Middle"] = "Посередине"
L["Bottom"] = "Снизу"
L["Text Inset"] = "Отступ текста"
L["Moves the left and right texts in from the bar's ends."] = "Сдвигает левый и правый текст внутрь от краёв полосы."
L["Spell Tray"] = "Панель заклинаний"
L["Show Spell Tray"] = "Показывать панель заклинаний"
L["Slots"] = "Ячейки"
L["Your racial and best consumables under the frame, with their cooldowns."] = "Ваша расовая способность и лучшие расходуемые предметы под рамкой, с их временем восстановления."
L["Racial"] = "Расовая"
L["Healthstone"] = "Камень здоровья"
L["Healing Potion"] = "Лечебное зелье"
L["Mana Potion"] = "Зелье маны"
L["Bandage"] = "Бинт"
L["Ammo Gauge"] = "Индикатор боеприпасов"
L["Show Ammo Gauge"] = "Показывать индикатор боеприпасов"
L["Shows your equipped ammo and how much is left on the player portrait."] = "Показывает надетые боеприпасы и их остаток на портрете игрока."

-- Ammo gauge tooltip (PlayerFrame/Ammo.lua)
L["%s left"] = "Осталось: %s"
L["%s throws left"] = "Осталось бросков: %s"
L["This ammo doesn't fit your weapon."] = "Эти боеприпасы не подходят к вашему оружию."
