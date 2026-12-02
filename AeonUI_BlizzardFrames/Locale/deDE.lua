if GetLocale() ~= "deDE" then
	return
end

local L = select(2, ...).L

-- Player Frame page (Settings)
L["Blizzard Player Frame"] = "Blizzard-Spielerfenster"
L["Center Name"] = "Namen zentrieren"
L["Class-Colored Health"] = "Gesundheit in Klassenfarbe"
L["Hide Resource"] = "Ressource ausblenden"
L["Blizzard Health"] = "Blizzard-Gesundheit"
L["Blizzard Power"] = "Blizzard-Energie"
L["Health fills the power bar's row; a druid's mana keeps its own row in an animal form."] = "Die Gesundheit füllt die Zeile der Energieleiste; das Mana eines Druiden behält in Tiergestalt seine eigene Zeile."
L["Position"] = "Position"
L["Top"] = "Oben"
L["Middle"] = "Mitte"
L["Bottom"] = "Unten"
L["Text Inset"] = "Texteinzug"
L["Moves the left and right texts in from the bar's ends."] = "Rückt den linken und rechten Text von den Enden der Leiste nach innen."
L["Spell Tray"] = "Zauberleiste"
L["Show Spell Tray"] = "Zauberleiste anzeigen"
L["Slots"] = "Plätze"
L["Your racial and best consumables under the frame, with their cooldowns."] = "Deine Volksfähigkeit und deine besten Verbrauchsgüter unter dem Fenster, mit ihren Abklingzeiten."
L["Racial"] = "Volksfähigkeit"
L["Healthstone"] = "Gesundheitsstein"
L["Healing Potion"] = "Heiltrank"
L["Mana Potion"] = "Manatrank"
L["Bandage"] = "Verband"
L["Ammo Gauge"] = "Munitionsanzeige"
L["Show Ammo Gauge"] = "Munitionsanzeige anzeigen"
L["Shows your equipped ammo and how much is left on the player portrait."] = "Zeigt deine angelegte Munition und wie viel davon übrig ist am Spielerporträt."

-- Ammo gauge tooltip (PlayerFrame/Ammo.lua)
L["%s left"] = "%s übrig"
L["%s throws left"] = "%s Würfe übrig"
L["This ammo doesn't fit your weapon."] = "Diese Munition passt nicht zu deiner Waffe."
