--[[
	Shop.lua – Gestraffte Shop-Struktur: 4 klare Hauptkategorien statt vieler Mini-Icons.
	Die frühere Feinunterteilung (Auren, Spuren, Rahmen, Titel, Fäuste, ...) lebt jetzt als
	Filter-Chips INNERHALB der Kategorie weiter, nicht mehr als eigene Top-Icons.
]]

local Shop = {}

Shop.Categories = {
	{ Id = "Karten", Name = "Karten", Icon = "Cards", Color = Color3.fromRGB(170, 110, 255) },
	{ Id = "Ausruestung", Name = "Ausrüstung", Icon = "Sword", Color = Color3.fromRGB(255, 120, 60) },
	{ Id = "Kosmetik", Name = "Kosmetik", Icon = "Star", Color = Color3.fromRGB(255, 110, 190) },
	{ Id = "Premium", Name = "Premium", Icon = "Gem", Color = Color3.fromRGB(255, 200, 60) },
}

-- Artikel der Kategorien „Ausrüstung“, „Kosmetik“, „Premium“.
-- Karten kommen automatisch aus Config/Cards.lua.
-- Kind = Item  -> wird ins Profil-Inventar gebucht (Economy.GrantItem)
-- Kind = Boost -> zeitlich begrenzter Buff
Shop.Items = {
	{ Id = "Faust_Glutband", Category = "Ausruestung", Filter = "Fäuste", Name = "Glutband-Fäuste", Price = 2500, Currency = "Coins", Kind = "Item", Color = Color3.fromRGB(255, 80, 40) },
	{ Id = "Faust_Mooskralle", Category = "Ausruestung", Filter = "Fäuste", Name = "Mooskrallen", Price = 1800, Currency = "Coins", Kind = "Item", Color = Color3.fromRGB(110, 220, 90) },
	{ Id = "Faust_Sandklinge", Category = "Ausruestung", Filter = "Fäuste", Name = "Sandklingen", Price = 60, Currency = "Gems", Kind = "Item", Color = Color3.fromRGB(230, 200, 130) },
	{ Id = "Aura_Bluetenwind", Category = "Kosmetik", Filter = "Auren", Name = "Aura: Blütenwind", Price = 3000, Currency = "Coins", Kind = "Item", Color = Color3.fromRGB(255, 150, 210) },
	{ Id = "Trail_Runenpfad", Category = "Kosmetik", Filter = "Spuren", Name = "Spur: Runenpfad", Price = 2200, Currency = "Coins", Kind = "Item", Color = Color3.fromRGB(90, 170, 255) },
	{ Id = "Titel_Golemfreund", Category = "Kosmetik", Filter = "Titel", Name = "Titel: Golemfreund", Price = 25, Currency = "Gems", Kind = "Item", Color = Color3.fromRGB(150, 220, 120) },
	{ Id = "Boost_XP2", Category = "Premium", Filter = "Boosts", Name = "XP-Boost x2 (30 Min.)", Price = 30, Currency = "Gems", Kind = "Boost", Boost = { Stat = "XP", Multiplier = 2, Minutes = 30 }, Color = Color3.fromRGB(120, 200, 255) },
	{ Id = "Boost_Coins2", Category = "Premium", Filter = "Boosts", Name = "Münz-Boost x2 (30 Min.)", Price = 30, Currency = "Gems", Kind = "Boost", Boost = { Stat = "Coins", Multiplier = 2, Minutes = 30 }, Color = Color3.fromRGB(255, 210, 70) },
}

-- RunenRift: Waffen, Auren, Skins, Titel und Pässe verkauft euer Rift-Markt bereits.
-- Dort gibt es jetzt den Reiter „KARTEN“, der diesen Shop nur mit den 3 neuen Karten öffnet.
if game:GetService("ReplicatedStorage"):FindFirstChild("WeltDaten") then
	Shop.Categories = { Shop.Categories[1] }
	Shop.Items = {}
end

Shop.ItemById = {}
for _, item in ipairs(Shop.Items) do
	Shop.ItemById[item.Id] = item
end

return Shop
