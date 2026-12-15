--[[
	Anchors.lua – Liest Platzhalter-Parts aus Workspace/WorldAnchors und
	ermittelt Bodenhöhen per Raycast. So lassen sich alle Orte in Studio
	verschieben, ohne Code zu ändern.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local World = require(ReplicatedStorage.Shared.Config.World)

local Anchors = {}

function Anchors.Folder(): Folder?
	return workspace:FindFirstChild(World.AnchorFolderName) :: Folder?
end

function Anchors.Get(name: string): BasePart?
	local f = Anchors.Folder()
	local p = f and f:FindFirstChild(name, true)
	if p and p:IsA("BasePart") then
		return p
	end
	return nil
end

local ignoreFolders = {}
function Anchors.AddRaycastIgnore(inst: Instance)
	table.insert(ignoreFolders, inst)
end

-- Bodenpunkt unter (x, z); ignoriert Spieler, Bosse, Golems, VFX
function Anchors.GroundAt(x: number, z: number, fromY: number?): Vector3
	-- RunenRift: Boden = Terrain (nicht Hausdächer/Baumkronen der Deko)
	if ReplicatedStorage:FindFirstChild("WeltDaten") then
		local tp = RaycastParams.new()
		tp.FilterType = Enum.RaycastFilterType.Include
		tp.FilterDescendantsInstances = { workspace.Terrain }
		tp.IgnoreWater = false
		local hit = workspace:Raycast(Vector3.new(x, fromY or 1500, z), Vector3.new(0, -3000, 0), tp)
		if hit then
			return hit.Position
		end
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore = { Anchors.Folder() }
	for _, f in ipairs(ignoreFolders) do
		table.insert(ignore, f)
	end
	for _, p in ipairs(game:GetService("Players"):GetPlayers()) do
		if p.Character then
			table.insert(ignore, p.Character)
		end
	end
	params.FilterDescendantsInstances = ignore
	params.IgnoreWater = false
	local origin = Vector3.new(x, fromY or 1500, z)
	local result = workspace:Raycast(origin, Vector3.new(0, -3000, 0), params)
	if result then
		return result.Position
	end
	return Vector3.new(x, 0, z)
end

function Anchors.BiomeCenter(biomeId: string): Vector3
	local anchor = Anchors.Get("BiomeAnchor_" .. biomeId)
	if anchor then
		return anchor.Position
	end
	local biome = World.BiomeById[biomeId]
	local c = biome and biome.Center or Vector2.zero
	return Anchors.GroundAt(c.X, c.Y)
end

-- Fester Boss-Platz: Anchor > Biomzentrum (am Boden)
function Anchors.BossHome(bossId: string, biomeId: string): CFrame
	local anchor = Anchors.Get("BossSpawn_" .. bossId)
	if anchor then
		local ground = Anchors.GroundAt(anchor.Position.X, anchor.Position.Z, anchor.Position.Y + 50)
		return CFrame.new(ground) * anchor.CFrame.Rotation
	end
	local center = Anchors.BiomeCenter(biomeId)
	local ground = Anchors.GroundAt(center.X, center.Z)
	return CFrame.new(ground)
end

function Anchors.SpawnMapRegion(): (Vector3, Vector2)
	local anchor = Anchors.Get("SpawnMapBounds")
	if anchor then
		return anchor.Position, Vector2.new(anchor.Size.X, anchor.Size.Z)
	end
	return World.SpawnMap.Center, World.SpawnMap.Size
end

function Anchors.MapBounds(): (Vector2, Vector2)
	local anchor = Anchors.Get("MapBounds")
	if anchor then
		local half = Vector2.new(anchor.Size.X, anchor.Size.Z) / 2
		local c = Vector2.new(anchor.Position.X, anchor.Position.Z)
		return c - half, c + half
	end
	return World.MapBounds.Min, World.MapBounds.Max
end

return Anchors
