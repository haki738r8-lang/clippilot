--[[
	ModelBuilder.lua – Baut Studs-/Voxel-Kreaturen aus Parts mit Motor6D-Gelenken.

	Aufbau:
	  Model
	   ├─ HumanoidRootPart (unsichtbar, Wurzel)
	   ├─ Gelenk-Parts (unsichtbar, per Motor6D am Elternteil -> animierbar über
	   │   Motor6D.Transform oder echte AnimationTracks)
	   ├─ Deko-Parts (WeldConstraint an ihr Gelenk)
	   └─ Humanoid + Animator

	Alles wird im Modell-Raum gebaut (Wurzel bei (0, Hüfthöhe+1, 0), Blick = -Z)
	und am Ende per PivotTo an den Zielort gesetzt.
]]

local ModelBuilder = {}
ModelBuilder.__index = ModelBuilder

local function scaleCF(cf: CFrame, s: number): CFrame
	return CFrame.new(cf.Position * s) * cf.Rotation
end

function ModelBuilder.new(name: string, seed: number, scale: number?, hipHeight: number)
	local self = setmetatable({}, ModelBuilder)
	self.Scale = scale or 1
	self.Rng = Random.new(seed)
	self.Joints = {}
	self.Motors = {}
	self.PartCount = 0
	self.HipHeight = hipHeight * self.Scale

	local model = Instance.new("Model")
	model.Name = name
	self.Model = model

	local root = Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.Size = Vector3.new(2, 2, 1) * math.max(1, self.Scale)
	root.Transparency = 1
	root.CanCollide = false
	root.CanQuery = true
	root.CanTouch = false
	root.CFrame = CFrame.new(0, self.HipHeight + root.Size.Y / 2, 0)
	root.Parent = model
	model.PrimaryPart = root
	self.Root = root
	self.Joints.Root = root
	return self
end

-- Unsichtbares Gelenk-Part, per Motor6D am Eltern-Gelenk befestigt
function ModelBuilder:Joint(name: string, parentName: string, offset: CFrame)
	local parent = self.Joints[parentName]
	assert(parent, "Unbekanntes Eltern-Gelenk: " .. tostring(parentName))
	local scaled = scaleCF(offset, self.Scale)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = Vector3.new(0.4, 0.4, 0.4)
	p.Transparency = 1
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.CFrame = parent.CFrame * scaled
	p.Parent = self.Model

	local motor = Instance.new("Motor6D")
	motor.Name = name
	motor.Part0 = parent
	motor.Part1 = p
	motor.C0 = scaled
	motor.C1 = CFrame.identity
	motor.Parent = parent

	self.Joints[name] = p
	self.Motors[name] = motor
	return p
end

export type BlockOpts = {
	Material: Enum.Material?,
	Studs: boolean?,
	Transparency: number?,
	Shape: Enum.PartType?,
	Reflectance: number?,
	Name: string?,
	Wedge: boolean?,
	CornerWedge: boolean?,
}

-- Sichtbarer Block an einem Gelenk
function ModelBuilder:Block(jointName: string, size: Vector3, cf: CFrame, color: Color3, opts: BlockOpts?)
	local joint = self.Joints[jointName]
	assert(joint, "Unbekanntes Gelenk: " .. tostring(jointName))
	local o = opts or {}
	local p: BasePart
	if o.Wedge then
		p = Instance.new("WedgePart")
	elseif o.CornerWedge then
		p = Instance.new("CornerWedgePart")
	else
		local part = Instance.new("Part")
		if o.Shape then
			part.Shape = o.Shape
		end
		p = part
	end
	p.Name = o.Name or "Block"
	p.Size = size * self.Scale
	p.Color = color
	p.Material = o.Material or Enum.Material.SmoothPlastic
	p.Transparency = o.Transparency or 0
	p.Reflectance = o.Reflectance or 0
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = true
	p.Massless = true
	p.CastShadow = size.Magnitude * self.Scale > 3
	if o.Studs then
		p.TopSurface = Enum.SurfaceType.Studs
		p.BottomSurface = Enum.SurfaceType.Inlet
	else
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
	end
	p.CFrame = joint.CFrame * scaleCF(cf, self.Scale)
	p.Parent = self.Model
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = joint
	weld.Part1 = p
	weld.Parent = p
	self.PartCount += 1
	return p
end

function ModelBuilder:Neon(jointName: string, size: Vector3, cf: CFrame, color: Color3, lightRange: number?, brightness: number?)
	local p = self:Block(jointName, size, cf, color, { Material = Enum.Material.Neon, Name = "Glow" })
	if lightRange then
		local light = Instance.new("PointLight")
		light.Color = color
		light.Range = lightRange * self.Scale
		light.Brightness = brightness or 2
		light.Shadows = false
		light.Parent = p
	end
	return p
