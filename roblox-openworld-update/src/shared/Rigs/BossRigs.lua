--[[
	BossRigs.lua – Sechs ultra-detaillierte Boss-Modelle im Studs-/Voxel-Stil.
	Orientierung an den Mehransichten (Front/Back/Left/Right/3/4):
	jede Seite hat eigene Details (z. B. Noppenplatten am Rücken, Runen an
	den Flanken, Gesicht/Brust vorne).

	Gelenknamen pro Gangart (für ProceduralAnimator):
	  Biped     : Waist, Neck, LShoulder, RShoulder, LElbow, RElbow, LHip, RHip, LKnee, RKnee
	  Quadruped : Body, Head, FL, FR, BL, BR
	  Spider    : Body, Abdomen, Head, L1..L4, R1..R4, L1k..R4k
	  Floating  : Waist, Neck, LShoulder, RShoulder, LElbow, RElbow, Vortex, Ring1..Ring5
]]

local ModelBuilder = require(script.Parent.ModelBuilder)

local BossRigs = {}

local function C(x: number, y: number, z: number)
	return CFrame.new(x, y, z)
end
local A = CFrame.Angles
local rad = math.rad

----------------------------------------------------------------------------
-- 1) Blütenmoos-Bestie – massiver Moosfelsen auf vier Beinen mit riesiger rosa Blüte
----------------------------------------------------------------------------
function BossRigs.Bluetenbestie(scale: number?)
	local b = ModelBuilder.new("Bluetenbestie", 101, scale, 7)
	local stone = Color3.fromRGB(128, 132, 128)
	local mossA, mossB, mossC = Color3.fromRGB(86, 170, 60), Color3.fromRGB(120, 200, 70), Color3.fromRGB(60, 140, 50)
	local pinkA, pinkB, pinkC = Color3.fromRGB(255, 150, 200), Color3.fromRGB(255, 110, 175), Color3.fromRGB(255, 200, 230)

	b:Joint("Body", "Root", C(0, 3, 0))
	b:Rock("Body", Vector3.new(18, 11, 24), C(0, 1.5, 0), stone, 0.14)
	b:Rock("Body", Vector3.new(14, 4, 18), C(0, 8, 1), stone:Lerp(Color3.new(1, 1, 1), 0.05), 0.1)
	b:Block("Body", Vector3.new(16, 2, 20), C(0, -4.6, 0), Color3.fromRGB(90, 92, 90)) -- Bauch
	b:Moss("Body", Vector2.new(17, 23), C(0, 7, 0), { mossA, mossB, mossC }, 0.45)
	b:Moss("Body", Vector2.new(13, 17), C(0, 10, 1), { mossA, mossB }, 0.5)
	-- Flanken: Moospolster + Wurzeln
	for side = -1, 1, 2 do
		for i = 1, 4 do
			b:Block("Body", Vector3.new(1.2, b.Rng:NextNumber(3, 6), b.Rng:NextNumber(3, 5)), C(side * 9.4, b.Rng:NextNumber(-1, 4), -9 + i * 4), mossC, { Studs = true })
		end
		for i = 1, 3 do
			b:Vine("Body", C(side * 9.3, -1, -8 + i * 5), b.Rng:NextNumber(4, 7), Color3.fromRGB(70, 130, 50), mossB)
		end
	end
	-- Rücken (Back View): Noppenplatten-Panzer
	for x = -1, 1 do
		b:Block("Body", Vector3.new(4.5, 1.2, 4.5), C(x * 5, 6.8, 11.5) * A(rad(-18), 0, 0), mossC, { Studs = true })
	end

	-- Riesige Blüte auf dem Rücken
	b:Joint("Bloom", "Body", C(0, 11, 2))
	b:Neon("Bloom", Vector3.new(5, 1.2, 5), C(0, 1.6, 0), Color3.fromRGB(255, 230, 90), 26, 3)
	b:Block("Bloom", Vector3.new(6, 1, 6), C(0, 1, 0), Color3.fromRGB(255, 200, 60), { Studs = true })
	for ring = 1, 2 do
		local count = ring == 1 and 6 or 8
		for i = 1, count do
			local ang = (i / count) * math.pi * 2 + (ring == 2 and math.pi / count or 0)
			local dist = ring == 1 and 5 or 8.5
			local petal = C(math.cos(ang) * dist, ring == 1 and 1.5 or 0.6, math.sin(ang) * dist) * A(0, -ang, 0) * A(0, 0, rad(ring == 1 and 28 or 12))
			local colA = ring == 1 and pinkA or pinkB
			b:Block("Bloom", Vector3.new(6, 0.8, 4), petal, colA, { Studs = true })
			b:Block("Bloom", Vector3.new(3.2, 0.9, 2.4), petal * C(1.6, 0.3, 0), pinkC)
			b:Block("Bloom", Vector3.new(1.6, 1, 1.2), petal * C(3.2, 0.4, 0), Color3.new(1, 1, 1))
		end
	end
	b:Emitter("Bloom", C(0, 2.5, 0), {
		Name = "Pollen", Color = ColorSequence.new(Color3.fromRGB(255, 240, 120), Color3.fromRGB(255, 180, 220)),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 0) }),
		Rate = 14, Lifetime = NumberRange.new(2.5, 4), Speed = NumberRange.new(2, 5), SpreadAngle = Vector2.new(60, 60),
		Acceleration = Vector3.new(0, -0.5, 0),
	})
	-- Kleine Begleitblüten
	for i = 1, 4 do
		local pos = C(b.Rng:NextNumber(-7, 7), 7.6, b.Rng:NextNumber(-9, 10))
		b:Block("Body", Vector3.new(1.2, 0.8, 1.2), pos * C(0, 0.6, 0), Color3.fromRGB(255, 230, 90))
		for k = 0, 3 do
			b:Block("Body", Vector3.new(1.6, 0.5, 1), pos * A(0, k * math.pi / 2, 0) * C(1.1, 0.4, 0), pinkA)
		end
	end

	-- Kopf
	b:Joint("Head", "Body", C(0, 1, -12))
	b:Rock("Head", Vector3.new(11, 8.5, 8), C(0, 0.5, -3.5), stone, 0.12)
	b:Block("Head", Vector3.new(10, 2.5, 7), C(0, -4, -4), Color3.fromRGB(100, 104, 100)) -- Kiefer
	for i = -2, 2 do
		b:Block("Head", Vector3.new(0.9, 1.2, 0.9), C(i * 2, -2.6, -7.4), Color3.fromRGB(240, 236, 220))
	end
	b:Eye("Head", C(-2.8, 1.8, -7.6), Vector3.new(2.2, 1.4, 0.6), Color3.fromRGB(170, 255, 90))
	b:Eye("Head", C(2.8, 1.8, -7.6), Vector3.new(2.2, 1.4, 0.6), Color3.fromRGB(170, 255, 90))
	b:Block("Head", Vector3.new(4, 1, 1.2), C(-2.8, 3.3, -7.4) * A(0, 0, rad(-12)), mossC, { Studs = true })
	b:Block("Head", Vector3.new(4, 1, 1.2), C(2.8, 3.3, -7.4) * A(0, 0, rad(12)), mossC, { Studs = true })
	b:Moss("Head", Vector2.new(10, 7), C(0, 4.7, -3.5), { mossA, mossB }, 0.5)
	b:Block("Head", Vector3.new(1.2, 1.8, 1.2), C(0, 6.5, -3) , Color3.fromRGB(255, 230, 90))
	for k = 0, 4 do
		b:Block("Head", Vector3.new(1.8, 0.5, 1.1), C(0, 7.2, -3) * A(0, k * math.pi * 2 / 5, 0) * C(1.2, 0, 0), pinkB)
	end

	-- Beine
	local legs = { FL = { -7.5, -9 }, FR = { 7.5, -9 }, BL = { -7.5, 8 }, BR = { 7.5, 8 } }
	for name, pos in pairs(legs) do
		b:Joint(name, "Body", C(pos[1], -4, pos[2]))
		b:Rock(name, Vector3.new(5.5, 7, 5.5), C(0, -3, 0), stone:Lerp(Color3.new(0, 0, 0), 0.06), 0.15)
		b:Block(name, Vector3.new(6.5, 1.6, 7.5), C(0, -6.6, -0.6), Color3.fromRGB(104, 106, 104))
		for t = -1, 1 do
			b:Block(name, Vector3.new(1.4, 1.2, 1.4), C(t * 2, -6.7, -4.6), Color3.fromRGB(200, 196, 180))
		end
		b:Moss(name, Vector2.new(5, 5), C(0, 0.4, 0), { mossA, mossC }, 0.4)
	end

	local model, hum = b:Finish()
	return model, hum, b
