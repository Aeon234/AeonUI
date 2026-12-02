if GetLocale() ~= "zhCN" then
	return
end

local L = select(2, ...).L

-- Player Frame page (Settings)
L["Blizzard Player Frame"] = "暴雪玩家框架"
L["Center Name"] = "名字居中"
L["Class-Colored Health"] = "职业颜色生命值"
L["Hide Resource"] = "隐藏资源"
L["Blizzard Health"] = "暴雪生命值"
L["Blizzard Power"] = "暴雪能量"
L["Health fills the power bar's row; a druid's mana keeps its own row in an animal form."] = "生命值填满能量条所在的行；德鲁伊变形为动物形态时，法力值保留自己的一行。"
L["Position"] = "位置"
L["Top"] = "顶部"
L["Middle"] = "中间"
L["Bottom"] = "底部"
L["Text Inset"] = "文字缩进"
L["Moves the left and right texts in from the bar's ends."] = "将左右两侧的文字从条的两端向内移动。"
L["Spell Tray"] = "法术栏"
L["Show Spell Tray"] = "显示法术栏"
L["Slots"] = "栏位"
L["Your racial and best consumables under the frame, with their cooldowns."] = "在框架下方显示你的种族技能和最好的消耗品及其冷却时间。"
L["Racial"] = "种族技能"
L["Healthstone"] = "治疗石"
L["Healing Potion"] = "治疗药水"
L["Mana Potion"] = "法力药水"
L["Bandage"] = "绷带"
L["Ammo Gauge"] = "弹药计量"
L["Show Ammo Gauge"] = "显示弹药计量"
L["Shows your equipped ammo and how much is left on the player portrait."] = "在玩家头像上显示已装备的弹药及剩余数量。"

-- Ammo gauge tooltip (PlayerFrame/Ammo.lua)
L["%s left"] = "剩余%s"
L["%s throws left"] = "剩余%s次投掷"
L["This ammo doesn't fit your weapon."] = "此弹药不适用于你的武器。"
