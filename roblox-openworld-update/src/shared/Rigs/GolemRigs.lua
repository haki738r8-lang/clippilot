--[[
	GolemRigs.lua – Drei friedliche Golems der Spawn-/Gras-Map (keine Bosse)
	  Moosschildkroete : kleine moosige Steinschildkröte mit Ranke (Gangart Turtle)
	  Moosgolem        : gedrungener Moos-Steingolem, reitbar (Gangart Gorilla)
	  Runenkoloss      : riesiger Stein-/Baumkronen-Golem mit Runen (Gangart Giant)
]]

local ModelBuilder = require(script.Parent.ModelBuilder)

local GolemRigs = {}

local function C(x: number, y: number, z: number)
	return CFrame.new(x, y, z)
end
local A = CFrame.Angles
local rad = math.rad

local STONE = Color3.fromRGB(176, 176, 170)
local STONE_DARK = Color3.fromRGB(136, 136, 132)
local MOSS = { Color3.fromRGB(110, 190, 60), Color3.fromRGB(150, 214, 80), Color3.fromRGB(80, 160, 56) }

local function weldSeat(model: Model, joint: BasePart, seat: BasePart, offset: CFrame)
	seat.CFrame = joint.CFrame * offset
	seat.CanCollide = false
	seat.Massless = true
	seat.Parent = model
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = joint
	weld.Part1 = seat
	weld.Parent = seat
end

----------------------------------------------------------------------------
-- Kleiner Golem: Mooskröte
----------------------------------------------------------------------------
function GolemRigs.Moosschildkroete(scale: number?)
	local b = ModelBuilder.new("Moosschildkroete", 711, scale, 1.6)
	b:Joint("Body", "Root", C(0, 0.6, 0))
	b:Rock("Body", Vector3.new(7, 2, 8), C(0, 0, 0), STONE, 0.1)
	b:Block("Body", Vector3.new(6.6, 1.2, 7.4), C(0, 1.5, 0), MOSS[1], { Studs = true })
	b:Block("Body", Vector3.new(5, 1.2, 6), C(0, 2.7, 0.2), MOSS[2], { Studs = true })
	b:Block("Body", Vector3.new(3.2, 1, 4), C(0, 3.8, 0.3), MOSS[1], { Studs = true })
	-- Steinflecken im Panzer (wie in der Referenz: Grau durchbricht das Moos)
	for _ = 1, 7 do
		local x, z = b.Rng:NextNumber(-2.8, 2.8), b.Rng:NextNumber(-3.2, 3.2)
		b:Block("Body", Vector3.new(b.Rng:NextNumber(1, 2), 0.5, b.Rng:NextNumber(1, 2)), C(x, b.Rng:NextInteger(0, 1) == 0 and 2.2 or 3.4, z), STONE, { Studs = true })
	end
	for side = -1, 1, 2 do -- Panzerkante seitlich
		for i = -1, 1 do
			b:Block("Body", Vector3.new(0.6, 1.4, 2.2), C(side * 3.6, 0.6, i * 2.4), STONE_DARK)
		end
	end
	-- Ranke mit Blättern (spiralförmig)
	local cf = C(0, 4.4, 0.6)
	for i = 1, 9 do
		cf = cf * A(rad(-14), rad(28), 0) * C(0, 0.55, 0)
		b:Block("Body", Vector3.new(0.35, 0.6, 0.35), cf, Color3.fromRGB(70, 170, 60))
		if i == 4 or i == 9 then
			b:Block("Body", Vector3.new(1.4, 0.2, 0.8), cf * C(0.7, 0, 0) * A(0, 0, rad(20)), Color3.fromRGB(100, 200, 70))
			b:Block("Body", Vector3.new(1.2, 0.2, 0.7), cf * C(-0.6, 0.1, 0) * A(0, 0, rad(-20)), Color3.fromRGB(100, 200, 70))
		end
	end
	b:Joint("Head", "Body", C(0, -0.1, -4.3))
	b:Rock("Head", Vector3.new(3.2, 2.4, 2.8), C(0, 0, -1), STONE, 0.08)
	b:Eye("Head", C(-0.8, 0.3, -2.45), Vector3.new(0.7, 0.6, 0.3), Color3.fromRGB(120, 220, 255))
	b:Eye("Head", C(0.8, 0.3, -2.45), Vector3.new(0.7, 0.6, 0.3), Color3.fromRGB(120, 220, 255))
	b:Block("Head", Vector3.new(2.4, 0.4, 0.3), C(0, -0.6, -2.45), STONE_DARK)
	for name, p in pairs({ FL = { -2.8, -2.6 }, FR = { 2.8, -2.6 }, BL = { -2.8, 2.6 }, BR = { 2.8, 2.6 } }) do
		b:Joint(name, "Body", C(p[1], -1, p[2]))
		b:Rock(name, Vector3.new(1.8, 2.2, 1.8), C(0, -1, 0), STONE, 0.08)
		b:Block(name, Vector3.new(2.1, 0.5, 2.3), C(0, -1.9, -0.2), STONE_DARK)
	end
	local model, hum = b:Finish()
	return model, hum, b