end

----------------------------------------------------------------------------
-- 2) Geweih-Riese – Rindenkörper, verzweigtes Geweih, hängende Ranken
----------------------------------------------------------------------------
function BossRigs.Geweihriese(scale: number?)
	local b = ModelBuilder.new("Geweihriese", 202, scale, 12)
	local bark, barkDark = Color3.fromRGB(120, 84, 54), Color3.fromRGB(80, 54, 36)
	local moss, mossLight = Color3.fromRGB(70, 150, 60), Color3.fromRGB(120, 200, 80)
	local glow = Color3.fromRGB(150, 255, 110)

	-- Beine
	for side = -1, 1, 2 do
		local hip = side < 0 and "LHip" or "RHip"
		local knee = side < 0 and "LKnee" or "RKnee"
		b:Joint(hip, "Root", C(side * 4, -1, 0))
		b:Block(hip, Vector3.new(5, 7, 5), C(0, -3.5, 0), bark)
		for i = 1, 3 do
			b:Block(hip, Vector3.new(0.8, 6, 0.8), C(-1.8 + i * 0.9, -3.5, -2.6), barkDark)
		end
		b:Joint(knee, hip, C(0, -6.5, 0))
		b:Block(knee, Vector3.new(5.5, 6, 5.5), C(0, -3, 0), bark)
		b:Block(knee, Vector3.new(6.2, 1.8, 8), C(0, -5.6, -0.9), barkDark) -- Wurzelfuß
		for t = -1, 1 do
			b:Block(knee, Vector3.new(1.2, 1, 3), C(t * 2.2, -6, -5) * A(rad(15), t * 0.3, 0), barkDark)
		end
		b:Moss(knee, Vector2.new(5, 5), C(0, 0, 0), { moss, mossLight }, 0.4)
	end

	-- Torso
	b:Joint("Waist", "Root", C(0, 1, 0))
	b:Block("Waist", Vector3.new(14, 14, 9), C(0, 7, 0), bark)
	for i = 0, 6 do -- Rindenfurchen vorne/hinten
		b:Block("Waist", Vector3.new(0.9, 12, 0.8), C(-6 + i * 2, 7, -4.7), barkDark)
		b:Block("Waist", Vector3.new(0.9, 12, 0.8), C(-6 + i * 2, 7, 4.7), barkDark)
	end
	b:Neon("Waist", Vector3.new(4, 4, 1), C(0, 8, -4.9), glow, 22, 2.5) -- Waldherz
	b:Block("Waist", Vector3.new(6, 6, 0.8), C(0, 8, -4.6), barkDark)
	b:Moss("Waist", Vector2.new(14, 9), C(0, 14, 0), { moss, mossLight }, 0.5)
	for i = 1, 6 do
		b:Vine("Waist", C(-6 + i * 2, 13.5, -4.6), b.Rng:NextNumber(3, 8), Color3.fromRGB(60, 120, 40), mossLight)
	end
	-- Rücken: Pilze + Moosnoppen (Back View)
	for i = 1, 5 do
		local cf = C(b.Rng:NextNumber(-5, 5), b.Rng:NextNumber(3, 12), 5)
		b:Block("Waist", Vector3.new(2.4, 0.6, 1.6), cf * C(0, 0, 0.8), Color3.fromRGB(230, 90, 70), { Studs = true })
		b:Block("Waist", Vector3.new(0.8, 0.8, 1), cf, Color3.fromRGB(240, 230, 210))
	end

	-- Kopf + Geweih
	b:Joint("Neck", "Waist", C(0, 14, -0.5))
	b:Block("Neck", Vector3.new(8, 8, 7), C(0, 4, 0), bark)
	b:Block("Neck", Vector3.new(8.4, 2, 7.4), C(0, 7.6, 0), barkDark)
	b:Eye("Neck", C(-2, 4.6, -3.6), Vector3.new(1.8, 1.2, 0.5), glow)
	b:Eye("Neck", C(2, 4.6, -3.6), Vector3.new(1.8, 1.2, 0.5), glow)
	b:Block("Neck", Vector3.new(6, 0.8, 0.6), C(0, 6, -3.6), barkDark) -- Stirn
	for i = -2, 2 do -- Moosbart
		b:Vine("Neck", C(i * 1.2, 1.5, -3.6), 3 + math.abs(i) * -0.5 + 3, moss, mossLight)
	end
	for side = -1, 1, 2 do
		local cf = C(side * 3, 8, 0)
		for seg = 1, 6 do
			cf = cf * C(side * 0.9, 1.4, 0) * A(0, 0, -side * rad(8))
			b:Block("Neck", Vector3.new(1.2, 1.8, 1.2), cf, Color3.fromRGB(196, 170, 130))
			if seg == 2 or seg == 4 or seg == 6 then
				local tine = cf
				for _ = 1, 3 do
					tine = tine * C(side * 0.9, 0.6, -0.4)
					b:Block("Neck", Vector3.new(0.9, 0.9, 0.9), tine, Color3.fromRGB(210, 190, 150))
				end
				b:Block("Neck", Vector3.new(1.6, 1, 1.6), tine * C(0, 0.6, 0), mossLight, { Studs = true })
			end
		end
		b:Vine("Neck", cf, 6, Color3.fromRGB(60, 120, 40), mossLight)
	end

	-- Arme
	for side = -1, 1, 2 do
		local sh = side < 0 and "LShoulder" or "RShoulder"
		local el = side < 0 and "LElbow" or "RElbow"
		b:Joint(sh, "Waist", C(side * 9.5, 12, 0))
		b:Block(sh, Vector3.new(6, 4, 6), C(0, 0.5, 0), barkDark)
		b:Moss(sh, Vector2.new(6, 6), C(0, 2.5, 0), { moss, mossLight }, 0.6)
		b:Block(sh, Vector3.new(5, 9, 5), C(0, -4, 0), bark)
		b:Vine(sh, C(side * 2.6, 1, 0), 9, Color3.fromRGB(60, 120, 40), mossLight)
		b:Joint(el, sh, C(0, -8.5, 0))
		b:Block(el, Vector3.new(6, 8, 6), C(0, -4, 0), bark)
		b:Block(el, Vector3.new(7.5, 5, 7.5), C(0, -9.5, 0), barkDark) -- Wurzelfaust
		for f = -1, 1 do
			b:Block(el, Vector3.new(1.6, 3, 1.6), C(f * 2.4, -12.5, -2), bark)
		end
	end

	local model, hum = b:Finish()
	return model, hum, b
