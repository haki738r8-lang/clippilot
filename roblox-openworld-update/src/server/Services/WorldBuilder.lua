--[[
	WorldBuilder.lua – Generiert (deterministisch, Studs-Stil) beim Serverstart:
	  1. Schlucht durch das Südgebirge mit Klippen-Aussichtspunkt
	  2. Serpentinenweg die Klippe hinunter + Hängebrücke
	  3. Fünf fliegende Inseln (Landeplatz, Arena, Schatz, Kristall, Turm)
	     mit Wasserfällen, Ruinen, Bäumen, Brücken, Truhen (Belohnungen)
	     und vorbereitetem Boss-Platz (WorldAnchors/BossSpawn_SkyArena)
	  4. Biom-Boss-Arenen (Runenring in Bossfarbe am festen Platz)
	  5. Einheitliche Lobby-Teleporter (Steinportal) in Modus-Farben
	Alles landet in Workspace/OpenWorldGenerated.
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local World = require(ReplicatedStorage.Shared.Config.World)
local Bosses = require(ReplicatedStorage.Shared.Config.Bosses)
local Anchors = require(script.Parent.Parent.Util.Anchors)
local PlayerData = require(script.Parent.PlayerData)
local Economy = require(script.Parent.Economy)
local RateLimiter = require(script.Parent.Parent.Util.RateLimiter)
local TeleporterService = require(script.Parent.TeleporterService)

local WorldBuilder = {}

local root: Folder
local rng = Random.new(4242)
local chestLimiter = RateLimiter.new(3, 1)

local COLORS = {
	Grass = { Color3.fromRGB(104, 190, 76), Color3.fromRGB(120, 204, 86), Color3.fromRGB(90, 176, 70) },
	Dirt = { Color3.fromRGB(140, 104, 70), Color3.fromRGB(124, 90, 60), Color3.fromRGB(156, 118, 80) },
	Rock = { Color3.fromRGB(128, 124, 120), Color3.fromRGB(110, 106, 104), Color3.fromRGB(146, 142, 136), Color3.fromRGB(96, 92, 92) },
	Wood = Color3.fromRGB(150, 104, 62),
	WoodDark = Color3.fromRGB(110, 74, 44),
	Rope = Color3.fromRGB(200, 170, 120),
	Gold = Color3.fromRGB(240, 190, 60),
	Water = Color3.fromRGB(110, 200, 255),
}

local function pick(list)
	return list[rng:NextInteger(1, #list)]
end

local function folder(name: string, parent: Instance?)
	local f = Instance.new("Folder")
	f.Name = name
	if not parent and not root then
		root = (workspace:FindFirstChild("OpenWorldGenerated") or Instance.new("Folder")) :: Folder
		root.Name = "OpenWorldGenerated"
		root.Parent = workspace
	end
	f.Parent = parent or root
	return f
end

local function block(parent: Instance, size: Vector3, cf: CFrame, color: Color3, opts: { [string]: any }?)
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
	if o.CanQuery == false then
		p.CanQuery = false
	end
	p.Name = o.Name or "Block"
	p.Parent = parent
	return p
end

local function light(part: BasePart, color: Color3, range: number, brightness: number)
	local l = Instance.new("PointLight")
	l.Color = color
	l.Range = range
	l.Brightness = brightness
	l.Shadows = false
	l.Parent = part
	return l
end

----------------------------------------------------------------------------
-- Deko-Bausteine
----------------------------------------------------------------------------
local function voxelTree(parent: Instance, base: Vector3, scale: number)
	local trunkH = 9 * scale
	block(parent, Vector3.new(2.4, trunkH, 2.4) * Vector3.new(scale, 1, scale), CFrame.new(base + Vector3.new(0, trunkH / 2, 0)), COLORS.WoodDark)
	local layers = { { 11, 0 }, { 13, 2.4 }, { 9, 4.8 }, { 5, 7 } }
	for i, l in ipairs(layers) do
		block(parent, Vector3.new(l[1], 2.6, l[1]) * scale, CFrame.new(base + Vector3.new(0, trunkH + l[2] * scale, 0)) * CFrame.Angles(0, rng:NextNumber(-0.2, 0.2), 0),
			COLORS.Grass[(i % 3) + 1]:Lerp(Color3.fromRGB(40, 110, 50), 0.35), { Studs = true })
	end
end

local function ruinArch(parent: Instance, cf: CFrame, width: number, height: number)
	for side = -1, 1, 2 do
		for y = 0, math.floor(height / 2.5) - 1 do
			if rng:NextNumber() > 0.12 then
				block(parent, Vector3.new(2.6, 2.5, 2.6), cf * CFrame.new(side * width / 2, 1.25 + y * 2.5, 0) * CFrame.Angles(0, rng:NextNumber(-0.08, 0.08), 0), pick(COLORS.Rock))
			end
		end
	end
	for x = -math.floor(width / 2.6), math.floor(width / 2.6) do
		if rng:NextNumber() > 0.25 then
			block(parent, Vector3.new(2.6, 2.2, 2.8), cf * CFrame.new(x * 1.3 * 2, height + 0.6, 0), pick(COLORS.Rock), { Studs = true })
		end
	end
	block(parent, Vector3.new(3, 1.2, 3), cf * CFrame.new(width / 2 - 1, height + 2, 0), COLORS.Grass[1], { Studs = true })
end

local function waterfall(parent: Instance, top: Vector3, outward: Vector3, height: number)
	local channel = block(parent, Vector3.new(3, 0.6, 8), CFrame.lookAt(top - outward * 4 + Vector3.new(0, 0.2, 0), top + outward * 4 + Vector3.new(0, 0.2, 0)),
		COLORS.Water, { Material = Enum.Material.Glass, Transparency = 0.25, CanCollide = false })
	local fall = block(parent, Vector3.new(3.2, height, 1.6), CFrame.lookAt(top + outward * 1 - Vector3.new(0, height / 2, 0), top + outward * 2 - Vector3.new(0, height / 2, 0)),
		COLORS.Water, { Material = Enum.Material.Neon, Transparency = 0.45, CanCollide = false, CastShadow = false })
	local att = Instance.new("Attachment")
	att.Position = Vector3.new(0, -height / 2, 0)
	att.Parent = fall
	local mist = Instance.new("ParticleEmitter")
	mist.Texture = "rbxasset://textures/particles/smoke_main.dds"
	mist.Color = ColorSequence.new(Color3.new(1, 1, 1))
	mist.Transparency = NumberSequence.new(0.55, 1)
	mist.Size = NumberSequence.new(3, 9)
	mist.Rate = 8
	mist.Lifetime = NumberRange.new(2, 3)
	mist.Speed = NumberRange.new(2, 4)
	mist.SpreadAngle = Vector2.new(70, 70)
	mist.Parent = att
	local drops = Instance.new("ParticleEmitter")
	drops.Color = ColorSequence.new(Color3.fromRGB(200, 240, 255))
	drops.Size = NumberSequence.new(0.4, 0)
	drops.Rate = 20
	drops.Lifetime = NumberRange.new(1, 1.6)
	drops.Speed = NumberRange.new(4, 8)
	drops.Acceleration = Vector3.new(0, -30, 0)
	drops.Parent = att
	return channel
end

-- Wolken: weiche Ellipsoid-Puffs (keine Würfel mehr)
local function puff(parent: Instance, size: Vector3, cf: CFrame, color: Color3, transp: number?)
	local p = block(parent, size, cf, color, { CanCollide = false, CastShadow = false, CanQuery = false, Transparency = transp or 0, Name = "Cloud" })
	local m = Instance.new("SpecialMesh")
	m.MeshType = Enum.MeshType.Sphere
	m.Parent = p
	return p
end

local function cloudCluster(parent: Instance, center: Vector3, size: number)
	for _ = 1, 7 do
		local s = rng:NextNumber(0.45, 0.9) * size
		puff(parent, Vector3.new(s * 1.7, s * 0.5, s * 1.25), CFrame.new(center + Vector3.new(rng:NextNumber(-0.7, 0.7) * size, rng:NextNumber(-0.06, 0.1) * size, rng:NextNumber(-0.5, 0.5) * size)) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0),
			Color3.fromRGB(246, 249, 255), 0.04)
	end
end

local function ropeLine(parent: Instance, p0: Vector3, p1: Vector3, thick: number)
	block(parent, Vector3.new(thick, thick, (p1 - p0).Magnitude + thick * 0.6), CFrame.lookAt((p0 + p1) / 2, p1), COLORS.Rope, { CanCollide = false, CanQuery = false, CastShadow = false, Name = "Rope" })
end

-- Brückenkopf: Steinsockel + zwei Holzpfosten mit Goldkappe und Querbalken
local function bridgeHead(parent: Instance, base: Vector3, faceDir: Vector3, width: number)
	local look = CFrame.lookAt(base, base + faceDir)
	block(parent, Vector3.new(width + 5, 1.4, 5), look * CFrame.new(0, -0.55, 1.2), COLORS.Rock[3], { Studs = true, Name = "BridgeFoot" })
	block(parent, Vector3.new(width + 4, 4, 4.2), look * CFrame.new(0, -3.2, 1.4), COLORS.Rock[2], { Name = "BridgeFoot" })
	for side = -1, 1, 2 do
		local pcf = look * CFrame.new(side * (width / 2 + 0.9), 0, 0)
		block(parent, Vector3.new(2.4, 1.3, 2.4), pcf * CFrame.new(0, 0.65, 0), COLORS.Rock[1], { Studs = true })
		block(parent, Vector3.new(1.3, 8.2, 1.3), pcf * CFrame.new(0, 5.2, 0), COLORS.WoodDark, { Name = "BridgePost" })
		block(parent, Vector3.new(1.7, 0.45, 1.7), pcf * CFrame.new(0, 9.4, 0), COLORS.Gold, { Material = Enum.Material.Metal })
		block(parent, Vector3.new(0.95, 0.95, 0.95), pcf * CFrame.new(0, 10.1, 0) * CFrame.Angles(math.rad(45), 0, math.rad(45)), COLORS.Gold, { Material = Enum.Material.Metal })
		for _, y in ipairs({ 3.4, 7.0 }) do
			block(parent, Vector3.new(1.5, 0.35, 1.5), pcf * CFrame.new(0, y, 0), COLORS.Rope, { CanCollide = false })
		end
	end
	block(parent, Vector3.new(width + 3.2, 0.9, 0.9), look * CFrame.new(0, 8.6, 0), COLORS.Wood)
	block(parent, Vector3.new(width + 1.6, 0.5, 0.6), look * CFrame.new(0, 7.9, 0), COLORS.WoodDark)
end

-- Hängebrücke: Brückenköpfe an beiden Enden, Handseile an den Pfosten befestigt,
-- Hänger zu jeder zweiten Planke, Tragseile unter den Planken
local function ropeBridge(parent: Instance, a: Vector3, b: Vector3, width: number)
	local f = folder("Bridge", parent)
	local flat = Vector3.new(b.X - a.X, 0, b.Z - a.Z)
	local dirF = flat.Magnitude > 0.01 and flat.Unit or Vector3.zAxis
	local right = dirF:Cross(Vector3.yAxis).Unit
	local length = (b - a).Magnitude
	local planks = math.max(4, math.floor(length / 1.6))
	local sag = math.min(6, length * 0.045)
	local function pointAt(k: number)
		return a:Lerp(b, k) - Vector3.new(0, math.sin(k * math.pi) * sag, 0)
	end
	bridgeHead(f, a, dirF, width)
	bridgeHead(f, b, -dirF, width)
	for i = 0, planks - 1 do
		local k0, k1 = i / planks, (i + 0.86) / planks
		local p0, p1 = pointAt(k0), pointAt(k1)
		local mid = (p0 + p1) / 2
		local cf = CFrame.lookAt(mid, mid + (p1 - p0))
		block(f, Vector3.new(width + (i % 2) * 0.3, 0.45, (p1 - p0).Magnitude), cf * CFrame.Angles(0, 0, math.rad((i % 3 - 1) * 1.2)), i % 3 == 0 and COLORS.WoodDark or COLORS.Wood, { Name = "Plank" })
	end
	local function rail(k: number, side: number)
		return pointAt(k) + right * side * (width / 2 + 0.9) + Vector3.new(0, 3.4 + 3.6 * (1 - math.sin(k * math.pi)) ^ 1.6, 0)
	end
	local function under(k: number, side: number)
		return pointAt(k) + right * side * (width / 2 - 0.4) - Vector3.new(0, 0.45, 0)
	end
	local segs = math.max(6, math.floor(planks / 2))
	for side = -1, 1, 2 do
		for i = 0, segs - 1 do
			local k0, k1 = i / segs, (i + 1) / segs
			ropeLine(f, rail(k0, side), rail(k1, side), 0.32)
			ropeLine(f, under(k0, side), under(k1, side), 0.4)
			if i > 0 then
				local d = pointAt(k0) + right * side * (width / 2 + 0.6)
				ropeLine(f, rail(k0, side), d, 0.16)
			end
		end
	end
	return f
end

-- Kristall-Gruppe: Glas-Prisma mit leuchtendem Kern, Diamant-Spitze, kleine Begleitkristalle, Steinfuß
local function crystalCluster(parent: Instance, base: Vector3, scale: number, color: Color3, withLight: boolean?)
	local m = Instance.new("Model")
	m.Name = "Crystal"
	block(m, Vector3.new(3.2, 1.2, 3.2) * scale, CFrame.new(base + Vector3.new(0, 0.4 * scale, 0)) * CFrame.Angles(0, rng:NextNumber(0, 3), 0), pick(COLORS.Rock), { Studs = true })
	local function one(h: number, w: number, tilt: CFrame, off: Vector3)
		local root = CFrame.new(base + off * scale) * tilt
		local body = block(m, Vector3.new(w, h, w) * scale, root * CFrame.new(0, h * scale / 2, 0) * CFrame.Angles(0, math.rad(45), 0), color, { Material = Enum.Material.Glass, Transparency = 0.18 })
		block(m, Vector3.new(w * 0.35, h * 0.85, w * 0.35) * scale, root * CFrame.new(0, h * scale / 2, 0), color:Lerp(Color3.new(1, 1, 1), 0.35), { Material = Enum.Material.Neon, CanCollide = false, CastShadow = false })
		local t = w * 0.72 * scale
		block(m, Vector3.new(t, t, t), root * CFrame.new(0, h * scale, 0) * CFrame.Angles(math.rad(45), 0, math.rad(35.26)), color:Lerp(Color3.new(1, 1, 1), 0.15), { Material = Enum.Material.Glass, Transparency = 0.12 })
		return body
	end
	local main = one(rng:NextNumber(6, 8), 1.7, CFrame.Angles(0, rng:NextNumber(0, 3), 0), Vector3.zero)
	for i = 1, 4 do
		local a = i / 4 * math.pi * 2 + rng:NextNumber(-0.3, 0.3)
		one(rng:NextNumber(2.2, 4), rng:NextNumber(0.8, 1.1), CFrame.Angles(0, -a, 0) * CFrame.Angles(0, 0, math.rad(rng:NextNumber(18, 32))), Vector3.new(math.cos(a) * 1.1, 0.4, math.sin(a) * 1.1))
	end
	if withLight then
		light(main, color, 16, 1.3)
	end
	m.Parent = parent
	return m
end

----------------------------------------------------------------------------
-- Fliegende Insel aus Voxel-Säulen (umgedrehter Kegel)
----------------------------------------------------------------------------
local function island(parent: Instance, name: string, center: Vector3, radius: number)
	local f = folder(name, parent)
	local step = 6
	for x = -radius, radius, step do
		for z = -radius, radius, step do
			local d = math.sqrt(x * x + z * z)
			if d <= radius then
				local edge = d / radius
				local jitter = rng:NextNumber(-0.6, 0.6)
				local top = center + Vector3.new(x, jitter * (edge > 0.85 and 1 or 0.3), z)
				block(f, Vector3.new(step, 3, step), CFrame.new(top), pick(COLORS.Grass), { Studs = true, Name = "Grass" })
				local depth = math.max(3, (1 - edge) ^ 0.7 * radius * 1.15 + rng:NextNumber(-3, 3))
				block(f, Vector3.new(step, 3, step), CFrame.new(top - Vector3.new(0, 3, 0)), pick(COLORS.Dirt), { CastShadow = false })
				block(f, Vector3.new(step * 0.96, depth, step * 0.96), CFrame.new(top - Vector3.new(0, 4.5 + depth / 2, 0)), pick(COLORS.Rock), { CastShadow = false })
				if edge > 0.8 and rng:NextNumber() < 0.25 then -- hängende Ranken an der Kante
					local vineLen = rng:NextNumber(6, 16)
					block(f, Vector3.new(0.6, vineLen, 0.6), CFrame.new(top + Vector3.new(x / d * 3, -vineLen / 2 - 1.5, z / d * 3)), Color3.fromRGB(70, 150, 60), { CanCollide = false })
				end
			end
		end
	end
	return f
end

----------------------------------------------------------------------------
-- Himmelstruhen – ultra-detailliert im Stil eurer Schatztruhen (gleiche Maße,
-- Deckel-Teile heißen "Deckel"/"Schloss", damit eure Öffnen-Animation greift)
-- stufe 1 = Himmelstruhe (Marmor/Gold/Eisblau), 2 = Himmelswächter-Truhe (Gold/Violett)
----------------------------------------------------------------------------
local CHEST_REWARDS = {
	{ Type = "Coins", Min = 350, Max = 700 },
	{ Type = "XP", Min = 500, Max = 900 },
}
local CHEST_BONUS = { Type = "Gems", Min = 2, Max = 6 }

local SKY_STYLE = {
	{ body = Color3.fromRGB(244, 246, 252), body2 = Color3.fromRGB(206, 216, 236), band = Color3.fromRGB(240, 196, 74), gem = Color3.fromRGB(120, 220, 255), glow = Color3.fromRGB(150, 225, 255), wing = Color3.fromRGB(255, 255, 255) },
	{ body = Color3.fromRGB(70, 46, 140), body2 = Color3.fromRGB(46, 28, 100), band = Color3.fromRGB(255, 210, 90), gem = Color3.fromRGB(255, 196, 60), glow = Color3.fromRGB(255, 205, 110), wing = Color3.fromRGB(255, 236, 170) },
}

local function chest(parent: Instance, id: string, cf: CFrame, stufe: number?)
	local st = stufe or 1
	local S = SKY_STYLE[st] or SKY_STYLE[1]
	local m = Instance.new("Model")
	m.Name = "SkyChest_" .. id
	local MET, NEON, GL, SP = Enum.Material.Metal, Enum.Material.Neon, Enum.Material.Glass, Enum.Material.SmoothPlastic
	local function t(size: Vector3, rel: CFrame, col: Color3, mat: Enum.Material?, name: string?, shape: Enum.PartType?)
		local p = block(m, size, cf * rel, col, { Material = mat or SP, CanCollide = false, Name = name or "Teil", Shape = shape, CastShadow = size.Magnitude > 2 })
		p.CanQuery = false
		return p
	end
	local dunkel = S.band:Lerp(Color3.new(0, 0, 0), 0.35)
	local hell = S.band:Lerp(Color3.new(1, 1, 1), 0.4)
	-- Wolkensockel (weiche Puffs) + Marmorplatte
	for i = 0, 5 do
		local a = i / 6 * math.pi * 2
		local p = t(Vector3.new(2.6, 1.2, 2.2), CFrame.new(math.cos(a) * 2.4, -0.1, math.sin(a) * 1.7), Color3.fromRGB(250, 252, 255), SP, "Wolke")
		local mesh = Instance.new("SpecialMesh"); mesh.MeshType = Enum.MeshType.Sphere; mesh.Parent = p
	end
	t(Vector3.new(5.6, 0.45, 4.2), CFrame.new(0, 0.22, 0), S.body2, SP)
	t(Vector3.new(5.8, 0.14, 4.4), CFrame.new(0, 0.48, 0), S.band, MET)
	-- Korpus (trägt Prompt + Licht)
	local basis = block(m, Vector3.new(5, 3, 3.6), cf * CFrame.new(0, 1.5, 0), S.body, { Material = SP, Name = "Korpus" })
	basis.CanCollide = true
	-- Paneele vorne/hinten (eingelassen) + Fugen
	for _, z in ipairs({ 1.81, -1.81 }) do
		for _, x in ipairs({ -1.85, 0, 1.85 }) do
			t(Vector3.new(1.2, 1.9, 0.06), CFrame.new(x, 1.45, z), S.body2, SP)
			t(Vector3.new(0.9, 1.6, 0.08), CFrame.new(x, 1.45, z * 1.005), S.body, SP)
		end
	end
	for _, y in ipairs({ 0.75, 2.2 }) do t(Vector3.new(5.04, 0.1, 3.64), CFrame.new(0, y, 0), S.body2, SP) end
	-- Eckbeschläge mit Nieten + Füße (goldene Krallen)
	for _, x in ipairs({ -2.35, 2.35 }) do for _, z in ipairs({ -1.6, 1.6 }) do
		t(Vector3.new(0.62, 3.15, 0.62), CFrame.new(x, 1.58, z), S.band, MET)
		for _, y in ipairs({ 0.7, 1.6, 2.5 }) do
			t(Vector3.new(0.2, 0.2, 0.2), CFrame.new(x + (x > 0 and 0.32 or -0.32), y, z), hell, MET)
		end
		t(Vector3.new(0.8, 0.5, 0.8), CFrame.new(x, 0.75, z), dunkel, MET)
		t(Vector3.new(0.5, 0.5, 0.5), CFrame.new(x * 1.04, 0.5, z * 1.1) * CFrame.Angles(math.rad(45), 0, math.rad(45)), S.band, MET)
	end end
	-- Bänder mit Nieten
	for _, x in ipairs({ -1.0, 1.0 }) do
		t(Vector3.new(0.42, 3.06, 3.7), CFrame.new(x, 1.53, 0), S.band, MET)
		for _, y in ipairs({ 0.6, 1.5, 2.4 }) do
			t(Vector3.new(0.18, 0.18, 0.1), CFrame.new(x, y, 1.87), hell, MET)
			t(Vector3.new(0.18, 0.18, 0.1), CFrame.new(x, y, -1.87), hell, MET)
		end
	end
	-- Edelsteine vorne (Diamant + Fassung) und an den Seiten
	for _, x in ipairs({ -1.85, 1.85 }) do
		t(Vector3.new(0.75, 0.75, 0.14), CFrame.new(x, 1.45, 1.86) * CFrame.Angles(0, 0, math.rad(45)), S.band, MET)
		t(Vector3.new(0.5, 0.5, 0.2), CFrame.new(x, 1.45, 1.9) * CFrame.Angles(0, 0, math.rad(45)), S.gem, NEON)
	end
	for _, x in ipairs({ -2.55, 2.55 }) do
		t(Vector3.new(0.16, 0.9, 0.9), CFrame.new(x, 1.5, 0) * CFrame.Angles(math.rad(45), 0, 0), S.band, MET)
		t(Vector3.new(0.2, 0.55, 0.55), CFrame.new(x * 1.01, 1.5, 0) * CFrame.Angles(math.rad(45), 0, 0), S.gem, NEON)
		-- Tragegriff (U aus drei Teilen)
		local sx = x > 0 and 1 or -1
		t(Vector3.new(0.18, 0.18, 1.3), CFrame.new(x + sx * 0.35, 2.15, 0), dunkel, MET)
		t(Vector3.new(0.35, 0.18, 0.18), CFrame.new(x + sx * 0.2, 2.15, 0.6), dunkel, MET)
		t(Vector3.new(0.35, 0.18, 0.18), CFrame.new(x + sx * 0.2, 2.15, -0.6), dunkel, MET)
	end
	-- Flügel an den Seiten (5 Federn je Seite, gestaffelt)
	for _, sx in ipairs({ -1, 1 }) do
		for i = 1, 5 do
			local len = 2.3 - i * 0.28
			t(Vector3.new(0.12, 0.42, len), CFrame.new(sx * (2.68 + i * 0.05), 1.95 - i * 0.26, -0.25 - i * 0.14) * CFrame.Angles(math.rad(-18 - i * 6), sx * math.rad(-22), 0), i % 2 == 0 and S.wing or S.wing:Lerp(S.band, 0.25), SP, "Feder")
		end
		t(Vector3.new(0.14, 0.3, 1.4), CFrame.new(sx * 2.7, 2.25, -0.1) * CFrame.Angles(math.rad(-12), sx * math.rad(-22), 0), S.band, MET)
	end
	-- Schatz innen (sichtbar, wenn offen): Münzhaufen, Kristalle, Leuchtkern
	t(Vector3.new(4.2, 0.3, 3.0), CFrame.new(0, 2.85, 0), Color3.fromRGB(240, 185, 40), MET)
	for i = 1, 10 do
		t(Vector3.new(0.2, 0.8, 0.8), CFrame.new(-1.9 + i * 0.36, 2.98 + (i % 2) * 0.12, (i % 3 - 1) * 0.8) * CFrame.Angles(0, i, math.pi / 2 + 0.25), Color3.fromRGB(255, 205, 60), MET, nil, Enum.PartType.Cylinder)
	end
	for i = 1, 3 do
		t(Vector3.new(0.5, 1.2, 0.5), CFrame.new(-1 + i * 0.6, 3.3, -0.4 + (i % 2) * 0.5) * CFrame.Angles(0.3 * i, 0.8 * i, 0.25), S.gem, GL)
	end
	local kern = t(Vector3.new(1.6, 0.2, 1.2), CFrame.new(0, 3.02, 0), S.glow, NEON)
	kern.Transparency = 0.4
	-- Deckel: gewölbt aus vier Lagen, Goldbänder, Kanten, Stern-Emblem
	local lagen = { { 5.2, 0.7, 3.8, 3.35, 0 }, { 5.2, 0.55, 3.3, 3.95, -0.08 }, { 5.2, 0.45, 2.5, 4.42, -0.14 }, { 5.2, 0.3, 1.4, 4.78, -0.18 } }
	for i, L in ipairs(lagen) do
		t(Vector3.new(L[1], L[2], L[3]), CFrame.new(0, L[4], L[5]), i % 2 == 1 and S.body or S.body:Lerp(S.body2, 0.4), SP, "Deckel")
		for _, x in ipairs({ -1.0, 1.0 }) do t(Vector3.new(0.44, L[2] + 0.06, L[3] + 0.08), CFrame.new(x, L[4], L[5]), S.band, MET, "Deckel") end
		for _, x in ipairs({ -2.45, 2.45 }) do t(Vector3.new(0.3, L[2] + 0.06, L[3] + 0.08), CFrame.new(x, L[4], L[5]), S.band, MET, "Deckel") end
	end
	t(Vector3.new(5.26, 0.18, 0.2), CFrame.new(0, 3.02, 1.9), S.band, MET, "Deckel")
	t(Vector3.new(5.26, 0.18, 0.2), CFrame.new(0, 3.02, -1.9), S.band, MET, "Deckel")
	-- Stern-Emblem oben (4 Zacken) mit Fassung
	t(Vector3.new(1.1, 0.12, 1.1), CFrame.new(0, 4.96, -0.18) * CFrame.Angles(0, math.rad(45), 0), S.band, MET, "Deckel")
	t(Vector3.new(0.3, 0.16, 1.6), CFrame.new(0, 5.02, -0.18), S.gem, NEON, "Deckel")
	t(Vector3.new(1.6, 0.16, 0.3), CFrame.new(0, 5.02, -0.18), S.gem, NEON, "Deckel")
	t(Vector3.new(0.55, 0.2, 0.55), CFrame.new(0, 5.06, -0.18) * CFrame.Angles(0, math.rad(45), 0), Color3.new(1, 1, 1), NEON, "Deckel")
	-- Kleine Flügel am Deckel-Emblem
	for _, sx in ipairs({ -1, 1 }) do
		for i = 1, 3 do
			t(Vector3.new(0.9 - i * 0.18, 0.1, 0.3), CFrame.new(sx * (0.75 + i * 0.32), 4.93 - i * 0.06, -0.15 - i * 0.05) * CFrame.Angles(0, sx * math.rad(-10 * i), sx * math.rad(-8 * i)), S.wing, SP, "Deckel")
		end
	end
	-- Schloss: Goldplatte, Sonnen-Rosette, Schlüsselloch
	t(Vector3.new(1.3, 1.35, 0.32), CFrame.new(0, 3.0, 2.02), S.band, MET, "Schloss")
	t(Vector3.new(1.0, 1.05, 0.1), CFrame.new(0, 3.0, 2.2), dunkel, MET, "Schloss")
	for k = 0, 3 do
		t(Vector3.new(0.12, 0.85, 0.08), CFrame.new(0, 3.08, 2.27) * CFrame.Angles(0, 0, k * math.pi / 4), hell, MET, "Schloss")
	end
	t(Vector3.new(0.4, 0.4, 0.1), CFrame.new(0, 3.08, 2.3) * CFrame.Angles(0, 0, math.rad(45)), S.gem, NEON, "Schloss")
	t(Vector3.new(0.12, 0.3, 0.1), CFrame.new(0, 2.72, 2.27), Color3.fromRGB(30, 14, 4), SP, "Schloss")
	if st == 2 then
		-- Wächter-Truhe: Krone auf dem Deckel
		for k = -2, 2 do
			t(Vector3.new(0.3, 0.7 - math.abs(k) * 0.12, 0.3), CFrame.new(k * 0.45, 5.35 - math.abs(k) * 0.06, -0.18) * CFrame.Angles(0, math.rad(45), 0), S.band, MET, "Deckel")
		end
		t(Vector3.new(2.6, 0.22, 0.5), CFrame.new(0, 5.06, -0.18), S.band, MET, "Deckel")
	end
	local pl = light(basis, S.glow, 16, 1.4)
	pl.Shadows = false
	local fx = Instance.new("ParticleEmitter")
	fx.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	fx.Rate = 4
	fx.Lifetime = NumberRange.new(0.8, 1.4)
	fx.Speed = NumberRange.new(0.4, 1)
	fx.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 0) })
	fx.Color = ColorSequence.new(S.glow, S.band)
	fx.LightEmission = 1
	fx.Parent = basis
	m.PrimaryPart = basis
	m:SetAttribute("ChestId", id)
	m:SetAttribute("Stufe", st)
	m.Parent = parent
	CollectionService:AddTag(m, "SkyChest")
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Öffnen"
	prompt.ObjectText = st == 2 and "Himmelswächter-Truhe" or "Himmelstruhe"
	prompt.HoldDuration = st == 2 and 1.5 or 0.8
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	prompt.Parent = basis
	prompt.Triggered:Connect(function(player)
		if not chestLimiter:Allow(player) then
			return
		end
		local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not hrp or (hrp.Position - basis.Position).Magnitude > 20 then
			return
		end
		-- Hauptspiel vorhanden: Belohnung + Anzeige über euer Profil (Münzen, Kristalle, Sonnensplitter, Himmelswaffe)
		local hostChest = (_G :: any).OpenWorldHimmelstruhe
		if type(hostChest) == "function" then
			local ok, err = pcall(hostChest, player, id, st, m)
			if not ok then
				warn("[OpenWorld] Himmelstruhe:", err)
			end
			return
		end
		local profile = PlayerData.Get(player)
		if not profile then
			return
		end
		local cooldown = World.SkyIslands.ChestCooldownHours * 3600
		local last = profile.ChestClaims[id] or 0
		if os.time() - last < cooldown then
			Net.Event("ChestOpened"):FireClient(player, { ChestId = id, Chest = m, Locked = true, ReadyIn = cooldown - (os.time() - last) })
			return
		end
		profile.ChestClaims[id] = os.time()
		local results = {}
		for _, r in ipairs(CHEST_REWARDS) do
			table.insert(results, Economy.GrantReward(player, r, rng))
		end
		if rng:NextNumber() < 0.3 then
			local r = Economy.GrantReward(player, CHEST_BONUS, rng)
			r.Bonus = true
			table.insert(results, r)
		end
		Economy.Push(player)
		Net.Event("ChestOpened"):FireClient(player, { ChestId = id, Chest = m, Results = results })
	end)
	return m