end

----------------------------------------------------------------------------
-- Mittlerer Golem: Moosbrocken (reitbar, Sitz auf dem Rücken)
----------------------------------------------------------------------------
function GolemRigs.Moosgolem(scale: number?)
	local b = ModelBuilder.new("Moosgolem", 722, scale, 3)
	b:Joint("Body", "Root", C(0, 1.5, 0))
	b:Rock("Body", Vector3.new(8, 6, 6), C(0, 1, 0), STONE, 0.12)
	b:Moss("Body", Vector2.new(8, 6), C(0, 4, 0), MOSS, 0.7)
	for _ = 1, 6 do -- Blätterbüschel
		local cf = C(b.Rng:NextNumber(-3, 3), 5, b.Rng:NextNumber(-2, 2))
		for k = 0, 2 do
			b:Block("Body", Vector3.new(0.3, 1.6, 0.8), cf * A(0, k * rad(60), rad(25)), Color3.fromRGB(90, 180, 70))
		end
	end
	for i = 1, 5 do
		b:Vine("Body", C(-3.5 + i * 1.4, 3.6, -3.1), b.Rng:NextNumber(1.6, 3.4), Color3.fromRGB(80, 150, 50), MOSS[2])
	end
	-- Rücken: Noppenplatten-Moos (Back View)
	b:Block("Body", Vector3.new(6, 3, 0.8), C(0, 2.5, 3.2), MOSS[1], { Studs = true })
	b:Block("Body", Vector3.new(3, 2, 0.9), C(0, 1.2, 3.4), MOSS[2], { Studs = true })
	-- Schulterscheiben mit konzentrischen Ringen
	for side = -1, 1, 2 do
		b:Block("Body", Vector3.new(1.4, 4.2, 4.2), C(side * 4.6, 2, -0.4), STONE, { Shape = Enum.PartType.Cylinder })
		b:Block("Body", Vector3.new(1.6, 2.8, 2.8), C(side * 4.7, 2, -0.4), STONE_DARK, { Shape = Enum.PartType.Cylinder })
		b:Block("Body", Vector3.new(1.8, 1.4, 1.4), C(side * 4.8, 2, -0.4), STONE, { Shape = Enum.PartType.Cylinder })
	end
	b:Joint("Head", "Body", C(0, 0.6, -3.2))
	b:Rock("Head", Vector3.new(4.4, 3.4, 2.6), C(0, 0, -0.8), STONE, 0.1)
	b:Eye("Head", C(-1, 0.3, -2.15), Vector3.new(0.6, 0.6, 0.3), Color3.fromRGB(255, 140, 60))
	b:Eye("Head", C(1, 0.3, -2.15), Vector3.new(0.6, 0.6, 0.3), Color3.fromRGB(255, 140, 60))
	b:Block("Head", Vector3.new(2, 0.35, 0.3), C(0, -0.8, -2.15) * A(0, 0, 0), STONE_DARK) -- Lächeln
	b:Block("Head", Vector3.new(0.5, 0.35, 0.3), C(-1.1, -0.6, -2.15), STONE_DARK)
	b:Block("Head", Vector3.new(0.5, 0.35, 0.3), C(1.1, -0.6, -2.15), STONE_DARK)
	-- Arme = Vorderbeine (Knöchelgang)
	for side = -1, 1, 2 do
		local name = side < 0 and "FL" or "FR"
		b:Joint(name, "Body", C(side * 4.8, 1.5, -1))
		b:Rock(name, Vector3.new(2.6, 6, 2.6), C(0, -2.8, -0.5), STONE, 0.1)
		b:Block(name, Vector3.new(3.4, 2.4, 3.6), C(0, -6, -0.8), MOSS[1], { Studs = true })
		b:Block(name, Vector3.new(3.2, 1.6, 3.4), C(0, -6.6, -0.8), STONE_DARK)
	end
	for side = -1, 1, 2 do
		local name = side < 0 and "BL" or "BR"
		b:Joint(name, "Body", C(side * 2.6, -2, 2))
		b:Rock(name, Vector3.new(2.6, 2.8, 2.6), C(0, -1.3, 0), STONE, 0.1)
		b:Block(name, Vector3.new(3, 1, 3.4), C(0, -3, -0.3), STONE_DARK)
	end
	local model, hum = b:Finish()
	-- Reitsitz
	local seat = Instance.new("VehicleSeat")
	seat.Name = "RideSeat"
	seat.Size = Vector3.new(2.6, 0.6, 2.6) * b.Scale
	seat.Transparency = 1
	seat.MaxSpeed = 0
	seat.Torque = 0
	seat.HeadsUpDisplay = false
	weldSeat(model, b.Joints.Body, seat, CFrame.new(0, 5.2 * b.Scale, 0.4 * b.Scale))
	b:Block("Body", Vector3.new(3.2, 0.5, 3.2), C(0, 4.9, 0.4), Color3.fromRGB(150, 90, 50)) -- Sattel
	b:Block("Body", Vector3.new(3.4, 0.3, 0.6), C(0, 5.1, -1.2), Color3.fromRGB(240, 200, 80))
	return model, hum, b
