if GetLocale() ~= "itIT" then
	return
end

local L = select(2, ...).L

-- Player Frame page (Settings)
L["Blizzard Player Frame"] = "Riquadro del giocatore di Blizzard"
L["Center Name"] = "Centra il nome"
L["Class-Colored Health"] = "Salute col colore della classe"
L["Hide Resource"] = "Nascondi risorsa"
L["Blizzard Health"] = "Salute Blizzard"
L["Blizzard Power"] = "Potere Blizzard"
L["Health fills the power bar's row; a druid's mana keeps its own row in an animal form."] = "La salute occupa la riga della barra del potere; il mana di un druido mantiene la propria riga in forma animale."
L["Position"] = "Posizione"
L["Top"] = "In alto"
L["Middle"] = "Al centro"
L["Bottom"] = "In basso"
L["Text Inset"] = "Rientro del testo"
L["Moves the left and right texts in from the bar's ends."] = "Sposta i testi a sinistra e a destra verso l'interno dalle estremità della barra."
L["Spell Tray"] = "Vassoio incantesimi"
L["Show Spell Tray"] = "Mostra vassoio incantesimi"
L["Slots"] = "Slot"
L["Your racial and best consumables under the frame, with their cooldowns."] = "La tua abilità razziale e i migliori consumabili sotto il riquadro, con i loro tempi di recupero."
L["Racial"] = "Razziale"
L["Healthstone"] = "Pietra della salute"
L["Healing Potion"] = "Pozione di cura"
L["Mana Potion"] = "Pozione di mana"
L["Bandage"] = "Benda"
L["Ammo Gauge"] = "Indicatore munizioni"
L["Show Ammo Gauge"] = "Mostra indicatore munizioni"
L["Shows your equipped ammo and how much is left on the player portrait."] = "Mostra le munizioni equipaggiate e quante ne restano sul ritratto del giocatore."

-- Ammo gauge tooltip (PlayerFrame/Ammo.lua)
L["%s left"] = "%s rimanenti"
L["%s throws left"] = "%s lanci rimanenti"
L["This ammo doesn't fit your weapon."] = "Queste munizioni non sono adatte alla tua arma."
