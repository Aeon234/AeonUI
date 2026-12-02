if GetLocale() ~= "esMX" then
	return
end

local L = select(2, ...).L

-- Player Frame page (Settings)
L["Blizzard Player Frame"] = "Marco del jugador de Blizzard"
L["Center Name"] = "Centrar nombre"
L["Class-Colored Health"] = "Salud con color de clase"
L["Hide Resource"] = "Ocultar recurso"
L["Blizzard Health"] = "Salud de Blizzard"
L["Blizzard Power"] = "Poder de Blizzard"
L["Health fills the power bar's row; a druid's mana keeps its own row in an animal form."] = "La salud ocupa la fila de la barra de poder; el maná de un druida conserva su propia fila en forma animal."
L["Position"] = "Posición"
L["Top"] = "Arriba"
L["Middle"] = "Centro"
L["Bottom"] = "Abajo"
L["Text Inset"] = "Sangría del texto"
L["Moves the left and right texts in from the bar's ends."] = "Mueve los textos izquierdo y derecho hacia adentro desde los extremos de la barra."
L["Spell Tray"] = "Bandeja de hechizos"
L["Show Spell Tray"] = "Mostrar bandeja de hechizos"
L["Slots"] = "Ranuras"
L["Your racial and best consumables under the frame, with their cooldowns."] = "Tu habilidad racial y tus mejores consumibles bajo el marco, con sus tiempos de reutilización."
L["Racial"] = "Racial"
L["Healthstone"] = "Piedra de salud"
L["Healing Potion"] = "Poción de sanación"
L["Mana Potion"] = "Poción de maná"
L["Bandage"] = "Venda"
L["Ammo Gauge"] = "Indicador de munición"
L["Show Ammo Gauge"] = "Mostrar indicador de munición"
L["Shows your equipped ammo and how much is left on the player portrait."] = "Muestra tu munición equipada y cuánta te queda en el retrato del jugador."

-- Ammo gauge tooltip (PlayerFrame/Ammo.lua)
L["%s left"] = "Quedan %s"
L["%s throws left"] = "Quedan %s lanzamientos"
L["This ammo doesn't fit your weapon."] = "Esta munición no sirve para tu arma."
