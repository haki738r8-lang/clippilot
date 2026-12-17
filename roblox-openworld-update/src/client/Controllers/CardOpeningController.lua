--[[
	CardOpeningController.lua – 3D-Kartenöffnung wie beim Box-Opening.

	Ablauf:
	  1. Bühne in eigener Szene (lokal, nur dieser Client): Sternen-/Glut-/Goldkulisse
	     in der Palette der Karte, Truhe in der Mitte.
	  2. Truhe wackelt, Licht bricht aus den Fugen, Deckel fliegt weg, Karten schießen heraus.
	  3. Karten ordnen sich je nach Kartentyp an:
	       Astral  -> "Circle": kreisen als Sternenring (Karussell)
	       Inferno -> "Storm":  wirbeln im Glutsturm, dann Fächer
	       Relikt  -> "Rise":   steigen aus einer Lichtsäule in Reihen empor
	     Alle Karten schweben und drehen sich leicht (3D-Rotation).
	  4. Antippen = Karte in den Fokus, Spannungsaufbau je Seltenheit, 3D-Flip,
	     Strahlenkranz, Partikel, Blitz.  "Alle aufdecken" / "Überspringen".
	  5. Zusammenfassung aller Belohnungen.

	BILDREGEL: Es werden KEINE Hände dargestellt – die Karten bewegen sich frei.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")

local UI = require(ReplicatedStorage.Shared.UI.UI)
local VFX = require(ReplicatedStorage.Shared.VFX)
local Cards = require(ReplicatedStorage.Shared.Config.Cards)
local ClientState = require(script.Parent.ClientState)

local CardOpeningController = {}

local player = Players.LocalPlayer
local STAGE = Vector3.new(0, 4200, 9000) -- weit außerhalb der Spielwelt
local BATCH = 10
local CARD_SIZE = Vector3.new(4, 5.6, 0.14)

local playing = false

local function rewardText(r): (string, string)
	if r.Type == "Coins" then
		return "+" .. UI.FormatNumber(r.Amount), "Münzen"
	elseif r.Type == "Gems" then
		return "+" .. UI.FormatNumber(r.Amount), "Kristalle"
	elseif r.Type == "XP" then
		return "+" .. UI.FormatNumber(r.Amount), "Erfahrung"
	elseif r.Type == "RankPoints" then
		return "+" .. UI.FormatNumber(r.Amount), "Rangpunkte"
	elseif r.Type == "Splitter" then
		return "+" .. UI.FormatNumber(r.Amount), "Sonnensplitter"
	end
	return r.Name or r.ItemId or "Gegenstand", "Neuer Gegenstand"
end

local function rewardIcon(r): string
	return ({ Coins = "Coin", Gems = "Gem", XP = "Star", RankPoints = "Rank", Splitter = "Star" })[r.Type] or "Chest"
end

----------------------------------------------------------------------------
-- Kartenoberflächen (SurfaceGui)
----------------------------------------------------------------------------
local function buildBackFace(part: BasePart, card)
	local pal = card.Palette
	local sg = UI.New("SurfaceGui", { Face = Enum.NormalId.Front, SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud, PixelsPerStud = 64, LightInfluence = 0, Brightness = 1.4, Parent = part })
	local root = UI.New("Frame", { BackgroundColor3 = Color3.new(1, 1, 1), Size = UDim2.fromScale(1, 1), Parent = sg })
	UI.Corner(root, 22)
	UI.New("UIGradient", { Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, pal.BackLight), ColorSequenceKeypoint.new(0.55, pal.Back), ColorSequenceKeypoint.new(1, pal.Space) }), Rotation = 60, Parent = root })
	UI.Stroke(root, 10, pal.Trim)
	local inner = UI.New("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, -40, 1, -40), Position = UDim2.fromOffset(20, 20), Parent = root })
	UI.Corner(inner, 14)
	UI.Stroke(inner, 3, pal.Trim, 0.25)
	if card.ArtImageId ~= "" then
		UI.New("ImageLabel", { BackgroundTransparency = 1, Image = card.ArtImageId, ScaleType = Enum.ScaleType.Crop, Size = UDim2.fromScale(1, 1), Parent = inner })
		return
	end
	-- prozedurales Motiv je Karte
	local function diamond(size, pos, color, rot, transp)
		local d = UI.New("Frame", { BackgroundColor3 = color, BackgroundTransparency = transp or 0, Size = size, Position = pos, AnchorPoint = Vector2.new(0.5, 0.5), Rotation = rot or 45, SizeConstraint = Enum.SizeConstraint.RelativeXX, Parent = inner })
		UI.Corner(d, 6)
		return d
	end
	if card.Layout == "Circle" then
		local ring = UI.New("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(0.78, 0.78), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5), SizeConstraint = Enum.SizeConstraint.RelativeXX, Parent = inner })
		UI.Corner(ring, UDim.new(1, 0))
		UI.Stroke(ring, 8, pal.Trim)
		local ring2 = UI.New("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(0.56, 0.56), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5), SizeConstraint = Enum.SizeConstraint.RelativeXX, Parent = inner })
		UI.Corner(ring2, UDim.new(1, 0))
		UI.Stroke(ring2, 3, pal.Glow)
		diamond(UDim2.fromScale(0.26, 0.26), UDim2.fromScale(0.5, 0.5), pal.Trim)
		diamond(UDim2.fromScale(0.26, 0.26), UDim2.fromScale(0.5, 0.5), pal.Trim, 0)
		diamond(UDim2.fromScale(0.12, 0.12), UDim2.fromScale(0.5, 0.5), Color3.new(1, 1, 1))
		for i = 1, 14 do
			local s = 0.015 + (i % 3) * 0.01
			diamond(UDim2.fromScale(s, s), UDim2.fromScale(0.1 + ((i * 37) % 80) / 100, 0.08 + ((i * 53) % 84) / 100), Color3.new(1, 1, 1), 45, 0.2)
		end
	elseif card.Layout == "Storm" then
		for i = 0, 4 do
			local h = 0.5 - i * 0.07
			diamond(UDim2.fromScale(h, h), UDim2.fromScale(0.5, 0.56 - i * 0.04), i % 2 == 0 and pal.BackLight or pal.Glow, 45, i * 0.08)
		end
		diamond(UDim2.fromScale(0.12, 0.12), UDim2.fromScale(0.5, 0.42), Color3.fromRGB(255, 240, 200))
		for i = 1, 4 do
			local y = i <= 2 and 0.1 or 0.9
			local x = i % 2 == 1 and 0.12 or 0.88
			diamond(UDim2.fromScale(0.1, 0.1), UDim2.fromScale(x, y), pal.Trim)
		end
	else -- Rise: goldene Sonne mit Strahlen
		for i = 0, 11 do
			local ray = UI.New("Frame", { BackgroundColor3 = pal.Trim, Size = UDim2.new(0.05, 0, 0.62, 0), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5), Rotation = i * 15, Parent = inner })
			UI.Corner(ray, 4)
		end
		local sun = UI.New("Frame", { BackgroundColor3 = pal.Glow, Size = UDim2.fromScale(0.42, 0.42), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5), SizeConstraint = Enum.SizeConstraint.RelativeXX, Parent = inner })
		UI.Corner(sun, UDim.new(1, 0))
		UI.Stroke(sun, 6, pal.Trim)
		diamond(UDim2.fromScale(0.16, 0.16), UDim2.fromScale(0.5, 0.5), Color3.new(1, 1, 1))
		for _, y in ipairs({ 0.08, 0.92 }) do
			local band = UI.New("Frame", { BackgroundColor3 = pal.Trim, Size = UDim2.new(0.9, 0, 0, 8), Position = UDim2.fromScale(0.5, y), AnchorPoint = Vector2.new(0.5, 0.5), Parent = inner })
			UI.Corner(band, 4)
		end
	end
end

local function buildRewardFace(part: BasePart, card, result)
	local rarity = Cards.RarityById[result.Rarity] or Cards.Rarities[1]
	local sg = UI.New("SurfaceGui", { Face = Enum.NormalId.Back, SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud, PixelsPerStud = 64, LightInfluence = 0, Brightness = 1.6, Parent = part })
	local root = UI.New("Frame", { BackgroundColor3 = Color3.new(1, 1, 1), Size = UDim2.fromScale(1, 1), Parent = sg })
	UI.Corner(root, 22)
	UI.New("UIGradient", { Color = ColorSequence.new(rarity.Color:Lerp(Color3.new(1, 1, 1), 0.35), rarity.Color:Lerp(Color3.new(0, 0, 0), 0.45)), Rotation = 90, Parent = root })
	UI.Stroke(root, 10, rarity.Tier >= 4 and card.Palette.Trim or rarity.Color:Lerp(Color3.new(1, 1, 1), 0.5))
	local glow = UI.New("Frame", { BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.75, Size = UDim2.fromScale(0.78, 0.78), Position = UDim2.fromScale(0.5, 0.4), AnchorPoint = Vector2.new(0.5, 0.5), SizeConstraint = Enum.SizeConstraint.RelativeXX, Parent = root })
	UI.Corner(glow, UDim.new(1, 0))
	local iconHolder = UI.New("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(0.56, 0.56), Position = UDim2.fromScale(0.5, 0.4), AnchorPoint = Vector2.new(0.5, 0.5), SizeConstraint = Enum.SizeConstraint.RelativeXX, Parent = root })
	UI.GlyphIcon(rewardIcon(result), result.Type == "Item" and rarity.Color or Color3.new(1, 1, 1), iconHolder, 2)
	local big, small = rewardText(result)
	UI.Label({ Text = big, Size = UDim2.new(0.9, 0, 0.13, 0), Position = UDim2.fromScale(0.5, 0.7), AnchorPoint = Vector2.new(0.5, 0.5), ZIndex = 3, Parent = root, StrokeThickness = 4 })
	UI.Label({ Text = small, Size = UDim2.new(0.9, 0, 0.07, 0), Position = UDim2.fromScale(0.5, 0.8), AnchorPoint = Vector2.new(0.5, 0.5), ZIndex = 3, Parent = root, Color = Color3.fromRGB(240, 240, 250) })
	local tag = UI.New("Frame", { BackgroundColor3 = rarity.Color, Size = UDim2.new(0.7, 0, 0.08, 0), Position = UDim2.fromScale(0.5, 0.92), AnchorPoint = Vector2.new(0.5, 0.5), ZIndex = 3, Parent = root })
	UI.Corner(tag, UDim.new(1, 0))
	UI.Stroke(tag, 4, UI.Colors.Stroke)
	UI.Label({ Text = string.upper(rarity.Name), Size = UDim2.fromScale(0.9, 0.8), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5), ZIndex = 4, Parent = tag })
end

----------------------------------------------------------------------------
-- Bühne
----------------------------------------------------------------------------
local function buildStage(card)
	local pal = card.Palette
	local folder = Instance.new("Folder")
	folder.Name = "CardStage"
	folder.Parent = workspace
	local function part(props)
		props.Parent = folder
		return VFX.Part(props)
	end
	-- Kulisse: tiefschwarzer, geschlossener Raum (nur Karten, Licht und Effekte leuchten heraus)
	local SCHWARZ = Color3.fromRGB(4, 4, 6)
	for i = -6, 6 do
		local a = math.rad(i * 15)
		local pos = STAGE + Vector3.new(math.sin(a) * 70, 0, -math.cos(a) * 70 + 10)
		part({ Material = Enum.Material.SmoothPlastic, Color = SCHWARZ, Size = Vector3.new(19, 140, 1), CFrame = CFrame.lookAt(pos, STAGE + Vector3.new(0, 0, 10)) })
	end
	part({ Material = Enum.Material.SmoothPlastic, Color = SCHWARZ, Size = Vector3.new(160, 1, 160), CFrame = CFrame.new(STAGE - Vector3.new(0, 7, 0)) })
	-- Decke + Rueckwand hinter der Kamera + Seiten: kein Himmel mehr sichtbar
	part({ Material = Enum.Material.SmoothPlastic, Color = SCHWARZ, Size = Vector3.new(200, 1, 200), CFrame = CFrame.new(STAGE + Vector3.new(0, 70, 0)) })
	part({ Material = Enum.Material.SmoothPlastic, Color = SCHWARZ, Size = Vector3.new(200, 160, 1), CFrame = CFrame.new(STAGE + Vector3.new(0, 0, 80)) })
	for _, sx in ipairs({ -1, 1 }) do
		part({ Material = Enum.Material.SmoothPlastic, Color = SCHWARZ, Size = Vector3.new(1, 160, 200), CFrame = CFrame.new(STAGE + Vector3.new(sx * 90, 0, 0)) })
	end
	-- Bodenrunen-Ring
	for i = 1, 24 do
		local a = i / 24 * math.pi * 2
		part({ Color = pal.Glow, Transparency = 0.2, Size = Vector3.new(0.4, 0.2, 2.2), CFrame = CFrame.new(STAGE + Vector3.new(math.cos(a) * 11, -6.4, math.sin(a) * 11)) * CFrame.Angles(0, -a, 0) })
	end
	-- Sterne / Funken / Goldstaub
	for _ = 1, 140 do
		local a = math.rad(math.random(-95, 95))
		local r = math.random(50, 66)
		local s = math.random() * 0.4 + 0.15
		local star = part({ Color = math.random() < 0.7 and Color3.new(1, 1, 1) or pal.Glow, Size = Vector3.new(s, s, s), CFrame = CFrame.new(STAGE + Vector3.new(math.sin(a) * r, math.random(-6, 60), -math.cos(a) * r + 10)) * CFrame.Angles(0, 0, math.rad(45)) })
		star.Transparency = math.random() * 0.4
	end
	local ambient = part({ Size = Vector3.new(1, 1, 1), Transparency = 1, CFrame = CFrame.new(STAGE + Vector3.new(0, 4, -10)) })
	local att = Instance.new("Attachment")
	att.Parent = ambient
	local motes = Instance.new("ParticleEmitter")
	motes.Texture = card.Layout == "Storm" and VFX.Textures.Fire or VFX.Textures.Sparkle
	motes.Color = ColorSequence.new(pal.Glow, pal.Trim)
	motes.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.3, card.Layout == "Storm" and 0.8 or 0.35), NumberSequenceKeypoint.new(1, 0) })
	motes.Lifetime = NumberRange.new(4, 7)
	motes.Rate = 40
	motes.Speed = NumberRange.new(1, 4)
	motes.SpreadAngle = Vector2.new(180, 180)
	motes.Acceleration = card.Layout == "Storm" and Vector3.new(0, 3, 0) or Vector3.new(0, 0.3, 0)
	motes.LightEmission = 1
	motes.Parent = att
	att.Position = Vector3.zero
	local light = Instance.new("PointLight")
	light.Color = pal.Glow
	light.Range = 40
	light.Brightness = 1.5
	light.Parent = ambient
	return folder
