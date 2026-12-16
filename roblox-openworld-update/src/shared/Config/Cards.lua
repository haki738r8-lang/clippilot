--[[
	Cards.lua – Die drei neuen Kaufkarten

	Bildregel: Die Referenzbilder zeigen Hände – diese werden NICHT übernommen.
	Die Karten schweben, drehen und öffnen sich ausschließlich durch
	Animation + VFX (siehe client/Controllers/CardOpeningController.lua).

	Optional: Lade die drei finalen Karten-Fotos (Drive-Ordner) als Decals hoch und
	trage die rbxassetid in ArtImageId ein. Leer = prozedurales Kartenmotiv.
]]

local Cards = {}

Cards.MaxPerPurchase = 50
Cards.QuickAmounts = { 1, 2, 5, 10, 20 }

-- Mengenrabatt (wird auf Client UND Server identisch berechnet)
Cards.BulkDiscounts = {
	{ MinAmount = 20, Discount = 0.12 },
	{ MinAmount = 10, Discount = 0.08 },
	{ MinAmount = 5, Discount = 0.04 },
}

Cards.Rarities = {
	{ Id = "Common", Name = "Gewöhnlich", Color = Color3.fromRGB(190, 200, 214), Tier = 1 },
	{ Id = "Uncommon", Name = "Ungewöhnlich", Color = Color3.fromRGB(90, 214, 110), Tier = 2 },
	{ Id = "Rare", Name = "Selten", Color = Color3.fromRGB(70, 160, 255), Tier = 3 },
	{ Id = "Epic", Name = "Episch", Color = Color3.fromRGB(176, 92, 255), Tier = 4 },
	{ Id = "Legendary", Name = "Legendär", Color = Color3.fromRGB(255, 186, 40), Tier = 5 },
	{ Id = "Mythic", Name = "Mythisch", Color = Color3.fromRGB(255, 60, 120), Tier = 6 },
	{ Id = "Divine", Name = "Göttlich", Color = Color3.fromRGB(255, 246, 200), Tier = 7 },
	{ Id = "Secret", Name = "Geheim", Color = Color3.fromRGB(40, 255, 226), Tier = 8 },
}
Cards.RarityById = {}
for _, r in ipairs(Cards.Rarities) do
	Cards.RarityById[r.Id] = r
end

