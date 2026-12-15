--[[
	TestWorldBuilder.lua – Gestaltet die mitgelieferte Testwelt zu einer fertigen Map.
	Läuft NUR in OpenWorldUpdate_Testwelt.rbxl (erkennt den Ordner Workspace/Testwelt).
	In eurem eigenen Spiel passiert hier nichts.

	Baut: gestaltete Lobby, Grasland, Uralter Wald, Blütenmoor, Dschungel-Ruinen,
	Steintempel-Gipfel, Glutvulkan, Pyramidenwüste, Südgebirge (mit Schlucht-Lücke),
	Kartenrand, Licht und Atmosphäre. Boss-Arenen und Golem-Wege bleiben frei.
]]

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local World = require(ReplicatedStorage.Shared.Config.World)

local TestWorldBuilder = {}

local rng = Random.new(777)
local root: Folder

local ROCK = { Color3.fromRGB(128, 124, 120), Color3.fromRGB(110, 106, 104), Color3.fromRGB(146, 142, 136) }
local LEAF = { Color3.fromRGB(70, 150, 66), Color3.fromRGB(56, 130, 58), Color3.fromRGB(88, 170, 74) }
local WOOD = Color3.fromRGB(116, 78, 46)

local function folder(name: string): Folder
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = root
	return f
end

local function block(parent: Instance, size: Vector3, cf: CFrame, color: Color3, opts: { [string]: any }?): Part
	local o = opts or {}
	local p = Instance.new("Part")
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = o.Material or Enum.Material.SmoothPlastic
	p.Transparency = o.Transparency or 0
	p.CanCollide = o.CanCollide ~= false
	p.CastShadow = o.CastShadow ~= false
	p.TopSurface = o.Studs and Enum.SurfaceType.Studs or Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if o.Shape then
		p.Shape = o.Shape
	end
	p.Name = o.Name or "Deko"
	p.Parent = parent
	return p
end

