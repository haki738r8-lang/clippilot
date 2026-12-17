--[[
	BossRigs.lua – Drei Boss-Modelle im Studs-/Voxel-Stil, 1:1 nach den Referenzbögen:
	  * Duneshard Warden   = "Sandstone Golem"  (Wüste)
	  * Pyroclad Crusher   = "Magma Elemental"  (Vulkan)
	  * Quetzalstone Warden = "Aztec Stone Golem" (Dschungel/Steinberge)

	Bauweise: saubere Blöcke mit Noppen, Arme mit Abstand zum Körper und sichtbaren
	Gelenken, Fäuste mit einzelnen Fingern + Daumen, leuchtende Teile (Neon + Licht),
	Partikel (Feuer, Rauch, Glut, Sand). Jede Seite hat eigene Details (Front/Seite/Rücken).

	Gelenknamen (für ProceduralAnimator):
	  Biped     : Waist, Neck, LShoulder, RShoulder, LElbow, RElbow, LHip, RHip, LKnee, RKnee (+ Jaw, Crest, DragonJaw)
	  Floating  : Waist, Neck, LShoulder, RShoulder, LElbow, RElbow, Vortex, Ring1..Ring5
	Benannte Teile: "Mouth" (Magma-Atem), "DragonMouth" (Drachenstrahl), "Gem" (Sand-Juwel)
]]

local ModelBuilder = require(script.Parent.ModelBuilder)

local BossRigs = {}

local function C(x: number, y: number, z: number)
	return CFrame.new(x, y, z)
end
local A = CFrame.Angles
local rad = math.rad
-- Noppenseite nach vorn (-Z) bzw. hinten (+Z) / außen (±X)
local FRONT = A(rad(-90), 0, 0)
local BACK = A(rad(90), 0, 0)
local function SIDE(side: number)
	return A(0, 0, side * rad(-90))
end
local WHITE = Color3.new(1, 1, 1)

----------------------------------------------------------------------------
-- gemeinsame Bausteine
----------------------------------------------------------------------------
-- Kugelgelenk (dunkel) zwischen zwei Segmenten
local function ball(b, joint: string, cf: CFrame, d: number, color: Color3)
	return b:Block(joint, Vector3.new(d, d, d), cf, color, { Shape = Enum.PartType.Ball })
end

-- Faust: Handballen + 4 Finger (2 Glieder, eingerollt) + Daumen zur Körpermitte
local function fist(b, joint: string, cf: CFrame, w: number, h: number, d: number, side: number, palm: Color3, finger: Color3, knuckle: Color3?)
	b:Block(joint, Vector3.new(w, h, d), cf, palm, { Studs = true })
	local fw = w / 4
	for i = 0, 3 do
		local fx = -w / 2 + fw * (i + 0.5)
		local base = cf * C(fx, -h / 2 - 0.2, -d * 0.22)
		b:Block(joint, Vector3.new(fw * 0.86, h * 0.42, d * 0.5), base * C(0, -h * 0.12, 0), finger)
		b:Block(joint, Vector3.new(fw * 0.8, h * 0.26, d * 0.42), base * C(0, -h * 0.36, -d * 0.12), finger:Lerp(palm, 0.35))
		if knuckle then
			b:Block(joint, Vector3.new(fw * 0.7, 0.35, d * 0.3), cf * C(fx, -h * 0.05, -d / 2 - 0.12), knuckle, { Material = Enum.Material.Neon })
		end
	end
	b:Block(joint, Vector3.new(w * 0.24, h * 0.55, d * 0.4), cf * C(-side * (w / 2 + w * 0.08), -h * 0.12, -d * 0.18) * A(0, 0, -side * rad(18)), finger)
end

