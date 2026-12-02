if GetLocale() ~= "zhTW" then
	return
end

local L = select(2, ...).L

-- Player Frame page (Settings)
L["Blizzard Player Frame"] = "暴雪玩家框架"
L["Center Name"] = "名字置中"
L["Class-Colored Health"] = "職業顏色生命值"
L["Hide Resource"] = "隱藏資源"
L["Blizzard Health"] = "暴雪生命力"
L["Blizzard Power"] = "暴雪能量"
L["Health fills the power bar's row; a druid's mana keeps its own row in an animal form."] = "生命值填滿能量條所在的行；德魯伊變形為動物形態時，法力值保留自己的一行。"
L["Position"] = "位置"
L["Top"] = "頂部"
L["Middle"] = "中間"
L["Bottom"] = "底部"
L["Text Inset"] = "文字縮排"
L["Moves the left and right texts in from the bar's ends."] = "將左右兩側的文字從條的兩端向內移動。"
L["Spell Tray"] = "法術欄"
L["Show Spell Tray"] = "顯示法術欄"
L["Slots"] = "欄位"
L["Your racial and best consumables under the frame, with their cooldowns."] = "在框架下方顯示你的種族技能和最好的消耗品及其冷卻時間。"
L["Racial"] = "種族技能"
L["Healthstone"] = "治療石"
L["Healing Potion"] = "治療藥水"
L["Mana Potion"] = "法力藥水"
L["Bandage"] = "繃帶"
L["Ammo Gauge"] = "彈藥計量"
L["Show Ammo Gauge"] = "顯示彈藥計量"
L["Shows your equipped ammo and how much is left on the player portrait."] = "在玩家頭像上顯示已裝備的彈藥及剩餘數量。"

-- Ammo gauge tooltip (PlayerFrame/Ammo.lua)
L["%s left"] = "剩餘%s"
L["%s throws left"] = "剩餘%s次投擲"
L["This ammo doesn't fit your weapon."] = "此彈藥不適用於你的武器。"
