--[[
	VFX.lua – Client-seitige Effekt-Bibliothek (nur lokal, keine Replikation).
	Bausteine für Boss-Attacken, Cutscenes, Karten-Öffnung, Rang-Aufstieg, Truhen.

	Alle Effekte räumen sich selbst auf (Debris). Texturen sind eingebaute
	Roblox-Inhalte (rbxasset://), es werden keine fremden Asset-IDs benötigt.
]]

local Debris = game:GetService("Debris")
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local VFX = {}

VFX.Textures = {
	Sparkle = "rbxasset://textures/particles/sparkles_main.dds",
	Fire = "rbxasset://textures/particles/fire_main.dds",
	Smoke = "rbxasset://textures/particles/smoke_main.dds",
	Spark = "rbxasset://textures/particles/fire_sparks_main.dds",
}

local folder: Folder? = nil
function VFX.Folder(): Folder
	if folder and folder.Parent then
		return folder
	end
	local f = workspace:FindFirstChild("ClientVFX") :: Folder?
	if not f then
		f = Instance.new("Folder")
		f.Name = "ClientVFX"
		f.Parent = workspace
	end
	folder = f
	return f :: Folder
end

local function tween(inst: Instance, time: number, goal: { [string]: any }, style: Enum.EasingStyle?, dir: Enum.EasingDirection?)
	local t = TweenService:Create(inst, TweenInfo.new(time, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), goal)
	t:Play()
	return t
end
VFX.Tween = tween

function VFX.Part(props: { [string]: any }): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = props.Material or Enum.Material.Neon
	p.Color = props.Color or Color3.new(1, 1, 1)
	p.Transparency = props.Transparency or 0
	p.Size = props.Size or Vector3.one
	if props.Shape then
		p.Shape = props.Shape
	end
	p.CFrame = props.CFrame or CFrame.new()
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = props.Parent or VFX.Folder()
	if props.Life then
		Debris:AddItem(p, props.Life)
	end
	return p
end

function VFX.Light(parent: Instance, color: Color3, range: number, brightness: number, life: number?)
	local l = Instance.new("PointLight")
	l.Color = color
	l.Range = range
	l.Brightness = brightness
	l.Shadows = false
	l.Parent = parent
	if life then
		tween(l, life, { Brightness = 0 })
	end
	return l
end

-- Einmaliger Partikelstoß an einer Position
function VFX.Burst(position: Vector3, props: { [string]: any })
	local holder = VFX.Part({ Size = Vector3.new(0.2, 0.2, 0.2), Transparency = 1, CFrame = CFrame.new(position), Life = (props.Lifetime or 2) + 1 })
	local att = Instance.new("Attachment")
	att.Parent = holder
	local e = Instance.new("ParticleEmitter")
	e.Texture = props.Texture or VFX.Textures.Sparkle
	e.Color = props.ColorSequence or ColorSequence.new(props.Color or Color3.new(1, 1, 1))
	e.Size = props.Size or NumberSequence.new({ NumberSequenceKeypoint.new(0, props.StartSize or 1.2), NumberSequenceKeypoint.new(1, 0) })
	e.Transparency = props.Transparency or NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.7, 0.2), NumberSequenceKeypoint.new(1, 1) })
	e.Lifetime = NumberRange.new((props.Lifetime or 1.2) * 0.6, props.Lifetime or 1.2)
	e.Speed = props.Speed or NumberRange.new(10, 25)
	e.SpreadAngle = props.Spread or Vector2.new(180, 180)
	e.Acceleration = props.Acceleration or Vector3.new(0, -10, 0)
	e.Drag = props.Drag or 2
	e.LightEmission = props.LightEmission or 1
	e.LightInfluence = 0
	e.Rotation = NumberRange.new(0, 360)
	e.RotSpeed = NumberRange.new(-180, 180)
	e.Rate = 0
	e.ZOffset = props.ZOffset or 0
	e.Parent = att
	e:Emit(props.Count or 30)
	return e
end

