--[[
	Ranks.lua – Rangsystem (inkl. neuem Rang „Special“)

	Jeder Rang besteht aus Einzelteilen (Layers), die das 3D-Rang-Icon
	(UI/RankIcon.lua) baut und die Aufstiegs-Animation einzeln animiert:
	  Base   – Grundmünze / Plakette
	  Rim    – Metallrand
	  Gem    – zentraler Edelstein
	  Spikes – Kristall-/Metallzacken oben
	  Ears   – seitliche „Ohren“ (Platin)
	  Wings  – Flügel (Rubin, Diamant)
	  Crown  – Krone (Diamant)
	  Star   – vierzackiger Kristallstern (Special)
	  Shards – schwebende Kristallsplitter (Special)
]]

local Ranks = {}

Ranks.Tiers = {
	{
		Id = "Bronze", Name = "Bronze", MinPoints = 0,
		Primary = Color3.fromRGB(150, 98, 64), Secondary = Color3.fromRGB(102, 64, 40),
		Accent = Color3.fromRGB(255, 214, 170), Glow = Color3.fromRGB(214, 150, 98),
		Layers = { Base = true, Rim = true, Gem = "Small" },
	},
	{
		Id = "Kupfer", Name = "Kupfer", MinPoints = 250,
		Primary = Color3.fromRGB(203, 120, 88), Secondary = Color3.fromRGB(142, 74, 52),
		Accent = Color3.fromRGB(255, 220, 200), Glow = Color3.fromRGB(255, 150, 110),
		Layers = { Base = true, Rim = true, Gem = "Small" },
	},
	{
		Id = "Silber", Name = "Silber", MinPoints = 600,
		Primary = Color3.fromRGB(196, 202, 214), Secondary = Color3.fromRGB(128, 134, 150),
		Accent = Color3.fromRGB(255, 255, 255), Glow = Color3.fromRGB(220, 230, 255),
		Layers = { Base = true, Rim = true, Gem = "Small" },
	},
	{
		Id = "Gold", Name = "Gold", MinPoints = 1100,
		Primary = Color3.fromRGB(246, 190, 52), Secondary = Color3.fromRGB(184, 120, 24),
		Accent = Color3.fromRGB(255, 244, 196), Glow = Color3.fromRGB(255, 210, 90),
		Layers = { Base = true, Rim = true, Gem = "Small" },
	},
	{
		Id = "Platin", Name = "Platin", MinPoints = 1800,
		Primary = Color3.fromRGB(208, 206, 232), Secondary = Color3.fromRGB(140, 136, 176),
		Accent = Color3.fromRGB(255, 255, 255), Glow = Color3.fromRGB(226, 220, 255),
		Layers = { Base = true, Rim = true, Gem = "Small", Ears = true },
	},
	{
		Id = "Amethyst", Name = "Amethyst", MinPoints = 2700,
		Primary = Color3.fromRGB(156, 92, 255), Secondary = Color3.fromRGB(236, 176, 196),
		Accent = Color3.fromRGB(240, 220, 255), Glow = Color3.fromRGB(190, 120, 255),
		Layers = { Gem = "Large", Rim = "Diamond", Spikes = 2 },
	},
	{
		Id = "Saphir", Name = "Saphir", MinPoints = 3800,
		Primary = Color3.fromRGB(52, 116, 255), Secondary = Color3.fromRGB(200, 208, 224),
		Accent = Color3.fromRGB(200, 230, 255), Glow = Color3.fromRGB(80, 160, 255),
		Layers = { Gem = "Large", Rim = "Diamond", Spikes = 0, Studs = true },
	},
	{
		Id = "Smaragd", Name = "Smaragd", MinPoints = 5100,
		Primary = Color3.fromRGB(40, 196, 120), Secondary = Color3.fromRGB(226, 184, 84),
		Accent = Color3.fromRGB(200, 255, 220), Glow = Color3.fromRGB(80, 255, 160),
		Layers = { Gem = "Large", Rim = "Diamond", Spikes = 3, Studs = true },
	},
	{
		Id = "Rubin", Name = "Rubin", MinPoints = 6600,
		Primary = Color3.fromRGB(236, 36, 84), Secondary = Color3.fromRGB(246, 190, 52),
		Accent = Color3.fromRGB(255, 200, 220), Glow = Color3.fromRGB(255, 70, 120),
		Layers = { Gem = "Hex", Rim = "Hex", Wings = "Gold" },
	},
	{
		Id = "Diamant", Name = "Diamant", MinPoints = 8400,
		Primary = Color3.fromRGB(214, 236, 255), Secondary = Color3.fromRGB(246, 190, 52),
		Accent = Color3.fromRGB(255, 120, 200), Glow = Color3.fromRGB(190, 230, 255),
		Layers = { Gem = "Hex", Rim = "Hex", Wings = "Silver", Crown = true },
	},
	{
		-- NEU: lila-goldener Kristallstern
		Id = "Special", Name = "Special", MinPoints = 10500,
		Primary = Color3.fromRGB(132, 84, 255), Secondary = Color3.fromRGB(236, 200, 120),
		Accent = Color3.fromRGB(236, 224, 255), Glow = Color3.fromRGB(170, 120, 255),
		Layers = { Star = true, Shards = true, Filigree = true },
		IsSpecial = true,
	},
}

-- Rangpunkte-Quellen (vom Server vergeben)
Ranks.PointSources = {
	PvPWin = 35,
	PvPLoss = -15,
	OpenWorldPvPKill = 10,
	BossKill = 60, -- * Boss.RankMultiplier
}

-- Wenn true, kann „Special“ NICHT erspielt, sondern nur per Admin vergeben werden.
Ranks.SpecialAdminOnly = false

Ranks.ById = {}
for index, tier in ipairs(Ranks.Tiers) do
	tier.Index = index
	Ranks.ById[tier.Id] = tier
end

function Ranks.GetTierForPoints(points: number)
	local result = Ranks.Tiers[1]
	for _, tier in ipairs(Ranks.Tiers) do
		if points >= tier.MinPoints then
			if tier.IsSpecial and Ranks.SpecialAdminOnly then
				continue
			end
			result = tier
		end
	end
	return result
end

function Ranks.GetNextTier(tier)
	return Ranks.Tiers[tier.Index + 1]
end

-- 0..1 Fortschritt bis zum nächsten Rang
function Ranks.GetProgress(points: number)
	local tier = Ranks.GetTierForPoints(points)
	local nextTier = Ranks.GetNextTier(tier)
	if not nextTier then
		return 1, tier, nil
	end
	local span = nextTier.MinPoints - tier.MinPoints
	return math.clamp((points - tier.MinPoints) / span, 0, 1), tier, nextTier
end

return Ranks