end

----------------------------------------------------------------------------
-- Himmelsturm mit Wendeltreppe, oben der Himmelswächter + Wächter-Truhe
----------------------------------------------------------------------------
local function cyl(parent: Instance, radius: number, height: number, pos: Vector3, color: Color3, opts: { [string]: any }?)
	local o = opts or {}
	o.Shape = Enum.PartType.Cylinder
	return block(parent, Vector3.new(height, radius * 2, radius * 2), CFrame.new(pos) * CFrame.Angles(0, 0, math.rad(90)), color, o)
end

local function skyTower(parent: Instance, base: Vector3)
	local f = folder("Himmelsturm", parent)
	local marble, marble2 = Color3.fromRGB(236, 238, 246), Color3.fromRGB(200, 206, 222)
	local gold = COLORS.Gold
	local tiers = { { 8, 12 }, { 7, 11 }, { 6, 10 } }
	local y = 0
	for i, tr in ipairs(tiers) do
		local r, h = tr[1], tr[2]
		cyl(f, r, h, base + Vector3.new(0, y + h / 2, 0), i % 2 == 1 and marble or marble2)
		cyl(f, r + 0.4, 0.8, base + Vector3.new(0, y + h - 0.2, 0), gold, { Material = Enum.Material.Metal })
		cyl(f, r + 0.3, 0.6, base + Vector3.new(0, y + 0.3, 0), marble2)
		-- Fensterschlitze (leuchtend)
		for k = 0, 5 do
			local a = k / 6 * math.pi * 2 + i * 0.4
			local p = base + Vector3.new(math.cos(a) * (r + 0.05), y + h * 0.55, math.sin(a) * (r + 0.05))
			block(f, Vector3.new(0.9, 2.6, 0.3), CFrame.lookAt(p, p + Vector3.new(math.cos(a), 0, math.sin(a))), Color3.fromRGB(130, 210, 255), { Material = Enum.Material.Neon, CanCollide = false })
		end
		y = y + h
	end
	-- Wendeltreppe außen (Marmorstufen + Goldkante), führt bis auf die Plattform
	local steps = 48
	local topY = y
	for s = 0, steps - 1 do
		local a = s / steps * math.pi * 4
		local hy = 0.5 + s * (topY - 0.3) / (steps - 1)
		local acc, rad = 0, tiers[1][1]
		for _, tr in ipairs(tiers) do
			if hy >= acc then rad = tr[1] end
			acc = acc + tr[2]
		end
		local outer = 13.8
		local mid = (rad + outer) / 2
		local p = base + Vector3.new(math.cos(a) * mid, hy, math.sin(a) * mid)
		local cf = CFrame.lookAt(p, p + Vector3.new(-math.sin(a), 0, math.cos(a)))
		block(f, Vector3.new(outer - rad, 1, 3.1), cf, s % 2 == 0 and marble or marble2, { Studs = true, Name = "Step" })
		block(f, Vector3.new(0.3, 1.1, 3.12), cf * CFrame.new((outer - rad) / 2, 0, 0), gold, { Material = Enum.Material.Metal })
	end
	-- Plattform oben mit Zinnen
	cyl(f, 10, 1.2, base + Vector3.new(0, topY + 0.6, 0), marble, { Name = "TowerTop" })
	cyl(f, 10.3, 0.5, base + Vector3.new(0, topY + 0.1, 0), gold, { Material = Enum.Material.Metal })
	for k = 0, 15 do
		local a = k / 16 * math.pi * 2
		if k ~= 0 then
			local p = base + Vector3.new(math.cos(a) * 9.4, topY + 2, math.sin(a) * 9.4)
			block(f, Vector3.new(2.2, 2.2, 1.2), CFrame.lookAt(p, base + Vector3.new(0, topY + 2, 0)), k % 2 == 0 and marble or marble2, { Studs = true })
		end
	end
	-- Runenkreis auf der Plattform
	cyl(f, 7, 0.15, base + Vector3.new(0, topY + 1.25, 0), Color3.fromRGB(120, 200, 255), { Material = Enum.Material.Neon, Transparency = 0.35, CanCollide = false })
	cyl(f, 6.4, 0.2, base + Vector3.new(0, topY + 1.27, 0), marble, { CanCollide = false })
	local top = base + Vector3.new(0, topY + 1.2, 0)

	-- Himmelswächter: Steinstatue mit Flügeln, Speer und leuchtenden Augen
	local g = Instance.new("Model")
	g.Name = "Himmelswaechter"
	local stone, stone2 = Color3.fromRGB(214, 218, 230), Color3.fromRGB(176, 182, 198)
	local W = CFrame.new(top + Vector3.new(0, 0, -3.5))
	local function gp(size: Vector3, rel: CFrame, col: Color3, mat: Enum.Material?)
		return block(g, size, W * rel, col, { Material = mat or Enum.Material.SmoothPlastic })
	end
	gp(Vector3.new(6, 1.6, 6), CFrame.new(0, 0.8, 0), stone2)
	gp(Vector3.new(6.4, 0.4, 6.4), CFrame.new(0, 1.7, 0), gold, Enum.Material.Metal)
	gp(Vector3.new(1.6, 5, 1.6), CFrame.new(-1.1, 4.4, 0), stone)
	gp(Vector3.new(1.6, 5, 1.6), CFrame.new(1.1, 4.4, 0), stone)
	gp(Vector3.new(4.4, 1.2, 2.4), CFrame.new(0, 7.2, 0), gold, Enum.Material.Metal)
	gp(Vector3.new(4.6, 5, 2.6), CFrame.new(0, 9.6, 0), stone)
	gp(Vector3.new(4.8, 1.2, 2.8), CFrame.new(0, 11.8, 0), stone2)
	gp(Vector3.new(1.6, 1.6, 0.3), CFrame.new(0, 9.8, 1.35) * CFrame.Angles(0, 0, math.rad(45)), Color3.fromRGB(120, 220, 255), Enum.Material.Neon)
	for _, sx in ipairs({ -1, 1 }) do
		gp(Vector3.new(1.8, 1.4, 2.4), CFrame.new(sx * 3, 11.7, 0), gold, Enum.Material.Metal) -- Schulterpanzer
		gp(Vector3.new(1.3, 4.4, 1.3), CFrame.new(sx * 3, 9.3, 0.3) * CFrame.Angles(math.rad(sx > 0 and -25 or 0), 0, 0), stone)
		-- Flügel: gestaffelte Federn
		for i = 1, 7 do
			local len = 7.5 - i * 0.6
			gp(Vector3.new(0.4, 1.1, len), CFrame.new(sx * (2.2 + i * 0.5), 12.4 + i * 0.55 - i * i * 0.07, -1.6 - len / 2 * 0.6) * CFrame.Angles(math.rad(-35 + i * 9), sx * math.rad(-38), 0), i % 2 == 0 and stone or Color3.fromRGB(240, 244, 252))
		end
	end
	gp(Vector3.new(2.2, 2.4, 2.2), CFrame.new(0, 13.6, 0), stone)
	gp(Vector3.new(2.5, 1.1, 2.5), CFrame.new(0, 14.7, 0), gold, Enum.Material.Metal) -- Helm
	gp(Vector3.new(0.5, 1.6, 0.5), CFrame.new(0, 15.8, 0), gold, Enum.Material.Metal)
	for _, sx in ipairs({ -1, 1 }) do
		local eye = gp(Vector3.new(0.45, 0.25, 0.1), CFrame.new(sx * 0.5, 13.8, 1.12), Color3.fromRGB(140, 230, 255), Enum.Material.Neon)
		eye.CanCollide = false
	end
	-- Speer
	gp(Vector3.new(0.45, 17, 0.45), CFrame.new(3.4, 9.6, 1.6), gold, Enum.Material.Metal)
	gp(Vector3.new(1, 2.2, 0.3), CFrame.new(3.4, 19, 1.6) * CFrame.Angles(0, 0, math.rad(45)), Color3.fromRGB(150, 230, 255), Enum.Material.Neon)
	local glow = gp(Vector3.new(1, 1, 1), CFrame.new(0, 9.8, 2), Color3.new(1, 1, 1))
	glow.Transparency = 1
	glow.CanCollide = false
	light(glow, Color3.fromRGB(150, 220, 255), 26, 1.6)
	g.Parent = f
	-- Wächter-Truhe zu Füßen des Wächters
	chest(f, "Sky_Waechter", CFrame.lookAt(top + Vector3.new(0, 0, 3), top + Vector3.new(0, 0, -10)), 2)
	return top