end

----------------------------------------------------------------------------
-- 3) Ruinen-Tempelspinne – Steinkörper mit blauen Runen, 8 Beine
----------------------------------------------------------------------------
function BossRigs.Tempelspinne(scale: number?)
	local b = ModelBuilder.new("Tempelspinne", 303, scale, 6.4)
	local stone, stoneDark = Color3.fromRGB(150, 150, 160), Color3.fromRGB(100, 100, 112)
	local blue = Color3.fromRGB(60, 170, 255)
	local moss = Color3.fromRGB(70, 140, 80)

	b:Joint("Body", "Root", C(0, 1, 0))
	b:Rock("Body", Vector3.new(14, 6, 13), C(0, 0, 0), stone, 0.12, true)
	b:Block("Body", Vector3.new(10, 2, 9), C(0, 3.8, 0), stoneDark, { Studs = true })
	b:Rune("Body", C(0, 0, -6.8), 4, blue)
	b:Moss("Body", Vector2.new(12, 11), C(0, 3.2, 0), { moss, Color3.fromRGB(90, 160, 90) }, 0.25)

	b:Joint("Abdomen", "Body", C(0, 2, 6.5))
	b:Rock("Abdomen", Vector3.new(16, 11, 16), C(0, 2.5, 7), stone, 0.12, true)
	b:Block("Abdomen", Vector3.new(12, 2, 12), C(0, 8.6, 7), stoneDark, { Studs = true })
	-- Tempeldach-Abdomen: Stufen + leuchtende Runen
	b:Block("Abdomen", Vector3.new(8, 2, 8), C(0, 10.4, 7), stone, { Studs = true })
	b:Neon("Abdomen", Vector3.new(3, 1.2, 3), C(0, 12, 7), blue, 28, 3)
	for side = -1, 1, 2 do
		b:Rune("Abdomen", C(side * 8.1, 3, 7) * A(0, side * rad(90), 0), 4.5, blue)
	end
	b:Rune("Abdomen", C(0, 3, 15.1) * A(0, rad(180), 0), 5, blue) -- Rückseite
	for i = 1, 4 do
		b:Neon("Abdomen", Vector3.new(14, 0.4, 0.4), C(0, -1 + i * 2, 15.2), blue)
	end

	b:Joint("Head", "Body", C(0, 0.5, -7))
	b:Rock("Head", Vector3.new(8, 5, 5), C(0, 0, -2), stone, 0.1)
	local eyeSpots = { { -2.2, 1.2 }, { 2.2, 1.2 }, { -1, 2 }, { 1, 2 }, { -3.2, 0 }, { 3.2, 0 } }
	for _, e in ipairs(eyeSpots) do
		b:Eye("Head", C(e[1], e[2], -4.6), Vector3.new(1, 1, 0.4), blue)
	end
	for side = -1, 1, 2 do -- Kieferklauen
		b:Block("Head", Vector3.new(1.4, 1.4, 4), C(side * 1.6, -2.2, -5) * A(rad(20), side * rad(10), 0), stoneDark)
		b:Block("Head", Vector3.new(1, 2, 1), C(side * 1.4, -3.6, -6.6), Color3.fromRGB(220, 230, 255))
	end

	local zs = { -5, -2, 1.5, 5 }
	local spread = { 40, 15, -15, -40 }
	for i = 1, 4 do
		for side = -1, 1, 2 do
			local name = (side < 0 and "L" or "R") .. i
			local yaw = side > 0 and rad(spread[i]) or (math.pi - rad(spread[i]))
			b:Joint(name, "Body", C(side * 6.5, 0, zs[i]) * A(0, yaw, 0))
			-- Oberschenkel (lokal: +X = nach außen)
			b:Block(name, Vector3.new(9, 2.2, 2.2), C(4.2, 2.2, 0) * A(0, 0, rad(28)), stone)
			b:Block(name, Vector3.new(2.6, 2.6, 2.6), C(0.6, 0, 0), stoneDark)
			b:Neon(name, Vector3.new(4, 0.4, 2.3), C(4.2, 2.2, 0) * A(0, 0, rad(28)) * C(0, 1.15, 0), blue)
			b:Joint(name .. "k", name, C(8.2, 4.4, 0))
			b:Block(name .. "k", Vector3.new(2.6, 2.6, 2.6), C(0, 0, 0), stoneDark)
			b:Block(name .. "k", Vector3.new(2, 12.5, 2), C(2.3, -6, 0) * A(0, 0, rad(-20)), stone)
			b:Block(name .. "k", Vector3.new(1.4, 2, 1.4), C(4.4, -12, 0), Color3.fromRGB(80, 80, 92)) -- Spitze
		end
	end

	local model, hum = b:Finish()
	return model, hum, b
