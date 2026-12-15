--[[
	Golems.lua – Drei friedliche Golems in der Spawn-/Gras-Map (KEINE Bosse)

	Jeder Golem: eigene Geh-Animation (Gangart), täglicher Loot (UTC-Reset 00:00),
	Interaktion per ProximityPrompt. Der mittlere Golem ist reitbar, der große hat
	zusätzliche Interaktionen (Runensegen, Schulterplatz, Weisheit).
]]

local Golems = {}

Golems.List = {
	{
		Id = "Moosschildkroete",
		Name = "Mooskröte",
		Title = "Kleiner Golem",
		Rig = "Moosschildkroete",
		Style = "Turtle",
		WalkSpeed = 5,
		WanderRadius = 260, -- innerhalb der Spawn-Map
		IdleTime = { 4, 9 },
		Loot = {
			{ Type = "Coins", Min = 120, Max = 220 },
			{ Type = "XP", Min = 200, Max = 320 },
		},
		BonusLoot = { Chance = 0.15, Reward = { Type = "Gems", Min = 2, Max = 4 } },
		Color = Color3.fromRGB(120, 200, 255),
	},
	{
		Id = "Moosgolem",
		Name = "Moosbrocken",
		Title = "Mittlerer Golem",
		Rig = "Moosgolem",
		Style = "Gorilla",
		WalkSpeed = 9,
		RideSpeed = 22,
		RideTurnSpeed = 120, -- Grad/Sekunde
		WanderRadius = 280,
		IdleTime = { 5, 11 },
		Rideable = true,
		Loot = {
			{ Type = "Coins", Min = 260, Max = 420 },
			{ Type = "XP", Min = 400, Max = 650 },
		},
		BonusLoot = { Chance = 0.25, Reward = { Type = "Gems", Min = 3, Max = 6 } },
		Color = Color3.fromRGB(255, 150, 70),
	},
	{
		Id = "Runenkoloss",
		Name = "Runenkoloss",
		Title = "Größter Golem",
		Rig = "Runenkoloss",
		Style = "Giant",
		WalkSpeed = 7,
		WanderRadius = 300, -- läuft über die gesamte Spawn-Map
		IdleTime = { 8, 16 },
		Loot = {
			{ Type = "Coins", Min = 500, Max = 800 },
			{ Type = "XP", Min = 900, Max = 1300 },
			{ Type = "RankPoints", Min = 5, Max = 10 },
		},
		BonusLoot = { Chance = 0.35, Reward = { Type = "Gems", Min = 5, Max = 10 } },
		Blessing = { DurationMinutes = 20, XPMultiplier = 1.25, SpeedBonus = 4 },
		Wisdom = {
			"Die Bosse der Biome erscheinen immer an ihrem festen Platz – schau auf die Karte!",
			"Unter 50 % Leben werden Bosse wütend und nutzen ihre stärkste Attacke.",
			"Hinter der Schlucht im Südgebirge schweben die Himmelsinseln mit Schatztruhen.",
			"Glutkarten wirbeln im Funkensturm – je heller das Leuchten, desto seltener die Belohnung.",
			"Der Moosbrocken lässt dich auf seinem Rücken reiten. Er ist schneller als er aussieht!",
		},
		Color = Color3.fromRGB(255, 214, 90),
	},
}

Golems.ById = {}
for _, g in ipairs(Golems.List) do
	Golems.ById[g.Id] = g
end

-- Tagesschlüssel (UTC), identisch auf Client und Server
function Golems.DayKey(unixTime: number?): string
	return os.date("!%Y-%m-%d", unixTime or os.time())
end

function Golems.SecondsUntilReset(unixTime: number?): number
	local now = unixTime or os.time()
	local t = os.date("!*t", now)
	local passed = t.hour * 3600 + t.min * 60 + t.sec
	return 86400 - passed
end

return Golems
