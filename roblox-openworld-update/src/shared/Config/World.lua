--[[
	World.lua – Weltlayout, Biome, Karte, Lobby-Teleporter, Bereinigung

	Alle Positionen sind Standardwerte. Ihr könnt sie in Studio überschreiben,
	ohne Code anzufassen, indem ihr unsichtbare, verankerte Parts anlegt:
	  Workspace/WorldAnchors/BiomeAnchor_<BiomeId>   -> Zentrum eines Bioms
	  Workspace/WorldAnchors/BossSpawn_<BossId>      -> fester Boss-Platz
	  Workspace/WorldAnchors/SpawnMapBounds          -> Fläche der Spawn-/Gras-Map (Golems)
	  Workspace/WorldAnchors/MapBounds               -> gesamte Open World (Karte)
	  Workspace/WorldAnchors/CanyonAnchor            -> Schlucht-Eingang (Blickrichtung = LookVector)
	  Workspace/WorldAnchors/PortalSpot_<PortalId>   -> Lobby-Teleporter-Position
	  Workspace/WorldAnchors/Destination_<Name>      -> Teleport-Zielpunkte
]]

local World = {}

World.AnchorFolderName = "WorldAnchors"

-- Gesamte Open World (X/Z in Studs) – Grundlage für die Karte
-- Angepasst an die Offene Welt von RunenRift (ServerStorage.OffeneWelt / WeltDaten)
World.MapBounds = {
	Min = Vector2.new(-1960, -16980),
	Max = Vector2.new(1960, -11240),
}

-- Spawn-/Gras-Map: hier (und NUR hier) laufen die drei Golems (Runental, Wiese am Startpunkt)
World.SpawnMap = {
	Center = Vector3.new(-60, 0, -12900),
	Size = Vector2.new(520, 440),
}

-- Biome = die 6 Biome eurer Offenen Welt (Ids bleiben, damit Bosse/Karte passen)
World.Biomes = {
	{ Id = "Gras", Name = "Runental (Spawn)", Center = Vector2.new(0, -13000), Size = Vector2.new(940, 940),
		Color = Color3.fromRGB(122, 172, 70), Detail = { Color3.fromRGB(96, 150, 60), Color3.fromRGB(150, 200, 96), Color3.fromRGB(255, 210, 122) } },
	{ Id = "Bluetenhain", Name = "Moostal", Center = Vector2.new(20, -14420), Size = Vector2.new(1200, 1040),
		Color = Color3.fromRGB(79, 154, 58), Detail = { Color3.fromRGB(255, 150, 200), Color3.fromRGB(60, 130, 50), Color3.fromRGB(240, 255, 240) } },
	{ Id = "Wald", Name = "Leuchtwald", Center = Vector2.new(-1420, -13000), Size = Vector2.new(1040, 1200),
		Color = Color3.fromRGB(80, 66, 160), Detail = { Color3.fromRGB(122, 90, 255), Color3.fromRGB(122, 240, 255), Color3.fromRGB(46, 40, 90) } },
	{ Id = "Tempelruinen", Name = "Dschungel-Ruinen", Center = Vector2.new(1420, -13000), Size = Vector2.new(1040, 1200),
		Color = Color3.fromRGB(47, 154, 58), Detail = { Color3.fromRGB(140, 146, 150), Color3.fromRGB(106, 255, 74), Color3.fromRGB(40, 110, 80) } },
	{ Id = "Wueste", Name = "Korallenküste", Center = Vector2.new(60, -11700), Size = Vector2.new(1280, 840),
		Color = Color3.fromRGB(226, 206, 160), Detail = { Color3.fromRGB(216, 168, 232), Color3.fromRGB(240, 226, 190), Color3.fromRGB(80, 190, 200) } },
	{ Id = "Steinberge", Name = "Frostgipfel (West)", Center = Vector2.new(-750, -15700), Size = Vector2.new(1500, 1040),
		Color = Color3.fromRGB(207, 230, 255), Detail = { Color3.fromRGB(255, 255, 255), Color3.fromRGB(170, 200, 230), Color3.fromRGB(120, 140, 160) } },
	{ Id = "Vulkan", Name = "Frostgipfel (Ost) · Glutkrater", Center = Vector2.new(750, -15700), Size = Vector2.new(1500, 1040),
		Color = Color3.fromRGB(190, 210, 235), Detail = { Color3.fromRGB(255, 110, 30), Color3.fromRGB(255, 255, 255), Color3.fromRGB(120, 140, 160) } },
	{ Id = "Suedgebirge", Name = "Frostschlucht", Center = Vector2.new(-120, -16190), Size = Vector2.new(260, 420),
		Color = Color3.fromRGB(150, 156, 166), Detail = { Color3.fromRGB(120, 120, 128), Color3.fromRGB(230, 230, 235), Color3.fromRGB(176, 170, 160) } },
	{ Id = "Himmelsinseln", Name = "Himmelsinseln", Center = Vector2.new(-120, -16680), Size = Vector2.new(700, 560),
		Color = Color3.fromRGB(150, 200, 255), Detail = { Color3.fromRGB(255, 255, 255), Color3.fromRGB(110, 190, 90), Color3.fromRGB(200, 230, 255) } },
}
World.BiomeById = {}
for _, b in ipairs(World.Biomes) do
	World.BiomeById[b.Id] = b
