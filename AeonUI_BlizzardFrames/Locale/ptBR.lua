if GetLocale() ~= "ptBR" then
	return
end

local L = select(2, ...).L

-- Player Frame page (Settings)
L["Blizzard Player Frame"] = "Quadro do jogador da Blizzard"
L["Center Name"] = "Centralizar nome"
L["Class-Colored Health"] = "Vida com cor da classe"
L["Hide Resource"] = "Ocultar recurso"
L["Blizzard Health"] = "Vida da Blizzard"
L["Blizzard Power"] = "Poder da Blizzard"
L["Health fills the power bar's row; a druid's mana keeps its own row in an animal form."] = "A vida ocupa a linha da barra de poder; a mana de um druida mantém a própria linha em forma animal."
L["Position"] = "Posição"
L["Top"] = "Topo"
L["Middle"] = "Meio"
L["Bottom"] = "Base"
L["Text Inset"] = "Recuo do texto"
L["Moves the left and right texts in from the bar's ends."] = "Move os textos da esquerda e da direita para dentro, afastando-os das pontas da barra."
L["Spell Tray"] = "Bandeja de feitiços"
L["Show Spell Tray"] = "Mostrar bandeja de feitiços"
L["Slots"] = "Espaços"
L["Your racial and best consumables under the frame, with their cooldowns."] = "Sua habilidade racial e seus melhores consumíveis sob o quadro, com as recargas."
L["Racial"] = "Racial"
L["Healthstone"] = "Pedra de vida"
L["Healing Potion"] = "Poção de cura"
L["Mana Potion"] = "Poção de mana"
L["Bandage"] = "Bandagem"
L["Ammo Gauge"] = "Medidor de munição"
L["Show Ammo Gauge"] = "Mostrar medidor de munição"
L["Shows your equipped ammo and how much is left on the player portrait."] = "Mostra a munição equipada e quanto resta no retrato do jogador."

-- Ammo gauge tooltip (PlayerFrame/Ammo.lua)
L["%s left"] = "%s restantes"
L["%s throws left"] = "%s arremessos restantes"
L["This ammo doesn't fit your weapon."] = "Esta munição não serve para sua arma."