end

-- Truhe (Box-Opening)
local function buildChest(folder: Folder, card)
	local pal = card.Palette
	local base = STAGE + Vector3.new(0, -4.6, 0)
	local parts = {}
	local function p(props)
		props.Parent = folder
		local x = VFX.Part(props)
		table.insert(parts, x)
		return x
	end
	local body = p({ Material = Enum.Material.SmoothPlastic, Color = pal.Back, Size = Vector3.new(6, 3.6, 4.2), CFrame = CFrame.new(base + Vector3.new(0, 1.8, 0)) })
	for _, x in ipairs({ -2.6, 0, 2.6 }) do
		p({ Material = Enum.Material.SmoothPlastic, Color = pal.Trim, Size = Vector3.new(0.5, 3.7, 4.3), CFrame = CFrame.new(base + Vector3.new(x, 1.8, 0)) })
	end
	local seam = p({ Color = pal.Glow, Size = Vector3.new(6.05, 0.18, 4.25), CFrame = CFrame.new(base + Vector3.new(0, 3.55, 0)), Transparency = 0.6 })
	local lid = p({ Material = Enum.Material.SmoothPlastic, Color = pal.BackLight:Lerp(pal.Back, 0.4), Size = Vector3.new(6.2, 1.3, 4.4), CFrame = CFrame.new(base + Vector3.new(0, 4.25, 0)) })
	local lidTrim = p({ Material = Enum.Material.SmoothPlastic, Color = pal.Trim, Size = Vector3.new(6.3, 0.4, 4.5), CFrame = CFrame.new(base + Vector3.new(0, 4.95, 0)) })
	local lock = p({ Color = pal.Trim, Size = Vector3.new(0.9, 0.9, 0.3), CFrame = CFrame.new(base + Vector3.new(0, 3.4, 2.15)) * CFrame.Angles(0, 0, math.rad(45)) })
	return { Parts = parts, Body = body, Lid = lid, LidTrim = lidTrim, Seam = seam, Lock = lock, Base = base }