local function pick<T>(list: { T }): T
	return list[rng:NextInteger(1, #list)]
end

-- Boss-Arenen (Biomzentren) und die Schlucht frei halten
local function blocked(x: number, z: number, extra: number?): boolean
	local e = extra or 0
	for _, b in ipairs(World.Biomes) do
		if b.Id ~= "Gras" and b.Id ~= "Himmelsinseln" and b.Id ~= "Suedgebirge" then
			if (Vector2.new(x, z) - b.Center).Magnitude < 135 + e then
				return true
			end
		end
	end
	local canyon = World.Canyon.Entrance.Position
	if math.abs(x - canyon.X) < World.Canyon.Width / 2 + 45 + e and z > canyon.Z - 160 and z < canyon.Z + World.Canyon.Length + 60 then
		return true
	end
	return false
end

local function randomIn(biomeId: string, margin: number): Vector3
	local b = World.BiomeById[biomeId]
	local x = b.Center.X + rng:NextNumber(-0.5, 0.5) * (b.Size.X - margin * 2)
	local z = b.Center.Y + rng:NextNumber(-0.5, 0.5) * (b.Size.Y - margin * 2)
	return Vector3.new(x, 0.2, z)
end

----------------------------------------------------------------------------
-- Bausteine
----------------------------------------------------------------------------
local function tree(parent: Instance, base: Vector3, scale: number, leaves: { Color3 }, trunk: Color3?)
	local h = 9 * scale
	block(parent, Vector3.new(2.4 * scale, h, 2.4 * scale), CFrame.new(base + Vector3.new(0, h / 2, 0)), trunk or WOOD)
	local layers = { { 11, 0 }, { 13, 2.4 }, { 9, 4.8 }, { 5, 7 } }
	for i, l in ipairs(layers) do
		block(parent, Vector3.new(l[1], 2.6, l[1]) * scale, CFrame.new(base + Vector3.new(0, h + l[2] * scale, 0)) * CFrame.Angles(0, rng:NextNumber(-0.3, 0.3), 0), leaves[(i - 1) % #leaves + 1], { Studs = true })
	end
end

local function rock(parent: Instance, base: Vector3, size: number, colors: { Color3 })
	for k = 1, 3 do
		local s = size * rng:NextNumber(0.5, 1)
		block(parent, Vector3.new(s, s * 0.8, s), CFrame.new(base + Vector3.new(rng:NextNumber(-1, 1) * size * 0.4, s * 0.35, rng:NextNumber(-1, 1) * size * 0.4)) * CFrame.Angles(rng:NextNumber(-0.3, 0.3), rng:NextNumber(0, 6), rng:NextNumber(-0.3, 0.3)), pick(colors), { Studs = k == 1 })
	end
end

local function flowers(parent: Instance, base: Vector3, colors: { Color3 }, count: number)
	for _ = 1, count do
		local p = base + Vector3.new(rng:NextNumber(-8, 8), 0, rng:NextNumber(-8, 8))
		block(parent, Vector3.new(0.4, 1.4, 0.4), CFrame.new(p + Vector3.new(0, 0.7, 0)), Color3.fromRGB(70, 150, 60), { CanCollide = false, CastShadow = false })
		block(parent, Vector3.new(1.2, 0.6, 1.2), CFrame.new(p + Vector3.new(0, 1.6, 0)) * CFrame.Angles(0, rng:NextNumber(0, 6), 0), pick(colors), { CanCollide = false, CastShadow = false })
	end
end

-- gestufter Voxel-Berg
local function mountain(parent: Instance, center: Vector3, radius: number, height: number, colors: { Color3 }, cap: Color3?)
	local steps = math.max(4, math.floor(height / 14))
	for i = 0, steps - 1 do
		local t = i / steps
		local r = radius * (1 - t * 0.85)
		local h = height / steps
		local color = (cap and t > 0.7) and cap or pick(colors)
		block(parent, Vector3.new(r * 2, h + 2, r * 2), CFrame.new(center + Vector3.new(rng:NextNumber(-3, 3), h * i + h / 2, rng:NextNumber(-3, 3))) * CFrame.Angles(0, rng:NextNumber(0, 1.5), 0), color, { Studs = true, Material = Enum.Material.Slate })
	end
end

----------------------------------------------------------------------------
-- Biome
----------------------------------------------------------------------------
local function buildGrassland()
	local f = folder("Grasland")
	for _ = 1, 26 do
		local a = rng:NextNumber(0, math.pi * 2)
		local r = rng:NextNumber(220, 330)
		tree(f, Vector3.new(math.cos(a) * r, 0.2, math.sin(a) * r), rng:NextNumber(0.9, 1.3), LEAF)
	end
	for _ = 1, 14 do
		local a = rng:NextNumber(0, math.pi * 2)
		local r = rng:NextNumber(60, 300)
		flowers(f, Vector3.new(math.cos(a) * r, 0.2, math.sin(a) * r), { Color3.fromRGB(255, 110, 120), Color3.fromRGB(255, 220, 90), Color3.fromRGB(250, 250, 255) }, 8)
	end
	-- Wege vom Spawn zu den Biomen
	for _, b in ipairs(World.Biomes) do
		if b.Id ~= "Gras" and b.Id ~= "Himmelsinseln" then
			local dir = Vector3.new(b.Center.X, 0, b.Center.Y)
			local len = math.min(dir.Magnitude - 140, 900)
			if len > 60 then
				local unit = dir.Unit
				local mid = unit * (60 + len / 2)
				block(f, Vector3.new(10, 0.3, len), CFrame.lookAt(mid + Vector3.new(0, 0.25, 0), mid + unit + Vector3.new(0, 0.25, 0)), Color3.fromRGB(176, 140, 96), { CanCollide = false, Name = "Weg" })
			end
		end
	end
end

local function buildForest()
	local f = folder("UralterWald")
	local leaves = { Color3.fromRGB(34, 96, 46), Color3.fromRGB(46, 116, 54), Color3.fromRGB(28, 84, 40) }
	for _ = 1, 70 do
		local p = randomIn("Wald", 30)
		if not blocked(p.X, p.Z) then
			tree(f, p, rng:NextNumber(1.4, 2.3), leaves, Color3.fromRGB(86, 58, 36))
		end
	end
	for _ = 1, 20 do
		local p = randomIn("Wald", 30)
		if not blocked(p.X, p.Z) then
			block(f, Vector3.new(1, 2, 1), CFrame.new(p + Vector3.new(0, 1, 0)), Color3.fromRGB(230, 220, 200), { CanCollide = false })
			block(f, Vector3.new(3.4, 1.2, 3.4), CFrame.new(p + Vector3.new(0, 2.4, 0)), Color3.fromRGB(220, 60, 60), { Studs = true, CanCollide = false })
		end
	end
end

local function buildBlossom()
	local f = folder("Bluetenmoor")
	local pink = { Color3.fromRGB(255, 160, 205), Color3.fromRGB(255, 190, 225), Color3.fromRGB(240, 130, 190) }
	for _ = 1, 40 do
		local p = randomIn("Bluetenhain", 30)
		if not blocked(p.X, p.Z) then
			tree(f, p, rng:NextNumber(1, 1.6), pink, Color3.fromRGB(120, 84, 70))
		end
	end
	for _ = 1, 22 do
		local p = randomIn("Bluetenhain", 30)
		if not blocked(p.X, p.Z, -40) then
			flowers(f, p, pink, 10)
		end
	end
	for _ = 1, 5 do
		local p = randomIn("Bluetenhain", 80)
		if not blocked(p.X, p.Z, 20) then
			block(f, Vector3.new(rng:NextNumber(30, 50), 0.4, rng:NextNumber(24, 40)), CFrame.new(p + Vector3.new(0, 0.1, 0)) * CFrame.Angles(0, rng:NextNumber(0, 3), 0), Color3.fromRGB(110, 200, 255), { Material = Enum.Material.Glass, Transparency = 0.3, CanCollide = false, Name = "Teich" })
		end
	end
end

local function buildRuins()
	local f = folder("DschungelRuinen")
	local leaves = { Color3.fromRGB(40, 130, 90), Color3.fromRGB(56, 150, 100) }
	for _ = 1, 35 do
		local p = randomIn("Tempelruinen", 30)
		if not blocked(p.X, p.Z) then
			tree(f, p, rng:NextNumber(1.3, 2), leaves)
		end
	end
	local c = World.BiomeById.Tempelruinen.Center
	for i = 1, 10 do
		local a = i / 10 * math.pi * 2
		local p = Vector3.new(c.X + math.cos(a) * 170, 0.2, c.Y + math.sin(a) * 170)
		local h = rng:NextInteger(3, 7)
		for y = 0, h - 1 do
			if rng:NextNumber() > 0.12 then
				block(f, Vector3.new(5, 4, 5), CFrame.new(p + Vector3.new(0, 2 + y * 4, 0)) * CFrame.Angles(0, rng:NextNumber(-0.1, 0.1), 0), pick(ROCK), { Studs = y == h - 1 })
			end
		end
		if i % 2 == 0 then
			local crystal = block(f, Vector3.new(3, 8, 3), CFrame.new(p + Vector3.new(8, 4, 0)) * CFrame.Angles(0, 0, math.rad(15)), Color3.fromRGB(70, 140, 255), { Material = Enum.Material.Neon })
			local l = Instance.new("PointLight")
			l.Color = crystal.Color
			l.Range = 18
			l.Parent = crystal
		end
	end
	-- Tempelstufen hinter der Arena
	for s = 0, 5 do
		local w = 90 - s * 14
		block(f, Vector3.new(w, 6, w * 0.7), CFrame.new(c.X, 3 + s * 6, c.Y + 230), pick(ROCK), { Studs = true, Material = Enum.Material.Slate })
	end
end

local function buildStoneMountains()
	local f = folder("Steintempel")
	local c = World.BiomeById.Steinberge.Center
	for i = 1, 14 do
		local a = i / 14 * math.pi * 2
		local r = rng:NextNumber(200, 300)
		local p = Vector3.new(c.X + math.cos(a) * r * 1.3, 0, c.Y + math.sin(a) * r * 0.9)
		if not blocked(p.X, p.Z) and p.Z > -1650 then
			mountain(f, p, rng:NextNumber(40, 70), rng:NextNumber(80, 160), ROCK, Color3.fromRGB(245, 245, 250))
		end
	end
	-- Jaguar-Statuen am Arenarand
	for side = -1, 1, 2 do
		local p = Vector3.new(c.X + side * 125, 0.2, c.Y - 40)
		block(f, Vector3.new(10, 6, 10), CFrame.new(p + Vector3.new(0, 3, 0)), Color3.fromRGB(150, 146, 140), { Studs = true })
		block(f, Vector3.new(6, 8, 10), CFrame.new(p + Vector3.new(0, 10, 0)), Color3.fromRGB(200, 160, 80))
		block(f, Vector3.new(5, 5, 5), CFrame.new(p + Vector3.new(0, 16, -3)), Color3.fromRGB(200, 160, 80))
		block(f, Vector3.new(1, 1, 0.4), CFrame.new(p + Vector3.new(-1.3, 16.5, -5.6)), Color3.fromRGB(60, 220, 200), { Material = Enum.Material.Neon })
		block(f, Vector3.new(1, 1, 0.4), CFrame.new(p + Vector3.new(1.3, 16.5, -5.6)), Color3.fromRGB(60, 220, 200), { Material = Enum.Material.Neon })
	end
end

local function buildVolcano()
	local f = folder("Glutvulkan")
	local dark = { Color3.fromRGB(56, 44, 46), Color3.fromRGB(70, 54, 54), Color3.fromRGB(44, 36, 38) }
	local v = Vector3.new(-1380, 0, 40)
	mountain(f, v, 150, 150, dark)
	local lava = block(f, Vector3.new(40, 2, 40), CFrame.new(v + Vector3.new(0, 151, 0)), Color3.fromRGB(255, 110, 30), { Material = Enum.Material.Neon, CanCollide = false, Name = "Krater" })
	local att = Instance.new("Attachment")
	att.Parent = lava
	local smoke = Instance.new("ParticleEmitter")
	smoke.Texture = "rbxasset://textures/particles/smoke_main.dds"
	smoke.Color = ColorSequence.new(Color3.fromRGB(60, 50, 50))
	smoke.Size = NumberSequence.new(14, 40)
	smoke.Transparency = NumberSequence.new(0.3, 1)
	smoke.Lifetime = NumberRange.new(6, 9)
	smoke.Rate = 6
	smoke.Speed = NumberRange.new(10, 18)
	smoke.SpreadAngle = Vector2.new(20, 20)
	smoke.Parent = att
	local fire = Instance.new("ParticleEmitter")
	fire.Texture = "rbxasset://textures/particles/fire_main.dds"
	fire.Color = ColorSequence.new(Color3.fromRGB(255, 200, 80), Color3.fromRGB(255, 70, 20))
	fire.Size = NumberSequence.new(10, 2)
	fire.LightEmission = 1
	fire.Lifetime = NumberRange.new(1, 2)
	fire.Rate = 20
	fire.Speed = NumberRange.new(12, 26)
	fire.Parent = att
	local l = Instance.new("PointLight")
	l.Color = Color3.fromRGB(255, 120, 40)
	l.Range = 60
	l.Brightness = 3
	l.Parent = lava
	-- Lavaflüsse und dunkle Felsen
	for i = 1, 6 do
		local a = i / 6 * math.pi * 2
		local start = v + Vector3.new(math.cos(a) * 150, 0.3, math.sin(a) * 150)
		local finish = start + Vector3.new(math.cos(a), 0, math.sin(a)) * 120
		if not blocked(finish.X, finish.Z, -60) then
			block(f, Vector3.new(6, 0.4, 120), CFrame.lookAt((start + finish) / 2, finish), Color3.fromRGB(255, 100, 30), { Material = Enum.Material.Neon, CanCollide = false })
		end
	end
	for _ = 1, 30 do
		local p = randomIn("Vulkan", 30)
		if not blocked(p.X, p.Z) then
			rock(f, p, rng:NextNumber(5, 12), dark)
		end
	end
end

local function buildDesert()
	local f = folder("Pyramidenwueste")
	local sand = { Color3.fromRGB(236, 206, 140), Color3.fromRGB(226, 194, 128), Color3.fromRGB(244, 218, 156) }
	local c = World.BiomeById.Wueste.Center
	-- Stufenpyramide hinter der Boss-Arena
	local base = Vector3.new(c.X, 0, c.Y + 270)
	for s = 0, 13 do
		local w = 200 - s * 14
		block(f, Vector3.new(w, 8, w), CFrame.new(base + Vector3.new(0, 4 + s * 8, 0)), sand[s % 3 + 1], { Studs = true, Material = Enum.Material.Sandstone })
	end
	local cap = block(f, Vector3.new(14, 10, 14), CFrame.new(base + Vector3.new(0, 117, 0)) * CFrame.Angles(0, math.rad(45), 0), Color3.fromRGB(60, 210, 180), { Material = Enum.Material.Neon })
	local l = Instance.new("PointLight")
	l.Color = cap.Color
	l.Range = 50
	l.Brightness = 2
	l.Parent = cap
	-- Dünen und Kakteen
	for _ = 1, 26 do
		local p = randomIn("Wueste", 40)
		if not blocked(p.X, p.Z) and (Vector2.new(p.X, p.Z) - Vector2.new(base.X, base.Z)).Magnitude > 140 then
			block(f, Vector3.new(rng:NextNumber(30, 60), rng:NextNumber(4, 9), rng:NextNumber(16, 28)), CFrame.new(p + Vector3.new(0, 1, 0)) * CFrame.Angles(0, rng:NextNumber(0, 3), 0), pick(sand), { Material = Enum.Material.Sand })
		end
	end
	for _ = 1, 24 do
		local p = randomIn("Wueste", 30)
		if not blocked(p.X, p.Z) then
			local h = rng:NextNumber(6, 11)
			block(f, Vector3.new(2, h, 2), CFrame.new(p + Vector3.new(0, h / 2, 0)), Color3.fromRGB(70, 150, 70), { Studs = true })
			block(f, Vector3.new(1.6, 4, 1.6), CFrame.new(p + Vector3.new(2, h * 0.6, 0)), Color3.fromRGB(70, 150, 70))
		end
	end
end

local function buildSouthMountains()
	local f = folder("Suedgebirge")
	local b = World.BiomeById.Suedgebirge
	local canyonX = World.Canyon.Entrance.Position.X
	local x = b.Center.X - b.Size.X / 2 + 50
	while x < b.Center.X + b.Size.X / 2 - 40 do
		if math.abs(x - canyonX) > World.Canyon.Width / 2 + 50 then
			mountain(f, Vector3.new(x, 0, b.Center.Y + rng:NextNumber(-60, 60)), rng:NextNumber(60, 85), rng:NextNumber(110, 170), ROCK, Color3.fromRGB(245, 245, 250))
		end
		x += rng:NextNumber(80, 110)
	end
end

local function buildEdges()
	local f = folder("Kartenrand")
	local min, max = World.MapBounds.Min, World.MapBounds.Max
	local size = max - min
	local center = (min + max) / 2
	local walls = {
		{ Vector3.new(center.X, 150, min.Y), Vector3.new(size.X, 300, 4) },
		{ Vector3.new(center.X, 150, max.Y), Vector3.new(size.X, 300, 4) },
		{ Vector3.new(min.X, 150, center.Y), Vector3.new(4, 300, size.Y) },
		{ Vector3.new(max.X, 150, center.Y), Vector3.new(4, 300, size.Y) },
	}
	for _, w in ipairs(walls) do
		block(f, w[2], CFrame.new(w[1]), Color3.new(1, 1, 1), { Transparency = 1, Name = "Grenze" })
	end
	-- sichtbarer Felsrand
	for i = 0, 40 do
		local t = i / 40
		for _, p in ipairs({
			Vector3.new(min.X + size.X * t, 0, min.Y + 20), Vector3.new(min.X + size.X * t, 0, max.Y - 20),
			Vector3.new(min.X + 20, 0, min.Y + size.Y * t), Vector3.new(max.X - 20, 0, min.Y + size.Y * t),
		}) do
			if (p - Vector3.new(0, 0, -1700)).Magnitude > 120 then
				block(f, Vector3.new(rng:NextNumber(50, 90), rng:NextNumber(20, 50), rng:NextNumber(30, 50)), CFrame.new(p + Vector3.new(0, 8, 0)) * CFrame.Angles(0, rng:NextNumber(0, 3), 0), pick(ROCK), { Studs = true, Material = Enum.Material.Slate })
			end
		end
	end
end

local function buildLobby()
	local spawn = workspace:FindFirstChild(World.Lobby.SpawnName, true)
	if not (spawn and spawn:IsA("BasePart")) then
		return
	end
	local f = folder("Lobby")
	local c = Vector3.new(spawn.Position.X, 0, spawn.Position.Z - 80)
	local half = 108
	-- Mauern mit Zinnen
	for side = -1, 1, 2 do
		block(f, Vector3.new(half * 2, 8, 4), CFrame.new(c + Vector3.new(0, 4, side * half)), Color3.fromRGB(110, 104, 136), { Studs = true })
		block(f, Vector3.new(4, 8, half * 2), CFrame.new(c + Vector3.new(side * half, 4, 0)), Color3.fromRGB(110, 104, 136), { Studs = true })
		for k = -4, 4 do
			block(f, Vector3.new(6, 4, 5), CFrame.new(c + Vector3.new(k * 24, 10, side * half)), Color3.fromRGB(88, 84, 110), { Studs = true })
			block(f, Vector3.new(5, 4, 6), CFrame.new(c + Vector3.new(side * half, 10, k * 24)), Color3.fromRGB(88, 84, 110), { Studs = true })
		end
	end
	-- Laternen
	for _, off in ipairs({ Vector3.new(-30, 0, 70), Vector3.new(30, 0, 70), Vector3.new(-80, 0, 0), Vector3.new(80, 0, 0) }) do
		local p = c + off
		block(f, Vector3.new(1.4, 12, 1.4), CFrame.new(p + Vector3.new(0, 6, 0)), Color3.fromRGB(50, 50, 60))
		local lamp = block(f, Vector3.new(3, 3, 3), CFrame.new(p + Vector3.new(0, 13, 0)), Color3.fromRGB(255, 220, 150), { Material = Enum.Material.Neon })
		local l = Instance.new("PointLight")
		l.Color = lamp.Color
		l.Range = 28
		l.Parent = lamp
	end
	for _, off in ipairs({ Vector3.new(-85, 0, 85), Vector3.new(85, 0, 85), Vector3.new(-85, 0, -85), Vector3.new(85, 0, -85) }) do
		tree(f, c + off + Vector3.new(0, 0, 0), 1.2, LEAF)
	end
	-- Unsichtbare Decke/Ränder gegen Herunterfallen
	block(f, Vector3.new(half * 2, 2, half * 2), CFrame.new(c + Vector3.new(0, 80, 0)), Color3.new(1, 1, 1), { Transparency = 1, Name = "Decke" })
end

local function setupLighting()
	Lighting.ClockTime = 14.5
	Lighting.Brightness = 2.4
	Lighting.OutdoorAmbient = Color3.fromRGB(140, 140, 150)
	Lighting.GlobalShadows = true
	if not Lighting:FindFirstChildOfClass("Atmosphere") then
		local a = Instance.new("Atmosphere")
		a.Density = 0.28
		a.Haze = 1.2
		a.Color = Color3.fromRGB(200, 220, 255)
		a.Decay = Color3.fromRGB(110, 140, 190)
		a.Parent = Lighting
	end
	if not Lighting:FindFirstChildOfClass("BloomEffect") then
		local bl = Instance.new("BloomEffect")
		bl.Intensity = 0.5
		bl.Size = 24
		bl.Threshold = 1.6
		bl.Parent = Lighting
	end
	if not Lighting:FindFirstChildOfClass("ColorCorrectionEffect") then
		local cc = Instance.new("ColorCorrectionEffect")
		cc.Saturation = 0.12
		cc.Contrast = 0.05
		cc.Parent = Lighting
	end
end

function TestWorldBuilder.IsTestWorld(): boolean
	return workspace:FindFirstChild("Testwelt") ~= nil
end

function TestWorldBuilder.Init()
	if not TestWorldBuilder.IsTestWorld() then
		return
	end
	root = Instance.new("Folder")
	root.Name = "TestweltDeko"
	root.Parent = workspace:FindFirstChild("Testwelt")
	for _, step in ipairs({ setupLighting, buildLobby, buildGrassland, buildForest, buildBlossom, buildRuins, buildStoneMountains, buildVolcano, buildDesert, buildSouthMountains, buildEdges }) do
		local ok, err = pcall(step)
		if not ok then
			warn("[TestWorldBuilder]", err)
		end
	end
end

return TestWorldBuilder