end

function ModelBuilder:Shade(color: Color3, amount: number): Color3
	local r = self.Rng:NextNumber(-amount, amount)
	if r >= 0 then
		return color:Lerp(Color3.new(1, 1, 1), r)
	end
	return color:Lerp(Color3.new(0, 0, 0), -r)
end

--[[
	Voxel-Stein: Hauptblock + herausstehende Brocken in leicht variierenden
	Grautönen auf Front/Seiten/Oberseite -> pixeliger Stein-Look wie im Spiel.
]]
function ModelBuilder:Rock(jointName: string, size: Vector3, cf: CFrame, color: Color3, chunkDensity: number?, studs: boolean?)
	local main = self:Block(jointName, size, cf, color, { Studs = studs })
	local density = chunkDensity or 0.12
	local faces = {
		{ axis = Vector3.new(0, 0, -1), u = Vector3.new(1, 0, 0), v = Vector3.new(0, 1, 0), du = size.X, dv = size.Y, depth = size.Z },
		{ axis = Vector3.new(0, 0, 1), u = Vector3.new(1, 0, 0), v = Vector3.new(0, 1, 0), du = size.X, dv = size.Y, depth = size.Z },
		{ axis = Vector3.new(1, 0, 0), u = Vector3.new(0, 0, 1), v = Vector3.new(0, 1, 0), du = size.Z, dv = size.Y, depth = size.X },
		{ axis = Vector3.new(-1, 0, 0), u = Vector3.new(0, 0, 1), v = Vector3.new(0, 1, 0), du = size.Z, dv = size.Y, depth = size.X },
		{ axis = Vector3.new(0, 1, 0), u = Vector3.new(1, 0, 0), v = Vector3.new(0, 0, 1), du = size.X, dv = size.Z, depth = size.Y },
	}
	for _, face in ipairs(faces) do
		local count = math.clamp(math.floor(face.du * face.dv * density / 4), 1, 14)
		for _ = 1, count do
			local w = self.Rng:NextNumber(0.18, 0.34) * math.min(face.du, 8)
			local h = self.Rng:NextNumber(0.18, 0.34) * math.min(face.dv, 8)
			local d = self.Rng:NextNumber(0.25, 0.7)
			local pu = self.Rng:NextNumber(-0.5, 0.5) * (face.du - w)
			local pv = self.Rng:NextNumber(-0.5, 0.5) * (face.dv - h)
			local pos = face.axis * (face.depth / 2 + d / 2 - 0.15) + face.u * pu + face.v * pv
			local sizeVec = face.u * w + face.v * h + face.axis * d
			sizeVec = Vector3.new(math.abs(sizeVec.X), math.abs(sizeVec.Y), math.abs(sizeVec.Z))
			self:Block(jointName, sizeVec, cf * CFrame.new(pos), self:Shade(color, 0.16))
		end
	end
	return main
end

