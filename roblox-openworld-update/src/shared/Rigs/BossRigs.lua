--[[
	BossRigs.lua – Drei ultra-detaillierte Boss-Modelle im Studs-/Voxel-Stil
	(Duneshard Warden, Pyroclad Crusher, Quetzalstone Warden).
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

-- Hilfen für Noppen-Platten, deren Noppenseite nach hinten (+Z) bzw. außen zeigt
local BACK = A(rad(90), 0, 0)

----------------------------------------------------------------------------
-- 1) Duneshard Warden – Sandstein-Golem auf einem Sandtornado (Wüstenruinen)
--    Pyramidenkopf mit türkisem Juwel in Goldfassung, türkise Augen,
--    Goldarmreifen, schwebende Steinbrocken, Noppen-Rückenplatte
----------------------------------------------------------------------------
function BossRigs.DuneshardWarden(scale: number?)
	local b = ModelBuilder.new("DuneshardWarden", 1101, scale, 13)
	local sand, sandDark, sandLight = Color3.fromRGB(214, 180, 122), Color3.fromRGB(178, 144, 92), Color3.fromRGB(236, 208, 152)
	local carve = Color3.fromRGB(160, 126, 80)
	local gold, goldDark = Color3.fromRGB(232, 182, 52), Color3.fromRGB(186, 136, 36)
	local turq = Color3.fromRGB(40, 230, 205)
	local face = Color3.fromRGB(56, 46, 38)

	-- Sandtornado: 5 gegenläufig drehende Ringe, unten schmal, oben breit
	b:Joint("Vortex", "Root", C(0, -2, 0))
	local rings = { { r = 2.2, y = -9.6, n = 9 }, { r = 3.2, y = -7.6, n = 11 }, { r = 4.3, y = -5.5, n = 13 }, { r = 5.5, y = -3.3, n = 16 }, { r = 6.6, y = -1.0, n = 19 } }
	for i, ring in ipairs(rings) do
		local name = "Ring" .. i
		b:Joint(name, "Vortex", C(0, ring.y, 0))
		for k = 1, ring.n do
			local ang = (k / ring.n) * math.pi * 2
			local col = (k % 3 == 0) and sandLight or ((k % 3 == 1) and sand or sandDark)
			local h = b.Rng:NextNumber(1.1, 1.7)
			b:Block(name, Vector3.new(1.7, h, 1.7), C(math.cos(ang) * ring.r, b.Rng:NextNumber(-0.35, 0.35), math.sin(ang) * ring.r) * A(0, -ang + b.Rng:NextNumber(-0.2, 0.2), 0), col, { Studs = k % 2 == 0 })
			if k % 4 == 0 then -- herausfliegende Sandkörner
				b:Block(name, Vector3.new(0.7, 0.7, 0.7), C(math.cos(ang) * (ring.r + 1.6), b.Rng:NextNumber(-0.8, 0.8), math.sin(ang) * (ring.r + 1.6)), sandLight)
			end
		end
	end
	-- Sandhaufen am Boden
	b:Block("Vortex", Vector3.new(12, 1, 12), C(0, -11.6, 0), sandDark, { Studs = true })
	b:Block("Vortex", Vector3.new(8.5, 1, 8.5), C(0, -10.8, 0), sand, { Studs = true })
	for k = 1, 10 do
		local ang = k / 10 * math.pi * 2
		b:Block("Vortex", Vector3.new(1.4, 0.8, 1.4), C(math.cos(ang) * 6.8, -11.2, math.sin(ang) * 6.8) * A(0, ang, 0), k % 2 == 0 and sandLight or sand)
	end
	b:Emitter("Vortex", C(0, -10, 0), {
		Name = "SandDust", Texture = "rbxasset://textures/particles/smoke_main.dds",
		Color = ColorSequence.new(sandLight, sand), Size = NumberSequence.new(2, 7),
		Transparency = NumberSequence.new(0.55, 1), Rate = 22, Lifetime = NumberRange.new(1.5, 2.6),
		Speed = NumberRange.new(3, 7), SpreadAngle = Vector2.new(85, 10), LightEmission = 0,
	})
	b:Emitter("Vortex", C(0, -5, 0), {
		Name = "SandSwirl", Color = ColorSequence.new(sandLight, Color3.fromRGB(255, 225, 150)),
		Size = NumberSequence.new(0.45, 0), Rate = 26, Lifetime = NumberRange.new(0.8, 1.6),
		Speed = NumberRange.new(5, 10), SpreadAngle = Vector2.new(180, 25), LightEmission = 0.2,
	})

	-- Becken + Oberschenkel-Stümpfe, die im Tornado verschwinden
	b:Joint("Waist", "Root", C(0, 1, 0))
	b:Rock("Waist", Vector3.new(8.5, 3, 5.6), C(0, -0.8, 0), sand, 0.1)
	for side = -1, 1, 2 do
		b:Block("Waist", Vector3.new(3, 3.4, 3.2), C(side * 2.4, -3.4, 0), sandDark, { Studs = true })
	end
	-- Bauch mit eingemeißelter Spiral-Hieroglyphe
	b:Rock("Waist", Vector3.new(8, 4.6, 5.8), C(0, 2.6, 0), sand, 0.1)
	b:Block("Waist", Vector3.new(3.4, 3.2, 0.4), C(0, 2.6, -3), carve)
	for _, bar in ipairs({ { 0, 1.2, 2.6, 0.45 }, { 1.1, 0.3, 0.45, 2.2 }, { -0.2, -0.75, 2.2, 0.45 }, { -1.1, 0.1, 0.45, 1.3 }, { 0, 0.3, 1.2, 0.45 } }) do
		b:Block("Waist", Vector3.new(bar[3], bar[4], 0.3), C(bar[1], 2.6 + bar[2], -3.25), sandDark)
	end
	-- Brustpanzer
	b:Rock("Waist", Vector3.new(14, 8, 8.4), C(0, 8.6, 0), sand, 0.12, true)
	for side = -1, 1, 2 do
		b:Rock("Waist", Vector3.new(5.6, 4.2, 1.4), C(side * 3.3, 9.6, -4.5), sandLight, 0.08)
		b:Block("Waist", Vector3.new(4.6, 0.4, 0.5), C(side * 3.3, 7.4, -5), carve) -- Plattenfuge
	end
	b:Block("Waist", Vector3.new(2.4, 2.4, 0.5), C(0, 6.6, -4.4), carve) -- Brust-Glyphe
	b:Block("Waist", Vector3.new(1.2, 1.2, 0.4), C(0, 6.6, -4.7), sandDark)
	-- Rücken (Back View): große Noppenplatte + Querfugen
	b:Block("Waist", Vector3.new(11.6, 1.2, 7.4), C(0, 8.8, 4.6) * BACK, sandLight, { Studs = true })
	b:Block("Waist", Vector3.new(8, 1, 3.2), C(0, 3, 3.4) * BACK, sandDark, { Studs = true })
	-- Schwebende Brocken um den Körper
	for i = 1, 7 do
		local ang = i / 7 * math.pi * 2
		local r = b.Rng:NextNumber(9.5, 11.5)
		local s = b.Rng:NextNumber(0.8, 1.6)
		b:Block("Waist", Vector3.new(s, s, s), C(math.cos(ang) * r, b.Rng:NextNumber(0, 13), math.sin(ang) * r * 0.7) * A(b.Rng:NextNumber(0, 1), b.Rng:NextNumber(0, 1), 0), i % 2 == 0 and sandLight or sand, { Studs = true })
	end

	-- Kopf: dunkles Gesicht unter der Pyramide, türkise Augen
	b:Joint("Neck", "Waist", C(0, 12.8, -0.4))
	b:Block("Neck", Vector3.new(4.6, 3.2, 4.2), C(0, 1.6, 0), face)
	b:Eye("Neck", C(-1, 1.7, -2.15), Vector3.new(0.9, 0.7, 0.3), turq)
	b:Eye("Neck", C(1, 1.7, -2.15), Vector3.new(0.9, 0.7, 0.3), turq)
	local widths = { 8, 6.6, 5.2, 3.8, 2.4 }
	for i, w in ipairs(widths) do
		local y = 3.6 + (i - 0.5) * 1.3
		b:Block("Neck", Vector3.new(w, 1.3, w), C(0, y, 0), i % 2 == 0 and sandLight or sand, { Studs = true })
	end
	b:Block("Neck", Vector3.new(1.2, 1, 1.2), C(0, 10.4, 0), sandLight, { Studs = true }) -- Spitze
	b:Block("Neck", Vector3.new(8.3, 0.7, 8.3), C(0, 3.5, 0), gold) -- Goldband
	-- Juwel in Goldfassung mit Flügel-Ornament (Front)
	b:Block("Neck", Vector3.new(3.6, 3.8, 0.6), C(0, 5.6, -3.45), gold)
	b:Block("Neck", Vector3.new(2.6, 2.9, 0.4), C(0, 5.6, -3.75), goldDark)
	b:Neon("Neck", Vector3.new(1.9, 2.3, 0.7), C(0, 5.6, -3.95), turq, 16, 3)
	b:Block("Neck", Vector3.new(0.8, 0.8, 0.5), C(0, 7.8, -3.4), gold)
	for side = -1, 1, 2 do
		b:Block("Neck", Vector3.new(2.6, 0.7, 0.5), C(side * 2.5, 6.3, -3.4) * A(0, 0, side * rad(-28)), gold)
		b:Block("Neck", Vector3.new(1.8, 0.6, 0.5), C(side * 2.6, 5.2, -3.3) * A(0, 0, side * rad(-12)), goldDark)
	end
	for i = 1, 3 do -- Brocken um den Kopf
		local ang = i * 2.1
		b:Block("Neck", Vector3.new(0.9, 0.9, 0.9), C(math.cos(ang) * 5.6, 5 + i, math.sin(ang) * 5.6) * A(0.5, ang, 0), sandLight)
	end

	-- Arme: Würfelschulter, Gelenkkugel, Goldarmreif, Blockhand mit Fingern
	for side = -1, 1, 2 do
		local sh = side < 0 and "LShoulder" or "RShoulder"
		local el = side < 0 and "LElbow" or "RElbow"
		b:Joint(sh, "Waist", C(side * 8.8, 10.6, 0))
		b:Rock(sh, Vector3.new(6, 5.6, 6), C(side * 0.6, 0.6, 0), sandLight, 0.12, true)
		b:Block(sh, Vector3.new(3.6, 4.6, 3.6), C(0, -4.2, 0), sandDark)
		b:Block(sh, Vector3.new(2.6, 2.6, 2.6), C(0, -6.8, 0), face) -- Gelenk
		b:Joint(el, sh, C(0, -7.2, 0))
		b:Rock(el, Vector3.new(4.6, 4.8, 4.6), C(0, -2.4, 0), sand, 0.1)
		b:Block(el, Vector3.new(5.3, 1.6, 5.3), C(0, -4, 0), gold) -- Goldarmreif
		b:Block(el, Vector3.new(5.4, 0.35, 5.4), C(0, -3.4, 0), goldDark)
		b:Block(el, Vector3.new(5.4, 0.35, 5.4), C(0, -4.6, 0), goldDark)
		b:Rock(el, Vector3.new(5.2, 3.8, 4.6), C(0, -6.8, 0), sandLight, 0.08, true) -- Handfläche
		for f = 0, 3 do
			b:Block(el, Vector3.new(1.1, 2.6, 1.2), C(-1.7 + f * 1.13, -9.8, -1.1), sand, { Studs = true })
		end
		b:Block(el, Vector3.new(1.2, 2.4, 1.2), C(side * -3, -7.4, -1.4) * A(0, 0, side * rad(20)), sand) -- Daumen
		b:Block(el, Vector3.new(1, 1, 1), C(side * 3.6, -2, 1.2) * A(0.4, 0.3, 0), sandLight) -- Brocken
	end

	local model, hum = b:Finish()
	return model, hum, b
end

----------------------------------------------------------------------------
-- 2) Pyroclad Crusher – Magma-Elementar (Vulkan)
--    Geschmolzener Körper, Obsidian-Noppenplatten, Mini-Vulkan mit Flamme
--    und Rauch, glühende Augen, feuriges Maul, tropfende Lava
----------------------------------------------------------------------------
function BossRigs.PyrocladCrusher(scale: number?)
	local b = ModelBuilder.new("PyrocladCrusher", 2202, scale, 8)
	local lava, lavaRed, lavaHot = Color3.fromRGB(236, 96, 32), Color3.fromRGB(206, 58, 26), Color3.fromRGB(255, 172, 48)
	local glow = Color3.fromRGB(255, 222, 110)
	local obs, obsDark = Color3.fromRGB(62, 56, 66), Color3.fromRGB(38, 34, 42)

	local function molten(joint: string, size: Vector3, cf: CFrame, veins: number?)
		b:Rock(joint, size, cf, lava, 0.22, true)
		local n = math.clamp(math.floor(size.Magnitude / 2.5), 3, 9)
		local half = size / 2
		for _ = 1, n do
			local f = b.Rng:NextInteger(1, 3)
			local pos
			if f == 1 then
				pos = Vector3.new((b.Rng:NextInteger(0, 1) * 2 - 1) * (half.X + 0.1), b.Rng:NextNumber(-0.4, 0.4) * size.Y, b.Rng:NextNumber(-0.4, 0.4) * size.Z)
			elseif f == 2 then
				pos = Vector3.new(b.Rng:NextNumber(-0.4, 0.4) * size.X, b.Rng:NextNumber(-0.4, 0.4) * size.Y, (b.Rng:NextInteger(0, 1) * 2 - 1) * (half.Z + 0.1))
			else
				pos = Vector3.new(b.Rng:NextNumber(-0.4, 0.4) * size.X, half.Y + 0.1, b.Rng:NextNumber(-0.4, 0.4) * size.Z)
			end
			local s = b.Rng:NextNumber(0.9, 1.7)
			b:Block(joint, Vector3.new(s, s, s), cf * CFrame.new(pos), b.Rng:NextNumber() < 0.5 and lavaRed or lavaHot, { Studs = true })
		end
		for _ = 1, veins or 2 do
			local side = b.Rng:NextInteger(0, 1) * 2 - 1
			b:Neon(joint, Vector3.new(b.Rng:NextNumber(0.4, 1.1), b.Rng:NextNumber(1, 2.4), 0.3), cf * C(b.Rng:NextNumber(-0.35, 0.35) * size.X, b.Rng:NextNumber(-0.35, 0.35) * size.Y, side * (half.Z + 0.12)), lavaHot)
		end
	end
	local function drip(joint: string, cf: CFrame, len: number)
		b:Neon(joint, Vector3.new(0.5, len, 0.5), cf * C(0, -len / 2, 0), lavaHot)
		b:Neon(joint, Vector3.new(0.85, 0.85, 0.85), cf * C(0, -len, 0), glow)
	end

	-- Beine
	for side = -1, 1, 2 do
		local hip = side < 0 and "LHip" or "RHip"
		local knee = side < 0 and "LKnee" or "RKnee"
		b:Joint(hip, "Root", C(side * 4.2, -1, 0))
		molten(hip, Vector3.new(5, 4.6, 5), C(0, -2.2, 0))
		b:Joint(knee, hip, C(0, -4.2, 0))
		molten(knee, Vector3.new(5.6, 3.6, 5.6), C(0, -1.8, 0))
		b:Block(knee, Vector3.new(6.6, 1.6, 7.4), C(0, -3.8, -0.6), lavaRed, { Studs = true })
		for t = -1, 1 do
			b:Block(knee, Vector3.new(1.6, 1.2, 1.4), C(t * 2.2, -4, -4.7), lava, { Studs = true })
		end
		drip(knee, C(side * 2.7, -2.4, -2.9), 1.4)
		b:Neon(knee, Vector3.new(3.4, 0.2, 3.4), C(0, -4.55, -1), lavaHot) -- Lavapfütze
	end

	-- Körper = Kopf: Gesicht mit feurigem Maul in der Brust
	b:Joint("Waist", "Root", C(0, 1, 0))
	molten("Waist", Vector3.new(15, 9, 10), C(0, 4, 0), 3)
	molten("Waist", Vector3.new(16, 7, 10.5), C(0, 11, 0), 3)
	-- Maul
	b:Block("Waist", Vector3.new(11.4, 1.4, 1.4), C(0, 9.4, -5.4), lava, { Studs = true }) -- Oberlippe
	b:Block("Waist", Vector3.new(11.4, 1.6, 1.6), C(0, 3.6, -5.3), lavaRed, { Studs = true }) -- Unterkiefer
	local mouth = b:Neon("Waist", Vector3.new(9.6, 4.6, 0.5), C(0, 6.5, -5.35), glow, 18, 3)
	mouth.Name = "Mouth"
	b:Block("Waist", Vector3.new(9.6, 1.4, 0.4), C(0, 5, -5.5), Color3.fromRGB(255, 140, 40), { Material = Enum.Material.Neon }) -- Zunge
	for i = -2, 2 do
		b:Block("Waist", Vector3.new(1.2, 1.9, 0.9), C(i * 2, 8, -5.75), Color3.fromRGB(255, 196, 96)) -- Reißzähne oben
	end
	for i = -1, 1 do
		b:Block("Waist", Vector3.new(1.1, 1.5, 0.9), C(i * 2.6 + 1, 4.9, -5.75), Color3.fromRGB(255, 196, 96)) -- Zähne unten
	end
	-- Augen + wütende Obsidian-Brauen
	b:Eye("Waist", C(-3.6, 12.3, -5.45), Vector3.new(3, 1.4, 0.6), glow)
	b:Eye("Waist", C(3.6, 12.3, -5.45), Vector3.new(3, 1.4, 0.6), glow)
	b:Block("Waist", Vector3.new(4.6, 1.4, 1.4), C(-3.5, 13.7, -5.55) * A(0, 0, rad(-16)), obsDark, { Studs = true })
	b:Block("Waist", Vector3.new(4.6, 1.4, 1.4), C(3.5, 13.7, -5.55) * A(0, 0, rad(16)), obsDark, { Studs = true })
	-- Obsidian-Kappe mit Noppen (Draufsicht)
	b:Block("Waist", Vector3.new(17, 2.2, 11.4), C(0, 15.5, 0.2), obs, { Studs = true })
	b:Block("Waist", Vector3.new(12, 1.4, 8.4), C(0, 17.2, 0.6), obsDark, { Studs = true })
	b:Block("Waist", Vector3.new(16.6, 1.4, 1.8), C(0, 14.4, -5.1), obsDark, { Studs = true }) -- Stirnkante
	-- Rücken: große Obsidian-Noppenplatte (Back View)
	b:Block("Waist", Vector3.new(13, 1.4, 11), C(0, 9, 5.6) * BACK, obs, { Studs = true })
	b:Block("Waist", Vector3.new(8, 1.2, 6), C(0, 8, 6.6) * BACK, obsDark, { Studs = true })
	b:Neon("Waist", Vector3.new(0.6, 6, 0.3), C(-4.2, 8, 6.35), lavaHot)
	b:Neon("Waist", Vector3.new(0.6, 4, 0.3), C(4.6, 9, 6.35), lavaHot)
	-- tropfende Lava am Körper
	for i = 1, 6 do
		drip("Waist", C(b.Rng:NextNumber(-6.5, 6.5), -0.4, b.Rng:NextNumber(-4.5, 4.5)), b.Rng:NextNumber(1, 2.2))
	end

	-- Mini-Vulkan auf dem Kopf mit Flamme + Rauch
	b:Joint("Neck", "Waist", C(0, 17.9, 0.6))
	local tiers = { { 5.4, 1.6, 4.8 }, { 4, 1.6, 3.6 }, { 2.8, 1.4, 2.6 } }
	local y = 0
	for i, t in ipairs(tiers) do
		y += t[2] / 2
		b:Block("Neck", Vector3.new(t[1], t[2], t[3]), C(0, y, 0), i % 2 == 0 and obsDark or obs, { Studs = true })
		y += t[2] / 2
	end
	b:Neon("Neck", Vector3.new(1.8, 0.5, 1.6), C(0, y + 0.05, 0), lavaHot, 30, 4) -- Krater
	for i = 1, 4 do -- Lavaströme
		local ang = i * math.pi / 2 + 0.5
		b:Neon("Neck", Vector3.new(0.6, 2.6, 0.6), C(math.cos(ang) * 1.8, 2.8, math.sin(ang) * 1.6) * A(math.sin(ang) * 0.45, 0, -math.cos(ang) * 0.45), lava)
	end
	local fireAtt = Instance.new("Attachment")
	fireAtt.CFrame = CFrame.new(0, (y + 1.2) * b.Scale, 0)
	fireAtt.Parent = b.Joints.Neck
	local fire = Instance.new("Fire")
	fire.Size = 5 * b.Scale
	fire.Heat = 16
	fire.Color = Color3.fromRGB(255, 120, 30)
	fire.SecondaryColor = Color3.fromRGB(255, 220, 80)
	fire.Parent = fireAtt
	local smoke = Instance.new("Smoke")
	smoke.Size = 5 * b.Scale
	smoke.RiseVelocity = 7
	smoke.Opacity = 0.22
	smoke.Color = Color3.fromRGB(80, 76, 80)
	smoke.Parent = fireAtt
	b:Emitter("Neck", C(0, y + 0.6, 0), {
		Name = "Embers", Color = ColorSequence.new(lavaHot, Color3.fromRGB(255, 60, 20)),
		Size = NumberSequence.new(0.5, 0), Rate = 28, Lifetime = NumberRange.new(1.2, 2.4),
		Speed = NumberRange.new(8, 16), SpreadAngle = Vector2.new(25, 25), Acceleration = Vector3.new(0, -12, 0), LightEmission = 1,
	})

	-- Arme: Obsidian-Schulterplatten, geschmolzene Fäuste
	for side = -1, 1, 2 do
		local sh = side < 0 and "LShoulder" or "RShoulder"
		local el = side < 0 and "LElbow" or "RElbow"
		b:Joint(sh, "Waist", C(side * 9.6, 10.6, 0))
		b:Block(sh, Vector3.new(6.2, 2.6, 7), C(side * 0.6, 1.6, 0), obs, { Studs = true })
		b:Block(sh, Vector3.new(4.4, 1.2, 5.4), C(side * 0.8, 3.4, 0), obsDark, { Studs = true })
		b:Block(sh, Vector3.new(2.6, 1.2, 7), C(side * 3.6, 0.6, 0) * A(0, 0, side * rad(90)), obs, { Studs = true })
		molten(sh, Vector3.new(5, 6, 5), C(0, -3, 0))
		drip(sh, C(side * 2, -1.2, -2.6), 1.6)
		b:Joint(el, sh, C(0, -6.4, 0))
		molten(el, Vector3.new(5.6, 4.6, 5.6), C(0, -2.3, 0))
		molten(el, Vector3.new(7.2, 5, 7), C(0, -7, 0), 3) -- Faust
		for f = -1, 1 do
			b:Block(el, Vector3.new(1.9, 2.4, 1.9), C(f * 2.3, -10.2, -2), lava, { Studs = true })
			b:Neon(el, Vector3.new(2, 0.35, 2), C(f * 2.3, -9.1, -2), lavaHot)
		end
		b:Block(el, Vector3.new(1.9, 2.4, 1.9), C(side * -3.4, -7.6, -1.6), lava, { Studs = true }) -- Daumen
		drip(el, C(side * 1.6, -9.6, 1.6), 1.2)
	end

	local model, hum = b:Finish()
	return model, hum, b
