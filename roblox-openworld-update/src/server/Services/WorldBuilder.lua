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

local function cloudCluster(parent: Instance, center: Vector3, size: number)
	for _ = 1, 6 do
		local s = Vector3.new(rng:NextNumber(0.5, 1) * size, rng:NextNumber(0.2, 0.35) * size, rng:NextNumber(0.4, 0.8) * size)
		block(parent, s, CFrame.new(center + Vector3.new(rng:NextNumber(-0.6, 0.6) * size, rng:NextNumber(-0.1, 0.15) * size, rng:NextNumber(-0.5, 0.5) * size)),
			Color3.fromRGB(248, 250, 255), { Transparency = 0.15, CanCollide = false, CastShadow = false })
	end
end

-- Hängebrücke (durchhängende Planken + Seile) zwischen zwei Punkten
local function ropeBridge(parent: Instance, a: Vector3, b: Vector3, width: number)
	local f = folder("Bridge", parent)
	local flatDir = Vector3.new(b.X - a.X, 0, b.Z - a.Z)
	local length = (b - a).Magnitude
	local planks = math.floor(length / 2.2)
	local sag = math.min(10, length * 0.06)
	local function pointAt(k: number)
		return a:Lerp(b, k) - Vector3.new(0, math.sin(k * math.pi) * sag, 0)
	end
	for i = 0, planks do
		local k0, k1 = i / planks, math.min(1, (i + 0.9) / planks)
		local p0, p1 = pointAt(k0), pointAt(k1)
		local mid = (p0 + p1) / 2
		local cf = CFrame.lookAt(mid, mid + (p1 - p0))
		block(f, Vector3.new(width, 0.5, (p1 - p0).Magnitude * 0.92), cf, i % 3 == 0 and COLORS.WoodDark or COLORS.Wood)
		if i % 4 == 0 then
			for side = -1, 1, 2 do
				block(f, Vector3.new(0.5, 3.2, 0.5), cf * CFrame.new(side * (width / 2 + 0.2), 1.6, 0), COLORS.WoodDark)
			end
		end
	end
	-- Handseile
	for side = -1, 1, 2 do
		local right = flatDir.Magnitude > 0 and flatDir.Unit:Cross(Vector3.yAxis) or Vector3.xAxis
		for i = 0, planks - 1 do
			local p0 = pointAt(i / planks) + right * side * (width / 2 + 0.2) + Vector3.new(0, 3.1 + math.sin(i / planks * math.pi) * sag * 0.3, 0)
			local p1 = pointAt((i + 1) / planks) + right * side * (width / 2 + 0.2) + Vector3.new(0, 3.1 + math.sin((i + 1) / planks * math.pi) * sag * 0.3, 0)
			block(f, Vector3.new(0.3, 0.3, (p1 - p0).Magnitude), CFrame.lookAt((p0 + p1) / 2, p1), COLORS.Rope, { CanCollide = false })
		end
	end
	return f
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
	-- schwebende Begleitfelsen
	for _ = 1, 5 do
		local ang = rng:NextNumber(0, math.pi * 2)
		local dist = radius + rng:NextNumber(10, 26)
		local p = center + Vector3.new(math.cos(ang) * dist, rng:NextNumber(-25, 8), math.sin(ang) * dist)
		local s = rng:NextNumber(3, 7)
		block(f, Vector3.new(s, s * 0.6, s), CFrame.new(p) * CFrame.Angles(0, ang, rng:NextNumber(-0.2, 0.2)), pick(COLORS.Rock))
		block(f, Vector3.new(s, 1, s), CFrame.new(p + Vector3.new(0, s * 0.3 + 0.5, 0)) * CFrame.Angles(0, ang, 0), COLORS.Grass[1], { Studs = true })
	end
	return f
end

----------------------------------------------------------------------------
-- Truhen (Belohnungen auf den Inseln)
----------------------------------------------------------------------------
local CHEST_REWARDS = {
	{ Type = "Coins", Min = 350, Max = 700 },
	{ Type = "XP", Min = 500, Max = 900 },
}
local CHEST_BONUS = { Type = "Gems", Min = 2, Max = 6 }