end

----------------------------------------------------------------------------
-- Layouts: liefern Ruheposition (CFrame) je Karte und Zeit
----------------------------------------------------------------------------
local camPos = STAGE + Vector3.new(0, 3.5, 25)

local function faceCamera(pos: Vector3): CFrame
	return CFrame.lookAt(pos, Vector3.new(camPos.X, pos.Y * 0.3 + camPos.Y * 0.7, camPos.Z))
end

local Layouts = {}
function Layouts.Circle(i: number, n: number)
	local radius = math.clamp(n * 1.25, 6.5, 12)
	return function(t: number)
		local a = (i - 1) / n * math.pi * 2 + t * 0.35
		local pos = STAGE + Vector3.new(math.sin(a) * radius, 2 + math.sin(t * 1.3 + i) * 0.25, math.cos(a) * radius * 0.55)
		return faceCamera(pos) * CFrame.Angles(0, 0, math.sin(a) * -0.12)
	end
end
function Layouts.Storm(i: number, n: number)
	local spread = math.clamp(n * 9, 30, 110)
	local ang = n == 1 and 0 or math.rad(-spread / 2 + spread * (i - 1) / (n - 1))
	return function(t: number)
		local pos = STAGE + Vector3.new(math.sin(ang) * 12, -5 + math.cos(ang) * 9 + math.sin(t * 2 + i) * 0.2, -math.abs(math.sin(ang)) * 3)
		return faceCamera(pos) * CFrame.Angles(0, 0, -ang * 0.8)
	end