--[[
	Reward-Typen: Coins | Gems | XP | RankPoints | Item
	Item-IDs werden in Profile.Items gezählt (an euer Inventar anschließbar,
	siehe server/Services/Economy.lua » GrantItem).
]]
Cards.List = {
	{
		Id = "Astral",
		Name = "Astralkarte",
		Description = "Kosmische Karte aus Sternenstaub. Die Karten kreisen im Sternenring und offenbaren ihr Geheimnis.",
		Price = 150,
		Currency = "Coins",
		Layout = "Circle", -- Karten kreisen im Sternenring
		ArtImageId = "",
		Palette = {
			Back = Color3.fromRGB(46, 26, 110), BackLight = Color3.fromRGB(150, 110, 255),
			Trim = Color3.fromRGB(236, 206, 140), Glow = Color3.fromRGB(190, 150, 255),
			Space = Color3.fromRGB(12, 8, 36),
		},
		Drops = {
			{ Rarity = "Common", Weight = 560, Reward = { Type = "Coins", Min = 60, Max = 140 } },
			{ Rarity = "Common", Weight = 300, Reward = { Type = "XP", Min = 150, Max = 300 } },
			{ Rarity = "Uncommon", Weight = 380, Reward = { Type = "Coins", Min = 140, Max = 220 } },
			{ Rarity = "Rare", Weight = 220, Reward = { Type = "Coins", Min = 220, Max = 400 } },
			{ Rarity = "Rare", Weight = 120, Reward = { Type = "RankPoints", Min = 10, Max = 20 } },
			{ Rarity = "Epic", Weight = 60, Reward = { Type = "Item", ItemId = "Aura_Sternenstaub", Name = "Aura: Sternenstaub" } },
			{ Rarity = "Legendary", Weight = 14, Reward = { Type = "Gems", Min = 20, Max = 35 } },
			{ Rarity = "Mythic", Weight = 3, Reward = { Type = "Item", ItemId = "Fluegel_Mondsichel", Name = "Flügel: Mondsichel" } },
			{ Rarity = "Divine", Weight = 2, Reward = { Type = "Gems", Min = 120, Max = 200 } },
			{ Rarity = "Secret", Weight = 1, Reward = { Type = "Splitter", Min = 1, Max = 1 } },
		},
	},
	{
		Id = "Inferno",
		Name = "Glutkarte",
		Description = "Glühende Karte aus Vulkanfeuer. Die Karten wirbeln durch Funkenregen, bevor sie aufbrennen.",
		Price = 400,
		Currency = "Coins",
		Layout = "Storm", -- Karten taumeln/wirbeln im Glutsturm
		ArtImageId = "",
		Palette = {
			Back = Color3.fromRGB(150, 14, 20), BackLight = Color3.fromRGB(255, 70, 50),
			Trim = Color3.fromRGB(255, 196, 120), Glow = Color3.fromRGB(255, 90, 40),
			Space = Color3.fromRGB(30, 4, 4),
		},
		Drops = {
			{ Rarity = "Common", Weight = 420, Reward = { Type = "Coins", Min = 180, Max = 360 } },
			{ Rarity = "Uncommon", Weight = 350, Reward = { Type = "XP", Min = 300, Max = 500 } },
			{ Rarity = "Rare", Weight = 300, Reward = { Type = "XP", Min = 500, Max = 900 } },
			{ Rarity = "Rare", Weight = 160, Reward = { Type = "RankPoints", Min = 20, Max = 40 } },
			{ Rarity = "Epic", Weight = 90, Reward = { Type = "Item", ItemId = "Trail_Glutspur", Name = "Spur: Glutspur" } },
			{ Rarity = "Epic", Weight = 50, Reward = { Type = "Gems", Min = 15, Max = 30 } },
			{ Rarity = "Legendary", Weight = 18, Reward = { Type = "Item", ItemId = "Faust_Magmakern", Name = "Fäuste: Magmakern" } },
			{ Rarity = "Mythic", Weight = 4, Reward = { Type = "Item", ItemId = "Aura_Hoellenfeuer", Name = "Aura: Höllenfeuer" } },
			{ Rarity = "Divine", Weight = 3, Reward = { Type = "Gems", Min = 150, Max = 250 } },
			{ Rarity = "Secret", Weight = 1, Reward = { Type = "Splitter", Min = 1, Max = 2 } },
		},
	},
	{
		Id = "Relikt",
		Name = "Goldene Reliktkarte",
		Description = "Uraltes Relikt aus purem Gold. Die Karten steigen aus einer Lichtsäule empor.",
		Price = 40,
		Currency = "Gems",
		Layout = "Rise", -- Karten steigen in 3+2-Formation aus Lichtsäule
		ArtImageId = "",
		Palette = {
			Back = Color3.fromRGB(246, 226, 180), BackLight = Color3.fromRGB(255, 246, 220),
			Trim = Color3.fromRGB(226, 168, 52), Glow = Color3.fromRGB(255, 214, 110),
			Space = Color3.fromRGB(34, 22, 8),
		},
		Drops = {
			{ Rarity = "Rare", Weight = 400, Reward = { Type = "Coins", Min = 600, Max = 1000 } },
			{ Rarity = "Rare", Weight = 220, Reward = { Type = "XP", Min = 1200, Max = 2000 } },
			{ Rarity = "Epic", Weight = 200, Reward = { Type = "RankPoints", Min = 40, Max = 80 } },
			{ Rarity = "Epic", Weight = 100, Reward = { Type = "Item", ItemId = "Rahmen_Relikt", Name = "Profilrahmen: Relikt" } },
			{ Rarity = "Legendary", Weight = 60, Reward = { Type = "Item", ItemId = "Reittier_Goldgolem", Name = "Begleiter: Goldgolem" } },
			{ Rarity = "Mythic", Weight = 20, Reward = { Type = "Item", ItemId = "Titel_Sternwaechter", Name = "Titel: Sternwächter" } },
			{ Rarity = "Divine", Weight = 8, Reward = { Type = "Gems", Min = 300, Max = 500 } },
			{ Rarity = "Secret", Weight = 3, Reward = { Type = "Splitter", Min = 1, Max = 3 } },
		},
	},
}

Cards.ById = {}
for _, card in ipairs(Cards.List) do
	Cards.ById[card.Id] = card
	local total = 0
	for _, drop in ipairs(card.Drops) do
		total += drop.Weight
	end
	card.TotalWeight = total
end

function Cards.GetDiscount(amount: number): number
	for _, entry in ipairs(Cards.BulkDiscounts) do
		if amount >= entry.MinAmount then
			return entry.Discount
		end
	end
	return 0
end

-- Gleiche Formel auf Client (Anzeige) und Server (Abbuchung)
function Cards.GetPrice(cardId: string, amount: number): number?
	local card = Cards.ById[cardId]
	if not card then
		return nil
	end
	if typeof(amount) ~= "number" or amount ~= amount or amount % 1 ~= 0 then
		return nil
	end
	if amount < 1 or amount > Cards.MaxPerPurchase then
		return nil
	end
	local discount = Cards.GetDiscount(amount)
	return math.floor(card.Price * amount * (1 - discount) + 0.5)
end

-- Wahrscheinlichkeit pro Seltenheit (für die Drop-Raten-Anzeige)
function Cards.GetRarityChances(cardId: string)
	local card = Cards.ById[cardId]
	local result = {}
	for _, drop in ipairs(card.Drops) do
		result[drop.Rarity] = (result[drop.Rarity] or 0) + drop.Weight / card.TotalWeight
	end
	return result
end

return Cards