local function chest(parent: Instance, id: string, cf: CFrame)
	local m = Instance.new("Model")
	m.Name = "Chest_" .. id
	local base = block(m, Vector3.new(5, 3, 3.4), cf * CFrame.new(0, 1.5, 0), Color3.fromRGB(150, 94, 48), { Name = "Base" })
	block(m, Vector3.new(5.2, 1.6, 3.6), cf * CFrame.new(0, 3.7, 0), Color3.fromRGB(176, 110, 56), { Studs = true, Name = "Lid" })
	for side = -1, 1, 2 do
		block(m, Vector3.new(0.5, 4.8, 3.7), cf * CFrame.new(side * 2.1, 2.4, 0), COLORS.Gold)
	end
	block(m, Vector3.new(1.2, 1.4, 0.4), cf * CFrame.new(0, 2.8, -1.85), COLORS.Gold, { Name = "Lock" })
	local glow = block(m, Vector3.new(4, 0.3, 2.6), cf * CFrame.new(0, 3, 0), Color3.fromRGB(255, 220, 120), { Material = Enum.Material.Neon, CanCollide = false, Name = "Glow" })
	light(glow, Color3.fromRGB(255, 210, 120), 14, 1.6)
	m.PrimaryPart = base
	m:SetAttribute("ChestId", id)
	m.Parent = parent
	CollectionService:AddTag(m, "SkyChest")
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Öffnen"
	prompt.ObjectText = "Himmelstruhe"
	prompt.HoldDuration = 0.8
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	prompt.Parent = base
	prompt.Triggered:Connect(function(player)
		if not chestLimiter:Allow(player) then
			return
		end
		local profile = PlayerData.Get(player)
		if not profile then
			return
		end
		local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not hrp or (hrp.Position - base.Position).Magnitude > 20 then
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
		if i % 3 == 0 then -- Fackeln
			for side = -1, 1, 2 do
				block(walls, Vector3.new(0.8, 6, 0.8), E * CFrame.new(side * 10.5, 3.5, z), COLORS.WoodDark)
				local flame = block(walls, Vector3.new(1.4, 1.4, 1.4), E * CFrame.new(side * 10.5, 7, z), Color3.fromRGB(255, 160, 60), { Material = Enum.Material.Neon, CanCollide = false })
				light(flame, Color3.fromRGB(255, 170, 90), 22, 1.4)
			end
		end
	end

	-- Aussichtspunkt an der Klippe
	local cliffTop = E * CFrame.new(0, 0, -cfg.Length - 10)
	block(f, Vector3.new(40, 2, 22), cliffTop * CFrame.new(0, 0, 0), Color3.fromRGB(170, 164, 156), { Studs = true, Name = "Overlook" })
	for x = -19, 19, 3.8 do
		block(f, Vector3.new(0.8, 3.4, 0.8), cliffTop * CFrame.new(x, 2.7, -10.6), COLORS.WoodDark)
	end
	block(f, Vector3.new(40, 0.6, 0.6), cliffTop * CFrame.new(0, 4.2, -10.6), COLORS.Wood)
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

	-- Serpentinen die Klippe hinunter (an der Klippenwand)
	local drop = cfg.CliffDrop
	local ramps = math.ceil(drop / 18)
	local rampLen = 56
	local wallCF = cliffTop * CFrame.new(0, -drop / 2, -14)
	block(f, Vector3.new(100, drop + 6, 10), wallCF, COLORS.Rock[2], { Name = "CliffFace" })
	local y = -1
	local x = 0
	local dir = 1
	for r = 1, ramps do
		local startPos = cliffTop * CFrame.new(x, y, -24)
		local endX = x + dir * rampLen
		local endY = y - drop / ramps
		local endPos = cliffTop * CFrame.new(endX, endY, -24)
		local mid = (startPos.Position + endPos.Position) / 2
		block(f, Vector3.new(12, 1.2, (endPos.Position - startPos.Position).Magnitude + 1), CFrame.lookAt(mid, endPos.Position), r % 2 == 0 and Color3.fromRGB(166, 160, 152) or Color3.fromRGB(150, 144, 138), { Studs = true, Name = "Ramp" })
		-- Geländer außen
		block(f, Vector3.new(0.6, 2.6, (endPos.Position - startPos.Position).Magnitude), CFrame.lookAt(mid, endPos.Position) * CFrame.new(-dir * 6, 1.6, 0), COLORS.WoodDark)
		-- Wendepodest
		block(f, Vector3.new(16, 1.2, 16), CFrame.new(endPos.Position) * cliffTop.Rotation, Color3.fromRGB(176, 170, 160), { Studs = true, Name = "Landing" })
		x, y, dir = endX, endY, -dir
		if r == 1 then
			-- Verbindung Aussichtspunkt -> erste Rampe
			block(f, Vector3.new(12, 1.2, 16), cliffTop * CFrame.new(0, -0.5, -16), Color3.fromRGB(176, 170, 160), { Studs = true })
		end
	end
	local bottom = (cliffTop * CFrame.new(x, y, -24)).Position
	local B = CFrame.new(bottom) * cliffTop.Rotation

	-- Startplattform + Wolkenmeer
	block(f, Vector3.new(24, 2, 24), B * CFrame.new(0, -1, -14), Color3.fromRGB(176, 170, 160), { Studs = true, Name = "LaunchPad" })
	for _ = 1, 14 do
		cloudCluster(f, (B * CFrame.new(rng:NextNumber(-220, 220), -90 + rng:NextNumber(-20, 10), rng:NextNumber(-420, 20))).Position, rng:NextNumber(30, 60))
	end

	-- Inseln (Position relativ zur Startplattform, -Z = weiter weg)
	local islands = {
		{ Id = "Landeplatz", Offset = Vector3.new(0, -6, -90), Radius = 30 },
		{ Id = "Arena", Offset = Vector3.new(-115, 8, -200), Radius = 46 },
		{ Id = "Schatz", Offset = Vector3.new(115, 22, -190), Radius = 28 },
		{ Id = "Kristall", Offset = Vector3.new(0, 42, -300), Radius = 24 },
		{ Id = "Turm", Offset = Vector3.new(-70, 66, -380), Radius = 20 },
	}
	local centers = {}
	local skyFolder = folder("SkyIslands", f)
	for _, spec in ipairs(islands) do
		local c = (B * CFrame.new(spec.Offset)).Position
		centers[spec.Id] = { Center = c, Radius = spec.Radius }
		local isl = island(skyFolder, "Island_" .. spec.Id, c, spec.Radius)
		-- Wasserfall an der Außenkante
		local ang = rng:NextNumber(0, math.pi * 2)
		local outward = Vector3.new(math.cos(ang), 0, math.sin(ang))
		waterfall(isl, c + outward * (spec.Radius - 4) + Vector3.new(0, 1.6, 0), outward, 70)
		if spec.Id == "Landeplatz" then
			voxelTree(isl, c + Vector3.new(-14, 1.5, 6), 1)
			ruinArch(isl, CFrame.new(c + Vector3.new(10, 1.5, -8)), 10, 10)
		elseif spec.Id == "Arena" then
			-- Kampfplattform + Runenring + Säulen; Boss-Platz für spätere Himmelsbosse
			block(isl, Vector3.new(1.2, 60, 60), CFrame.new(c + Vector3.new(0, 1.7, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(176, 172, 166), { Shape = Enum.PartType.Cylinder, Name = "ArenaFloor" })
			block(isl, Vector3.new(1.3, 52, 52), CFrame.new(c + Vector3.new(0, 1.8, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(120, 170, 255), { Shape = Enum.PartType.Cylinder, Material = Enum.Material.Neon, Transparency = 0.6, CanCollide = false })
			block(isl, Vector3.new(1.4, 48, 48), CFrame.new(c + Vector3.new(0, 1.85, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(176, 172, 166), { Shape = Enum.PartType.Cylinder, CanCollide = false })
			for i = 1, 8 do
				local a = i / 8 * math.pi * 2
				local p = c + Vector3.new(math.cos(a) * 34, 1.5, math.sin(a) * 34)
				local h = rng:NextNumber(8, 16)
				block(isl, Vector3.new(3.4, h, 3.4), CFrame.new(p + Vector3.new(0, h / 2, 0)), pick(COLORS.Rock))
				local crystal = block(isl, Vector3.new(1.6, 3, 1.6), CFrame.new(p + Vector3.new(0, h + 1.6, 0)) * CFrame.Angles(0, a, math.rad(10)), Color3.fromRGB(140, 190, 255), { Material = Enum.Material.Neon, CanCollide = false })
				light(crystal, Color3.fromRGB(140, 190, 255), 12, 1.2)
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
				chest(isl, "Sky_Schatz_" .. i, CFrame.new(c + Vector3.new(math.cos(a) * 10, 1.5, math.sin(a) * 10)) * CFrame.Angles(0, -a + math.pi / 2, 0))
			end
			voxelTree(isl, c + Vector3.new(0, 1.5, 0), 0.9)
		elseif spec.Id == "Kristall" then
			for i = 1, 9 do
				local a = rng:NextNumber(0, math.pi * 2)
				local d = rng:NextNumber(4, spec.Radius - 5)
				local h = rng:NextNumber(4, 11)
				local cr = block(isl, Vector3.new(2, h, 2), CFrame.new(c + Vector3.new(math.cos(a) * d, 1.5 + h / 2, math.sin(a) * d)) * CFrame.Angles(rng:NextNumber(-0.3, 0.3), a, rng:NextNumber(-0.3, 0.3)),
					i % 2 == 0 and Color3.fromRGB(120, 230, 255) or Color3.fromRGB(170, 140, 255), { Material = Enum.Material.Glass, Transparency = 0.2 })
				if i % 3 == 0 then
					light(cr, cr.Color, 16, 1.5)
				end
			end
			chest(isl, "Sky_Kristall_1", CFrame.new(c + Vector3.new(6, 1.5, 0)))
			chest(isl, "Sky_Kristall_2", CFrame.new(c + Vector3.new(-6, 1.5, 4)) * CFrame.Angles(0, math.pi, 0))
		elseif spec.Id == "Turm" then
			for level = 0, 6 do
				for k = 0, 7 do
					if not (level < 2 and k == 0) and rng:NextNumber() > 0.08 + level * 0.05 then
						local a = k / 8 * math.pi * 2
						block(isl, Vector3.new(3.4, 3, 3.4), CFrame.new(c + Vector3.new(math.cos(a) * 6, 3 + level * 3, math.sin(a) * 6)) * CFrame.Angles(0, -a, 0), pick(COLORS.Rock), { Studs = level == 6 })
					end
				end
			end
			chest(isl, "Sky_Turm_1", CFrame.new(c + Vector3.new(0, 1.5, 0)))
		end
	end
	-- Brücken
	local function edge(fromId: string, toId: string)
		local a, b = centers[fromId], centers[toId]
		local dir = Vector3.new(b.Center.X - a.Center.X, 0, b.Center.Z - a.Center.Z).Unit
		return a.Center + dir * (a.Radius - 3) + Vector3.new(0, 1.6, 0), b.Center - dir * (b.Radius - 3) + Vector3.new(0, 1.6, 0)
	end
	local pad = (B * CFrame.new(0, 0, -26)).Position
	local land = centers.Landeplatz
	local toLand = Vector3.new(land.Center.X - pad.X, 0, land.Center.Z - pad.Z).Unit
	ropeBridge(skyFolder, pad, land.Center - toLand * (land.Radius - 3) + Vector3.new(0, 1.6, 0), 7)
	for _, pair in ipairs({ { "Landeplatz", "Arena" }, { "Landeplatz", "Schatz" }, { "Arena", "Kristall" }, { "Schatz", "Kristall" }, { "Kristall", "Turm" } }) do
		local a, b = edge(pair[1], pair[2])
		ropeBridge(skyFolder, a, b, 6)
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