end

----------------------------------------------------------------------------
-- Größter Golem: Runenkoloss (Baumkrone, goldene Runen, Schulterplatz)
----------------------------------------------------------------------------
function GolemRigs.Runenkoloss(scale: number?)
	local b = ModelBuilder.new("Runenkoloss", 733, scale, 13)
	local gray = Color3.fromRGB(150, 152, 150)
	local rune = Color3.fromRGB(255, 214, 90)
	local leaf = { Color3.fromRGB(60, 150, 60), Color3.fromRGB(90, 180, 70), Color3.fromRGB(40, 120, 50) }
	local trunk = Color3.fromRGB(110, 76, 50)

	local function tree(joint: string, base: CFrame, size: number)
		b:Block(joint, Vector3.new(1.4, 5, 1.4) * size, base * C(0, 2.5 * size, 0), trunk)
		b:Block(joint, Vector3.new(0.8, 3, 0.8) * size, base * C(0.9 * size, 3.5 * size, 0) * A(0, 0, rad(-40)), trunk)
		b:Block(joint, Vector3.new(0.8, 3, 0.8) * size, base * C(-0.9 * size, 3.8 * size, 0.3) * A(0, 0, rad(40)), trunk)
		local layers = { { 9, 5.5 }, { 11, 6.8 }, { 8, 8.1 }, { 5, 9.2 } }
		for i, layer in ipairs(layers) do
			b:Block(joint, Vector3.new(layer[1], 1.4, layer[1]) * size, base * C(0, layer[2] * size, 0), leaf[(i % 3) + 1], { Studs = true })
		end
		for i = 1, 6 do -- hängende Lianen
			local ang = i / 6 * math.pi * 2
			b:Vine(joint, base * C(math.cos(ang) * 4.8 * size, 6 * size, math.sin(ang) * 4.8 * size), 3 * size, Color3.fromRGB(80, 160, 60), leaf[2])
		end
	end

	for side = -1, 1, 2 do
		local hip = side < 0 and "LHip" or "RHip"
		local knee = side < 0 and "LKnee" or "RKnee"
		b:Joint(hip, "Root", C(side * 4.5, -1, 0))
		b:Rock(hip, Vector3.new(6, 7, 6), C(0, -3.5, 0), gray, 0.14)
		b:Joint(knee, hip, C(0, -6.5, 0))
		b:Rock(knee, Vector3.new(6.5, 6, 6.5), C(0, -3, 0), gray, 0.14)
		b:Block(knee, Vector3.new(7.5, 1.8, 9), C(0, -5.6, -1), STONE_DARK, { Studs = true })
		b:Block(knee, Vector3.new(4, 1.2, 4), C(side * 1, -1, -3.3), leaf[1], { Studs = true })
	end

	b:Joint("Waist", "Root", C(0, 1, 0))
	b:Rock("Waist", Vector3.new(12, 4, 8), C(0, 2, 0), gray, 0.1)
	b:Rock("Waist", Vector3.new(18, 12, 10), C(0, 10, 0), gray, 0.16)
	-- Brust-Runen
	b:Rune("Waist", C(-5, 10, -5.3), 3, rune)
	b:Rune("Waist", C(5, 10, -5.3), 3, rune)
	-- Rücken: Noppen-Moosplatten (Back View)
	for x = -1, 1 do
		b:Block("Waist", Vector3.new(4.5, 4, 1), C(x * 5, 11, 5.4), leaf[(x + 2) % 3 + 1], { Studs = true })
	end
	b:Moss("Waist", Vector2.new(17, 9), C(0, 16, 0), leaf, 0.35)
	-- goldene Einsprengsel
	for _ = 1, 10 do
		b:Neon("Waist", Vector3.new(0.6, 0.6, 0.6), C(b.Rng:NextNumber(-8, 8), b.Rng:NextNumber(5, 15), -5.3), rune)
	end

	b:Joint("Neck", "Waist", C(0, 16, -1))
	b:Rock("Neck", Vector3.new(7, 7, 6.5), C(0, 3.5, -0.5), gray, 0.12)
	b:Eye("Neck", C(-1.6, 4.2, -3.85), Vector3.new(1.2, 0.8, 0.4), Color3.fromRGB(120, 210, 255))
	b:Eye("Neck", C(1.6, 4.2, -3.85), Vector3.new(1.2, 0.8, 0.4), Color3.fromRGB(120, 210, 255))
	b:Block("Neck", Vector3.new(5, 0.8, 0.5), C(0, 5.4, -3.85), STONE_DARK)
	for i = -2, 2 do -- Moosbart
		b:Vine("Neck", C(i * 0.9, 2, -3.9), 4 - math.abs(i) * 0.8, Color3.fromRGB(70, 150, 50), leaf[2])
	end
	tree("Neck", C(0, 7, 0), 1)
	b:Block("Neck", Vector3.new(0.8, 3, 0.8), C(2.6, 8, 1) * A(0, 0, rad(-30)), trunk) -- Nebenast
	b:Block("Neck", Vector3.new(2.4, 1, 2.4), C(3.8, 9.6, 1), leaf[2], { Studs = true })

	for side = -1, 1, 2 do
		local sh = side < 0 and "LShoulder" or "RShoulder"
		local el = side < 0 and "LElbow" or "RElbow"
		b:Joint(sh, "Waist", C(side * 11.5, 14, 0))
		b:Rock(sh, Vector3.new(8, 7, 8), C(side * 0.5, 0.5, 0), gray, 0.14)
		b:Rune(sh, C(side * 0.5, 0.5, -4.15), 3.2, rune)
		b:Rune(sh, C(side * 4.6, 0.5, 0) * A(0, side * rad(90), 0), 3.2, rune)
		b:Block(sh, Vector3.new(6, 1, 6), C(side * 0.5, 4.3, 0), leaf[1], { Studs = true })
		b:Rock(sh, Vector3.new(6, 9, 6), C(0, -5, 0), gray, 0.12)
		b:Joint(el, sh, C(0, -9.5, 0))
		b:Rock(el, Vector3.new(7, 9, 7), C(0, -4.5, 0), gray, 0.12)
		b:Rune(el, C(0, -4, -3.6), 3, rune)
		b:Block(el, Vector3.new(7.5, 5, 7.5), C(0, -10.5, 0), STONE_DARK, { Studs = true })
		for f = -1, 1 do
			b:Block(el, Vector3.new(1.8, 2.4, 1.8), C(f * 2.4, -13.6, -2.4), gray)
		end
	end
	-- Kleiner Baum auf der rechten Schulter
	tree("RShoulder", C(1.5, 4.8, 1), 0.45)

	local model, hum = b:Finish()
	-- Schulterplatz (linke Schulter)
	local seat = Instance.new("Seat")
	seat.Name = "ShoulderSeat"
	seat.Size = Vector3.new(3, 0.6, 3) * b.Scale
	seat.Transparency = 1
	weldSeat(model, b.Joints.LShoulder, seat, CFrame.new(-0.5 * b.Scale, 5.1 * b.Scale, 0))
	b:Block("LShoulder", Vector3.new(3.4, 0.6, 3.4), C(-0.5, 4.9, 0), Color3.fromRGB(150, 90, 50))
	return model, hum, b
end

function GolemRigs.Build(rigName: string, scale: number?)
	local fn = (GolemRigs :: any)[rigName]
	assert(type(fn) == "function", "Unbekanntes Golem-Rig: " .. tostring(rigName))
	return fn(scale)
end

return GolemRigs