-- Flache Schockwelle (Scheibe + Ring aus Voxel-Splittern)
function VFX.Shockwave(position: Vector3, color: Color3, radius: number, duration: number?, thickness: number?)
	local d = duration or 0.6
	local disc = VFX.Part({
		Shape = Enum.PartType.Cylinder, Color = color, Transparency = 0.15,
		Size = Vector3.new(thickness or 0.4, 1, 1), CFrame = CFrame.new(position) * CFrame.Angles(0, 0, math.rad(90)), Life = d + 0.1,
	})
	tween(disc, d, { Size = Vector3.new(thickness or 0.4, radius * 2, radius * 2), Transparency = 1 }, Enum.EasingStyle.Quart)
	local ring = VFX.Part({
		Shape = Enum.PartType.Cylinder, Color = color:Lerp(Color3.new(1, 1, 1), 0.5), Transparency = 0.4, Material = Enum.Material.ForceField,
		Size = Vector3.new(2.5, 1, 1), CFrame = CFrame.new(position + Vector3.new(0, 0.6, 0)) * CFrame.Angles(0, 0, math.rad(90)), Life = d + 0.1,
	})
	tween(ring, d * 0.9, { Size = Vector3.new(0.5, radius * 2.15, radius * 2.15), Transparency = 1 }, Enum.EasingStyle.Quad)
	-- Voxel-Splitter fliegen radial
	local count = math.clamp(math.floor(radius * 0.9), 6, 26)
	for i = 1, count do
		local ang = (i / count) * math.pi * 2
		local dir = Vector3.new(math.cos(ang), 0, math.sin(ang))
		local cube = VFX.Part({ Color = color, Size = Vector3.one * math.random(6, 12) / 10, CFrame = CFrame.new(position + dir * 1.5 + Vector3.new(0, 0.6, 0)), Life = d + 0.1 })
		tween(cube, d, { CFrame = CFrame.new(position + dir * radius + Vector3.new(0, math.random() * 2, 0)) * CFrame.Angles(math.random() * 6, math.random() * 6, 0), Transparency = 1, Size = Vector3.one * 0.2 })
	end
	return disc
end

-- Senkrechte Lichtsäule / Energiesäule
function VFX.Pillar(position: Vector3, color: Color3, height: number, width: number, duration: number)
	local core = VFX.Part({
		Shape = Enum.PartType.Cylinder, Color = color, Transparency = 0.1,
		Size = Vector3.new(0.1, width * 0.5, width * 0.5), CFrame = CFrame.new(position) * CFrame.Angles(0, 0, math.rad(90)), Life = duration + 0.2,
	})
	tween(core, duration * 0.2, { Size = Vector3.new(height, width, width), CFrame = CFrame.new(position + Vector3.new(0, height / 2, 0)) * CFrame.Angles(0, 0, math.rad(90)) }, Enum.EasingStyle.Back)
	task.delay(duration * 0.55, function()
		tween(core, duration * 0.45, { Size = Vector3.new(height, 0.1, 0.1), Transparency = 1 })
	end)
	local glow = VFX.Part({
		Shape = Enum.PartType.Cylinder, Color = color:Lerp(Color3.new(1, 1, 1), 0.4), Material = Enum.Material.ForceField, Transparency = 0.2,
		Size = Vector3.new(height, width * 1.8, width * 1.8), CFrame = CFrame.new(position + Vector3.new(0, height / 2, 0)) * CFrame.Angles(0, 0, math.rad(90)), Life = duration + 0.2,
	})
	tween(glow, duration, { Transparency = 1 })
	VFX.Light(core, color, width * 6, 4, duration)
	return core
end