end

----------------------------------------------------------------------------
-- 4) Antiker Jaguar-Wächter – Stein, Jaguarkopf-Schulterplatten, Federkrone
----------------------------------------------------------------------------
function BossRigs.Jaguarwaechter(scale: number?)
	local b = ModelBuilder.new("Jaguarwaechter", 404, scale, 9)
	local stone, stoneDark = Color3.fromRGB(176, 178, 172), Color3.fromRGB(130, 132, 128)
	local gold, terra = Color3.fromRGB(214, 166, 84), Color3.fromRGB(214, 110, 80)
	local teal, blue = Color3.fromRGB(40, 190, 160), Color3.fromRGB(70, 150, 230)
	local eye = Color3.fromRGB(255, 220, 80)

	for side = -1, 1, 2 do
		local hip = side < 0 and "LHip" or "RHip"
		local knee = side < 0 and "LKnee" or "RKnee"
		b:Joint(hip, "Root", C(side * 3.6, -1, 0))
		b:Rock(hip, Vector3.new(4.5, 5, 4.5), C(0, -2.5, 0), stone, 0.12, true)
		b:Joint(knee, hip, C(0, -4.6, 0))
		b:Rock(knee, Vector3.new(5, 4.5, 5), C(0, -2.3, 0), stone, 0.12)
		b:Block(knee, Vector3.new(6, 1.8, 7), C(0, -4.2, -0.8), stoneDark, { Studs = true })
	end

	b:Joint("Waist", "Root", C(0, 1, 0))
	-- Gürtel mit Federn + Lendenschurz
	b:Block("Waist", Vector3.new(11, 2, 7), C(0, 0.5, 0), gold, { Studs = true })
	b:Block("Waist", Vector3.new(4, 5, 0.6), C(0, -2.5, -3.5), Color3.fromRGB(110, 70, 50))
	for i = -4, 4 do
		local col = (i % 2 == 0) and teal or blue
		b:Block("Waist", Vector3.new(0.9, 3, 0.4), C(i * 1.2, -1.6, -3.7) * A(0, 0, rad(i * 4)), col)
	end
	b:Rock("Waist", Vector3.new(13, 11, 8), C(0, 7, 0), stone, 0.14, true)
	b:Block("Waist", Vector3.new(9, 5, 1), C(0, 8, -4.3), stoneDark)
	-- Rücken (Back View): Steinplatte mit Noppen + Tempelsymbol
	b:Block("Waist", Vector3.new(11, 8, 1.2), C(0, 8, 4.4), stoneDark, { Studs = true })
	b:Block("Waist", Vector3.new(4, 4, 0.6), C(0, 8.5, 5.1), gold)

	b:Joint("Neck", "Waist", C(0, 12.5, 0))
	b:Rock("Neck", Vector3.new(6, 6, 6), C(0, 3, 0), stone, 0.1)
	-- Goldmaske
	b:Block("Neck", Vector3.new(5, 4.4, 0.8), C(0, 3, -3.3), gold)
	b:Block("Neck", Vector3.new(5.6, 1, 1), C(0, 5, -3.5), terra)
	b:Eye("Neck", C(-1.2, 3.4, -3.8), Vector3.new(1.2, 0.6, 0.4), eye)
	b:Eye("Neck", C(1.2, 3.4, -3.8), Vector3.new(1.2, 0.6, 0.4), eye)
	b:Block("Neck", Vector3.new(2.6, 0.6, 0.4), C(0, 1.9, -3.8), terra)
	-- Federkrone
	for i = -4, 4 do
		local col = (math.abs(i) % 2 == 0) and teal or blue
		b:Block("Neck", Vector3.new(0.9, 5, 0.5), C(i * 0.8, 7.5, -1) * A(rad(-10), 0, rad(-i * 9)), col)
		b:Block("Neck", Vector3.new(0.6, 1.5, 0.55), C(i * 0.8, 7.5, -1) * A(rad(-10), 0, rad(-i * 9)) * C(0, 2.2, 0), Color3.fromRGB(240, 240, 255))
	end
	b:Block("Neck", Vector3.new(6.4, 1.4, 6.4), C(0, 6.2, 0), gold, { Studs = true })

	for side = -1, 1, 2 do
		local sh = side < 0 and "LShoulder" or "RShoulder"
		local el = side < 0 and "LElbow" or "RElbow"
		b:Joint(sh, "Waist", C(side * 8.5, 10.5, 0))
		-- Jaguarkopf-Schulterplatte
		b:Block(sh, Vector3.new(6, 5, 6.5), C(side * 0.5, 1.5, -0.5), gold)
		b:Block(sh, Vector3.new(5, 2, 3), C(side * 0.5, 1, -4.2), terra) -- Schnauze
		b:Neon(sh, Vector3.new(1.2, 0.8, 0.4), C(side * 0.5 - 1.3, 2.6, -3.9), eye, 6)
		b:Neon(sh, Vector3.new(1.2, 0.8, 0.4), C(side * 0.5 + 1.3, 2.6, -3.9), eye, 6)
		for t = -1, 1 do
			b:Block(sh, Vector3.new(0.6, 1, 0.6), C(side * 0.5 + t * 1.4, -0.1, -5.6), Color3.new(1, 1, 1))
		end
		b:Block(sh, Vector3.new(1.6, 1.6, 1.6), C(side * 0.5 - 2.2, 4.4, 0), terra) -- Ohren
		b:Block(sh, Vector3.new(1.6, 1.6, 1.6), C(side * 0.5 + 2.2, 4.4, 0), terra)
		for k = 0, 3 do
			b:Block(sh, Vector3.new(1.4, 0.6, 1.4), C(side * 0.5 - 2.4 + k * 1.6, 2.2, 2.7), Color3.fromRGB(200, 160, 80))
		end
		b:Rock(sh, Vector3.new(4.5, 6, 4.5), C(0, -4, 0), stone, 0.12)
		b:Joint(el, sh, C(0, -6.5, 0))
		b:Rock(el, Vector3.new(5, 5, 5), C(0, -2.5, 0), stone, 0.12)
		b:Block(el, Vector3.new(5.6, 2, 5.6), C(0, -1, 0), gold) -- Armreif
		for f = -1, 1, 2 do
			b:Block(el, Vector3.new(0.5, 2.6, 0.5), C(side * 2.9, -1, f * 1.2), teal) -- Federn am Reif
		end
		b:Block(el, Vector3.new(6, 4.5, 6), C(0, -7, 0), stoneDark, { Studs = true })
	end

	local model, hum = b:Finish()
	return model, hum, b