----------------------------------------------------------------------------
-- 1) Duneshard Warden – Sandsteingolem auf einem Sandtornado
--    Pyramidenkopf mit Goldfassung + türkisem Juwel, dunkles Gesicht mit
--    türkisen Augen, gemeißelte Brustplatten, Kugelgelenke, Goldarmreifen,
--    Blockfäuste, schwebende Brocken, Noppen-Rückenplatte
----------------------------------------------------------------------------
function BossRigs.DuneshardWarden(scale: number?)
	local b = ModelBuilder.new("DuneshardWarden", 1101, scale, 13)
	local sand, sandDark, sandLight = Color3.fromRGB(214, 180, 122), Color3.fromRGB(176, 142, 92), Color3.fromRGB(234, 206, 150)
	local carve = Color3.fromRGB(150, 116, 74)
	local gold, goldDark = Color3.fromRGB(236, 184, 52), Color3.fromRGB(184, 132, 34)
	local turq = Color3.fromRGB(40, 232, 208)
	local face = Color3.fromRGB(48, 40, 34)
	local jointCol = Color3.fromRGB(70, 58, 46)

	local function carved(joint: string, size: Vector3, cf: CFrame, col: Color3, studsUp: boolean?)
		-- Block mit eingemeißelter Kante (dunkle Fuge rundherum) -> Steinquader-Look
		b:Block(joint, size, cf, col, { Studs = studsUp })
		b:Block(joint, size + Vector3.new(0.2, -size.Y + 0.25, 0.2), cf * C(0, -size.Y / 2 + 0.3, 0), carve)
	end

	-- Sandtornado: 5 gegenläufige Ringe, oben breit, unten schmal, Sandhügel am Boden
	b:Joint("Vortex", "Root", C(0, -2, 0))
	local rings = { { r = 2.0, y = -9.6, n = 9 }, { r = 3.0, y = -7.7, n = 11 }, { r = 4.1, y = -5.7, n = 14 }, { r = 5.2, y = -3.6, n = 17 }, { r = 6.2, y = -1.4, n = 20 } }
	for i, ring in ipairs(rings) do
		local name = "Ring" .. i
		b:Joint(name, "Vortex", C(0, ring.y, 0))
		for k = 1, ring.n do
			local ang = (k / ring.n) * math.pi * 2
			local col = (k % 3 == 0) and sandLight or ((k % 3 == 1) and sand or sandDark)
			local h = 1.2 + (k % 2) * 0.4
			b:Block(name, Vector3.new(1.6, h, 1.6), C(math.cos(ang) * ring.r, ((k % 3) - 1) * 0.3, math.sin(ang) * ring.r) * A(0, -ang, rad(8)), col, { Studs = k % 2 == 0 })
			if k % 4 == 0 then
				b:Block(name, Vector3.new(0.6, 0.6, 0.6), C(math.cos(ang) * (ring.r + 1.5), 0.6, math.sin(ang) * (ring.r + 1.5)) * A(0.4, ang, 0), sandLight)
			end
		end
	end
	b:Block("Vortex", Vector3.new(12, 1, 12), C(0, -11.5, 0), sandDark, { Studs = true })
	b:Block("Vortex", Vector3.new(8.4, 1, 8.4), C(0, -10.7, 0), sand, { Studs = true })
	b:Block("Vortex", Vector3.new(4.6, 1, 4.6), C(0, -9.9, 0), sandLight, { Studs = true })
	for k = 1, 12 do
		local ang = k / 12 * math.pi * 2
		b:Block("Vortex", Vector3.new(1.3, 0.8, 1.3), C(math.cos(ang) * 6.9, -11.1, math.sin(ang) * 6.9) * A(0, ang, 0), k % 2 == 0 and sandLight or sand, { Studs = true })
	end
	b:Emitter("Vortex", C(0, -10, 0), {
		Name = "SandDust", Texture = "rbxasset://textures/particles/smoke_main.dds",
		Color = ColorSequence.new(sandLight, sand), Size = NumberSequence.new(2, 7),
		Transparency = NumberSequence.new(0.55, 1), Rate = 22, Lifetime = NumberRange.new(1.5, 2.6),
		Speed = NumberRange.new(3, 7), SpreadAngle = Vector2.new(85, 10), LightEmission = 0,
	})
	b:Emitter("Vortex", C(0, -5, 0), {
		Name = "SandSwirl", Color = ColorSequence.new(sandLight, Color3.fromRGB(255, 225, 150)),
		Size = NumberSequence.new(0.45, 0), Rate = 30, Lifetime = NumberRange.new(0.8, 1.6),
		Speed = NumberRange.new(5, 10), SpreadAngle = Vector2.new(180, 25), LightEmission = 0.2,
	})

	-- Becken (verschwindet im Tornado) + schmale Taille
	b:Joint("Waist", "Root", C(0, 1, 0))
	carved("Waist", Vector3.new(8, 2.6, 5.4), C(0, -0.8, 0), sandDark)
	carved("Waist", Vector3.new(6.6, 2.8, 4.8), C(0, 1.8, 0), sand)
	-- Bauchplatte mit eckiger Spirale
	b:Block("Waist", Vector3.new(3.2, 2.4, 0.4), C(0, 1.8, -2.5), carve)
	for _, bar in ipairs({ { 0, 0.9, 2.4, 0.4 }, { 1, 0.15, 0.4, 1.9 }, { -0.15, -0.6, 2, 0.4 }, { -0.95, 0.05, 0.4, 1.3 }, { 0, 0.25, 1.1, 0.4 } }) do
		b:Block("Waist", Vector3.new(bar[3], bar[4], 0.3), C(bar[1], 1.8 + bar[2], -2.75), sandDark)
	end
	-- Brustkorb: breite Quader, zwei gemeißelte Brustplatten, Schulterwülste
	carved("Waist", Vector3.new(14, 7.4, 8), C(0, 7, 0), sand, true)
	for side = -1, 1, 2 do
		b:Block("Waist", Vector3.new(5.8, 4.4, 1), C(side * 3.2, 7.8, -4.3), sandLight)
		b:Block("Waist", Vector3.new(5.8, 0.4, 1.1), C(side * 3.2, 5.5, -4.3), carve)
		b:Block("Waist", Vector3.new(1.4, 1.4, 0.4), C(side * 4.6, 8.8, -4.9), carve) -- Glyphe
		b:Block("Waist", Vector3.new(0.7, 0.7, 0.3), C(side * 4.6, 8.8, -5.05), sandDark)
		b:Block("Waist", Vector3.new(2.4, 3, 6), C(side * 6.4, 9.4, 0), sandLight, { Studs = true }) -- Schulterwulst
	end
	b:Block("Waist", Vector3.new(2.6, 2.6, 0.5), C(0, 4.6, -4.2), carve) -- Brustbein-Glyphe
	b:Neon("Waist", Vector3.new(0.9, 0.9, 0.3), C(0, 4.6, -4.5), turq)
	-- Rücken: Noppenplatte + Fugen (Back View)
	b:Block("Waist", Vector3.new(11, 1.2, 6.6), C(0, 7.2, 4.5) * BACK, sandLight, { Studs = true })
	b:Block("Waist", Vector3.new(6.6, 1, 2.4), C(0, 2, 2.9) * BACK, sandLight, { Studs = true })
	-- schwebende Steinbrocken
	for i = 1, 8 do
		local ang = i / 8 * math.pi * 2 + 0.3
		local s = 0.7 + (i % 3) * 0.35
		b:Block("Waist", Vector3.new(s, s, s), C(math.cos(ang) * 10.5, 2 + (i % 4) * 3, math.sin(ang) * 7.5) * A(0.5 * i, 0.7 * i, 0), i % 2 == 0 and sandLight or sand, { Studs = true })
	end

	-- Kopf: dunkles Gesicht unter der Pyramide, türkise Augen
	b:Joint("Neck", "Waist", C(0, 10.7, -0.6))
	b:Block("Neck", Vector3.new(4.4, 3, 4), C(0, 1.5, 0), face)
	b:Eye("Neck", C(-1, 1.6, -2.05), Vector3.new(0.9, 0.65, 0.3), turq)
	b:Eye("Neck", C(1, 1.6, -2.05), Vector3.new(0.9, 0.65, 0.3), turq)
	local widths = { 8.2, 6.8, 5.4, 4, 2.6, 1.3 }
	for i, w in ipairs(widths) do
		b:Block("Neck", Vector3.new(w, 1.25, w), C(0, 3.6 + (i - 0.5) * 1.25, 0), i % 2 == 0 and sandLight or sand, { Studs = true })
	end
	b:Block("Neck", Vector3.new(8.5, 0.7, 8.5), C(0, 3.4, 0), gold)
	-- Juwel in Goldfassung mit Flügel-Ornament
	b:Block("Neck", Vector3.new(3.4, 3.8, 0.6), C(0, 5.7, -3.6) * A(rad(-14), 0, 0), gold)
	b:Block("Neck", Vector3.new(2.5, 2.9, 0.4), C(0, 5.7, -3.85) * A(rad(-14), 0, 0), goldDark)
	local gem = b:Neon("Neck", Vector3.new(1.8, 2.2, 0.7), C(0, 5.7, -4.05) * A(rad(-14), 0, 0), turq, 16, 3)
	gem.Name = "Gem"
	b:Block("Neck", Vector3.new(0.8, 0.8, 0.5), C(0, 8, -3.2), gold)
	for side = -1, 1, 2 do
		b:Block("Neck", Vector3.new(2.6, 0.7, 0.5), C(side * 2.5, 6.4, -3.5) * A(0, 0, side * rad(-28)), gold)
		b:Block("Neck", Vector3.new(1.8, 0.6, 0.5), C(side * 2.7, 5.3, -3.4) * A(0, 0, side * rad(-12)), goldDark)
		b:Neon("Neck", Vector3.new(0.5, 0.5, 0.4), C(side * 3.6, 6.9, -3.5), turq)
	end

	-- Arme: Schulterquader, dunkle Kugelgelenke, Goldarmreif, Blockfaust
	for side = -1, 1, 2 do
		local sh = side < 0 and "LShoulder" or "RShoulder"
		local el = side < 0 and "LElbow" or "RElbow"
		b:Joint(sh, "Waist", C(side * 9.6, 8.8, 0))
		ball(b, sh, C(-side * 0.8, 0, 0), 2.6, jointCol)
		carved(sh, Vector3.new(5.4, 4.8, 5.4), C(side * 0.6, 0.9, 0), sandLight, true)
		b:Block(sh, Vector3.new(0.4, 2.4, 2.4), C(side * 3.35, 0.9, 0), carve)
		b:Block(sh, Vector3.new(3.4, 4.2, 3.4), C(side * 0.2, -3.6, 0), sand)
		ball(b, sh, C(side * 0.2, -6.1, 0), 2.4, jointCol)
		b:Joint(el, sh, C(side * 0.2, -6.4, 0))
		carved(el, Vector3.new(4.2, 3.8, 4.2), C(0, -2.2, 0), sand)
		b:Block(el, Vector3.new(4.9, 1.5, 4.9), C(0, -3.6, 0), gold, { Studs = true })
		b:Block(el, Vector3.new(5, 0.3, 5), C(0, -3, 0), goldDark)
		b:Block(el, Vector3.new(5, 0.3, 5), C(0, -4.2, 0), goldDark)
		fist(b, el, C(0, -6.4, 0), 4.8, 3.6, 4.4, side, sandLight, sand)
		b:Block(el, Vector3.new(0.9, 0.9, 0.9), C(side * 3.4, -1.6, 1.2) * A(0.4, 0.3, 0), sandLight) -- schwebender Brocken
	end

	local model, hum = b:Finish()
	return model, hum, b
