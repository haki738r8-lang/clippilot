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
World.MapBounds = {
	Min = Vector2.new(-1700, -1700),
	Max = Vector2.new(1700, 2300),
}

-- Spawn-/Gras-Map: hier (und NUR hier) laufen die drei Golems
World.SpawnMap = {
	Center = Vector3.new(0, 0, 0),
	Size = Vector2.new(620, 620),
}

World.Biomes = {
	{ Id = "Gras", Name = "Grasland (Spawn)", Center = Vector2.new(0, 0), Size = Vector2.new(700, 700),
		Color = Color3.fromRGB(104, 196, 86), Detail = { Color3.fromRGB(80, 170, 70), Color3.fromRGB(140, 220, 110), Color3.fromRGB(240, 110, 120) } },
	{ Id = "Wald", Name = "Uralter Wald", Center = Vector2.new(-950, -800), Size = Vector2.new(900, 820),
		Color = Color3.fromRGB(46, 120, 60), Detail = { Color3.fromRGB(30, 92, 46), Color3.fromRGB(70, 150, 70), Color3.fromRGB(96, 70, 44) } },
	{ Id = "Bluetenhain", Name = "Blütenmoor", Center = Vector2.new(900, -820), Size = Vector2.new(860, 780),
		Color = Color3.fromRGB(120, 186, 96), Detail = { Color3.fromRGB(255, 150, 200), Color3.fromRGB(90, 160, 80), Color3.fromRGB(255, 200, 230) } },
	{ Id = "Tempelruinen", Name = "Dschungel-Ruinen", Center = Vector2.new(1150, 200), Size = Vector2.new(720, 760),
		Color = Color3.fromRGB(64, 140, 110), Detail = { Color3.fromRGB(140, 146, 150), Color3.fromRGB(60, 120, 255), Color3.fromRGB(40, 110, 80) } },
	{ Id = "Steinberge", Name = "Steintempel-Gipfel", Center = Vector2.new(0, -1250), Size = Vector2.new(900, 640),
		Color = Color3.fromRGB(150, 150, 156), Detail = { Color3.fromRGB(120, 120, 128), Color3.fromRGB(220, 170, 80), Color3.fromRGB(60, 180, 170) } },
	{ Id = "Vulkan", Name = "Glutvulkan", Center = Vector2.new(-1150, 250), Size = Vector2.new(780, 820),
		Color = Color3.fromRGB(70, 50, 52), Detail = { Color3.fromRGB(255, 110, 30), Color3.fromRGB(40, 32, 34), Color3.fromRGB(255, 190, 60) } },
	{ Id = "Wueste", Name = "Pyramidenwüste", Center = Vector2.new(850, 1000), Size = Vector2.new(900, 800),
		Color = Color3.fromRGB(226, 196, 130), Detail = { Color3.fromRGB(240, 214, 150), Color3.fromRGB(200, 166, 100), Color3.fromRGB(60, 200, 170) } },
	{ Id = "Suedgebirge", Name = "Südgebirge & Schlucht", Center = Vector2.new(-350, 1150), Size = Vector2.new(1100, 380),
		Color = Color3.fromRGB(120, 116, 112), Detail = { Color3.fromRGB(96, 92, 90), Color3.fromRGB(150, 146, 140), Color3.fromRGB(230, 230, 235) } },
	{ Id = "Himmelsinseln", Name = "Himmelsinseln", Center = Vector2.new(-350, 1850), Size = Vector2.new(1000, 760),
		Color = Color3.fromRGB(150, 200, 255), Detail = { Color3.fromRGB(255, 255, 255), Color3.fromRGB(110, 190, 90), Color3.fromRGB(200, 230, 255) } },
}
World.BiomeById = {}
for _, b in ipairs(World.Biomes) do
	World.BiomeById[b.Id] = b
end

-- Schlucht durch das Südgebirge zu den Himmelsinseln
World.Canyon = {
	Enabled = true,
	Entrance = CFrame.new(-350, 0, 980) * CFrame.Angles(0, math.rad(180), 0), -- Blick nach Süden (+Z)
	Length = 420,
	Width = 70,
	WallHeight = 140,
	CarveTerrain = true, -- Terrain-Berge werden entlang der Schlucht ausgeschnitten
	CliffDrop = 120, -- Höhe der Klippe am Schluchtende (Weg führt in Serpentinen hinunter)
}

World.SkyIslands = {
	Enabled = true,
	BaseHeight = -40, -- relativ zum Klippenfuß
	ChestCooldownHours = 6,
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