end

----------------------------------------------------------------------------
-- 5) Vulkan-Magmagolem – glühender Lavakörper, Felsplatten, Vulkankrone
----------------------------------------------------------------------------
function BossRigs.Magmagolem(scale: number?)
	local b = ModelBuilder.new("Magmagolem", 505, scale, 8)
	local lava, lavaHot = Color3.fromRGB(230, 90, 30), Color3.fromRGB(255, 170, 40)
	local rock, rockDark = Color3.fromRGB(64, 56, 62), Color3.fromRGB(40, 34, 40)

	local function lavaBlock(joint: string, size: Vector3, cf: CFrame)
		b:Block(joint, size, cf, lava, { Studs = true })
		-- glühende Adern
		local veins = math.clamp(math.floor(size.Magnitude / 3), 2, 6)
		for _ = 1, veins do
			local face = b.Rng:NextInteger(1, 2) == 1 and -1 or 1
			b:Neon(joint, Vector3.new(b.Rng:NextNumber(0.5, 1.6), b.Rng:NextNumber(0.8, 2.4), 0.3),
				cf * C(b.Rng:NextNumber(-0.4, 0.4) * size.X, b.Rng:NextNumber(-0.4, 0.4) * size.Y, face * (size.Z / 2 + 0.05)), lavaHot)
		end
	end

	for side = -1, 1, 2 do
		local hip = side < 0 and "LHip" or "RHip"
		local knee = side < 0 and "LKnee" or "RKnee"
		b:Joint(hip, "Root", C(side * 3.8, -1, 0))
		lavaBlock(hip, Vector3.new(5, 4.5, 5), C(0, -2.2, 0))
		b:Joint(knee, hip, C(0, -4.2, 0))
		lavaBlock(knee, Vector3.new(5.5, 4, 5.5), C(0, -2, 0))
		b:Block(knee, Vector3.new(6.4, 1.6, 7), C(0, -3.8, -0.5), rockDark, { Studs = true })
		-- Lavatropfen am Fuß
		for d = 1, 3 do
			b:Neon(knee, Vector3.new(0.6, 1.2, 0.6), C(b.Rng:NextNumber(-2.5, 2.5), -4.2, b.Rng:NextNumber(-3, 2)), lavaHot)
			if d == 1 then
				b:Neon(knee, Vector3.new(2.2, 0.3, 2.2), C(0, -4.6, -3), lava)
			end
		end
	end

	b:Joint("Waist", "Root", C(0, 1, 0))
	lavaBlock("Waist", Vector3.new(14, 10, 9), C(0, 5.5, 0))
	lavaBlock("Waist", Vector3.new(16, 6, 10), C(0, 12, 0))
	-- Gesicht in der Brust: Augen + Maul mit Zähnen (Front View)
	b:Block("Waist", Vector3.new(10, 6, 0.6), C(0, 6, -4.8), Color3.fromRGB(255, 200, 80), { Material = Enum.Material.Neon })
	b:Block("Waist", Vector3.new(8, 4, 0.7), C(0, 5.5, -4.9), Color3.fromRGB(255, 120, 30), { Material = Enum.Material.Neon })
	for i = -3, 3 do
		b:Block("Waist", Vector3.new(0.9, 1.4, 0.9), C(i * 1.3, 8, -5.2), rockDark) -- obere Zähne
		if i ~= 0 then
			b:Block("Waist", Vector3.new(0.9, 1.2, 0.9), C(i * 1.3, 3.2, -5.2), rockDark)
		end
	end
	b:Eye("Waist", C(-3, 12.5, -5.2), Vector3.new(2.6, 1.4, 0.6), Color3.fromRGB(255, 240, 160))
	b:Eye("Waist", C(3, 12.5, -5.2), Vector3.new(2.6, 1.4, 0.6), Color3.fromRGB(255, 240, 160))
	b:Block("Waist", Vector3.new(4, 1.2, 1), C(-3, 14, -5.3) * A(0, 0, rad(-14)), rockDark)
	b:Block("Waist", Vector3.new(4, 1.2, 1), C(3, 14, -5.3) * A(0, 0, rad(14)), rockDark)
	-- Rücken: dunkle Felsplatte mit Noppen (Back View)
	b:Block("Waist", Vector3.new(14, 12, 1.2), C(0, 9, 5), rockDark, { Studs = true })
	b:Neon("Waist", Vector3.new(3, 3, 0.4), C(0, 9, 5.7), lava, 12, 2) -- glühender Riss im Rücken

	-- Kopf = Vulkankrone
	b:Joint("Neck", "Waist", C(0, 15, 0))
	b:Block("Neck", Vector3.new(14, 2.5, 9), C(0, 1.2, 0), rock, { Studs = true })
	b:Block("Neck", Vector3.new(10, 3, 7), C(0, 3.8, 0), rock, { Studs = true })
	b:Block("Neck", Vector3.new(6, 3, 5), C(0, 6.6, 0), rockDark, { Studs = true })
	b:Neon("Neck", Vector3.new(3, 1, 2.6), C(0, 8.2, 0), lavaHot, 30, 4)
	for i = 1, 4 do -- Lavaströme den Krater herunter
		local ang = i * math.pi / 2 + 0.4
		b:Neon("Neck", Vector3.new(0.8, 4, 0.8), C(math.cos(ang) * 3, 5, math.sin(ang) * 2.4) * A(math.sin(ang) * 0.4, 0, -math.cos(ang) * 0.4), lava)
	end
	local fireAtt = Instance.new("Attachment")
	fireAtt.CFrame = CFrame.new(0, 9 * b.Scale, 0)
	fireAtt.Parent = b.Joints.Neck
	local fire = Instance.new("Fire")
	fire.Size = 10 * b.Scale
	fire.Heat = 18
	fire.Color = Color3.fromRGB(255, 120, 30)
	fire.SecondaryColor = Color3.fromRGB(255, 220, 80)
	fire.Parent = fireAtt
	local smoke = Instance.new("Smoke")
	smoke.Size = 6 * b.Scale
	smoke.RiseVelocity = 8
	smoke.Opacity = 0.18
	smoke.Color = Color3.fromRGB(90, 86, 90)
	smoke.Parent = fireAtt
	b:Emitter("Neck", C(0, 8.5, 0), {
		Name = "Embers", Color = ColorSequence.new(lavaHot, Color3.fromRGB(255, 60, 20)),
		Size = NumberSequence.new(0.5, 0), Rate = 30, Lifetime = NumberRange.new(1.2, 2.4),
		Speed = NumberRange.new(8, 16), SpreadAngle = Vector2.new(25, 25), Acceleration = Vector3.new(0, -12, 0), LightEmission = 1,
	})

	for side = -1, 1, 2 do
		local sh = side < 0 and "LShoulder" or "RShoulder"
		local el = side < 0 and "LElbow" or "RElbow"
		b:Joint(sh, "Waist", C(side * 10, 13, 0))
		b:Block(sh, Vector3.new(7, 5, 8), C(side * 0.6, 1.8, 0), rock, { Studs = true }) -- Felsschulter
		b:Block(sh, Vector3.new(5, 2, 6), C(side * 1, 4.6, 0), rockDark, { Studs = true })
		for d = 1, 3 do
			b:Neon(sh, Vector3.new(0.6, 1.6, 0.6), C(side * 0.6 + b.Rng:NextNumber(-3, 3), -0.8, b.Rng:NextNumber(-3.5, 3.5)), lavaHot)
			if d == 3 then
				b:Neon(sh, Vector3.new(0.5, 2.4, 0.5), C(side * 3.2, -1.6, 2), lava)
			end
		end
		lavaBlock(sh, Vector3.new(5, 6.5, 5), C(0, -3.5, 0))
		b:Joint(el, sh, C(0, -6.6, 0))
		lavaBlock(el, Vector3.new(5.5, 5, 5.5), C(0, -2.5, 0))
		-- Riesige Lavafaust mit Fingern
		b:Block(el, Vector3.new(7, 5, 7), C(0, -7.2, 0), lava, { Studs = true })
		for f = -1, 1 do
			b:Block(el, Vector3.new(1.8, 2.6, 1.8), C(f * 2.3, -10.4, -2), lava)
			b:Neon(el, Vector3.new(1.9, 0.4, 1.9), C(f * 2.3, -9.4, -2), lavaHot)
		end
		b:Block(el, Vector3.new(1.8, 2.4, 1.8), C(side * -3.3, -8, -1.5), lava) -- Daumen
	end

	local model, hum = b:Finish()
	return model, hum, b