end
function Layouts.Rise(i: number, n: number)
	local perRow = n <= 5 and n or math.ceil(n / 2)
	local row = i <= perRow and 0 or 1
	local col = row == 0 and i or i - perRow
	local count = row == 0 and perRow or (n - perRow)
	return function(t: number)
		local x = (col - (count + 1) / 2) * 4.8
		local pos = STAGE + Vector3.new(x, 5.4 - row * 6.4 + math.sin(t * 1.6 + i * 0.7) * 0.2, -row * 1.5)
		return faceCamera(pos)
	end
end

----------------------------------------------------------------------------
-- Haupt-Ablauf
----------------------------------------------------------------------------
local function rays(center: CFrame, color: Color3, count: number, life: number)
	local folder = VFX.Folder()
	local holder = {}
	for k = 1, count do
		local r = Instance.new("Part")
		r.Anchored, r.CanCollide, r.CanQuery, r.CanTouch, r.CastShadow = true, false, false, false, false
		r.Material = Enum.Material.Neon
		r.Color = color
		r.Transparency = 0.45
		r.Size = Vector3.new(0.5, 0.05, 1)
		r.Parent = folder
		holder[k] = r
	end
	local t0 = os.clock()
	local conn
	conn = RunService.RenderStepped:Connect(function()
		local t = os.clock() - t0
		local grow = math.min(1, t / 0.35)
		local fade = math.clamp((life - t) / 0.4, 0, 1)
		for k, r in ipairs(holder) do
			local a = (k / count) * math.pi * 2 + t * 0.8
			local len = (k % 2 == 0 and 14 or 9) * grow
			r.Size = Vector3.new(k % 2 == 0 and 0.7 or 0.4, 0.05, len)
			r.CFrame = center * CFrame.new(0, 0, 1.2) * CFrame.Angles(0, 0, a) * CFrame.new(0, len / 2, 0) * CFrame.Angles(math.rad(90), 0, 0)
			r.Transparency = 1 - (0.55 * fade)
		end
		if t > life then
			conn:Disconnect()
			for _, r in ipairs(holder) do
				r:Destroy()
			end
		end
	end)