end

-- Schlucht vom Frostgipfel nach Norden, Klippe hinunter zu den Himmelsinseln
World.Canyon = {
	Enabled = true,
	Entrance = CFrame.new(-120, 0, -15980), -- Blick nach Norden (-Z), zwischen den Schneeklippen
	Length = 420,
	Width = 70,
	WallHeight = 140,
	CarveTerrain = true, -- Terrain-Berge werden entlang der Schlucht ausgeschnitten
	CliffDrop = 120, -- Höhe der Klippe am Schluchtende (Weg führt in Serpentinen hinunter)
}

World.SkyIslands = {
	Enabled = true,
	BaseHeight = -40, -- relativ zum Klippenfuß
	ChestCooldownHours = 0.5, -- Himmelstruhen alle 30 Minuten wieder voll
}

-- Lobby-Teleporter: einheitlicher Stil (Steinportal), unterschiedliche Farben
World.Portals = {
	{ Id = "PvP", Label = "PvP-ARENA", Color = Color3.fromRGB(255, 64, 72), Accent = Color3.fromRGB(255, 180, 160),
		Destination = { Type = "Anchor", Name = "Destination_PvP" } },
	{ Id = "OpenWorldPvP", Label = "OPEN WORLD PVP", Color = Color3.fromRGB(255, 140, 30), Accent = Color3.fromRGB(255, 220, 140),
		Destination = { Type = "Anchor", Name = "Destination_OpenWorldPvP" } },
	{ Id = "OpenWorld", Label = "OPEN WORLD", Color = Color3.fromRGB(70, 220, 110), Accent = Color3.fromRGB(200, 255, 200),
		Destination = { Type = "Position", Position = Vector3.new(0, 8, 0) } },
	{ Id = "Himmelsinseln", Label = "HIMMELSINSELN", Color = Color3.fromRGB(80, 170, 255), Accent = Color3.fromRGB(210, 240, 255),
		Destination = { Type = "Anchor", Name = "Destination_Canyon" } },
	{ Id = "Ranked", Label = "RANKED", Color = Color3.fromRGB(170, 110, 255), Accent = Color3.fromRGB(236, 210, 140),
		Destination = { Type = "Anchor", Name = "Destination_Ranked" } },
	-- Andere Places: { Type = "Place", PlaceId = 123456789 }
}

-- Lobby-Standard: Portale im Halbkreis vor dem Lobby-Spawn
World.Lobby = {
	SpawnName = "LobbySpawn", -- SpawnLocation-Name; sonst wird die erste SpawnLocation genutzt
	PortalArcRadius = 46,
	PortalArcDegrees = 150,
}

-- Bereinigung (Fix: Lichtreihen, „Fang“-Kugel, kaputte Boss-Titel)
World.Cleanup = {
	RemoveNames = { "LightRow", "LightRows", "Lichtreihe", "Lichtreihen", "LightBeam", "LichtSaeule", "LightPillar", "GodRay", "Lichtstrahl" },
	RemoveTag = "RemoveOnLoad",
	KeepTag = "KeepOnCleanup",
	-- Heuristik für Lichtsäulen ohne sprechenden Namen: hoch, schmal, neon, gelblich, ohne Kollision
	HeuristicLightPillars = { Enabled = true, MinHeight = 28, MaxFootprint = 10, Delete = true },
	-- ProximityPrompts mit diesen Texten (+ deren Kugel/Modell) werden entfernt
	PromptTextPatterns = { "^fang", "fangen" },
	-- Texte, die nach Bereinigung ungültiger Glyphen ersetzt werden
	TitleFixes = { ["BOSS%-QUEST"] = "BOSS-QUEST" },
}

return World