end

----------------------------------------------------------------------------
-- 3) Quetzalstone Warden – Azteken-Steingolem (Dschungel)
--    Rot-goldene Maske, gelbe Augen, Federkrone in Türkis/Blau, goldener
--    Drachenkopf auf der rechten Schulter mit glühendem Maul, Goldplatten mit
--    Türkis, dunkler Lendenschurz mit Türkisfedern
----------------------------------------------------------------------------
function BossRigs.QuetzalstoneWarden(scale: number?)
	local b = ModelBuilder.new("QuetzalstoneWarden", 3303, scale, 8)
	local stone, stoneDark, stoneLight = Color3.fromRGB(150, 152, 150), Color3.fromRGB(112, 114, 114), Color3.fromRGB(178, 180, 178)
	local gold, goldDark = Color3.fromRGB(214, 168, 72), Color3.fromRGB(168, 124, 50)
	local red = Color3.fromRGB(214, 98, 66)
	local teal, blue, green = Color3.fromRGB(40, 196, 184), Color3.fromRGB(40, 120, 205), Color3.fromRGB(56, 170, 96)
	local yellow = Color3.fromRGB(255, 220, 80)
	local leather, cloth = Color3.fromRGB(128, 86, 52), Color3.fromRGB(82, 52, 40)
	local feathers = { teal, blue, green, teal }

	local function spiral(joint: string, cf: CFrame, s: number, color: Color3)
		-- eckige Azteken-Spirale (4 Balken + Mittelpunkt)
		b:Block(joint, Vector3.new(s, s * 0.22, 0.3), cf * C(0, s * 0.39, 0), color)
		b:Block(joint, Vector3.new(s * 0.22, s, 0.3), cf * C(s * 0.39, 0, 0), color)
		b:Block(joint, Vector3.new(s * 0.75, s * 0.22, 0.3), cf * C(0.06 * s, -s * 0.39, 0), color)
		b:Block(joint, Vector3.new(s * 0.22, s * 0.55, 0.3), cf * C(-s * 0.27, -0.12 * s, 0), color)
		b:Block(joint, Vector3.new(s * 0.3, s * 0.22, 0.3), cf * C(-0.05 * s, 0.05 * s, 0), color)
	end

	-- Beine
	for side = -1, 1, 2 do
		local hip = side < 0 and "LHip" or "RHip"
		local knee = side < 0 and "LKnee" or "RKnee"
		b:Joint(hip, "Root", C(side * 4.2, -1, 0))
		b:Rock(hip, Vector3.new(5, 4.6, 5.2), C(0, -2.2, 0), stone, 0.14)
		b:Joint(knee, hip, C(0, -4.4, 0))
		b:Block(knee, Vector3.new(5.6, 2.2, 1.4), C(0, 0, -2.7) * A(rad(-90), 0, 0), stoneLight, { Studs = true }) -- Kniescheibe
		b:Rock(knee, Vector3.new(5.4, 3.4, 5.4), C(0, -1.8, 0), stone, 0.12)
		b:Block(knee, Vector3.new(6.2, 1.6, 7.2), C(0, -3.6, -0.5), stoneDark, { Studs = true })
		for t = -1, 1 do
			b:Block(knee, Vector3.new(1.6, 1.2, 1.3), C(t * 2.1, -3.8, -4.5), stoneLight)
		end
	end

	-- Becken, Gürtel, Lendenschurz mit Federn
	b:Joint("Waist", "Root", C(0, 1, 0))
	b:Rock("Waist", Vector3.new(10, 3, 6.6), C(0, 0.4, 0), stone, 0.1)
	b:Block("Waist", Vector3.new(11, 1.4, 7.3), C(0, 1.7, 0), leather)
	b:Block("Waist", Vector3.new(2.8, 2, 0.5), C(0, 1.7, -3.8), gold)
	b:Block("Waist", Vector3.new(1.2, 1, 0.4), C(0, 1.7, -4.1), red)
	for z = -1, 1, 2 do
		b:Block("Waist", Vector3.new(4.4, 5, 0.5), C(0, -1.9, z * 3.5), cloth) -- Schurz vorne/hinten
		b:Block("Waist", Vector3.new(4.6, 0.5, 0.6), C(0, 0.4, z * 3.55), goldDark)
	end
	for i = 0, 13 do
		local ang = i / 14 * math.pi * 2
		local col = feathers[(i % 4) + 1]
		local cf = C(math.cos(ang) * 5.3, -0.6, math.sin(ang) * 3.6) * A(0, -ang + math.pi / 2, 0) * A(rad(10), 0, 0)
		b:Block("Waist", Vector3.new(1, 3.4, 0.4), cf, col)
		b:Block("Waist", Vector3.new(0.7, 0.8, 0.45), cf * C(0, -1.9, 0), col:Lerp(Color3.new(1, 1, 1), 0.25))
	end
	-- Bauch + massige Brust
	b:Rock("Waist", Vector3.new(11, 4.5, 7), C(0, 4.4, 0), stone, 0.12)
	b:Rock("Waist", Vector3.new(15.5, 7.4, 9.4), C(0, 9.8, 0.2), stone, 0.14)
	for side = -1, 1, 2 do
		b:Rock("Waist", Vector3.new(5.8, 3.6, 1.2), C(side * 3.4, 10.6, -4.7), stoneLight, 0.06)
	end
	-- Rücken: Noppenplatten + Totem mit Türkisstreifen
	b:Block("Waist", Vector3.new(12, 1.2, 6.6), C(0, 9.8, 4.9) * BACK, stoneLight, { Studs = true })
	b:Block("Waist", Vector3.new(9, 1.2, 3.4), C(0, 4.6, 3.8) * BACK, stoneLight, { Studs = true })
	b:Block("Waist", Vector3.new(5.6, 6, 4), C(0, 15.4, 2.8), stone, { Studs = true })
	b:Block("Waist", Vector3.new(1.4, 6.1, 4.1), C(0, 15.4, 2.8), teal)
	b:Block("Waist", Vector3.new(6, 1, 4.4), C(0, 12.6, 2.8), gold)

	-- Kopf mit rot-goldener Maske und Federkrone
	b:Joint("Neck", "Waist", C(0, 13.6, -2))
	b:Block("Neck", Vector3.new(4.8, 4.2, 4.6), C(0, 1.8, 0), stoneDark)
	b:Block("Neck", Vector3.new(4.4, 3.8, 0.6), C(0, 1.6, -2.5), gold) -- Maske
	b:Block("Neck", Vector3.new(5, 1, 0.8), C(0, 3.4, -2.65), red) -- Stirnband
	b:Block("Neck", Vector3.new(0.9, 1.9, 0.6), C(0, 1.7, -2.95), red) -- Nasengrat
	b:Eye("Neck", C(-1.15, 2.4, -2.95), Vector3.new(1.1, 0.6, 0.3), yellow)
	b:Eye("Neck", C(1.15, 2.4, -2.95), Vector3.new(1.1, 0.6, 0.3), yellow)
	for i = -1, 1 do
		b:Block("Neck", Vector3.new(0.6, 1.2, 0.5), C(i * 1.1, 0.3, -2.95), goldDark) -- Mundgitter
	end
	for side = -1, 1, 2 do
		b:Block("Neck", Vector3.new(0.7, 2.6, 1.8), C(side * 2.55, 1.6, -1.8), red) -- Wangenplatten
		b:Block("Neck", Vector3.new(0.6, 1, 1), C(side * 2.65, 0.2, -1.8), gold)
	end
	-- Federkrone (Fächer hinter dem Kopf)
	for i = 0, 10 do
		local ang = rad(-85 + i * 17)
		local col = feathers[(i % 4) + 1]
		local base = C(0, 2.6, 0.4) * A(0, 0, ang)
		b:Block("Neck", Vector3.new(1, 5, 0.5), base * C(0, 3.6, 0), col)
		b:Block("Neck", Vector3.new(0.7, 1, 0.55), base * C(0, 6.3, 0), col:Lerp(Color3.new(1, 1, 1), 0.3))
		if i % 2 == 0 then
			b:Block("Neck", Vector3.new(0.8, 2.6, 0.5), base * C(0, 2.4, -0.3), i % 4 == 0 and gold or red)
		end
	end

	-- Arme
	for side = -1, 1, 2 do
		local sh = side < 0 and "LShoulder" or "RShoulder"
		local el = side < 0 and "LElbow" or "RElbow"
		b:Joint(sh, "Waist", C(side * 9.4, 11.8, 0))
		b:Rock(sh, Vector3.new(5.6, 6, 5.6), C(0, -3, 0), stone, 0.12)
		if side < 0 then
			-- linke Schulter: Gold-Panzer mit roter Spirale + Ring
			b:Block(sh, Vector3.new(7, 4.6, 7.6), C(-0.6, 1.8, 0), gold, { Studs = true })
			b:Block(sh, Vector3.new(7.2, 0.8, 7.8), C(-0.6, -0.2, 0), teal)
			spiral(sh, C(-4.2, 2, 0) * A(0, rad(90), 0), 3.4, red)
			b:Block(sh, Vector3.new(0.5, 1.8, 1.8), C(-4.3, -1.4, -1.6), goldDark, { Shape = Enum.PartType.Cylinder })
		else
			-- rechte Schulter: goldener Drachenkopf mit glühendem Maul
			b:Block(sh, Vector3.new(6.6, 2.2, 7.6), C(0.6, 0.6, 0), goldDark, { Studs = true }) -- Sockel
			b:Block(sh, Vector3.new(6, 4.6, 6.4), C(0.6, 3.6, 0.6), gold, { Studs = true }) -- Schädel
			b:Block(sh, Vector3.new(4.6, 2.6, 4.2), C(0.6, 3.6, -4.3), gold) -- Schnauze
			b:Block(sh, Vector3.new(4.4, 1.2, 4.4), C(0.6, 1.4, -4) * A(rad(12), 0, 0), goldDark) -- Unterkiefer (offen)
			local dm = b:Neon(sh, Vector3.new(3.6, 1.4, 3.4), C(0.6, 2.4, -4.4), yellow, 18, 3)
			dm.Name = "DragonMouth"
			for t = -1, 1, 2 do
				b:Block(sh, Vector3.new(0.6, 1, 0.6), C(0.6 + t * 1.6, 2.6, -6.2), Color3.fromRGB(250, 246, 230)) -- Fangzähne
				b:Neon(sh, Vector3.new(0.35, 0.8, 1.4), C(0.6 + t * 3.05, 4.4, -2.2), yellow) -- Augen
				b:Block(sh, Vector3.new(0.4, 0.7, 4), C(0.6 + t * 2.35, 3.2, -4.2), teal) -- Türkis-Wangen
			end
			for k = 0, 3 do -- rote Kammplatten
				b:Block(sh, Vector3.new(1.2, 1.7 - k * 0.2, 1.8), C(0.6, 6.5 - k * 0.15, -1.6 + k * 2), red)
			end
			b:Block(sh, Vector3.new(6.4, 3.6, 1.2), C(0.6, 3.6, 4), red) -- Nackenschild
			spiral(sh, C(0.6, 3.6, 4.65) * A(0, math.pi, 0), 2.6, gold)
			b:Block(sh, Vector3.new(0.5, 2, 2), C(3.9, 0.6, -2.4), gold, { Shape = Enum.PartType.Cylinder }) -- Goldring
		end
		b:Joint(el, sh, C(0, -6.6, 0))
		b:Rock(el, Vector3.new(6, 4.6, 6), C(0, -2.3, 0), stone, 0.1)
		b:Block(el, Vector3.new(6.6, 3, 6.6), C(0, -2.6, 0), gold, { Studs = true }) -- Goldarmschiene
		b:Block(el, Vector3.new(6.7, 0.6, 6.7), C(0, -2.6, 0), teal)
		for k = -1, 1 do
			b:Block(el, Vector3.new(0.9, 3, 0.4), C(side * 2.2 + k * 1, -0.4, 3) * A(rad(-25), 0, 0), feathers[k + 2])
		end
		b:Rock(el, Vector3.new(6.4, 4.6, 6.4), C(0, -6.8, 0), stoneLight, 0.1) -- Faust
		for f = -1, 1 do
			b:Block(el, Vector3.new(1.8, 1.4, 1.2), C(f * 2, -6.2, -3.4), stone)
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