end

local function runBatch(card, batch: { any }, ui, cam: Camera, stage: Folder, skipAll: { value: boolean })
	local n = #batch
	local layoutFn = Layouts[card.Layout] or Layouts.Circle
	local entries = {}
	local start = os.clock()
	local function now()
		return os.clock() - start
	end

	-- Truhe
	local chest = buildChest(stage, card)
	VFX.Light(chest.Seam, card.Palette.Glow, 18, 2)
	-- Wackeln mit steigender Intensität
	if not skipAll.value then
		for k = 1, 6 do
			local amp = k * 0.06
			for _, p in ipairs(chest.Parts) do
				local base = p.CFrame
				TweenService:Create(p, TweenInfo.new(0.06, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, 1, true), { CFrame = base * CFrame.Angles(0, 0, (k % 2 == 0 and 1 or -1) * amp) }):Play()
			end
			chest.Seam.Transparency = 0.6 - k * 0.09
			VFX.Burst(chest.Base + Vector3.new(0, 3.6, 0), { Color = card.Palette.Glow, Count = 6 + k * 3, Speed = NumberRange.new(4, 10), Lifetime = 0.6, StartSize = 0.4 })
			task.wait(0.16 - k * 0.01)
		end
	end
	-- Aufspringen
	local lidGoal = chest.Lid.CFrame * CFrame.new(0, 9, -5) * CFrame.Angles(math.rad(-120), math.rad(30), 0)
	VFX.Tween(chest.Lid, 0.6, { CFrame = lidGoal, Transparency = 1 })
	VFX.Tween(chest.LidTrim, 0.6, { CFrame = lidGoal * CFrame.new(0, 0.7, 0), Transparency = 1 })
	VFX.Tween(chest.Lock, 0.5, { CFrame = chest.Lock.CFrame * CFrame.new(0, -3, 4), Transparency = 1 })
	VFX.Pillar(chest.Base + Vector3.new(0, 3.6, 0), card.Palette.Glow, 40, 5, 1.2)
	VFX.Burst(chest.Base + Vector3.new(0, 4, 0), { Color = card.Palette.Trim, Count = 70, Speed = NumberRange.new(14, 30), Lifetime = 1.2, StartSize = 0.6, Spread = Vector2.new(50, 50) })
	VFX.Flash(card.Palette.Glow, 0.8, 0.4)
	VFX.Shake(1, 0.3)

	-- Karten erzeugen
	for i, result in ipairs(batch) do
		local part = Instance.new("Part")
		part.Name = "Card"
		part.Anchored, part.CanCollide, part.CanTouch, part.CastShadow = true, false, false, false
		part.CanQuery = true
		part.Size = CARD_SIZE
		part.Material = Enum.Material.SmoothPlastic
		part.Color = card.Palette.Back
		part.CFrame = CFrame.new(chest.Base + Vector3.new(0, 2, 0))
		part.Parent = stage
		buildBackFace(part, card)
		buildRewardFace(part, card, result)
		local edge = Instance.new("SelectionBox")
		edge.Adornee = part
		edge.LineThickness = 0.05
		edge.Color3 = card.Palette.Trim
		edge.SurfaceTransparency = 1
		edge.Parent = part
		local att0 = Instance.new("Attachment")
		att0.Position = Vector3.new(0, CARD_SIZE.Y / 2, 0)
		att0.Parent = part
		local att1 = Instance.new("Attachment")
		att1.Position = Vector3.new(0, -CARD_SIZE.Y / 2, 0)
		att1.Parent = part
		local trail = Instance.new("Trail")
		trail.Attachment0, trail.Attachment1 = att0, att1
		trail.Color = ColorSequence.new(card.Palette.Glow, card.Palette.Trim)
		trail.Transparency = NumberSequence.new(0.3, 1)
		trail.Lifetime = 0.35
		trail.LightEmission = 1
		trail.Parent = part
		local target = Instance.new("CFrameValue")
		target.Value = part.CFrame
		local blend = Instance.new("NumberValue")
		blend.Value = 0
		local flip = Instance.new("NumberValue")
		flip.Value = 0
		entries[i] = { Part = part, Result = result, Target = target, Blend = blend, Flip = flip, Slot = layoutFn(i, n), Revealed = false, Busy = false, Edge = edge, Trail = trail }
	end

	local conn = RunService.RenderStepped:Connect(function()
		local t = now()
		for _, e in ipairs(entries) do
			local slot = e.Slot(t)
			-- schwebt + leichte 3D-Drehung
			local wobble = e.Revealed and CFrame.Angles(0, math.sin(t * 1.4 + e.Result.Index) * 0.12, 0) or CFrame.Angles(math.sin(t * 1.1 + e.Result.Index) * 0.08, math.sin(t * 0.9 + e.Result.Index * 2) * 0.25, 0)
			local cf = e.Target.Value:Lerp(slot * wobble, e.Blend.Value)
			e.Part.CFrame = cf * CFrame.Angles(0, math.rad(e.Flip.Value), 0)
		end
	end)

	-- Herausschießen + Anordnen (Layout-spezifisch)
	for i, e in ipairs(entries) do
		local delayT = skipAll.value and 0 or (i - 1) * 0.07
		task.delay(delayT, function()
			local mid
			if card.Layout == "Storm" then
				local a = i * 2.4
				mid = CFrame.new(STAGE + Vector3.new(math.cos(a) * 9, 4 + i % 3 * 2, math.sin(a) * 5)) * CFrame.Angles(math.random() * 6, math.random() * 6, math.random() * 6)
			elseif card.Layout == "Rise" then
				mid = CFrame.new(chest.Base + Vector3.new(0, 14 + i * 0.4, 0)) * CFrame.Angles(0, i * 0.8, 0)
			else
				local a = i / n * math.pi * 2
				mid = CFrame.new(STAGE + Vector3.new(math.sin(a) * 4, 7, math.cos(a) * 3)) * CFrame.Angles(0, a + math.pi, 0)
			end
			local tw = TweenService:Create(e.Target, TweenInfo.new(skipAll.value and 0.05 or 0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Value = mid })
			tw:Play()
			tw.Completed:Wait()
			TweenService:Create(e.Blend, TweenInfo.new(skipAll.value and 0.05 or 0.9, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Value = 1 }):Play()
		end)
	end
	task.wait(skipAll.value and 0.2 or (n * 0.07 + 1.4))
	for _, p in ipairs(chest.Parts) do
		VFX.Tween(p, 0.5, { Transparency = 1 })
	end
	for _, e in ipairs(entries) do
		e.Trail.Enabled = false
	end

	-- Aufdecken
	local focusCF = CFrame.lookAt(STAGE + Vector3.new(0, 3.2, 13), camPos)
	local revealedCount = 0
	local function reveal(e, quick: boolean)
		if e.Revealed or e.Busy then
			return
		end
		e.Busy = true
		local rarity = Cards.RarityById[e.Result.Rarity] or Cards.Rarities[1]
		local tier = rarity.Tier
		if quick then
			TweenService:Create(e.Flip, TweenInfo.new(0.35, Enum.EasingStyle.Back), { Value = 180 }):Play()
			VFX.Burst(e.Part.Position, { Color = rarity.Color, Count = 10 + tier * 6, Lifetime = 0.8, StartSize = 0.5 })
			e.Edge.Color3 = rarity.Color
			e.Revealed = true
			e.Busy = false
			revealedCount += 1
			return
		end
		-- in den Fokus holen
		e.Target.Value = e.Part.CFrame * CFrame.Angles(0, -math.rad(e.Flip.Value), 0)
		e.Blend.Value = 0
		local tw = TweenService:Create(e.Target, TweenInfo.new(0.4, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), { Value = focusCF })
		tw:Play()
		tw.Completed:Wait()
		-- Spannungsaufbau (länger bei höherer Seltenheit)
		local charge = 0.25 + tier * 0.22
		local glowColor = tier >= 3 and rarity.Color or card.Palette.Glow
		local aura = VFX.Part({ Material = Enum.Material.ForceField, Color = glowColor, Size = CARD_SIZE * Vector3.new(1.25, 1.18, 1.2), CFrame = focusCF * CFrame.new(0, 0, 0.6), Transparency = 0.8, Life = charge + 1 })
		VFX.Light(aura, glowColor, 16 + tier * 4, 2 + tier, charge + 0.6)
		VFX.Burst(focusCF.Position, { Color = glowColor, Count = 20 + tier * 10, Speed = NumberRange.new(-12, -6), Spread = Vector2.new(180, 180), Lifetime = charge, StartSize = 0.5, Acceleration = Vector3.zero })
		local shakeEnd = os.clock() + charge
		while os.clock() < shakeEnd do
			local k = 1 - (shakeEnd - os.clock()) / charge
			local amp = 0.04 + k * 0.08 * tier
			e.Target.Value = focusCF * CFrame.new(math.random(-10, 10) / 100 * amp * 4, math.random(-10, 10) / 100 * amp * 4, 0) * CFrame.Angles(0, 0, (math.random() - 0.5) * amp)
			e.Edge.Color3 = card.Palette.Trim:Lerp(rarity.Color, k)
			if tier >= 5 then
				e.Edge.Color3 = Color3.fromHSV((os.clock() * 1.5) % 1, 0.7, 1)
			end
			task.wait(0.03)
		end
		e.Target.Value = focusCF
		aura:Destroy()
		-- Flip (mehrfache Drehung bei hoher Seltenheit)
		local spins = tier >= 4 and 2 or (tier >= 3 and 1 or 0)
		local flipTw = TweenService:Create(e.Flip, TweenInfo.new(0.45 + spins * 0.2, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Value = 180 + 360 * spins })
		flipTw:Play()
		task.wait(0.18)
		-- Ausbruch
		VFX.Burst(focusCF.Position, { Color = rarity.Color, Count = 30 + tier * 25, Speed = NumberRange.new(12, 22 + tier * 6), Lifetime = 1 + tier * 0.2, StartSize = 0.4 + tier * 0.15 })
		VFX.Shockwave(focusCF.Position - Vector3.new(0, 3.2, 0), rarity.Color, 6 + tier * 3, 0.6)
		if tier >= 2 then
			rays(focusCF, rarity.Color, 8 + tier * 4, 1.4 + tier * 0.25)
		end
		if tier >= 3 then
			VFX.Shake(0.4 + tier * 0.25, 0.3)
			VFX.Flash(rarity.Color, 0.4 + tier * 0.15, 0.35)
		end
		if tier >= 4 then
			for k = 1, 3 do
				task.delay(k * 0.18, function()
					local off = Vector3.new(math.random(-8, 8), math.random(2, 7), math.random(-4, 2))
					VFX.Burst(focusCF.Position + off, { Color = k % 2 == 0 and card.Palette.Trim or rarity.Color, Count = 40, Speed = NumberRange.new(10, 20), Lifetime = 1.2, StartSize = 0.5 })
				end)
			end
			VFX.Pillar((focusCF * CFrame.new(0, -8, 9)).Position, rarity.Color, 30, 3, 1.4) -- hinter der Karte, schmal: Karte bleibt lesbar
		end
		if tier >= 5 then
			task.delay(0.35, function()
				VFX.Flash(Color3.new(1, 1, 1), 1.4, 0.6)
				VFX.Shake(1.6, 0.5)
			end)
		end
		e.Edge.Color3 = rarity.Color
		-- Seltenheitsbanner
		local big, small = rewardText(e.Result)
		local banner = UI.Label({ Text = string.upper(rarity.Name), Size = UDim2.new(0.5, 0, 0, 54), Position = UDim2.fromScale(0.5, 0.16), AnchorPoint = Vector2.new(0.5, 0.5), Color = rarity.Color, ZIndex = 5, Parent = ui, StrokeThickness = 4, MaxTextSize = 52 })
		local sub = UI.Label({ Text = big .. "  " .. small, Size = UDim2.new(0.5, 0, 0, 30), Position = UDim2.fromScale(0.5, 0.23), AnchorPoint = Vector2.new(0.5, 0.5), ZIndex = 5, Parent = ui, MaxTextSize = 28 })
		UI.PopIn(banner, 0.3)
		task.wait(0.7 + tier * 0.25)
		banner:Destroy()
		sub:Destroy()
		-- zurück an den Platz
		e.Revealed = true
		revealedCount += 1
		TweenService:Create(e.Blend, TweenInfo.new(0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut), { Value = 1 }):Play()
		e.Busy = false
	end

	-- Eingabe: Karten antippen
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	local list = {}
	for _, e in ipairs(entries) do
		table.insert(list, e.Part)
	end
	params.FilterDescendantsInstances = list
	local busyFocus = false
	local inputConn = UserInputService.InputBegan:Connect(function(input, processed)
		if processed or busyFocus then
			return
		end
		if input.UserInputType ~= Enum.UserInputType.MouseButton1 and input.UserInputType ~= Enum.UserInputType.Touch then
			return
		end
		local ray = cam:ViewportPointToRay(input.Position.X, input.Position.Y)
		local hit = workspace:Raycast(ray.Origin, ray.Direction * 200, params)
		if hit then
			for _, e in ipairs(entries) do
				if e.Part == hit.Instance and not e.Revealed then
					busyFocus = true
					task.spawn(function()
						reveal(e, false)
						busyFocus = false
					end)
					break
				end
			end
		end
	end)

	local hint = UI.Label({ Text = "Tippe eine Karte an", Size = UDim2.new(0.6, 0, 0, 30), Position = UDim2.new(0.5, 0, 1, -110), AnchorPoint = Vector2.new(0.5, 0.5), ZIndex = 5, Parent = ui, MaxTextSize = 26, Color = UI.Colors.TextDim })
	local revealAllRequested = false
	local allButton = UI.Button({ Text = "Alle aufdecken", Color = card.Palette.Back:Lerp(card.Palette.BackLight, 0.4), Size = UDim2.fromOffset(230, 56), Position = UDim2.new(0.5, 0, 1, -60), AnchorPoint = Vector2.new(0.5, 0.5), ZIndex = 5, Parent = ui, OnClick = function()
		revealAllRequested = true
	end })

	while revealedCount < n do
		if skipAll.value then
			for _, e in ipairs(entries) do
				reveal(e, true)
			end
		elseif revealAllRequested and not busyFocus then
			busyFocus = true
			-- höchste Seltenheit zuletzt und mit vollem Effekt
			local order = table.clone(entries)
			table.sort(order, function(a, b)
				return (Cards.RarityById[a.Result.Rarity] or Cards.Rarities[1]).Tier < (Cards.RarityById[b.Result.Rarity] or Cards.Rarities[1]).Tier
			end)
			for _, e in ipairs(order) do
				if skipAll.value then
					break
				end
				local tier = (Cards.RarityById[e.Result.Rarity] or Cards.Rarities[1]).Tier
				if tier >= 4 then
					reveal(e, false)
				else
					reveal(e, true)
					task.wait(0.18)
				end
			end
			busyFocus = false
		end
		task.wait(0.05)
	end
	hint:Destroy()
	allButton:Destroy()
	inputConn:Disconnect()
	task.wait(skipAll.value and 0.1 or 1.1)
	conn:Disconnect()
	for _, e in ipairs(entries) do
		e.Part:Destroy()
		e.Target:Destroy()
		e.Blend:Destroy()
		e.Flip:Destroy()
	end
	for _, p in ipairs(chest.Parts) do
		p:Destroy()
	end
