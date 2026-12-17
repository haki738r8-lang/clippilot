--[[
	BossArena.lua – Sucht für jeden Boss einen FLACHEN, freien Kampfplatz in der
	Nähe seines Spawn-Ankers (kein Berg, kein Wasser, keine Bäume) und ebnet
	den Boden dort sanft ein. Läuft einmal, nachdem eure Offene Welt erzeugt ist.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Bosses = require(ReplicatedStorage.Shared.Config.Bosses)
local Anchors = require(script.Parent.Parent.Util.Anchors)

local BossArena = {}

local RING = 30 -- Prüf-Radius (Kampffläche)
local FLAT = 44 -- eingeebneter Radius (Arena-Plattform 34 + Rand)
local SEARCH = 420 -- Suchradius um den Anker
local STEP = 28

local terrainParams = RaycastParams.new()
terrainParams.FilterType = Enum.RaycastFilterType.Include
terrainParams.FilterDescendantsInstances = { workspace.Terrain }
terrainParams.IgnoreWater = false

local function ground(x: number, z: number): (number?, Enum.Material?)
	local hit = workspace:Raycast(Vector3.new(x, 1600, z), Vector3.new(0, -3200, 0), terrainParams)
	if not hit then
		return nil, nil
	end
	return hit.Position.Y, hit.Material
end

local BAD = {
	[Enum.Material.Water] = true,
	[Enum.Material.Air] = true,
	[Enum.Material.Ice] = true,
	[Enum.Material.Glacier] = true,
}

-- Bewertet einen Platz: kleiner = besser (Höhenunterschied + Hindernisse)
local function score(x: number, z: number, wantMat: Enum.Material?): (number?, number?, Enum.Material?)
	local cy, cm = ground(x, z)
	if not cy or BAD[cm :: any] then
		return nil
	end
	local lo, hi, sum, n = cy, cy, cy, 1
	for ring = 1, 2 do
		local r = RING * ring / 2
		local count = ring == 1 and 6 or 12
		for i = 1, count do
			local a = (i / count) * math.pi * 2
			local y, m = ground(x + math.cos(a) * r, z + math.sin(a) * r)
			if not y or BAD[m :: any] then
				return nil
			end
			lo = math.min(lo, y)
			hi = math.max(hi, y)
			sum += y
			n += 1
		end
	end
	local avg = sum / n
	local s = hi - lo
	if wantMat and cm ~= wantMat then
		s += 3
	end
	-- Hindernisse (Bäume, Felsen, Häuser) auf der Fläche
	local ov = OverlapParams.new()
	ov.FilterType = Enum.RaycastFilterType.Exclude
	ov.FilterDescendantsInstances = { workspace.Terrain, Anchors.Folder() or workspace.Terrain }
	ov.MaxParts = 40
	local parts = workspace:GetPartBoundsInBox(CFrame.new(x, avg + 14, z), Vector3.new(RING * 2, 26, RING * 2), ov)
	s += #parts * 1.5
	return s, avg, cm
end

local function prepare(config)
	local anchor = Anchors.Get("BossSpawn_" .. config.Id)
	if not anchor then
		return
	end
	local ax, az = anchor.Position.X, anchor.Position.Z
	local _, wantMat = ground(ax, az)
	if BAD[wantMat :: any] then
		wantMat = nil
	end
	local best, bx, bz, by, bm = math.huge, ax, az, nil, nil
	local steps = math.floor(SEARCH / STEP)
	for ix = -steps, steps do
		for iz = -steps, steps do
			local dx, dz = ix * STEP, iz * STEP
			local d = math.sqrt(dx * dx + dz * dz)
			if d <= SEARCH then
				local s, avg, m = score(ax + dx, az + dz, wantMat)
				if s then
					s += d * 0.004
					if s < best then
						best, bx, bz, by, bm = s, ax + dx, az + dz, avg, m
					end
				end
			end
		end
		if ix % 4 == 0 then
			task.wait()
		end
	end
	if not by then
		return
	end
	local mat = bm or wantMat or Enum.Material.Ground
	local t = workspace.Terrain
	-- Fläche einebnen: Luft darüber, fester Boden darunter, weicher Rand
	t:FillCylinder(CFrame.new(bx, by + 30, bz), 60, FLAT, Enum.Material.Air)
	t:FillCylinder(CFrame.new(bx, by - 5, bz), 10, FLAT, mat)
	t:FillCylinder(CFrame.new(bx, by - 2.5, bz), 5, FLAT + 8, mat)
	anchor.Position = Vector3.new(bx, by + 3, bz)
	-- eigene, thematische Kampf-Arena auf dem eingeebneten Platz
	local ok, err = pcall(buildArena, config, Vector3.new(bx, by, bz))
	if not ok then
		warn("[OpenWorldUpdate] Arena-Bau " .. config.Id .. ": " .. tostring(err))
	end
	print(string.format("[OpenWorldUpdate] Boss-Arena %s: flacher Platz bei (%.0f, %.0f, %.0f), Unebenheit %.1f", config.Id, bx, by, bz, best))
end


----------------------------------------------------------------------------
-- Eigene Kampf-Arena je Boss (thematisch): runder Steinboden aus Noppenplatten,
-- leuchtender Runenkreis in der Mitte, Säulen/Totems mit Feuer, Deko am Rand.
-- Alles verankert; nur Boden + Säulen haben Kollision.
----------------------------------------------------------------------------
local THEMES = {
	PyrocladCrusher = {
		base = Color3.fromRGB(30, 26, 32), tiles = { Color3.fromRGB(58, 52, 62), Color3.fromRGB(46, 42, 50), Color3.fromRGB(70, 62, 72) },
		glow = Color3.fromRGB(255, 120, 30), glow2 = Color3.fromRGB(255, 200, 70), mat = Enum.Material.Basalt,
		pillar = Color3.fromRGB(40, 36, 44), cap = Color3.fromRGB(255, 120, 30), edge = "lava", pillars = 6,
	},
	DuneshardWarden = {
		base = Color3.fromRGB(176, 142, 92), tiles = { Color3.fromRGB(214, 180, 122), Color3.fromRGB(226, 196, 140), Color3.fromRGB(198, 164, 108) },
		glow = Color3.fromRGB(40, 232, 208), glow2 = Color3.fromRGB(236, 184, 52), mat = Enum.Material.Sandstone,
		pillar = Color3.fromRGB(220, 188, 130), cap = Color3.fromRGB(236, 184, 52), edge = "ruins", pillars = 8,
	},
	QuetzalstoneWarden = {
		base = Color3.fromRGB(96, 100, 98), tiles = { Color3.fromRGB(150, 154, 150), Color3.fromRGB(132, 136, 134), Color3.fromRGB(166, 170, 166) },
		glow = Color3.fromRGB(40, 210, 190), glow2 = Color3.fromRGB(216, 168, 70), mat = Enum.Material.Slate,
		pillar = Color3.fromRGB(140, 144, 140), cap = Color3.fromRGB(216, 168, 70), edge = "temple", pillars = 4,
	},
}

local function part(parent: Instance, size: Vector3, cf: CFrame, color: Color3, props: { [string]: any }?)
	local p = Instance.new("Part")
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CanCollide = false
	p.CanTouch = false
	p.CastShadow = size.Magnitude > 4
	if props then
		for k, v in pairs(props) do
			(p :: any)[k] = v
		end
	end
	p.Parent = parent
	return p
end

local function neon(parent, size, cf, color)
	return part(parent, size, cf, color, { Material = Enum.Material.Neon, CastShadow = false })
end

local function buildArena(config, center: Vector3)
	local th = THEMES[config.Id]
	if not th then
		return
	end
	local root = workspace:FindFirstChild("BossArenen") or Instance.new("Folder")
	root.Name = "BossArenen"
	root.Parent = workspace
	local old = root:FindFirstChild(config.Id)
	if old then
		old:Destroy()
	end
	local m = Instance.new("Model")
	m.Name = config.Id
	local rng = Random.new(#config.Id * 977)
	local y0 = center.Y + 0.1 -- Oberkante Boden
	local R = 34

	-- Unterbau + Bodenring aus Noppenplatten (4 Ringe)
	part(m, Vector3.new(2, (R + 2) * 2, (R + 2) * 2), CFrame.new(center.X, y0 - 1.6, center.Z) * CFrame.Angles(0, 0, math.rad(90)), th.base,
		{ Shape = Enum.PartType.Cylinder, CanCollide = true, Material = th.mat })
	local rings = { { 8, 14.5 }, { 14.5, 21 }, { 21, 27.5 }, { 27.5, R } }
	for ri, rr in ipairs(rings) do
		local mid = (rr[1] + rr[2]) / 2
		local depth = rr[2] - rr[1] - 0.35
		local n = math.max(8, math.floor(2 * math.pi * mid / 6.2))
		for k = 1, n do
			local a = (k / n) * math.pi * 2 + (ri % 2) * (math.pi / n)
			local w = 2 * math.pi * mid / n - 0.35
			local col = th.tiles[rng:NextInteger(1, #th.tiles)]
			local cf = CFrame.new(center.X + math.cos(a) * mid, y0 - 0.35, center.Z + math.sin(a) * mid) * CFrame.Angles(0, -a + math.pi / 2, 0)
			part(m, Vector3.new(w, 0.7, depth), cf, col, { CanCollide = true, Material = th.mat, TopSurface = Enum.SurfaceType.Studs })
			-- glühende Risse (Vulkan) bzw. Fugen-Einlagen
			if th.edge == "lava" and rng:NextNumber() < 0.28 then
				neon(m, Vector3.new(0.35, 0.12, depth * rng:NextNumber(0.5, 0.95)), cf * CFrame.new(w / 2 + 0.17, 0.32, 0), th.glow)
			elseif th.edge == "temple" and rng:NextNumber() < 0.22 then
				part(m, Vector3.new(w * 0.7, 0.18, depth * 0.5), cf * CFrame.new(0, 0.42, 0), Color3.fromRGB(70, 140, 70), { Material = Enum.Material.Grass })
			end
		end
	end
	-- Runenkreis in der Mitte (Mitte + 2 Leuchtringe + 8 Runen-Balken)
	part(m, Vector3.new(0.8, 16, 16), CFrame.new(center.X, y0 - 0.4, center.Z) * CFrame.Angles(0, 0, math.rad(90)), th.tiles[3],
		{ Shape = Enum.PartType.Cylinder, CanCollide = true, Material = th.mat })
	for i, rad in ipairs({ 7.2, 4.4 }) do
		local seg = 32
		for k = 1, seg do
			local a = (k / seg) * math.pi * 2
			local w = 2 * math.pi * rad / seg + 0.05
			neon(m, Vector3.new(w, 0.14, 0.45), CFrame.new(center.X + math.cos(a) * rad, y0 + 0.02, center.Z + math.sin(a) * rad) * CFrame.Angles(0, -a + math.pi / 2, 0), i == 1 and th.glow or th.glow2)
		end
	end
	for k = 1, 8 do
		local a = k / 8 * math.pi * 2
		neon(m, Vector3.new(0.4, 0.14, 2.2), CFrame.new(center.X + math.cos(a) * 5.8, y0 + 0.02, center.Z + math.sin(a) * 5.8) * CFrame.Angles(0, -a, 0), th.glow2)
	end
	local light = part(m, Vector3.new(1, 1, 1), CFrame.new(center.X, y0 + 2, center.Z), th.glow, { Transparency = 1 })
	local pl = Instance.new("PointLight")
	pl.Color = th.glow
	pl.Range = 26
	pl.Brightness = 1.6
	pl.Parent = light

	-- Säulen / Totems am Rand mit Feuer
	for k = 1, th.pillars do
		local a = (k / th.pillars) * math.pi * 2 + math.pi / th.pillars
		local px, pz = center.X + math.cos(a) * (R - 2.5), center.Z + math.sin(a) * (R - 2.5)
		local face = CFrame.new(px, y0, pz) * CFrame.Angles(0, -a - math.pi / 2, 0)
		local h = th.edge == "ruins" and (k % 3 == 0 and 5 + rng:NextNumber(0, 3) or 12) or (th.edge == "temple" and 15 or 11)
		part(m, Vector3.new(4.6, 1.4, 4.6), face * CFrame.new(0, 0.7, 0), th.tiles[2], { CanCollide = true, Material = th.mat, TopSurface = Enum.SurfaceType.Studs })
		part(m, Vector3.new(3.2, h, 3.2), face * CFrame.new(0, 1.4 + h / 2, 0), th.pillar, { CanCollide = true, Material = th.mat })
		for b = 1, math.floor(h / 3) do -- Rillen/Bänder
			part(m, Vector3.new(3.5, 0.35, 3.5), face * CFrame.new(0, 1.4 + b * 3, 0), th.base, { Material = th.mat })
		end
		local top = face * CFrame.new(0, 1.4 + h, 0)
		if th.edge == "ruins" and h < 10 then
			-- abgebrochene Säule: schräge Bruchkante + Brocken am Boden
			part(m, Vector3.new(3.4, 1, 3.4), top * CFrame.Angles(0.3, 0, 0.2), th.pillar, { Material = th.mat })
			for _ = 1, 3 do
				local s = rng:NextNumber(1, 2)
				part(m, Vector3.new(s, s, s), face * CFrame.new(rng:NextNumber(-4, 4), s / 2, rng:NextNumber(2, 5)) * CFrame.Angles(rng:NextNumber(0, 1), rng:NextNumber(0, 3), 0), th.pillar, { Material = th.mat })
			end
		else
			part(m, Vector3.new(4.4, 1.4, 4.4), top * CFrame.new(0, 0.7, 0), th.cap, { Material = th.edge == "lava" and Enum.Material.Basalt or Enum.Material.Metal, TopSurface = Enum.SurfaceType.Studs })
			-- Feuerschale
			part(m, Vector3.new(3, 0.8, 3), top * CFrame.new(0, 1.8, 0), th.base, { Material = th.mat })
			local fireBase = neon(m, Vector3.new(2.2, 0.4, 2.2), top * CFrame.new(0, 2.3, 0), th.edge == "lava" and th.glow or (th.edge == "temple" and th.glow or Color3.fromRGB(255, 170, 60)))
			local fire = Instance.new("Fire")
			fire.Size = 6
			fire.Heat = 12
			fire.Color = th.edge == "ruins" and Color3.fromRGB(40, 220, 200) or Color3.fromRGB(255, 130, 40)
			fire.SecondaryColor = th.edge == "ruins" and Color3.fromRGB(200, 255, 240) or Color3.fromRGB(255, 220, 90)
			fire.Parent = fireBase
			local l = Instance.new("PointLight")
			l.Color = fire.Color
			l.Range = 18
			l.Brightness = 1.4
			l.Parent = fireBase
		end
		-- thematische Front-Deko
		if th.edge == "temple" then
			-- Federschlangen-Kopf am Totem (Gold, türkise Augen, rote Zunge) + Federn
			local head = face * CFrame.new(0, 1.4 + h * 0.62, -2)
			part(m, Vector3.new(3, 2.4, 2.6), head, th.cap, { Material = Enum.Material.Metal })
			part(m, Vector3.new(2.4, 1.2, 1.6), head * CFrame.new(0, -0.5, -1.9), th.cap, { Material = Enum.Material.Metal })
			neon(m, Vector3.new(0.5, 0.4, 0.3), head * CFrame.new(-0.8, 0.5, -1.35), th.glow)
			neon(m, Vector3.new(0.5, 0.4, 0.3), head * CFrame.new(0.8, 0.5, -1.35), th.glow)
			part(m, Vector3.new(0.4, 0.2, 1.4), head * CFrame.new(0, -1.1, -2.9), Color3.fromRGB(214, 92, 62))
			for f = -2, 2 do
				local col = ({ Color3.fromRGB(40, 196, 184), Color3.fromRGB(44, 118, 210), Color3.fromRGB(56, 172, 96) })[(f + 3) % 3 + 1]
				part(m, Vector3.new(0.8, 3.4, 0.3), head * CFrame.new(f * 0.75, 2.4, 0.6) * CFrame.Angles(-0.3, 0, f * 0.25), col)
			end
		elseif th.edge == "ruins" and h >= 10 then
			-- Gold-Kapitell mit türkisem Juwel
			neon(m, Vector3.new(1.2, 1.4, 0.3), face * CFrame.new(0, 1.4 + h * 0.7, -1.7), th.glow)
			part(m, Vector3.new(2, 2.2, 0.25), face * CFrame.new(0, 1.4 + h * 0.7, -1.62), th.cap, { Material = Enum.Material.Metal })
		elseif th.edge == "lava" then
			-- Lavastrom an der Säule
			neon(m, Vector3.new(0.6, h * 0.8, 0.3), face * CFrame.new(0.7, 1.4 + h * 0.45, -1.62), th.glow)
		end
	end

	-- Rand-Thema
	if th.edge == "lava" then
		-- Lavagraben rund um die Arena mit Obsidian-Brocken
		local seg = 40
		for k = 1, seg do
			local a = (k / seg) * math.pi * 2
			local w = 2 * math.pi * (R + 2.5) / seg + 0.3
			neon(m, Vector3.new(w, 0.5, 3.4), CFrame.new(center.X + math.cos(a) * (R + 2.6), y0 - 0.6, center.Z + math.sin(a) * (R + 2.6)) * CFrame.Angles(0, -a + math.pi / 2, 0), k % 3 == 0 and th.glow2 or th.glow)
			if k % 4 == 0 then
				local s = rng:NextNumber(1.5, 3)
				part(m, Vector3.new(s, s * 1.4, s), CFrame.new(center.X + math.cos(a) * (R + 5), y0 + s * 0.5, center.Z + math.sin(a) * (R + 5)) * CFrame.Angles(0.2, a, 0.15), th.pillar, { Material = Enum.Material.Basalt, CanCollide = true })
			end
		end
	elseif th.edge == "ruins" then
		for k = 1, 18 do -- Sandverwehungen
			local a = rng:NextNumber(0, math.pi * 2)
			local r = rng:NextNumber(R - 6, R + 3)
			local s = rng:NextNumber(3, 6)
			part(m, Vector3.new(s * 1.6, s * 0.35, s), CFrame.new(center.X + math.cos(a) * r, y0, center.Z + math.sin(a) * r) * CFrame.Angles(0, a, 0), th.tiles[2], { Material = Enum.Material.Sand })
		end
	elseif th.edge == "temple" then
		-- zwei Stufen um die Plattform herum (Tempel-Sockel)
		for step = 1, 2 do
			local rr = R + step * 2.4
			local seg = 44
			for k = 1, seg do
				local a = (k / seg) * math.pi * 2
				local w = 2 * math.pi * rr / seg + 0.3
				part(m, Vector3.new(w, 1.2, 2.6), CFrame.new(center.X + math.cos(a) * rr, y0 - 0.6 - step * 1.1, center.Z + math.sin(a) * rr) * CFrame.Angles(0, -a + math.pi / 2, 0),
					th.tiles[(k + step) % 3 + 1], { CanCollide = true, Material = th.mat, TopSurface = Enum.SurfaceType.Studs })
			end
		end
	end

	-- Partikel über der Fläche (Glut / Sand / Glühwürmchen)
	local emitPart = part(m, Vector3.new(R * 1.8, 1, R * 1.8), CFrame.new(center.X, y0 + 1, center.Z), th.glow, { Transparency = 1 })
	local e = Instance.new("ParticleEmitter")
	e.Shape = Enum.ParticleEmitterShape.Box
	e.Rate = 14
	e.Lifetime = NumberRange.new(3, 6)
	e.Speed = NumberRange.new(1, 3)
	e.EmissionDirection = Enum.NormalId.Top
	e.Size = NumberSequence.new(0.35, 0)
	e.LightEmission = 1
	e.Color = ColorSequence.new(th.glow2, th.glow)
	e.Transparency = NumberSequence.new(0.1, 1)
	e.Acceleration = Vector3.new(0, th.edge == "lava" and 2 or 0.5, 0)
	e.Parent = emitPart

	pcall(function()
		m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	end)
	m.Parent = root
end

function BossArena.Prepare()
	for _, config in ipairs(Bosses.List) do
		local ok, err = pcall(prepare, config)
		if not ok then
			warn("[OpenWorldUpdate] Boss-Arena " .. config.Id .. ": " .. tostring(err))
		end
	end
end

return BossArena