end

----------------------------------------------------------------------------
-- 2) Pyroclad Crusher – Magma-Elementar
--    Körper = Kopf: riesiges glühendes Maul mit Reißzähnen, wütende Augen unter
--    Obsidian-Brauen, Obsidian-Haube mit Seitenlaschen, Mini-Vulkan mit Feuer
--    und Rauch, Obsidian-Schulterplatten mit Noppen, lange Lava-Arme mit
--    Fingerfäusten, kurze dicke Beine, tropfende Lava, Rücken-Panzerplatte
----------------------------------------------------------------------------
function BossRigs.PyrocladCrusher(scale: number?)
	local b = ModelBuilder.new("PyrocladCrusher", 2202, scale, 5.5)
	local lava, lavaRed, lavaHot = Color3.fromRGB(232, 92, 30), Color3.fromRGB(190, 52, 22), Color3.fromRGB(255, 168, 44)
	local glow = Color3.fromRGB(255, 226, 120)
	local obs, obsDark, obsLight = Color3.fromRGB(56, 52, 62), Color3.fromRGB(34, 31, 38), Color3.fromRGB(78, 72, 84)
	local fang = Color3.fromRGB(255, 200, 110)

	-- Lavahaut: Grundblock + flache Kacheln in Rot/Gelb + glühende Risse (keine Klumpen)
	local function molten(joint: string, size: Vector3, cf: CFrame, tiles: number?, studs: boolean?)
		b:Block(joint, size, cf, lava, { Studs = studs })
		local half = size / 2
		for i = 1, tiles or 4 do
			local face = i % 3
			local w = math.min(size.X, size.Z) * (0.25 + (i % 2) * 0.12)
			local h = size.Y * (0.25 + ((i + 1) % 3) * 0.1)
			local u = ((i * 37) % 10) / 10 - 0.5
			local v = ((i * 53) % 10) / 10 - 0.5
			local col = (i % 2 == 0) and lavaRed or lavaHot
			if face == 0 then
				b:Block(joint, Vector3.new(w, h, 0.3), cf * C(u * (size.X - w), v * (size.Y - h), -half.Z - 0.1), col)
			elseif face == 1 then
				local s = (i % 4 < 2) and -1 or 1
				b:Block(joint, Vector3.new(0.3, h, w), cf * C(s * (half.X + 0.1), v * (size.Y - h), u * (size.Z - w)), col)
			else
				b:Block(joint, Vector3.new(w, h, 0.3), cf * C(u * (size.X - w), v * (size.Y - h), half.Z + 0.1), col)
			end
		end
		b:Neon(joint, Vector3.new(0.35, size.Y * 0.55, 0.25), cf * C(size.X * 0.28, 0, -half.Z - 0.14) * A(0, 0, 0.35), lavaHot)
	end
	local function drip(joint: string, cf: CFrame, len: number)
		b:Neon(joint, Vector3.new(0.5, len, 0.5), cf * C(0, -len / 2, 0), lavaHot)
		b:Neon(joint, Vector3.new(0.8, 0.8, 0.8), cf * C(0, -len, 0), glow)
	end

	-- Beine: kurz und dick, Lava tropft, glühende Pfütze unter den Füßen
	for side = -1, 1, 2 do
		local hip = side < 0 and "LHip" or "RHip"
		local knee = side < 0 and "LKnee" or "RKnee"
		b:Joint(hip, "Root", C(side * 4.2, -1, 0))
		molten(hip, Vector3.new(4.8, 3.2, 4.8), C(0, -1.3, 0), 3)
		b:Joint(knee, hip, C(0, -2.6, 0))
		molten(knee, Vector3.new(5.2, 2.2, 5.2), C(0, -0.6, 0), 3)
		b:Block(knee, Vector3.new(6.2, 1.4, 7.2), C(0, -2.2, -0.6), lavaRed, { Studs = true })
		for t = -1, 1 do
			b:Block(knee, Vector3.new(1.6, 1.1, 1.4), C(t * 2.1, -2.35, -4.5), lava, { Studs = true })
			b:Neon(knee, Vector3.new(1.2, 0.3, 0.4), C(t * 2.1, -1.9, -5.15), lavaHot)
		end
		drip(knee, C(side * 2.7, -0.2, -2.7), 1.3)
		b:Neon(knee, Vector3.new(3.6, 0.15, 3.6), C(0, -2.85, -0.8), lavaHot) -- Lavapfütze
	end

	-- Unterkörper
	b:Joint("Waist", "Root", C(0, 1, 0))
	molten("Waist", Vector3.new(10.5, 2.6, 8), C(0, -0.4, 0), 3)
	molten("Waist", Vector3.new(14, 5, 10.5), C(0, 2.6, 0), 5)
	b:Block("Waist", Vector3.new(10, 3.6, 1.4), C(0, 1.6, 5.4) * BACK, obs, { Studs = true }) -- untere Rückenplatte
	for i = 1, 5 do
		drip("Waist", C(-6 + i * 2.2, 0.1, (i % 2 == 0) and -5.2 or 5.2), 0.8 + (i % 3) * 0.5)
	end

	-- Oberkörper = Kopf mit Maul (auf "Neck", damit er beim Brüllen/Speien kippt)
	b:Joint("Neck", "Waist", C(0, 5.2, 0))
	molten("Neck", Vector3.new(16, 10.5, 11.6), C(0, 5.2, 0), 7)
	-- Maul: dunkler Rahmen, glühendes Inneres, Zunge, Lippen, Reißzähne
	b:Block("Neck", Vector3.new(12.6, 6.8, 0.6), C(0, 4.4, -5.85), lavaRed)
	local mouth = b:Neon("Neck", Vector3.new(11, 5.6, 0.4), C(0, 4.4, -6.05), glow, 20, 3)
	mouth.Name = "Mouth"
	b:Neon("Neck", Vector3.new(8, 1.6, 0.3), C(0, 2.4, -6.25), Color3.fromRGB(255, 120, 30)) -- Zunge
	b:Block("Neck", Vector3.new(13.4, 1.5, 1.6), C(0, 7.9, -6.1), lava, { Studs = true }) -- Oberlippe
	b:Block("Neck", Vector3.new(13, 1.6, 1.8), C(0, 0.9, -6), lavaRed, { Studs = true }) -- Unterkiefer
	for i = -2, 2 do -- Reißzähne oben (zur Spitze schmaler)
		local x = i * 2.35
		local big = (i == -2 or i == 2) and 1.25 or 1
		b:Block("Neck", Vector3.new(1.4 * big, 1.5 * big, 0.9), C(x, 6.6, -6.35), fang)
		b:Block("Neck", Vector3.new(0.8 * big, 1.1 * big, 0.8), C(x, 5.4 - (big - 1) * 0.8, -6.35), fang:Lerp(WHITE, 0.25))
	end
	for i = -1, 1 do -- Zähne unten
		local x = i * 3.1
		b:Block("Neck", Vector3.new(1.3, 1.4, 0.9), C(x, 2.2, -6.35), fang)
		b:Block("Neck", Vector3.new(0.7, 0.9, 0.8), C(x, 3.2, -6.35), fang:Lerp(WHITE, 0.25))
	end
	-- Augen + wütende Obsidian-Brauen
	for side = -1, 1, 2 do
		b:Eye("Neck", C(side * 3.9, 9.7, -6.05), Vector3.new(3.2, 1.5, 0.5), glow)
		b:Block("Neck", Vector3.new(5.4, 1.5, 1.6), C(side * 3.7, 11.1, -6.25) * A(0, 0, side * rad(17)), obsDark, { Studs = true })
	end
	-- Obsidian-Haube: dicke Platte, Stirnkante, Seitenlaschen, Stufen nach oben
	molten("Neck", Vector3.new(16, 2.2, 11.6), C(0, 11.4, 0), 2)
	b:Block("Neck", Vector3.new(18.6, 2.6, 13.4), C(0, 13.4, 0.3), obs, { Studs = true })
	b:Block("Neck", Vector3.new(17.6, 1.4, 1.8), C(0, 12.2, -6.4), obsDark)
	for side = -1, 1, 2 do
		b:Block("Neck", Vector3.new(2, 5, 11.4), C(side * 8.8, 10.6, 0.8), obs)
		b:Block("Neck", Vector3.new(2.2, 1, 11.6), C(side * 8.8, 8.3, 0.8), obsDark)
		b:Neon("Neck", Vector3.new(0.3, 2.6, 0.5), C(side * 9.85, 10.6, -2), lavaHot)
	end
	b:Block("Neck", Vector3.new(14.6, 1.4, 10.4), C(0, 15.3, 0.8), obsDark, { Studs = true })
	-- Rücken: große Obsidian-Noppenplatte (Back View) mit Lavafuge
	b:Block("Neck", Vector3.new(13.4, 9, 1.4), C(0, 5, 6.4), obs)
	b:Block("Neck", Vector3.new(13.4, 1.4, 9), C(0, 5, 7.2) * BACK, obsLight, { Studs = true })
	b:Neon("Neck", Vector3.new(0.5, 8, 0.3), C(0, 5, 7.95), lavaHot)

	-- Mini-Vulkan auf dem Kopf (eigenes Gelenk "Crest" -> wackelt beim Stampfen)
	b:Joint("Crest", "Neck", C(0, 16, 1.4))
	local tiers = { { 5.6, 1.6, 5.2 }, { 4.4, 1.6, 4.2 }, { 3.4, 1.6, 3.2 }, { 2.6, 1.2, 2.4 } }
	local y = 0
	for i, t in ipairs(tiers) do
		y += t[2] / 2
		b:Block("Crest", Vector3.new(t[1], t[2], t[3]), C(0, y, 0), i % 2 == 0 and obsDark or obs, { Studs = true })
		y += t[2] / 2
	end
	b:Neon("Crest", Vector3.new(2, 0.5, 2), C(0, y + 0.05, 0), lavaHot, 30, 4) -- Krater
	for i = 1, 4 do
		local ang = i * math.pi / 2 + 0.5
		b:Neon("Crest", Vector3.new(0.6, 2.8, 0.6), C(math.cos(ang) * 1.9, 2.6, math.sin(ang) * 1.7) * A(math.sin(ang) * 0.45, 0, -math.cos(ang) * 0.45), lava)
	end
	local fireAtt = Instance.new("Attachment")
	fireAtt.CFrame = CFrame.new(0, (y + 1.2) * b.Scale, 0)
	fireAtt.Parent = b.Joints.Crest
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
	b:Emitter("Crest", C(0, y + 0.6, 0), {
		Name = "Embers", Color = ColorSequence.new(lavaHot, Color3.fromRGB(255, 60, 20)),
		Size = NumberSequence.new(0.5, 0), Rate = 28, Lifetime = NumberRange.new(1.2, 2.4),
		Speed = NumberRange.new(8, 16), SpreadAngle = Vector2.new(25, 25), Acceleration = Vector3.new(0, -12, 0), LightEmission = 1,
	})

	-- Arme: Obsidian-Schulterplatten, lange Lava-Arme, Fingerfäuste
	for side = -1, 1, 2 do
		local sh = side < 0 and "LShoulder" or "RShoulder"
		local el = side < 0 and "LElbow" or "RElbow"
		b:Joint(sh, "Waist", C(side * 12, 11.2, 0.4))
		b:Block(sh, Vector3.new(7, 3, 8.2), C(side * 0.4, 1.6, 0), obs, { Studs = true })
		b:Block(sh, Vector3.new(5, 1.4, 6.2), C(side * 0.6, 3.7, 0), obsDark, { Studs = true })
		b:Block(sh, Vector3.new(1.4, 2.8, 8.2), C(side * 3.9, 0.9, 0), obsDark)
		b:Block(sh, Vector3.new(7.2, 0.7, 8.4), C(side * 0.4, 0, 0), obsLight)
		molten(sh, Vector3.new(4.2, 7, 4.2), C(side * 0.4, -3.6, 0), 3)
		drip(sh, C(side * 2.2, -1.6, -2.2), 1.5)
		b:Joint(el, sh, C(side * 0.4, -7.4, 0))
		molten(el, Vector3.new(5, 4.4, 5), C(0, -2.2, 0), 3)
		b:Block(el, Vector3.new(5.8, 1.4, 5.8), C(0, -4.5, 0), obs, { Studs = true }) -- Handgelenk-Manschette
		fist(b, el, C(0, -7.4, -0.2), 6.6, 4.4, 6.2, side, lava, lavaHot, glow)
		drip(el, C(side * 1.8, -9.2, 1.8), 1.1)
	end

	local model, hum = b:Finish()
	return model, hum, b