end

----------------------------------------------------------------------------
-- 1–3: Schlucht, Serpentinen, Inseln
----------------------------------------------------------------------------
function WorldBuilder.BuildCanyonAndIslands()
	local cfg = World.Canyon
	if not cfg.Enabled then
		return
	end
	local f = folder("CanyonAndSkyIslands")
	local anchor = Anchors.Get("CanyonAnchor")
	local entranceCF = anchor and anchor.CFrame or cfg.Entrance
	local ground = Anchors.GroundAt(entranceCF.Position.X, entranceCF.Position.Z)
	local E = CFrame.new(ground) * entranceCF.Rotation
	local forward = E.LookVector

	-- Teleport-Ziel für das „Himmelsinseln“-Portal anlegen, falls nicht vorhanden
	if not Anchors.Get("Destination_Canyon") then
		local anchorsFolder = Anchors.Folder() or Instance.new("Folder")
		anchorsFolder.Name = World.AnchorFolderName
		anchorsFolder.Parent = workspace
		local dest = Instance.new("Part")
		dest.Name = "Destination_Canyon"
		dest.Anchored = true
		dest.CanCollide = false
		dest.Transparency = 1
		dest.Size = Vector3.new(4, 1, 4)
		dest.CFrame = E * CFrame.new(0, 4, 10)
		dest.Parent = anchorsFolder
	end

	-- Terrain-Berge entlang der Schlucht ausschneiden
	if cfg.CarveTerrain then
		pcall(function()
			workspace.Terrain:FillBlock(E * CFrame.new(0, cfg.WallHeight / 2 + 2, -cfg.Length / 2), Vector3.new(cfg.Width, cfg.WallHeight + 8, cfg.Length + 10), Enum.Material.Air)
		end)
	end

	-- Schluchtwände (Voxel-Klippen) + Weg
	local walls = folder("CanyonWalls", f)
	local segment = 14
	for i = 0, math.floor(cfg.Length / segment) do
		local z = -i * segment
		for side = -1, 1, 2 do
			local x = side * (cfg.Width / 2 + rng:NextNumber(0, 6))
			local h = cfg.WallHeight * rng:NextNumber(0.75, 1)
			local layers = 5
			for l = 0, layers - 1 do
				local lh = h / layers
				local inset = l * rng:NextNumber(1, 2.5)
				block(walls, Vector3.new(16 + rng:NextNumber(0, 6), lh, segment + 1), E * CFrame.new(x + side * (8 + inset), lh / 2 + l * lh, z),
					COLORS.Rock[(l + i) % #COLORS.Rock + 1], { Studs = l == layers - 1 })
			end
			block(walls, Vector3.new(14, 2, segment + 1), E * CFrame.new(x + side * 10, h + 1, z), pick(COLORS.Grass), { Studs = true })
			if rng:NextNumber() < 0.3 then
				local vl = rng:NextNumber(10, 30)
				block(walls, Vector3.new(0.8, vl, 0.8), E * CFrame.new(x + side * 0.5, h - vl / 2, z + rng:NextNumber(-5, 5)), Color3.fromRGB(70, 150, 60), { CanCollide = false })
			end
		end
		-- Weg aus Steinplatten
		block(walls, Vector3.new(18, 1, segment), E * CFrame.new(0, 0.5, z), i % 2 == 0 and Color3.fromRGB(176, 170, 160) or Color3.fromRGB(160, 154, 146), { Studs = true, Name = "Path" })
		if i % 3 == 0 then -- sanftes Licht statt Fackeln (unsichtbare Lichtquelle)
			local lamp = block(walls, Vector3.new(1, 1, 1), E * CFrame.new(0, 14, z), Color3.new(1, 1, 1), { Transparency = 1, CanCollide = false, CastShadow = false, CanQuery = false, Name = "PathLight" })
			light(lamp, Color3.fromRGB(255, 238, 214), 30, 0.75)
		end
	end

	-- Aussichtspunkt an der Klippe (mit Felsfundament – nichts schwebt)
	local cliffTop = E * CFrame.new(0, 0, -cfg.Length - 10)
	block(f, Vector3.new(40, 2, 22), cliffTop, Color3.fromRGB(170, 164, 156), { Studs = true, Name = "Overlook" })
	for l = 0, 5 do
		local w = 44 - l * 3
		block(f, Vector3.new(w, 12, 26 - l * 2), cliffTop * CFrame.new(rng:NextNumber(-1, 1), -7 - l * 12, l * 0.8), COLORS.Rock[(l % #COLORS.Rock) + 1], { Name = "CliffRock" })
	end
	for x = -19, 19, 3.8 do
		if math.abs(x) > 5 then
			block(f, Vector3.new(0.8, 3.4, 0.8), cliffTop * CFrame.new(x, 2.7, -10.6), COLORS.WoodDark)
		end
	end
	block(f, Vector3.new(14.5, 0.6, 0.6), cliffTop * CFrame.new(-12.6, 4.2, -10.6), COLORS.Wood)
	block(f, Vector3.new(14.5, 0.6, 0.6), cliffTop * CFrame.new(12.6, 4.2, -10.6), COLORS.Wood)
	-- Wegweiser
	local sign = block(f, Vector3.new(10, 3.4, 0.6), cliffTop * CFrame.new(-14, 6, -6) * CFrame.Angles(0, math.rad(15), 0), COLORS.Wood, { Name = "Sign" })
	block(f, Vector3.new(0.8, 7, 0.8), cliffTop * CFrame.new(-14, 2.5, -6), COLORS.WoodDark)
	local sg = Instance.new("SurfaceGui")
	sg.Face = Enum.NormalId.Back
	sg.CanvasSize = Vector2.new(400, 136)
	sg.Parent = sign
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Size = UDim2.fromScale(1, 1)
	t.Font = Enum.Font.FredokaOne
	t.TextScaled = true
	t.Text = "HIMMELSINSELN"
	t.TextColor3 = Color3.fromRGB(255, 240, 200)
	t.Parent = sg

	-- Wolkenmeer weit unter den Inseln (weiche Wolken statt Würfel)
	local B = cliffTop
	local clouds = folder("CloudSea", f)
	for _ = 1, 26 do
		cloudCluster(clouds, (B * CFrame.new(rng:NextNumber(-260, 260), -92 + rng:NextNumber(-10, 6), rng:NextNumber(-520, -30))).Position, rng:NextNumber(34, 64))
	end

	-- Inseln (Position relativ zum Aussichtspunkt, -Z = weiter weg); alle über Brücken erreichbar,
	-- der Himmelsturm nur über den schweren Felsnadel-Parkour
	local islands = {
		{ Id = "Landeplatz", Offset = Vector3.new(0, -3, -96), Radius = 30 },
		{ Id = "Arena", Offset = Vector3.new(-118, 1, -206), Radius = 46 },
		{ Id = "Schatz", Offset = Vector3.new(118, 6, -196), Radius = 28 },
		{ Id = "Kristall", Offset = Vector3.new(0, 14, -300), Radius = 24 },
		{ Id = "Turm", Offset = Vector3.new(-82, 62, -430), Radius = 20 },
	}
	local centers = {}
	local skyFolder = folder("SkyIslands", f)
	local CRYSTAL_COLORS = { Color3.fromRGB(120, 220, 255), Color3.fromRGB(176, 140, 255), Color3.fromRGB(150, 245, 230) }
	for _, spec in ipairs(islands) do
		local c = (B * CFrame.new(spec.Offset)).Position
		centers[spec.Id] = { Center = c, Radius = spec.Radius }
		local isl = island(skyFolder, "Island_" .. spec.Id, c, spec.Radius)
		if spec.Id ~= "Turm" then
			local ang = rng:NextNumber(0, math.pi * 2)
			local outward = Vector3.new(math.cos(ang), 0, math.sin(ang))
			waterfall(isl, c + outward * (spec.Radius - 4) + Vector3.new(0, 1.6, 0), outward, 46)
		end
		if spec.Id == "Landeplatz" then
			voxelTree(isl, c + Vector3.new(-14, 1.5, 6), 1)
			ruinArch(isl, CFrame.new(c + Vector3.new(12, 1.5, -6)), 10, 10)
			crystalCluster(isl, c + Vector3.new(-6, 1.5, -14), 0.8, CRYSTAL_COLORS[1], true)
		elseif spec.Id == "Arena" then
			block(isl, Vector3.new(1.2, 60, 60), CFrame.new(c + Vector3.new(0, 1.7, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(176, 172, 166), { Shape = Enum.PartType.Cylinder, Name = "ArenaFloor" })
			block(isl, Vector3.new(1.3, 52, 52), CFrame.new(c + Vector3.new(0, 1.8, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(120, 170, 255), { Shape = Enum.PartType.Cylinder, Material = Enum.Material.Neon, Transparency = 0.6, CanCollide = false })
			block(isl, Vector3.new(1.4, 48, 48), CFrame.new(c + Vector3.new(0, 1.85, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(176, 172, 166), { Shape = Enum.PartType.Cylinder, CanCollide = false })
			for i = 1, 8 do
				local a = i / 8 * math.pi * 2
				local p = c + Vector3.new(math.cos(a) * 34, 1.5, math.sin(a) * 34)
				local h = rng:NextNumber(8, 14)
				block(isl, Vector3.new(3.6, h, 3.6), CFrame.new(p + Vector3.new(0, h / 2, 0)), pick(COLORS.Rock), { Studs = true })
				block(isl, Vector3.new(4.4, 1, 4.4), CFrame.new(p + Vector3.new(0, h + 0.5, 0)), COLORS.Rock[3], { Studs = true })
				crystalCluster(isl, p + Vector3.new(0, h + 1, 0), 0.45, CRYSTAL_COLORS[(i % 3) + 1], i % 2 == 0)
			end
			local anchorsFolder = Anchors.Folder()
			if anchorsFolder and not Anchors.Get("BossSpawn_SkyArena") then
				local a = Instance.new("Part")
				a.Name = "BossSpawn_SkyArena"
				a.Anchored = true
				a.CanCollide = false
				a.Transparency = 1
				a.Size = Vector3.new(4, 1, 4)
				a.CFrame = CFrame.new(c + Vector3.new(0, 3, 0))
				a.Parent = anchorsFolder
			end
		elseif spec.Id == "Schatz" then
			for i = 1, 3 do
				local a = i / 3 * math.pi * 2
				chest(isl, "Sky_Schatz_" .. i, CFrame.lookAt(c + Vector3.new(math.cos(a) * 10, 1.5, math.sin(a) * 10), c + Vector3.new(0, 1.5, 0)) * CFrame.Angles(0, math.pi, 0), 1)
			end
			voxelTree(isl, c + Vector3.new(0, 1.5, 0), 0.9)
		elseif spec.Id == "Kristall" then
			for i = 1, 7 do
				local a = i / 7 * math.pi * 2 + rng:NextNumber(-0.25, 0.25)
				local d = rng:NextNumber(9, spec.Radius - 5)
				crystalCluster(isl, c + Vector3.new(math.cos(a) * d, 1.5, math.sin(a) * d), rng:NextNumber(0.7, 1.15), CRYSTAL_COLORS[(i % 3) + 1], i % 2 == 1)
			end
			chest(isl, "Sky_Kristall_1", CFrame.lookAt(c + Vector3.new(5, 1.5, 2), c + Vector3.new(5, 1.5, 12)), 1)
			chest(isl, "Sky_Kristall_2", CFrame.lookAt(c + Vector3.new(-5, 1.5, 2), c + Vector3.new(-5, 1.5, 12)), 1)
		elseif spec.Id == "Turm" then
			skyTower(isl, c + Vector3.new(0, 1.5, 0))
		end
	end

	-- Hängebrücken (mit Brückenköpfen an beiden Enden)
	local function edge(fromId: string, toId: string)
		local a, b = centers[fromId], centers[toId]
		local dir = Vector3.new(b.Center.X - a.Center.X, 0, b.Center.Z - a.Center.Z).Unit
		return a.Center + dir * (a.Radius - 4) + Vector3.new(0, 1.5, 0), b.Center - dir * (b.Radius - 4) + Vector3.new(0, 1.5, 0)
	end
	local land = centers.Landeplatz
	local start = (cliffTop * CFrame.new(0, 1, -11)).Position
	local toLand = Vector3.new(land.Center.X - start.X, 0, land.Center.Z - start.Z).Unit
	ropeBridge(skyFolder, start, land.Center - toLand * (land.Radius - 4) + Vector3.new(0, 1.5, 0), 8)
	for _, pair in ipairs({ { "Landeplatz", "Arena" }, { "Landeplatz", "Schatz" }, { "Arena", "Kristall" }, { "Schatz", "Kristall" } }) do
		local a, b = edge(pair[1], pair[2])
		ropeBridge(skyFolder, a, b, 6)
	end

	-- Schwerer Parkour zum Himmelsturm: Felsnadeln, die aus dem Wolkenmeer aufragen
	do
		local pk = folder("HimmelsturmParkour", skyFolder)
		local kr, tu = centers.Kristall, centers.Turm
		local flatDir = Vector3.new(tu.Center.X - kr.Center.X, 0, tu.Center.Z - kr.Center.Z).Unit
		local side = flatDir:Cross(Vector3.yAxis).Unit
		local s = kr.Center + flatDir * (kr.Radius - 1) + Vector3.new(0, 1.5, 0)
		local e = tu.Center - flatDir * (tu.Radius - 1) + Vector3.new(0, 1.5, 0)
		local n = 15
		local floorY = (B * CFrame.new(0, -110, 0)).Position.Y
		for i = 1, n do
			local k = i / (n + 1)
			local wobble = math.sin(k * math.pi * 2.2) * 13
			local top = s:Lerp(e, k) + side * wobble
			local rest = (i == 5 or i == 10)
			local w = rest and 8 or (i % 3 == 0 and 3.4 or 4.2)
			local depth = top.Y - floorY
			-- Kappe
			block(pk, Vector3.new(w, 1.2, w), CFrame.new(top - Vector3.new(0, 0.6, 0)) * CFrame.Angles(0, i * 0.7, 0), rest and COLORS.Rock[3] or pick(COLORS.Grass), { Studs = true, Name = "ParkourTop" })
			-- Nadel nach unten bis ins Wolkenmeer, unten breiter
			local segs = 3
			for sgi = 1, segs do
				local h = depth / segs
				local ww = w + sgi * 1.6
				block(pk, Vector3.new(ww, h, ww), CFrame.new(top - Vector3.new(0, 1.2 + h * (sgi - 0.5), 0)) * CFrame.Angles(0, i * 0.7 + sgi * 0.3, 0), COLORS.Rock[((i + sgi) % #COLORS.Rock) + 1], { CastShadow = false })
			end
			if rest then
				crystalCluster(pk, top + side * 2.2 + flatDir * 2.2, 0.35, CRYSTAL_COLORS[1], true)
			end
		end
	end

	-- Wer abstürzt, landet wieder am Aussichtspunkt
	do
		local catcher = block(f, Vector3.new(900, 4, 700), B * CFrame.new(0, -125, -330), Color3.new(0, 0, 0), { Transparency = 1, CanCollide = false, CastShadow = false, Name = "FallCatcher" })
		local backTo = cliffTop * CFrame.new(0, 4, 4)
		catcher.Touched:Connect(function(hit)
			local ch = hit.Parent
			local hum = ch and ch:FindFirstChildOfClass("Humanoid")
			local hrp = ch and ch:FindFirstChild("HumanoidRootPart") :: BasePart?
			if hum and hrp then
				hrp.AssemblyLinearVelocity = Vector3.zero
				ch:PivotTo(backTo)
			end
		end)
	end

	-- Status für die Karte
	local status = ReplicatedStorage:FindFirstChild("WorldStatus") or Instance.new("Configuration")
	status.Name = "WorldStatus"
	status:SetAttribute("CanyonX", E.Position.X)
	status:SetAttribute("CanyonZ", E.Position.Z)
	status:SetAttribute("SkyX", land.Center.X)
	status:SetAttribute("SkyZ", land.Center.Z)
	status.Parent = ReplicatedStorage
end

----------------------------------------------------------------------------
-- 4: Biom-Boss-Arenen (Runenring in Bossfarbe am festen Platz)
----------------------------------------------------------------------------
function WorldBuilder.BuildBossArenas()
	local f = folder("BossArenas")
	for _, config in ipairs(Bosses.List) do
		local home = Anchors.BossHome(config.Id, config.Biome)
		local arena = folder("Arena_" .. config.Id, f)
		local ringR = math.min(36, config.ArenaRadius * 0.4)
		local segments = 40
		for i = 0, segments - 1 do
			local a = i / segments * math.pi * 2
			local p = home.Position + Vector3.new(math.cos(a) * ringR, 0, math.sin(a) * ringR)
			local g = Anchors.GroundAt(p.X, p.Z, home.Position.Y + 30)
			local segLen = 2 * math.pi * ringR / segments + 0.3
			block(arena, Vector3.new(3.2, 0.5, segLen), CFrame.new(g + Vector3.new(0, 0.25, 0)) * CFrame.Angles(0, -a, 0), config.Color, { Material = Enum.Material.Neon, CanCollide = false, CanQuery = false, Transparency = 0.15 })
			block(arena, Vector3.new(4.4, 0.4, segLen), CFrame.new(g + Vector3.new(0, 0.1, 0)) * CFrame.Angles(0, -a, 0), Color3.fromRGB(70, 66, 64), { CanCollide = false, CanQuery = false })
		end
		for i = 1, 6 do
			local a = i / 6 * math.pi * 2 + 0.3
			local p = home.Position + Vector3.new(math.cos(a) * (ringR + 10), 0, math.sin(a) * (ringR + 10))
			local g = Anchors.GroundAt(p.X, p.Z, home.Position.Y + 30)
			local h = rng:NextNumber(6, 12)
			block(arena, Vector3.new(3, h, 3), CFrame.new(g + Vector3.new(0, h / 2, 0)), pick(COLORS.Rock), { Studs = true })
			local orb = block(arena, Vector3.new(1.8, 1.8, 1.8), CFrame.new(g + Vector3.new(0, h + 1.5, 0)) * CFrame.Angles(math.rad(45), 0, math.rad(45)), config.Color, { Material = Enum.Material.Neon, CanCollide = false })
			light(orb, config.Color, 14, 1.4)
		end
	end
end


----------------------------------------------------------------------------
-- 6: Fehlende Portal-Ziele automatisch herstellen (nichts von Hand einzurichten)
--   1. Anchor in WorldAnchors vorhanden -> wird genutzt
--   2. Sonst: passender Ort in eurer Map per Name (z. B. "PvPArena", "RankedSpawn")
--   3. Sonst: eigene Arena wird gebaut (mit Rückportal zur Lobby)
----------------------------------------------------------------------------
local function anchorsFolder(): Instance
	local f = Anchors.Folder()
	if not f then
		f = Instance.new("Folder")
		f.Name = World.AnchorFolderName
		f.Parent = workspace
	end
	return f :: Instance
end

local function makeAnchor(name: string, cf: CFrame)
	local a = Instance.new("Part")
	a.Name = name
	a.Anchored = true
	a.CanCollide = false
	a.CanQuery = false
	a.CanTouch = false
	a.Transparency = 1
	a.Size = Vector3.new(4, 1, 4)
	a.CFrame = cf
	a.Parent = anchorsFolder()
	return a
end

local SEARCH_KEYS = {
	Destination_PvP = { "pvparena", "pvpspawn", "pvpmap", "duellarena", "arenaspawn" },
	Destination_Ranked = { "rankedarena", "rankedspawn", "rankedmap" },
	Destination_OpenWorldPvP = { "openworldpvp", "owpvp", "pvpzone" },
}

local function normalize(n: string): string
	return (string.lower(n):gsub("[%s_%-]", ""))
end

local function findExisting(destName: string): BasePart?
	local keys = SEARCH_KEYS[destName]
	if not keys then
		return nil
	end
	for _, key in ipairs(keys) do
		for _, d in ipairs(workspace:GetDescendants()) do
			if d:IsA("BasePart") and not d:IsDescendantOf(root) and not d:IsDescendantOf(anchorsFolder()) and normalize(d.Name):find(key, 1, true) then
				return d
			end
		end
	end
	return nil
end

local buildPortal -- vorwärts deklariert (unten definiert)

local function buildArena(name: string, center: Vector3, color: Color3, title: string)
	local f = folder("Arena_" .. name)
	local size = 150
	block(f, Vector3.new(size, 4, size), CFrame.new(center - Vector3.new(0, 2, 0)), Color3.fromRGB(96, 94, 110), { Studs = true, Name = "Floor" })
	-- Bodenmuster
	for i = -3, 3 do
		block(f, Vector3.new(size - 10, 0.2, 1.2), CFrame.new(center + Vector3.new(0, 0.1, i * 20)), color, { Material = Enum.Material.Neon, CanCollide = false, Transparency = 0.5 })
	end
	block(f, Vector3.new(0.2, 36, 36), CFrame.new(center + Vector3.new(0, 0.12, 0)) * CFrame.Angles(0, 0, math.rad(90)), color, { Shape = Enum.PartType.Cylinder, Material = Enum.Material.Neon, CanCollide = false, Transparency = 0.3 })
	-- Mauern (begehbare Ränder, niemand fällt herunter)
	for side = -1, 1, 2 do
		block(f, Vector3.new(size, 10, 4), CFrame.new(center + Vector3.new(0, 5, side * size / 2)), Color3.fromRGB(70, 68, 84), { Studs = true })
		block(f, Vector3.new(4, 10, size), CFrame.new(center + Vector3.new(side * size / 2, 5, 0)), Color3.fromRGB(70, 68, 84), { Studs = true })
		for k = -1, 1, 2 do
			local corner = center + Vector3.new(side * size / 2, 0, k * size / 2)
			block(f, Vector3.new(8, 22, 8), CFrame.new(corner + Vector3.new(0, 11, 0)), Color3.fromRGB(110, 104, 136), { Studs = true })
			local orb = block(f, Vector3.new(4, 4, 4), CFrame.new(corner + Vector3.new(0, 24, 0)) * CFrame.Angles(math.rad(45), 0, math.rad(45)), color, { Material = Enum.Material.Neon, CanCollide = false })
			light(orb, color, 40, 2)
		end
	end
	-- Unsichtbare Decke gegen Herausspringen
	block(f, Vector3.new(size, 2, size), CFrame.new(center + Vector3.new(0, 60, 0)), Color3.new(1, 1, 1), { Transparency = 1 })
	local spawnCF = CFrame.new(center + Vector3.new(0, 4, size / 2 - 26)) * CFrame.Angles(0, 0, 0)
	-- Rückportal zur Lobby
	buildPortal(f, {
		Id = "Back_" .. name, Label = "ZUR LOBBY", Color = Color3.fromRGB(230, 230, 240), Accent = color,
		Destination = { Type = "Anchor", Name = "Destination_Lobby" },
	}, CFrame.lookAt(center + Vector3.new(0, 0, size / 2 - 8), center))
	local sign = Instance.new("BillboardGui")
	sign.Size = UDim2.fromOffset(360, 80)
	sign.StudsOffsetWorldSpace = Vector3.new(0, 30, 0)
	sign.MaxDistance = 400
	local holder = block(f, Vector3.new(1, 1, 1), CFrame.new(center), color, { Transparency = 1, CanCollide = false })
	sign.Adornee = holder
	sign.Parent = holder
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Size = UDim2.fromScale(1, 1)
	t.Font = Enum.Font.FredokaOne
	t.TextScaled = true
	t.Text = title
	t.TextColor3 = color
	t.Parent = sign
	local st = Instance.new("UIStroke")
	st.Thickness = 4
	st.Parent = t
	return spawnCF
end

local ARENA_SPOTS = {
	Destination_PvP = { Offset = Vector3.new(-600, 700, -2600), Color = Color3.fromRGB(255, 64, 72), Title = "PVP-ARENA" },
	Destination_Ranked = { Offset = Vector3.new(600, 700, -2600), Color = Color3.fromRGB(170, 110, 255), Title = "RANKED-ARENA" },
}

local function ensureDestinations(lobbyCF: CFrame)
	if not Anchors.Get("Destination_Lobby") then
		makeAnchor("Destination_Lobby", lobbyCF)
	end
	for _, spec in ipairs(World.Portals) do
		local dest = spec.Destination
		if dest.Type == "Anchor" and dest.Name ~= "Destination_Canyon" and not Anchors.Get(dest.Name) then
			local existing = findExisting(dest.Name)
			if existing then
				makeAnchor(dest.Name, CFrame.new(existing.Position + Vector3.new(0, existing.Size.Y / 2 + 4, 0)))
			elseif ARENA_SPOTS[dest.Name] then
				local spot = ARENA_SPOTS[dest.Name]
				makeAnchor(dest.Name, buildArena(spec.Id, spot.Offset, spot.Color, spot.Title))
			else
				-- Open World PvP: in die offene Welt (Grasland, etwas abseits vom Zentrum)
				local g = Anchors.GroundAt(140, 140)
				makeAnchor(dest.Name, CFrame.new(g + Vector3.new(0, 4, 0)))
			end
		end
	end
end

----------------------------------------------------------------------------
-- 5: Lobby-Teleporter – einheitlicher Steinportal-Stil, Farben je Modus
----------------------------------------------------------------------------
function buildPortal(parent: Instance, spec, cf: CFrame)
	local m = Instance.new("Model")
	m.Name = "Portal_" .. spec.Id
	local stoneA, stoneB = Color3.fromRGB(88, 84, 110), Color3.fromRGB(110, 104, 136)
	block(m, Vector3.new(18, 2, 10), cf * CFrame.new(0, 1, 0), Color3.fromRGB(70, 66, 90), { Studs = true, Name = "Base" })
	block(m, Vector3.new(14, 0.4, 8), cf * CFrame.new(0, 2.2, 0), spec.Color, { Material = Enum.Material.Neon, CanCollide = false, Transparency = 0.35 })
	-- Säulen aus unregelmäßigen Steinen
	for side = -1, 1, 2 do
		for row = 0, 5 do
			local w = rng:NextNumber(2.6, 3.4)
			block(m, Vector3.new(w, 2.3, 3.2), cf * CFrame.new(side * (6 + rng:NextNumber(-0.3, 0.3)), 3.2 + row * 2.3, 0) * CFrame.Angles(0, 0, rng:NextNumber(-0.05, 0.05)), row % 2 == 0 and stoneA or stoneB)
		end
		-- Felsspitzen unten (wie in der Vorlage)
		for k = 1, 2 do
			block(m, Vector3.new(1.6, 4 + k, 1.6), cf * CFrame.new(side * (8 + k * 1.3), 3 + k * 0.5, 0.5) * CFrame.Angles(0, 0, side * math.rad(-18 - k * 8)), stoneA)
		end
	end
	-- Bogen
	local arcR = 6
	for i = 0, 8 do
		local a = math.pi * i / 8
		block(m, Vector3.new(3, 2.6, 3.2), cf * CFrame.new(math.cos(a) * arcR, 16.6 + math.sin(a) * arcR * 0.8, 0) * CFrame.Angles(0, 0, a - math.pi / 2), i % 2 == 0 and stoneB or stoneA)
	end
	block(m, Vector3.new(3.4, 4, 3.6), cf * CFrame.new(0, 22.8, 0), stoneB, { Name = "Keystone" })
	block(m, Vector3.new(1.4, 1.4, 3.8), cf * CFrame.new(0, 22.8, 0) * CFrame.Angles(0, 0, math.rad(45)), spec.Color, { Material = Enum.Material.Neon })
	-- Portalfläche
	local surface = block(m, Vector3.new(9.4, 13.5, 0.6), cf * CFrame.new(0, 9.4, 0), spec.Color, { Material = Enum.Material.Neon, Transparency = 0.25, CanCollide = false, Name = "Surface" })
	block(m, Vector3.new(0.6, 9.4, 9.4), cf * CFrame.new(0, 16, 0) * CFrame.Angles(0, math.rad(90), 0), spec.Color, { Shape = Enum.PartType.Cylinder, Material = Enum.Material.Neon, Transparency = 0.25, CanCollide = false })
	light(surface, spec.Color, 26, 2.5)
	-- Spiral-Wirbel (dreht sich client-seitig, Tag "PortalSwirl")
	local swirl = Instance.new("Model")
	swirl.Name = "Swirl"
	for k = 1, 28 do
		local t = k / 28
		local a = t * math.pi * 5
		local r = 4.2 * (1 - t * 0.85)
		block(swirl, Vector3.new(0.7, 0.7, 0.4), cf * CFrame.new(math.cos(a) * r, 11 + math.sin(a) * r, -0.5), spec.Accent:Lerp(spec.Color, t), { Material = Enum.Material.Neon, CanCollide = false, CastShadow = false })
	end
	swirl.Parent = m
	CollectionService:AddTag(swirl, "PortalSwirl")
	swirl:SetAttribute("Center", (cf * CFrame.new(0, 11, -0.5)).Position)
	local att = Instance.new("Attachment")
	att.Parent = surface
	local pe = Instance.new("ParticleEmitter")
	pe.Color = ColorSequence.new(spec.Accent, spec.Color)
	pe.Size = NumberSequence.new(0.6, 0)
	pe.Rate = 24
	pe.Lifetime = NumberRange.new(1, 2)
	pe.Speed = NumberRange.new(1, 3)
	pe.SpreadAngle = Vector2.new(180, 180)
	pe.LightEmission = 1
	pe.Parent = att
	-- Beschriftung
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(260, 60)
	bb.StudsOffsetWorldSpace = Vector3.new(0, 15.5, 0)
	bb.MaxDistance = 150
	bb.Adornee = surface
	bb.Parent = m
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.Text = spec.Label
	label.TextColor3 = spec.Accent
	label.Parent = bb
	local st = Instance.new("UIStroke")
	st.Thickness = 3.5
	st.Color = spec.Color:Lerp(Color3.new(0, 0, 0), 0.6)
	st.Parent = label
	-- Teleport-Zone
	local zone = block(m, Vector3.new(9, 12, 3), cf * CFrame.new(0, 8.5, 0), Color3.new(1, 1, 1), { Transparency = 1, CanCollide = false, Name = "Zone" })
	m.PrimaryPart = zone
	m.Parent = parent
	TeleporterService.Register(zone, spec.Destination, { Label = spec.Label, Color = spec.Color })
	return m
end

function WorldBuilder.BuildLobbyPortals()
	local f = folder("LobbyPortals")
	local spawn = workspace:FindFirstChild(World.Lobby.SpawnName, true)
	if not (spawn and spawn:IsA("SpawnLocation")) then
		spawn = nil
		for _, d in ipairs(workspace:GetDescendants()) do
			if d:IsA("SpawnLocation") then
				spawn = d
				break
			end
		end
	end
	local base = spawn and (spawn :: BasePart).CFrame or CFrame.new(0, 0, 0)
	local origin = Vector3.new(base.Position.X, base.Position.Y + (spawn and (spawn :: BasePart).Size.Y / 2 or 0), base.Position.Z)
	local look = Vector3.new(base.LookVector.X, 0, base.LookVector.Z)
	look = look.Magnitude > 0.1 and look.Unit or Vector3.new(0, 0, -1)
	-- Lobby-Rückkehrpunkt: vor dem Spawn, Richtung Portale
	ensureDestinations(CFrame.new(origin + look * 14 + Vector3.new(0, 4, 0)))
	local n = #World.Portals
	for i, spec in ipairs(World.Portals) do
		local anchor = Anchors.Get("PortalSpot_" .. spec.Id)
		local cf
		if anchor then
			cf = anchor.CFrame
		else
			local t = n == 1 and 0 or (i - 1) / (n - 1) - 0.5
			local ang = math.rad(World.Lobby.PortalArcDegrees) * t
			local dir = (CFrame.Angles(0, ang, 0) * look)
			local pos = origin + dir * World.Lobby.PortalArcRadius
			local g = Anchors.GroundAt(pos.X, pos.Z, origin.Y + 40)
			-- Portal schaut zum Spawn (Vorderseite = -Z zeigt zum Spieler)
			cf = CFrame.lookAt(g, Vector3.new(origin.X, g.Y, origin.Z))
		end
		buildPortal(f, spec, cf)
	end
end

function WorldBuilder.Init()
	root = workspace:FindFirstChild("OpenWorldGenerated") or Instance.new("Folder")
	root.Name = "OpenWorldGenerated"
	root.Parent = workspace
	local steps = {
		{ "Lobby-Portale", WorldBuilder.BuildLobbyPortals },
		{ "Boss-Arenen", WorldBuilder.BuildBossArenas },
		{ "Schlucht & Himmelsinseln", WorldBuilder.BuildCanyonAndIslands },
	}
	for _, s in ipairs(steps) do
		local ok, err = pcall(s[2])
		if not ok then
			warn("[WorldBuilder] " .. s[1] .. " fehlgeschlagen:", err)
		end
	end
	return root
end

return WorldBuilder
