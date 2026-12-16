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
local FLAT = 38 -- eingeebneter Radius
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
	print(string.format("[OpenWorldUpdate] Boss-Arena %s: flacher Platz bei (%.0f, %.0f, %.0f), Unebenheit %.1f", config.Id, bx, by, bz, best))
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