end

----------------------------------------------------------------------------
-- 6) Pyramiden-Wächter – Sandsteinkörper, Pyramidenkopf mit Smaragd, Sandwirbel
----------------------------------------------------------------------------
function BossRigs.Pyramidenwaechter(scale: number?)
	local b = ModelBuilder.new("Pyramidenwaechter", 606, scale, 13)
	local sand, sandDark, sandLight = Color3.fromRGB(222, 192, 132), Color3.fromRGB(190, 158, 100), Color3.fromRGB(240, 216, 160)
	local gold = Color3.fromRGB(230, 180, 50)
	local emerald = Color3.fromRGB(40, 220, 170)

	-- Sandwirbel (rotierende Ringe aus Sandblöcken)
	b:Joint("Vortex", "Root", C(0, -2, 0))
	local rings = { { r = 2.5, y = -9.5, n = 8 }, { r = 3.5, y = -7.5, n = 10 }, { r = 4.6, y = -5.3, n = 12 }, { r = 5.8, y = -3, n = 14 }, { r = 7, y = -0.6, n = 16 } }
	for i, ring in ipairs(rings) do
		local name = "Ring" .. i
		b:Joint(name, "Vortex", C(0, ring.y, 0))
		for k = 1, ring.n do
			local ang = (k / ring.n) * math.pi * 2
			local col = (k % 3 == 0) and sandLight or ((k % 3 == 1) and sand or sandDark)
			b:Block(name, Vector3.new(1.8, 1.4, 1.8), C(math.cos(ang) * ring.r, b.Rng:NextNumber(-0.3, 0.3), math.sin(ang) * ring.r) * A(0, -ang, 0), col, { Studs = true })
		end
	end
	b:Block("Vortex", Vector3.new(11, 1, 11), C(0, -11.6, 0), sandDark, { Studs = true }) -- Sockel
	b:Block("Vortex", Vector3.new(7, 1, 7), C(0, -10.8, 0), sand, { Studs = true })
	b:Emitter("Vortex", C(0, -10, 0), {
		Name = "SandDust", Texture = "rbxasset://textures/particles/smoke_main.dds",
		Color = ColorSequence.new(sandLight, sand), Size = NumberSequence.new(2, 6),
		Transparency = NumberSequence.new(0.6, 1), Rate = 18, Lifetime = NumberRange.new(1.5, 2.5),
		Speed = NumberRange.new(3, 6), SpreadAngle = Vector2.new(80, 10), LightEmission = 0,
	})

	-- Schwebender Torso
	b:Joint("Waist", "Root", C(0, 1, 0))
	b:Rock("Waist", Vector3.new(7, 5, 5), C(0, 1.5, 0), sand, 0.1) -- Bauch
	b:Block("Waist", Vector3.new(4, 3, 0.6), C(0, 1.5, -2.8), sandDark)
	b:Neon("Waist", Vector3.new(2.2, 0.3, 0.3), C(0, 2.2, -3.15), emerald) -- Hieroglyphe
	b:Neon("Waist", Vector3.new(0.3, 1.6, 0.3), C(-0.8, 1.2, -3.15), emerald)
	b:Rock("Waist", Vector3.new(13, 8, 8), C(0, 8, 0), sand, 0.14, true)
	for x = -1, 1, 2 do
		b:Rock("Waist", Vector3.new(5, 4, 4), C(x * 3.2, 9, -3.5), sandLight, 0.1)
	end
	b:Block("Waist", Vector3.new(11, 7, 1), C(0, 8, 4.3), sandDark, { Studs = true }) -- Rücken
	b:Block("Waist", Vector3.new(13.4, 1, 8.4), C(0, 4.3, 0), gold) -- Goldgürtel

	-- Pyramidenkopf mit Goldband und Smaragd
	b:Joint("Neck", "Waist", C(0, 12, 0))
	b:Block("Neck", Vector3.new(4, 3, 4), C(0, 1.5, 0), Color3.fromRGB(50, 44, 40)) -- dunkles Gesicht
	b:Eye("Neck", C(-0.9, 1.6, -2.1), Vector3.new(0.8, 0.8, 0.3), emerald)
	b:Eye("Neck", C(0.9, 1.6, -2.1), Vector3.new(0.8, 0.8, 0.3), emerald)
	local levels = { 7, 5.6, 4.2, 2.8, 1.6 }
	for i, w in ipairs(levels) do
		b:Block("Neck", Vector3.new(w, 1.3, w), C(0, 3 + i * 1.3, 0), i % 2 == 0 and sandLight or sand, { Studs = i == #levels })
	end
	b:Block("Neck", Vector3.new(7.4, 0.9, 7.4), C(0, 4.2, 0), gold)
	b:Neon("Neck", Vector3.new(2, 2.4, 0.8), C(0, 5.2, -3.8), emerald, 14, 3)
	b:Block("Neck", Vector3.new(3, 3.2, 0.6), C(0, 5.2, -3.6), gold)
	for side = -1, 1, 2 do
		b:Block("Neck", Vector3.new(2.6, 0.7, 0.6), C(side * 2.2, 5.6, -3.6) * A(0, 0, side * rad(-30)), gold)
	end

	for side = -1, 1, 2 do
		local sh = side < 0 and "LShoulder" or "RShoulder"
		local el = side < 0 and "LElbow" or "RElbow"
		b:Joint(sh, "Waist", C(side * 8.5, 10, 0))
		b:Rock(sh, Vector3.new(5.5, 5, 5.5), C(side * 0.4, 0.5, 0), sand, 0.12)
		b:Block(sh, Vector3.new(3.2, 5, 3.2), C(0, -4.5, 0), sandDark)
		b:Joint(el, sh, C(0, -7, 0))
		b:Block(el, Vector3.new(4.2, 5, 4.2), C(0, -2.2, 0), sand)
		b:Block(el, Vector3.new(4.8, 1.6, 4.8), C(0, -1.6, 0), gold) -- Goldarmreif
		b:Block(el, Vector3.new(5, 3.6, 4.2), C(0, -6.4, 0), sandLight, { Studs = true }) -- Hand
		for f = -1, 2 do
			b:Block(el, Vector3.new(1.1, 2.6, 1.1), C(-1.6 + f * 1.1, -9.2, -1), sand)
		end
		-- schwebende Sandbrocken um die Arme
		for _ = 1, 2 do
			b:Block(el, Vector3.new(1, 1, 1), C(side * b.Rng:NextNumber(3, 4.5), b.Rng:NextNumber(-6, 0), b.Rng:NextNumber(-2, 2)), sandLight)
		end
	end

	local model, hum = b:Finish()
	return model, hum, b
end

function BossRigs.Build(rigName: string, scale: number?)
	local fn = (BossRigs :: any)[rigName]
	assert(type(fn) == "function", "Unbekanntes Boss-Rig: " .. tostring(rigName))
	return fn(scale)
end

return BossRigs
