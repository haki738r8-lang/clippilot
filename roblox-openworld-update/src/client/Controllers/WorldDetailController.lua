--!nonstrict
--[[
	WorldDetailController – mehr Detail in der Open World (nur auf dem Client, kein Einfluss auf Hitboxen)

	* Gras-Büschel, Blumen, Kiesel, Farn und Sand-Halme werden um den Spieler herum auf
	  passende Böden (Terrain + Teile mit Gras/Sand/Erde/Fels) gestreut – je Biom eigene Farben.
	  Gebaut in 16er-Zellen, deterministisch (gleiche Stelle = gleiche Deko), weit weg wird abgebaut.
	  Alles ohne Kollision, ohne Raycast-Treffer, ohne Schatten -> kein Lag, keine Hindernisse.
	* Bessere Licht-Werte (Future-Licht voll ausnutzen): klare, kräftige Farben ohne Farbstich,
	  weicheres Licht, weniger milchiger Dunst.
]]

local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")
local UserInputService = game:GetService("UserInputService")

local WorldDetailController = {}

local player = Players.LocalPlayer
local CELL = 16
local MOBIL = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
local RADIUS = MOBIL and 48 or 80
local PER_CELL = MOBIL and 5 or 11

local M = Enum.Material
-- Boden -> Deko-Satz
local SETS = {
	[M.Grass] = { kind = "gras", c1 = Color3.fromRGB(88, 158, 62), c2 = Color3.fromRGB(132, 196, 80), blumen = true },
	[M.LeafyGrass] = { kind = "gras", c1 = Color3.fromRGB(70, 136, 58), c2 = Color3.fromRGB(110, 170, 70), blumen = true, farn = true },
	[M.Ground] = { kind = "erde", c1 = Color3.fromRGB(110, 92, 64), c2 = Color3.fromRGB(96, 128, 60) },
	[M.Mud] = { kind = "erde", c1 = Color3.fromRGB(86, 70, 52), c2 = Color3.fromRGB(80, 108, 54) },
	[M.Sand] = { kind = "sand", c1 = Color3.fromRGB(214, 190, 132), c2 = Color3.fromRGB(176, 168, 98) },
	[M.Sandstone] = { kind = "sand", c1 = Color3.fromRGB(196, 160, 110), c2 = Color3.fromRGB(170, 150, 96) },
	[M.Rock] = { kind = "fels", c1 = Color3.fromRGB(120, 118, 114), c2 = Color3.fromRGB(96, 120, 72) },
	[M.Slate] = { kind = "fels", c1 = Color3.fromRGB(98, 100, 104), c2 = Color3.fromRGB(86, 110, 70) },
	[M.Snow] = { kind = "schnee", c1 = Color3.fromRGB(235, 242, 250), c2 = Color3.fromRGB(170, 200, 230) },
	[M.Basalt] = { kind = "lava", c1 = Color3.fromRGB(52, 48, 48), c2 = Color3.fromRGB(255, 110, 40) },
	[M.CrackedLava] = { kind = "lava", c1 = Color3.fromRGB(60, 50, 46), c2 = Color3.fromRGB(255, 120, 40) },
}
local BLUMEN = {
	Color3.fromRGB(255, 236, 110), Color3.fromRGB(255, 120, 160), Color3.fromRGB(190, 140, 255),
	Color3.fromRGB(255, 255, 255), Color3.fromRGB(120, 200, 255), Color3.fromRGB(255, 150, 70),
}

local root: Folder
local cells = {}
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.IgnoreWater = true

local function part(size, cf, color, mat, shape)
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Massless = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = mat or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if shape then p.Shape = shape end
	return p
end