-- Trümmer mit Physik (lokal), die nach kurzer Zeit verblassen
function VFX.Debris(position: Vector3, colors: { Color3 }, count: number, power: number?)
	for _ = 1, count do
		local p = Instance.new("Part")
		p.Size = Vector3.one * (math.random(5, 15) / 10)
		p.Color = colors[math.random(1, #colors)]
		p.Material = Enum.Material.SmoothPlastic
		p.CanCollide = true
		p.CanQuery = false
		p.CanTouch = false
		p.CFrame = CFrame.new(position + Vector3.new(math.random(-2, 2), 1, math.random(-2, 2)))
		p.Parent = VFX.Folder()
		local dir = Vector3.new(math.random() - 0.5, math.random() * 0.8 + 0.6, math.random() - 0.5).Unit
		p.AssemblyLinearVelocity = dir * (power or 40) * (0.5 + math.random() * 0.5)
		p.AssemblyAngularVelocity = Vector3.new(math.random(-10, 10), math.random(-10, 10), math.random(-10, 10))
		task.delay(1.4, function()
			if p.Parent then
				tween(p, 0.6, { Transparency = 1, Size = Vector3.one * 0.1 })
			end
		end)
		Debris:AddItem(p, 2.2)
	end
end

-- Farb-Blitz + Kontrast (ColorCorrection, lokal)
-- Kurzer, NEUTRALER Helligkeits-Impuls (keine Farbtönung mehr: der Bildschirm wird nie orange/dunkel eingefärbt).
-- "color" bleibt als Parameter erhalten, wird aber nur ganz leicht beigemischt.
function VFX.Flash(color: Color3, intensity: number?, duration: number?)
	local cc = Instance.new("ColorCorrectionEffect")
	cc.Name = "VFXFlash"
	cc.TintColor = Color3.new(1, 1, 1):Lerp(color, 0.08)
	cc.Brightness = math.min(0.12, 0.07 * (intensity or 1))
	cc.Contrast = 0
	cc.Saturation = 0.05
	cc.Parent = Lighting
	tween(cc, math.min(duration or 0.35, 0.45), { TintColor = Color3.new(1, 1, 1), Brightness = 0, Saturation = 0 })
	Debris:AddItem(cc, math.min(duration or 0.35, 0.45) + 0.1)
end

-- Kamerawackeln (überlagert sich, zerfällt exponentiell)
local shakeIntensity = 0
local shakeDecay = 2.5
local shaking = false
function VFX.Shake(intensity: number, duration: number?)
	shakeIntensity = math.max(shakeIntensity, intensity)
	shakeDecay = 1 / math.max(0.1, duration or 0.4)
	if shaking then
		return
	end
	shaking = true
	RunService:BindToRenderStep("VFXShake", Enum.RenderPriority.Camera.Value + 1, function(dt)
		local cam = workspace.CurrentCamera
		if shakeIntensity <= 0.01 then
			shakeIntensity = 0
			shaking = false
			RunService:UnbindFromRenderStep("VFXShake")
			return
		end
		local t = os.clock() * 40
		local offset = CFrame.Angles(math.noise(t, 0.3) * 0.02 * shakeIntensity, math.noise(0.7, t) * 0.02 * shakeIntensity, math.noise(t, t) * 0.012 * shakeIntensity)
		cam.CFrame = cam.CFrame * offset
		shakeIntensity -= shakeIntensity * math.min(1, dt * shakeDecay * 3)
	end)
end

--[[
	Boden-Telegraph: Rand (sofort sichtbar) + Füllung, die über "duration"
	vom Zentrum nach außen wächst -> Spieler sehen exakt, wann es einschlägt.
	shape: { Kind="Circle", Center, Radius } | { Kind="Ring", Center, Inner, Outer }
	     | { Kind="Line", Origin, Direction, Length, Width } | { Kind="Cone", Origin, Direction, Angle, Range }
]]
function VFX.Telegraph(shape: { [string]: any }, color: Color3, duration: number)
	local parts = {}
	local y = 0.35
	if shape.Kind == "Circle" or shape.Kind == "Ring" then
		local center = shape.Center
		local outer = shape.Radius or shape.Outer
		local edge = VFX.Part({
			Shape = Enum.PartType.Cylinder, Color = color, Transparency = 0.35,
			Size = Vector3.new(0.2, outer * 2, outer * 2), CFrame = CFrame.new(center + Vector3.new(0, y, 0)) * CFrame.Angles(0, 0, math.rad(90)),
			Life = duration + 0.15,
		})
		local inner = VFX.Part({
			Shape = Enum.PartType.Cylinder, Color = Color3.fromRGB(20, 10, 10), Transparency = 0.45, Material = Enum.Material.SmoothPlastic,
			Size = Vector3.new(0.22, outer * 2 - 1, outer * 2 - 1), CFrame = edge.CFrame, Life = duration + 0.15,
		})
		local fill = VFX.Part({
			Shape = Enum.PartType.Cylinder, Color = color, Transparency = 0.25,
			Size = Vector3.new(0.25, 0.5, 0.5), CFrame = edge.CFrame, Life = duration + 0.15,
		})
		tween(fill, duration, { Size = Vector3.new(0.25, outer * 2 - 1, outer * 2 - 1) }, Enum.EasingStyle.Linear)
		if shape.Kind == "Ring" then
			-- sicheres Zentrum (Loch) dunkel/grün markieren
			local safe = VFX.Part({
				Shape = Enum.PartType.Cylinder, Color = Color3.fromRGB(90, 255, 140), Transparency = 0.6,
				Size = Vector3.new(0.3, shape.Inner * 2, shape.Inner * 2), CFrame = edge.CFrame, Life = duration + 0.15,
			})
			table.insert(parts, safe)
		end
		table.insert(parts, edge)
		table.insert(parts, inner)
		table.insert(parts, fill)
	elseif shape.Kind == "Line" then
		local dir = Vector3.new(shape.Direction.X, 0, shape.Direction.Z).Unit
		local origin = shape.Origin
		local mid = origin + dir * shape.Length / 2
		local cf = CFrame.lookAt(mid + Vector3.new(0, y, 0), mid + Vector3.new(0, y, 0) + dir)
		local edge = VFX.Part({ Color = color, Transparency = 0.35, Size = Vector3.new(shape.Width, 0.2, shape.Length), CFrame = cf, Life = duration + 0.15 })
		local inner = VFX.Part({ Color = Color3.fromRGB(20, 10, 10), Material = Enum.Material.SmoothPlastic, Transparency = 0.45, Size = Vector3.new(shape.Width - 0.8, 0.22, shape.Length - 0.8), CFrame = cf, Life = duration + 0.15 })
		local startCF = CFrame.lookAt(origin + Vector3.new(0, y, 0), origin + Vector3.new(0, y, 0) + dir)
		local fill = VFX.Part({ Color = color, Transparency = 0.25, Size = Vector3.new(shape.Width - 0.8, 0.25, 0.2), CFrame = startCF * CFrame.new(0, 0, -0.1), Life = duration + 0.15 })
		tween(fill, duration, { Size = Vector3.new(shape.Width - 0.8, 0.25, shape.Length - 0.8), CFrame = cf }, Enum.EasingStyle.Linear)
		table.insert(parts, edge)
		table.insert(parts, inner)
		table.insert(parts, fill)
	elseif shape.Kind == "Cone" then
		-- Kegel aus Keilsegmenten
		local dir = Vector3.new(shape.Direction.X, 0, shape.Direction.Z).Unit
		local base = CFrame.lookAt(shape.Origin + Vector3.new(0, y, 0), shape.Origin + Vector3.new(0, y, 0) + dir)
		local segments = math.max(4, math.floor(shape.Angle / 12))
		local half = math.rad(shape.Angle) / 2
		local segAngle = (half * 2) / segments
		local width = 2 * shape.Range * math.tan(segAngle / 2) + 0.4
		for i = 0, segments - 1 do
			local a = -half + segAngle * (i + 0.5)
			local segCF = base * CFrame.Angles(0, a, 0)
			local edge = VFX.Part({ Color = color, Transparency = 0.4, Size = Vector3.new(width, 0.2, shape.Range), CFrame = segCF * CFrame.new(0, 0, -shape.Range / 2), Life = duration + 0.15 })
			local fill = VFX.Part({ Color = color, Transparency = 0.2, Size = Vector3.new(width * 0.1, 0.24, 0.3), CFrame = segCF * CFrame.new(0, 0, -0.15), Life = duration + 0.15 })
			tween(fill, duration, { Size = Vector3.new(width, 0.24, shape.Range), CFrame = segCF * CFrame.new(0, 0, -shape.Range / 2) }, Enum.EasingStyle.Linear)
			table.insert(parts, edge)
			table.insert(parts, fill)
		end
	end
	-- Pulsierendes Leuchten des Randes
	for _, p in ipairs(parts) do
		local light = p:IsA("BasePart") and p.Material == Enum.Material.Neon and p.Transparency < 0.4
		if light then
			local s = Instance.new("SurfaceLight")
			s.Face = Enum.NormalId.Top
			s.Color = color
			s.Range = 8
			s.Brightness = 1.5
			s.Parent = p
			break
		end
	end
	return parts
end

-- Strahl zwischen zwei Punkten (Beam, mit Textur-Fluss)
function VFX.Beam(a: Vector3, b: Vector3, color: Color3, width: number, duration: number)
	local pa = VFX.Part({ Size = Vector3.one * 0.2, Transparency = 1, CFrame = CFrame.new(a), Life = duration + 0.2 })
	local pb = VFX.Part({ Size = Vector3.one * 0.2, Transparency = 1, CFrame = CFrame.new(b), Life = duration + 0.2 })
	local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
	a0.Parent, a1.Parent = pa, pb
	local beam = Instance.new("Beam")
	beam.Attachment0, beam.Attachment1 = a0, a1
	beam.Color = ColorSequence.new(color:Lerp(Color3.new(1, 1, 1), 0.5), color)
	beam.Width0, beam.Width1 = width, width * 0.7
	beam.LightEmission = 1
	beam.LightInfluence = 0
	beam.FaceCamera = true
	beam.Texture = VFX.Textures.Spark
	beam.TextureSpeed = 3
	beam.TextureLength = 4
	beam.Transparency = NumberSequence.new(0.1)
	beam.Parent = pa
	task.delay(duration * 0.6, function()
		local start = os.clock()
		local conn
		conn = RunService.RenderStepped:Connect(function()
			local k = (os.clock() - start) / (duration * 0.4)
			if k >= 1 or not beam.Parent then
				conn:Disconnect()
				return
			end
			beam.Transparency = NumberSequence.new(0.1 + k * 0.9)
		end)
	end)
	return beam, pa, pb
end

-- Meteor/Projektil, das von a nach b fliegt (mit Schweif), dann callback
function VFX.Projectile(a: Vector3, b: Vector3, color: Color3, size: number, travel: number, onArrive: (() -> ())?, arc: number?)
	local ball = VFX.Part({ Shape = Enum.PartType.Ball, Color = color, Size = Vector3.one * size, CFrame = CFrame.new(a), Life = travel + 0.5 })
	VFX.Light(ball, color, size * 5, 3)
	local att0, att1 = Instance.new("Attachment"), Instance.new("Attachment")
	att0.Position = Vector3.new(0, size * 0.4, 0)
	att1.Position = Vector3.new(0, -size * 0.4, 0)
	att0.Parent, att1.Parent = ball, ball
	local trail = Instance.new("Trail")
	trail.Attachment0, trail.Attachment1 = att0, att1
	trail.Color = ColorSequence.new(color:Lerp(Color3.new(1, 1, 1), 0.6), color)
	trail.Transparency = NumberSequence.new(0, 1)
	trail.Lifetime = 0.35
	trail.LightEmission = 1
	trail.FaceCamera = true
	trail.Parent = ball
	local start = os.clock()
	local h = arc or 0
	local conn
	conn = RunService.RenderStepped:Connect(function()
		local k = math.clamp((os.clock() - start) / travel, 0, 1)
		local pos = a:Lerp(b, k) + Vector3.new(0, math.sin(k * math.pi) * h, 0)
		ball.CFrame = CFrame.new(pos)
		if k >= 1 then
			conn:Disconnect()
			ball.Transparency = 1
			if onArrive then
				onArrive()
			end
		end
	end)
	return ball
end

-- Wirbel aus rotierenden Partikeln/Ringen (Sandsog, Portal, Karten-Energie)
function VFX.Vortex(position: Vector3, color: Color3, radius: number, duration: number)
	local rings = {}
	for i = 1, 3 do
		local ring = VFX.Part({
			Shape = Enum.PartType.Cylinder, Material = Enum.Material.ForceField, Color = color, Transparency = 0.3,
			Size = Vector3.new(1.5 + i, radius * 2 * (1 - i * 0.22), radius * 2 * (1 - i * 0.22)),
			CFrame = CFrame.new(position + Vector3.new(0, i * 1.6, 0)) * CFrame.Angles(0, 0, math.rad(90)), Life = duration + 0.3,
		})
		table.insert(rings, ring)
	end
	local start = os.clock()
	local conn
	conn = RunService.RenderStepped:Connect(function()
		local t = os.clock() - start
		if t > duration then
			conn:Disconnect()
			for _, r in ipairs(rings) do
				tween(r, 0.3, { Transparency = 1 })
			end
			return
		end
		for i, r in ipairs(rings) do
			r.CFrame = CFrame.new(position + Vector3.new(0, i * 1.6, 0)) * CFrame.Angles(0, t * (2 + i) * (i % 2 == 0 and -1 or 1), 0) * CFrame.Angles(0, 0, math.rad(90))
		end
	end)
	VFX.Burst(position + Vector3.new(0, 2, 0), {
		Texture = VFX.Textures.Smoke, Color = color, Count = 40, Lifetime = duration, Speed = NumberRange.new(4, 10),
		Spread = Vector2.new(180, 20), Acceleration = Vector3.new(0, 3, 0), StartSize = 4, LightEmission = 0.2,
	})
	return rings
end

return VFX
