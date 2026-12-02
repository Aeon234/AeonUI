if GetLocale() ~= "frFR" then
	return
end

local L = select(2, ...).L

-- Player Frame page (Settings)
L["Blizzard Player Frame"] = "Cadre du joueur de Blizzard"
L["Center Name"] = "Centrer le nom"
L["Class-Colored Health"] = "Vie aux couleurs de classe"
L["Hide Resource"] = "Masquer la ressource"
L["Blizzard Health"] = "Vie Blizzard"
L["Blizzard Power"] = "Puissance Blizzard"
L["Health fills the power bar's row; a druid's mana keeps its own row in an animal form."] = "La vie occupe la ligne de la barre de puissance ; le mana d'un druide garde sa propre ligne en forme animale."
L["Position"] = "Position"
L["Top"] = "Haut"
L["Middle"] = "Milieu"
L["Bottom"] = "Bas"
L["Text Inset"] = "Retrait du texte"
L["Moves the left and right texts in from the bar's ends."] = "Rapproche les textes gauche et droit du centre, loin des bords de la barre."
L["Spell Tray"] = "Barre de sorts"
L["Show Spell Tray"] = "Afficher la barre de sorts"
L["Slots"] = "Emplacements"
L["Your racial and best consumables under the frame, with their cooldowns."] = "Votre technique raciale et vos meilleurs consommables sous le cadre, avec leurs temps de recharge."
L["Racial"] = "Raciale"
L["Healthstone"] = "Pierre de soins"
L["Healing Potion"] = "Potion de soins"
L["Mana Potion"] = "Potion de mana"
L["Bandage"] = "Bandage"
L["Ammo Gauge"] = "Jauge de munitions"
L["Show Ammo Gauge"] = "Afficher la jauge de munitions"
L["Shows your equipped ammo and how much is left on the player portrait."] = "Affiche vos munitions équipées et ce qu'il en reste sur le portrait du joueur."

-- Ammo gauge tooltip (PlayerFrame/Ammo.lua)
L["%s left"] = "%s restantes"
L["%s throws left"] = "%s lancers restants"
L["This ammo doesn't fit your weapon."] = "Ces munitions ne conviennent pas à votre arme."