-- ein Büschel: 3 schräge Halme (zwei Farbtöne)
local function grasBueschel(parent, pos, up, set, rng, h)
	local _ = up
	local cf0 = CFrame.new(pos)
	for i = 1, 3 do
		local hh = h * (0.7 + rng:NextNumber() * 0.6)
		local rot = CFrame.Angles(0, (i / 3) * math.pi * 2 + rng:NextNumber(), 0) * CFrame.Angles(math.rad(10 + rng:NextNumber() * 18), 0, 0)
		local cf = cf0 * rot * CFrame.new(0, hh / 2, 0)
		local col = set.c1:Lerp(set.c2, rng:NextNumber())
		part(Vector3.new(0.16, hh, 0.05), cf, col).Parent = parent
	end
end

local function blume(parent, pos, rng)
	local h = 0.8 + rng:NextNumber() * 0.7
	local col = BLUMEN[rng:NextInteger(1, #BLUMEN)]
	part(Vector3.new(0.08, h, 0.08), CFrame.new(pos + Vector3.new(0, h / 2, 0)), Color3.fromRGB(70, 140, 60)).Parent = parent
	local kopf = part(Vector3.new(0.42, 0.14, 0.42), CFrame.new(pos + Vector3.new(0, h, 0)) * CFrame.Angles(0, rng:NextNumber() * 6, 0), col, Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
	kopf.Size = Vector3.new(0.12, 0.46, 0.46)
	kopf.CFrame = CFrame.new(pos + Vector3.new(0, h, 0)) * CFrame.Angles(0, 0, math.pi / 2)
	kopf.Parent = parent
	part(Vector3.new(0.16, 0.16, 0.16), CFrame.new(pos + Vector3.new(0, h + 0.06, 0)), Color3.fromRGB(255, 210, 60), Enum.Material.SmoothPlastic, Enum.PartType.Ball).Parent = parent
end

local function kiesel(parent, pos, up, col, rng, groesse)
	local s = groesse * (0.6 + rng:NextNumber() * 0.8)
	local cf = CFrame.new(pos + up * (s * 0.18)) * CFrame.Angles(rng:NextNumber() * 0.6, rng:NextNumber() * 6, rng:NextNumber() * 0.6)
	part(Vector3.new(s, s * 0.55, s * 0.8), cf, col:Lerp(Color3.new(0, 0, 0), rng:NextNumber() * 0.25), Enum.Material.Slate).Parent = parent
end

local function farn(parent, pos, col, rng)
	for i = 1, 5 do
		local a = (i / 5) * math.pi * 2 + rng:NextNumber()
		local cf = CFrame.new(pos) * CFrame.Angles(0, a, 0) * CFrame.Angles(math.rad(-55), 0, 0) * CFrame.new(0, 0.9, 0)
		part(Vector3.new(0.5, 1.8, 0.05), cf, col:Lerp(Color3.new(0.1, 0.3, 0.05), rng:NextNumber() * 0.3), Enum.Material.Grass).Parent = parent
	end
end

local function glut(parent, pos, col)
	local p = part(Vector3.new(0.5, 0.12, 0.5), CFrame.new(pos + Vector3.new(0, 0.05, 0)), col, Enum.Material.Neon)
	p.Parent = parent
end

local function buildCell(cx, cz)
	local key = cx .. "," .. cz
	if cells[key] then return end
	local m = Instance.new("Folder")
	m.Name = key
	cells[key] = m
	local rng = Random.new(bit32.bxor((cx * 73856093) % 4294967296, (cz * 19349663) % 4294967296))
	local ex = { root }
	local ch = player.Character
	if ch then table.insert(ex, ch) end
	params.FilterDescendantsInstances = ex
	for _ = 1, PER_CELL do
		local x = (cx + rng:NextNumber()) * CELL
		local z = (cz + rng:NextNumber()) * CELL
		local origin = Vector3.new(x, 900, z)
		local hit = workspace:Raycast(origin, Vector3.new(0, -1400, 0), params)
		if hit and hit.Normal.Y > 0.72 then
			local inst = hit.Instance
			local okInst = inst == workspace.Terrain or (inst:IsA("BasePart") and inst.Anchored and inst.Size.X > 12 and inst.Size.Z > 12)
			local set = okInst and SETS[hit.Material]
			if set then
				local pos, up = hit.Position, hit.Normal
				local r = rng:NextNumber()
				if set.kind == "gras" then
					if r < 0.62 then
						grasBueschel(m, pos, up, set, rng, 1.1 + rng:NextNumber() * 0.9)
					elseif r < 0.8 and set.blumen then
						blume(m, pos, rng)
					elseif r < 0.9 and set.farn then
						farn(m, pos, set.c1, rng)
					else
						kiesel(m, pos, up, Color3.fromRGB(128, 124, 118), rng, 0.9)
					end
				elseif set.kind == "erde" then
					if r < 0.5 then grasBueschel(m, pos, up, set, rng, 0.9) else kiesel(m, pos, up, set.c1, rng, 1) end
				elseif set.kind == "sand" then
					if r < 0.3 then grasBueschel(m, pos, up, { c1 = set.c2, c2 = Color3.fromRGB(196, 186, 120) }, rng, 1.4) else kiesel(m, pos, up, set.c1, rng, 0.8) end
				elseif set.kind == "fels" then
					if r < 0.7 then kiesel(m, pos, up, set.c1, rng, 1.4) else grasBueschel(m, pos, up, { c1 = set.c2, c2 = set.c2 }, rng, 0.7) end
				elseif set.kind == "schnee" then
					kiesel(m, pos, up, set.c1, rng, 1.1)
				elseif set.kind == "lava" then
					if r < 0.35 then glut(m, pos, set.c2) else kiesel(m, pos, up, set.c1, rng, 1.2) end
				end
			end
		end
	end
	m.Parent = root
end

local function update()
	local ch = player.Character
	local hrp = ch and ch:FindFirstChild("HumanoidRootPart")
	if not hrp then return end
	local p = hrp.Position
	local pcx, pcz = math.floor(p.X / CELL), math.floor(p.Z / CELL)
	local r = math.ceil(RADIUS / CELL)
	local built = 0
	-- von innen nach aussen bauen, max. ein paar Zellen pro Takt (kein Ruckeln)
	for ring = 0, r do
		for dx = -ring, ring do
			for dz = -ring, ring do
				if math.max(math.abs(dx), math.abs(dz)) == ring and dx * dx + dz * dz <= r * r then
					local key = (pcx + dx) .. "," .. (pcz + dz)
					if not cells[key] then
						buildCell(pcx + dx, pcz + dz)
						built += 1
						if built >= 6 then return end
					end
				end
			end
		end
	end
	for key, f in pairs(cells) do
		local sx, sz = string.match(key, "^(-?%d+),(-?%d+)$")
		local dx, dz = tonumber(sx) - pcx, tonumber(sz) - pcz
		if dx * dx + dz * dz > (r + 1) * (r + 1) then
			f:Destroy()
			cells[key] = nil
		end
	end
end

local function licht()
	pcall(function()
		Lighting.EnvironmentDiffuseScale = 1
		Lighting.EnvironmentSpecularScale = 1
		Lighting.ShadowSoftness = 0.22
	end)
	local atm = Lighting:FindFirstChildOfClass("Atmosphere")
	if atm then
		atm.Density = math.min(atm.Density, 0.3)
		atm.Haze = math.min(atm.Haze, 1.2)
		atm.Glare = math.max(atm.Glare, 0.35)
	end
	if not Lighting:FindFirstChild("WeltKlarheit") then
		local cc = Instance.new("ColorCorrectionEffect")
		cc.Name = "WeltKlarheit"
		cc.TintColor = Color3.new(1, 1, 1) -- kein Farbstich
		cc.Saturation = 0.12
		cc.Contrast = 0.06
		cc.Brightness = 0.01
		cc.Parent = Lighting
	end
end

function WorldDetailController.Init()
	root = Instance.new("Folder")
	root.Name = "WeltDetail"
	root.Parent = workspace
	licht()
	-- Host-Skript setzt Grafik-Werte evtl. später erneut -> nach dem Laden noch einmal
	task.delay(8, licht)
	task.spawn(function()
		while true do
			pcall(update)
			task.wait(0.35)
		end
	end)
end

return WorldDetailController