end

----------------------------------------------------------------------------
-- 3) Quetzalstone Warden – Azteken-Steingolem
--    Graue Noppensteine, goldene Maske mit rotem Rahmen + gelben Augen,
--    Federkrone in Türkis/Blau/Grün, goldener Drachenkopf auf der rechten
--    Schulter (glühendes Maul), linke Goldschulter mit roter Spirale, Gürtel
--    mit Goldschnalle, Lendenschurz + Federn, Goldarmschienen mit Federn
----------------------------------------------------------------------------
function BossRigs.QuetzalstoneWarden(scale: number?)
	local b = ModelBuilder.new("QuetzalstoneWarden", 3303, scale, 7)
	local stone, stoneDark, stoneLight = Color3.fromRGB(150, 154, 150), Color3.fromRGB(112, 116, 114), Color3.fromRGB(184, 188, 184)
	local gold, goldDark = Color3.fromRGB(216, 168, 70), Color3.fromRGB(166, 122, 48)
	local red, orange = Color3.fromRGB(214, 92, 62), Color3.fromRGB(236, 140, 70)
	local teal, blue, green = Color3.fromRGB(40, 196, 184), Color3.fromRGB(44, 118, 210), Color3.fromRGB(56, 172, 96)
	local yellow = Color3.fromRGB(255, 222, 80)
	local leather, cloth = Color3.fromRGB(126, 84, 52), Color3.fromRGB(84, 54, 42)
	local feathers = { teal, blue, green, teal }

	local function spiral(joint: string, cf: CFrame, s: number, color: Color3)
		-- eckige Azteken-Spirale
		local t = s * 0.2
		b:Block(joint, Vector3.new(s, t, 0.3), cf * C(0, s / 2 - t / 2, 0), color)
		b:Block(joint, Vector3.new(t, s, 0.3), cf * C(s / 2 - t / 2, 0, 0), color)
		b:Block(joint, Vector3.new(s - t, t, 0.3), cf * C(t / 2, -s / 2 + t / 2, 0), color)
		b:Block(joint, Vector3.new(t, s * 0.62, 0.3), cf * C(-s / 2 + t / 2, -s * 0.12, 0), color)
		b:Block(joint, Vector3.new(s * 0.42, t, 0.3), cf * C(-s * 0.1, s * 0.12, 0), color)
		b:Block(joint, Vector3.new(t, s * 0.3, 0.3), cf * C(s * 0.1, 0, 0), color)
	end
	local function stoneBlock(joint: string, size: Vector3, cf: CFrame, col: Color3?, studs: boolean?)
		b:Block(joint, size, cf, col or stone, { Studs = studs })
		-- Fugen-Kante + 2 hellere Platten -> Steinmauer-Look
		b:Block(joint, Vector3.new(size.X + 0.15, 0.25, size.Z + 0.15), cf * C(0, -size.Y / 2 + 0.35, 0), stoneDark)
		b:Block(joint, Vector3.new(size.X * 0.36, size.Y * 0.32, 0.3), cf * C(-size.X * 0.2, size.Y * 0.12, -size.Z / 2 - 0.1), stoneLight)
		b:Block(joint, Vector3.new(size.X * 0.28, size.Y * 0.26, 0.3), cf * C(size.X * 0.24, -size.Y * 0.18, -size.Z / 2 - 0.1), stoneDark)
	end

	-- Beine: dicke Steinsäulen, Goldband am Knöchel
	for side = -1, 1, 2 do
		local hip = side < 0 and "LHip" or "RHip"
		local knee = side < 0 and "LKnee" or "RKnee"
		b:Joint(hip, "Root", C(side * 4.4, -1, 0))
		stoneBlock(hip, Vector3.new(4.8, 4, 4.8), C(0, -1.8, 0))
		b:Joint(knee, hip, C(0, -3.6, 0))
		stoneBlock(knee, Vector3.new(5.4, 2.8, 5.4), C(0, -0.9, 0), stoneLight)
		b:Block(knee, Vector3.new(5.8, 0.8, 5.8), C(0, -1.6, 0), gold)
		b:Block(knee, Vector3.new(5.9, 0.3, 5.9), C(0, -1.6, 0), teal)
		b:Block(knee, Vector3.new(6.4, 1.5, 7.4), C(0, -2.65, -0.6), stoneDark, { Studs = true })
		for t = -1, 1 do
			b:Block(knee, Vector3.new(1.6, 1.1, 1.3), C(t * 2.1, -2.8, -4.6), stone, { Studs = true })
		end
	end

	-- Becken, Gürtel mit Goldschnalle, Lendenschurz, Federrock
	b:Joint("Waist", "Root", C(0, 1, 0))
	stoneBlock("Waist", Vector3.new(10.5, 3, 7), C(0, 0.3, 0))
	b:Block("Waist", Vector3.new(11.4, 1.6, 7.7), C(0, 1.8, 0), leather)
	b:Block("Waist", Vector3.new(3, 2.2, 0.5), C(0, 1.8, -4), gold)
	b:Block("Waist", Vector3.new(1.4, 1.1, 0.4), C(0, 1.8, -4.3), red)
	for z = -1, 1, 2 do
		b:Block("Waist", Vector3.new(4.6, 5.4, 0.5), C(0, -1.9, z * 3.6), cloth)
		b:Block("Waist", Vector3.new(4.8, 0.5, 0.6), C(0, 0.6, z * 3.65), goldDark)
		b:Block("Waist", Vector3.new(4.6, 0.6, 0.55), C(0, -4.3, z * 3.6), red)
	end
	for i = 0, 15 do
		local ang = i / 16 * math.pi * 2
		if math.abs(math.cos(ang)) > 0.35 then -- Federn an den Seiten (vorne/hinten hängt der Schurz)
			local col = feathers[(i % 4) + 1]
			local cf = C(math.cos(ang) * 5.4, -0.8, math.sin(ang) * 3.7) * A(0, -ang + math.pi / 2, 0) * A(rad(10), 0, 0)
			b:Block("Waist", Vector3.new(1, 3.6, 0.4), cf, col)
			b:Block("Waist", Vector3.new(0.7, 0.8, 0.45), cf * C(0, -2, 0), col:Lerp(WHITE, 0.3))
		end
	end
	-- Bauch + massige Brust mit Noppen-Brustplatten
	stoneBlock("Waist", Vector3.new(11.4, 4.2, 7.2), C(0, 4.6, 0))
	stoneBlock("Waist", Vector3.new(17, 8, 10), C(0, 10.6, 0.3), stone, true)
	for side = -1, 1, 2 do
		b:Block("Waist", Vector3.new(6.6, 1, 4.4), C(side * 3.7, 11.2, -5.05) * FRONT, stoneLight, { Studs = true })
	end
	b:Block("Waist", Vector3.new(2.4, 3, 0.6), C(0, 9.8, -5.1), gold) -- Brustamulett
	b:Neon("Waist", Vector3.new(1.2, 1.4, 0.4), C(0, 9.8, -5.4), teal)
	-- Rücken: zwei große Noppenplatten (Back View)
	b:Block("Waist", Vector3.new(13, 1.2, 7), C(0, 10.6, 5.4) * BACK, stoneLight, { Studs = true })
	b:Block("Waist", Vector3.new(9, 1.2, 3.2), C(0, 4.6, 3.8) * BACK, stoneLight, { Studs = true })

	-- Kopf: goldene Maske mit rotem Rahmen, gelbe Augen, Ohrpflöcke, Federkrone
	b:Joint("Neck", "Waist", C(0, 14.8, -1.6))
	b:Block("Neck", Vector3.new(5.6, 5, 5.2), C(0, 2.3, 0), stoneDark)
	b:Block("Neck", Vector3.new(5, 4.4, 0.7), C(0, 2.2, -2.85), gold) -- Maske
	b:Block("Neck", Vector3.new(6.2, 1.1, 0.9), C(0, 4.6, -3), red) -- Stirnband
	b:Block("Neck", Vector3.new(6.4, 0.5, 1), C(0, 5.3, -3.05), orange)
	b:Block("Neck", Vector3.new(1, 2.2, 0.6), C(0, 2.4, -3.3), red) -- Nasengrat
	b:Eye("Neck", C(-1.3, 3, -3.25), Vector3.new(1.3, 0.6, 0.3), yellow)
	b:Eye("Neck", C(1.3, 3, -3.25), Vector3.new(1.3, 0.6, 0.3), yellow)
	for i = -1, 1 do
		b:Block("Neck", Vector3.new(0.6, 1.2, 0.5), C(i * 1.1, 0.7, -3.25), goldDark) -- Mundgitter
	end
	for side = -1, 1, 2 do
		b:Block("Neck", Vector3.new(0.8, 3.4, 2.2), C(side * 2.95, 2.2, -1.9), red) -- Wangenplatten
		b:Block("Neck", Vector3.new(0.6, 1.8, 1.8), C(side * 3.3, 2.2, -0.4), gold, { Shape = Enum.PartType.Cylinder }) -- Ohrpflock
		b:Block("Neck", Vector3.new(0.7, 1, 1), C(side * 3.35, 2.2, -0.4), teal, { Shape = Enum.PartType.Cylinder })
	end
	-- Federkrone: Fächer aus Türkis/Blau/Grün mit goldenem Stirnreif
	b:Block("Neck", Vector3.new(6.4, 1.4, 5.8), C(0, 5.4, 0.2), gold, { Studs = true })
	for i = 0, 12 do
		local ang = rad(-96 + i * 16)
		local col = feathers[(i % 4) + 1]
		local base = C(0, 4.4, 0.8) * A(0, 0, ang)
		b:Block("Neck", Vector3.new(1.1, 5.6, 0.5), base * C(0, 4.4, 0), col)
		b:Block("Neck", Vector3.new(0.8, 1.2, 0.55), base * C(0, 7.4, 0), col:Lerp(WHITE, 0.35))
		if i % 2 == 0 then
			b:Block("Neck", Vector3.new(0.9, 2.8, 0.5), base * C(0, 2.8, -0.35), i % 4 == 0 and gold or red)
		end
	end

	-- Arme
	for side = -1, 1, 2 do
		local sh = side < 0 and "LShoulder" or "RShoulder"
		local el = side < 0 and "LElbow" or "RElbow"
		b:Joint(sh, "Waist", C(side * 11.4, 12.2, 0.3))
		stoneBlock(sh, Vector3.new(5.2, 6, 5.2), C(0, -3, 0))
		if side < 0 then
			-- linke Schulter: Goldpanzer in Stufen, rote Spirale außen, Federn nach hinten
			b:Block(sh, Vector3.new(7.4, 3.2, 8), C(-0.4, 1.2, 0), gold, { Studs = true })
			b:Block(sh, Vector3.new(5.6, 1.6, 6.4), C(-0.6, 3.2, 0), goldDark, { Studs = true })
			b:Block(sh, Vector3.new(7.6, 0.8, 8.2), C(-0.4, -0.6, 0), teal)
			b:Block(sh, Vector3.new(0.6, 3.8, 3.8), C(-4.25, 1, 0), red)
			spiral(sh, C(-4.6, 1, 0) * A(0, rad(90), 0), 3, gold)
			for k = 0, 2 do
				b:Block(sh, Vector3.new(0.9, 4, 0.4), C(-1 + k * 1, 4.4, 3.2) * A(rad(-35), 0, rad(-10 + k * 10)), feathers[k + 1])
			end
		else
			-- rechte Schulter: goldener Drachenkopf mit offenem, glühendem Maul (eigenes Kiefer-Gelenk)
			b:Block(sh, Vector3.new(7, 2.2, 8), C(0.4, 0.4, 0), goldDark, { Studs = true })
			b:Block(sh, Vector3.new(6.6, 5, 7), C(0.6, 3.6, 0.6), gold, { Studs = true }) -- Schädel
			b:Block(sh, Vector3.new(5, 2.8, 4.8), C(0.6, 4, -4.6), gold) -- Schnauze
			b:Block(sh, Vector3.new(5.2, 0.8, 1), C(0.6, 4.6, -7.1), goldDark) -- Nasenrücken
			for t = -1, 1, 2 do
				b:Block(sh, Vector3.new(0.7, 0.6, 0.7), C(0.6 + t * 1.4, 4.9, -7), Color3.fromRGB(40, 30, 26)) -- Nüstern
				b:Neon(sh, Vector3.new(0.4, 0.9, 1.6), C(0.6 + t * 3.35, 4.8, -2.3), yellow) -- Augen
				b:Block(sh, Vector3.new(0.4, 2, 4.4), C(0.6 + t * 2.6, 3.4, -4.4), teal) -- Türkis-Wangen
				b:Block(sh, Vector3.new(0.6, 1.1, 0.6), C(0.6 + t * 1.8, 2.3, -6.6), Color3.fromRGB(250, 246, 230)) -- Fangzähne
			end
			local dm = b:Neon(sh, Vector3.new(4, 1.3, 3.8), C(0.6, 2.2, -4.6), yellow, 18, 3)
			dm.Name = "DragonMouth"
			for k = 0, 3 do -- rote Kammplatten
				b:Block(sh, Vector3.new(1.2, 1.8 - k * 0.2, 1.8), C(0.6, 6.9 - k * 0.15, -1.6 + k * 2), red)
			end
			b:Block(sh, Vector3.new(6.8, 4, 1.2), C(0.6, 3.6, 4.1), red) -- Nackenschild
			spiral(sh, C(0.6, 3.6, 4.75) * A(0, math.pi, 0), 2.8, gold)
			b:Block(sh, Vector3.new(0.5, 2.2, 2.2), C(4.1, 1, -2.4), gold, { Shape = Enum.PartType.Cylinder }) -- Goldring
			-- Unterkiefer an eigenem Gelenk (öffnet sich beim Drachenstrahl)
			b:Joint("DragonJaw", sh, C(0.6, 2.4, -2.4))
			b:Block("DragonJaw", Vector3.new(4.8, 1, 4.6), C(0, -0.6, -2.3), goldDark)
			for t = -1, 1, 2 do
				b:Block("DragonJaw", Vector3.new(0.5, 0.9, 0.5), C(t * 1.6, 0.2, -4.2), Color3.fromRGB(250, 246, 230))
			end
		end
		b:Joint(el, sh, C(0, -6.4, 0))
		stoneBlock(el, Vector3.new(5.6, 4.4, 5.6), C(0, -2.2, 0))
		b:Block(el, Vector3.new(6.4, 3, 6.4), C(0, -2.6, 0), gold, { Studs = true }) -- Goldarmschiene
		b:Block(el, Vector3.new(6.5, 0.6, 6.5), C(0, -2.6, 0), teal)
		b:Block(el, Vector3.new(1.2, 1.2, 0.4), C(0, -2.6, -3.3), red)
		for k = -1, 1 do
			b:Block(el, Vector3.new(0.9, 3, 0.4), C(side * 2.2 + k * 1, -0.4, 3) * A(rad(-25), 0, 0), feathers[k + 2])
		end
		fist(b, el, C(0, -6.6, -0.2), 6.2, 4.2, 5.8, side, stoneLight, stone)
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
