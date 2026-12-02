if GetLocale() ~= "koKR" then
	return
end

local L = select(2, ...).L

-- Player Frame page (Settings)
L["Blizzard Player Frame"] = "블리자드 플레이어 프레임"
L["Center Name"] = "이름 가운데 정렬"
L["Class-Colored Health"] = "직업 색상 생명력"
L["Hide Resource"] = "자원 숨기기"
L["Blizzard Health"] = "블리자드 생명력"
L["Blizzard Power"] = "블리자드 자원"
L["Health fills the power bar's row; a druid's mana keeps its own row in an animal form."] = "생명력이 자원 바의 줄을 채웁니다. 동물 변신 중인 드루이드의 마나는 자신의 줄을 유지합니다."
L["Position"] = "위치"
L["Top"] = "위"
L["Middle"] = "가운데"
L["Bottom"] = "아래"
L["Text Inset"] = "텍스트 들여쓰기"
L["Moves the left and right texts in from the bar's ends."] = "왼쪽과 오른쪽 텍스트를 바 끝에서 안쪽으로 옮깁니다."
L["Spell Tray"] = "주문 칸"
L["Show Spell Tray"] = "주문 칸 표시"
L["Slots"] = "칸"
L["Your racial and best consumables under the frame, with their cooldowns."] = "프레임 아래에 종족 특성과 가장 좋은 소모품을 재사용 대기시간과 함께 표시합니다."
L["Racial"] = "종족 특성"
L["Healthstone"] = "생명석"
L["Healing Potion"] = "치유 물약"
L["Mana Potion"] = "마나 물약"
L["Bandage"] = "붕대"
L["Ammo Gauge"] = "탄약 게이지"
L["Show Ammo Gauge"] = "탄약 게이지 표시"
L["Shows your equipped ammo and how much is left on the player portrait."] = "장착한 탄약과 남은 양을 플레이어 초상화에 표시합니다."

-- Ammo gauge tooltip (PlayerFrame/Ammo.lua)
L["%s left"] = "%s 남음"
L["%s throws left"] = "투척 %s회 남음"
L["This ammo doesn't fit your weapon."] = "이 탄약은 무기에 맞지 않습니다."