-- Moos-/Pflanzenteppich auf einer Oberseite (Voxel-Platten in 3 Grüntönen)
function ModelBuilder:Moss(jointName: string, area: Vector2, cf: CFrame, colors: { Color3 }, density: number?, studs: boolean?)
	local count = math.clamp(math.floor(area.X * area.Y * (density or 0.35) / 3), 2, 40)
	for _ = 1, count do
		local w = self.Rng:NextNumber(1, 3)
		local d = self.Rng:NextNumber(1, 3)
		local h = self.Rng:NextNumber(0.4, 1.4)
		local x = self.Rng:NextNumber(-0.5, 0.5) * math.max(0, area.X - w)
		local z = self.Rng:NextNumber(-0.5, 0.5) * math.max(0, area.Y - d)
		local c = colors[self.Rng:NextInteger(1, #colors)]
		self:Block(jointName, Vector3.new(w, h, d), cf * CFrame.new(x, h / 2, z), c, { Studs = studs ~= false })
	end
end

-- Herabhängende Ranke (Kette kleiner Blöcke mit Blättern)
function ModelBuilder:Vine(jointName: string, startCF: CFrame, length: number, color: Color3, leafColor: Color3?)
	local segments = math.max(2, math.floor(length / 1.2))
	local cf = startCF
	for i = 1, segments do
		local sway = self.Rng:NextNumber(-0.25, 0.25)
		cf = cf * CFrame.new(sway, -1.1, sway * 0.5)
		self:Block(jointName, Vector3.new(0.45, 1.2, 0.45), cf, self:Shade(color, 0.08))
		if leafColor and i % 2 == 0 then
			local side = (i % 4 == 0) and 0.55 or -0.55
			self:Block(jointName, Vector3.new(0.9, 0.25, 0.6), cf * CFrame.new(side, 0, 0) * CFrame.Angles(0, 0, side * 0.6), leafColor)
		end
	end
end

-- Leuchtendes Auge inkl. Licht
function ModelBuilder:Eye(jointName: string, cf: CFrame, size: Vector3, color: Color3)
	local eye = self:Neon(jointName, size, cf, color, 8, 3)
	-- dunkle Augenhöhle dahinter für Tiefe
	self:Block(jointName, size + Vector3.new(0.5, 0.5, -size.Z * 0.5), cf * CFrame.new(0, 0, size.Z * 0.4), Color3.fromRGB(20, 20, 26))
	return eye
end

-- Leuchtende Rune aus kleinen Balken (zufälliges Glyphenmuster)
function ModelBuilder:Rune(jointName: string, cf: CFrame, size: number, color: Color3)
	local patterns = {
		{ { 0, 0.3, 0.15, 0.7 }, { 0.25, 0, 0.6, 0.15 }, { 0.25, -0.3, 0.6, 0.15 } },
		{ { -0.2, 0, 0.15, 0.8 }, { 0.2, 0, 0.15, 0.8 }, { 0, 0.3, 0.5, 0.15 } },
		{ { 0, 0, 0.15, 0.9 }, { 0.15, 0.2, 0.45, 0.15, 35 }, { -0.15, -0.2, 0.45, 0.15, 35 } },
		{ { -0.25, 0, 0.15, 0.6 }, { 0.1, 0.3, 0.6, 0.15 }, { 0.1, -0.3, 0.6, 0.15 }, { 0.35, 0, 0.15, 0.6 } },
		{ { 0, 0, 0.8, 0.15, 45 }, { 0, 0, 0.8, 0.15, -45 } },
	}
	local pattern = patterns[self.Rng:NextInteger(1, #patterns)]
	for _, bar in ipairs(pattern) do
		local rot = bar[5] and math.rad(bar[5]) or 0
		self:Neon(jointName, Vector3.new(bar[3] * size, bar[4] * size, 0.25), cf * CFrame.new(bar[1] * size, bar[2] * size, 0) * CFrame.Angles(0, 0, rot), color)
	end
end

function ModelBuilder:Emitter(jointName: string, cf: CFrame, props: { [string]: any })
	local joint = self.Joints[jointName]
	local att = Instance.new("Attachment")
	att.Name = props.Name or "FX"
	att.CFrame = scaleCF(cf, self.Scale)
	att.Parent = joint
	local e = Instance.new("ParticleEmitter")
	e.Name = props.Name or "Emitter"
	e.Texture = props.Texture or "rbxasset://textures/particles/sparkles_main.dds"
	e.Color = props.Color or ColorSequence.new(Color3.new(1, 1, 1))
	e.Size = props.Size or NumberSequence.new(0.5 * self.Scale, 0)
	e.Transparency = props.Transparency or NumberSequence.new(0, 1)
	e.Lifetime = props.Lifetime or NumberRange.new(1, 2)
	e.Rate = props.Rate or 10
	e.Speed = props.Speed or NumberRange.new(2, 4)
	e.SpreadAngle = props.SpreadAngle or Vector2.new(30, 30)
	e.Acceleration = props.Acceleration or Vector3.zero
	e.LightEmission = props.LightEmission or 0.6
	e.Rotation = props.Rotation or NumberRange.new(0, 360)
	e.RotSpeed = props.RotSpeed or NumberRange.new(-60, 60)
	e.EmissionDirection = props.EmissionDirection or Enum.NormalId.Top
	e.Drag = props.Drag or 0
	e.Parent = att
	return e, att
end

-- Abschluss: Humanoid + Animator, Kollisionsgruppe, Attribute
function ModelBuilder:Finish(humanoidName: string?)
	local humanoid = Instance.new("Humanoid")
	humanoid.Name = humanoidName or "Humanoid"
	humanoid.HipHeight = self.HipHeight
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	humanoid.RequiresNeck = false
	humanoid.BreakJointsOnDeath = false
	humanoid.AutomaticScalingEnabled = false
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, false)
	humanoid:SetStateEnabled(Enum.HumanoidStateType.FallingDown, false)
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Climbing, false)
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Seated, false)
	humanoid.Parent = self.Model
	local animator = Instance.new("Animator")
	animator.Parent = humanoid

	self.Root.CanCollide = true
	self.Model:SetAttribute("PartCount", self.PartCount)
	return self.Model, humanoid
end

return ModelBuilder