end

-- Öffentliche API: spielt die Öffnung ab und kehrt danach zurück
-- Truhen, die keine kaufbare Karte sind (z. B. Himmelstruhe): eigene Farben, gleiche Aufdeck-Animation
local SONDER = {
	Himmel = { Id = "Himmel", Name = "Himmelstruhe", Layout = "Rise", Palette = {
		Back = Color3.fromRGB(40, 90, 160), BackLight = Color3.fromRGB(170, 225, 255),
		Trim = Color3.fromRGB(240, 205, 120), Glow = Color3.fromRGB(150, 225, 255), Space = Color3.fromRGB(4, 4, 6) } },
	Waechter = { Id = "Waechter", Name = "Himmelswächter-Truhe", Layout = "Storm", Palette = {
		Back = Color3.fromRGB(70, 40, 140), BackLight = Color3.fromRGB(200, 160, 255),
		Trim = Color3.fromRGB(255, 210, 90), Glow = Color3.fromRGB(255, 220, 120), Space = Color3.fromRGB(4, 4, 6) } },
}

function CardOpeningController.Play(cardId: string, results: { any })
	local card = Cards.ById[cardId] or SONDER[cardId]
	if not card or playing or #results == 0 then
		return
	end
	playing = true
	-- Während der Animation: komplettes HUD aus (eigenes + Spiel-HUD + Touch-Steuerung)
	local lp = game:GetService("Players").LocalPlayer
	lp:SetAttribute("OW_Kino", true)
	local touchGui = lp:FindFirstChild("PlayerGui") and lp.PlayerGui:FindFirstChild("TouchGui")
	local touchWas = touchGui and touchGui:IsA("ScreenGui") and touchGui.Enabled
	if touchGui and touchGui:IsA("ScreenGui") then
		touchGui.Enabled = false
	end
	local mainGui = ClientState.Gui()
	local wasEnabled = mainGui.Enabled
	mainGui.Enabled = false
	local cam = workspace.CurrentCamera
	local savedType, savedCF, savedFov = cam.CameraType, cam.CFrame, cam.FieldOfView

	local overlay = ClientState.OverlayGui("OpenWorldCardOpening", 80)
	overlay.Enabled = true
	local ui = UI.New("Frame", { Name = "Opening", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = overlay })
	-- Übergang
	local fade = UI.New("Frame", { BackgroundColor3 = card.Palette.Space, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 20, Parent = ui })
	UI.Tween(fade, 0.3, { BackgroundTransparency = 0 })
	task.wait(0.32)

	local stage = buildStage(card)
	-- Dunst/Nebel waehrend der Oeffnung aus, damit der Hintergrund wirklich schwarz ist
	local Lighting = game:GetService("Lighting")
	local atm = Lighting:FindFirstChildOfClass("Atmosphere")
	local atmAlt = atm and { atm.Density, atm.Haze, atm.Glare } or nil
	if atm then atm.Density, atm.Haze, atm.Glare = 0, 0, 0 end
	cam.CameraType = Enum.CameraType.Scriptable
	cam.FieldOfView = 55
	cam.CFrame = CFrame.lookAt(camPos + Vector3.new(0, 6, 10), STAGE)
	TweenService:Create(cam, TweenInfo.new(1.2, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), { CFrame = CFrame.lookAt(camPos, STAGE + Vector3.new(0, 1.5, 0)) }):Play()
	UI.Tween(fade, 0.5, { BackgroundTransparency = 1 })

	local skipAll = { value = false }

	local ok, err = pcall(function()
		local total = #results
		local i = 1
		while i <= total do
			local batch = {}
			for k = i, math.min(total, i + BATCH - 1) do
				table.insert(batch, results[k])
			end
			runBatch(card, batch, ui, cam, stage, skipAll)
			i += BATCH
		end
	end)
	if not ok then
		warn("[CardOpening] Fehler:", err)
	end

	UI.Tween(fade, 0.25, { BackgroundTransparency = 0 })
	task.wait(0.27)
	stage:Destroy()
	if atm and atmAlt and atm.Parent then atm.Density, atm.Haze, atm.Glare = atmAlt[1], atmAlt[2], atmAlt[3] end
	cam.CameraType = savedType == Enum.CameraType.Scriptable and Enum.CameraType.Custom or savedType
	cam.FieldOfView = savedFov
	if cam.CameraType == Enum.CameraType.Scriptable then
		cam.CFrame = savedCF
	end
	ui:Destroy()
	-- Reste aller Effekte sicher entfernen (keine hängenden Ringe/Strahlen)
	for _, child in ipairs(VFX.Folder():GetChildren()) do
		child:Destroy()
	end
	mainGui.Enabled = wasEnabled
	if touchGui and touchGui.Parent and touchGui:IsA("ScreenGui") then
		touchGui.Enabled = touchWas ~= false
	end
	lp:SetAttribute("OW_Kino", false)
	playing = false
end

function CardOpeningController.IsPlaying(): boolean
	return playing
end

return CardOpeningController
