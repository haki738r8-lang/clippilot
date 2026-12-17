--[[
	BossController.lua – Client-Seite der Bosse:
	  * Obere Boss-Leiste (KORRIGIERTER Titel ohne Emoji-Ersatzkästchen)
	  * Telegraphen + eigene VFX je Attacken-Art (synchron per Serverzeit)
	  * Cutscenes: Intro (Kamerafahrt, Titelkarte, Brüllen), Phase 2, Sieg
	  * Knockback/Sog auf den eigenen Charakter, Beute-Banner
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Net = require(ReplicatedStorage.Shared.Net)
local UI = require(ReplicatedStorage.Shared.UI.UI)
local VFX = require(ReplicatedStorage.Shared.VFX)
local Bosses = require(ReplicatedStorage.Shared.Config.Bosses)
local ClientState = require(script.Parent.ClientState)

local BossController = {}

local player = Players.LocalPlayer
local cutsceneActive = false

local function serverNow()
	return workspace:GetServerTimeNow()
end

local function controls()
	local ok, c = pcall(function()
		return require(player:WaitForChild("PlayerScripts"):WaitForChild("PlayerModule")):GetControls()
	end)
	return ok and c or nil
end

----------------------------------------------------------------------------
-- Boss-Leiste oben (ersetzt den fehlerhaften „▯ BOSS-QUEST •“-Titel)
----------------------------------------------------------------------------
local bar = {}
local function buildBar()
	local gui = ClientState.Gui()
	local holder = UI.New("Frame", { Name = "BossBar", BackgroundTransparency = 1, Size = UDim2.new(0.44, 0, 0, 92), Position = UDim2.new(0.5, 0, 0, 92), AnchorPoint = Vector2.new(0.5, 0), Visible = false, ZIndex = 10, Parent = gui })
	UI.New("UISizeConstraint", { MinSize = Vector2.new(360, 92), MaxSize = Vector2.new(860, 92), Parent = holder })
	local badge = UI.New("Frame", { BackgroundTransparency = 1, Size = UDim2.fromOffset(44, 44), Position = UDim2.fromOffset(0, 0), ZIndex = 11, Parent = holder })
	bar.Badge = badge
	bar.Name = UI.Label({ Text = "", Size = UDim2.new(1, -150, 0, 34), Position = UDim2.fromOffset(52, 2), XAlign = Enum.TextXAlignment.Left, ZIndex = 11, Parent = holder, StrokeThickness = 3, MaxTextSize = 32 })
	bar.Level = UI.Label({ Text = "", Size = UDim2.new(0, 120, 0, 26), Position = UDim2.new(1, 0, 0, 6), AnchorPoint = Vector2.new(1, 0), XAlign = Enum.TextXAlignment.Right, Color = UI.Colors.Gold, ZIndex = 11, Parent = holder, MaxTextSize = 24 })
	local back = UI.New("Frame", { BackgroundColor3 = Color3.fromRGB(12, 12, 16), Size = UDim2.new(1, 0, 0, 34), Position = UDim2.fromOffset(0, 44), ZIndex = 11, Parent = holder })
	UI.Corner(back, UDim.new(1, 0))
	UI.Stroke(back, 3.5, Color3.fromRGB(240, 240, 250))
	local lag = UI.New("Frame", { BackgroundColor3 = Color3.fromRGB(255, 240, 200), Size = UDim2.fromScale(1, 1), ZIndex = 12, Parent = back })
	UI.Corner(lag, UDim.new(1, 0))
	local fill = UI.New("Frame", { BackgroundColor3 = Color3.new(1, 1, 1), Size = UDim2.fromScale(1, 1), ZIndex = 13, Parent = back })
	UI.Corner(fill, UDim.new(1, 0))
	bar.Gradient = UI.Gradient(fill, Color3.fromRGB(200, 255, 170), Color3.fromRGB(110, 200, 80), 0)
	bar.HP = UI.Label({ Text = "", Size = UDim2.new(1, 0, 0.8, 0), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5), ZIndex = 14, Parent = back, MaxTextSize = 24 })
	bar.Phase = UI.Label({ Text = "PHASE 2", Size = UDim2.new(0, 120, 0, 18), Position = UDim2.new(0.5, 0, 1, -12), AnchorPoint = Vector2.new(0.5, 0), Color = Color3.fromRGB(255, 120, 100), ZIndex = 11, Parent = holder, MaxTextSize = 18 })
	bar.Phase.Visible = false
	bar.Holder, bar.Fill, bar.Lag = holder, fill, lag
end

local trackedBoss: string? = nil
local function updateBar()
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local statusFolder = ReplicatedStorage:FindFirstChild("BossStatus")
	if not hrp or not statusFolder or cutsceneActive then
		bar.Holder.Visible = false
		return
	end
	local best, bestDist = nil, math.huge
	for _, s in ipairs(statusFolder:GetChildren()) do
		local config = Bosses.ById[s.Name]
		if config and s:GetAttribute("Alive") then
			local d = (Vector3.new(s:GetAttribute("HomeX"), 0, s:GetAttribute("HomeZ")) - Vector3.new(hrp.Position.X, 0, hrp.Position.Z)).Magnitude
			if d <= config.ArenaRadius + 10 and d < bestDist then
				best, bestDist = s, d
			end
		end
	end
	if not best then
		bar.Holder.Visible = false
		trackedBoss = nil
		return
	end
	local config = Bosses.ById[best.Name]
	if trackedBoss ~= best.Name then
		trackedBoss = best.Name
		bar.Name.Text = config.Name
		bar.Name.TextColor3 = config.Color:Lerp(Color3.new(1, 1, 1), 0.25)
		bar.Level.Text = "LV " .. config.Level
		bar.Badge:ClearAllChildren()
		UI.GlyphIcon("Skull", config.Color, bar.Badge, 12)
		bar.Holder.Visible = true
		UI.PopIn(bar.Holder, 0.3)
	end
	bar.Holder.Visible = true
	local hp = best:GetAttribute("Health") or 0
	local max = best:GetAttribute("MaxHealth") or 1
	local frac = math.clamp(hp / max, 0, 1)
	bar.HP.Text = UI.FormatNumber(hp) .. " / " .. UI.FormatNumber(max)
	if math.abs(bar.Fill.Size.X.Scale - frac) > 0.001 then
		UI.Tween(bar.Fill, 0.2, { Size = UDim2.fromScale(frac, 1) })
		task.delay(0.45, function()
			UI.Tween(bar.Lag, 0.5, { Size = UDim2.fromScale(frac, 1) })
		end)
	end
	local phase2 = best:GetAttribute("Phase") == 2
	bar.Phase.Visible = phase2
	if phase2 then
		bar.Gradient.Color = ColorSequence.new(Color3.fromRGB(255, 170, 120), Color3.fromRGB(230, 70, 50))
	else
		bar.Gradient.Color = ColorSequence.new(Color3.fromRGB(200, 255, 170), Color3.fromRGB(110, 200, 80))
	end
end

----------------------------------------------------------------------------
-- Attacken-VFX
----------------------------------------------------------------------------
local function rising(position: Vector3, color: Color3, height: number, width: number, life: number, pointed: boolean?)
	local p = VFX.Part({ Material = Enum.Material.SmoothPlastic, Color = color, Size = Vector3.new(width, height, width), CFrame = CFrame.new(position - Vector3.new(0, height / 2 + 0.5, 0)) * CFrame.Angles(0, math.random() * 6, 0), Life = life + 0.6 })
	VFX.Tween(p, 0.14, { CFrame = CFrame.new(position + Vector3.new(0, height / 2 - 0.5, 0)) * p.CFrame.Rotation }, Enum.EasingStyle.Back)
	if pointed then
		local tip = VFX.Part({ Material = Enum.Material.SmoothPlastic, Color = color:Lerp(Color3.new(1, 1, 1), 0.2), Size = Vector3.new(width * 0.7, width * 0.7, width * 0.7), CFrame = CFrame.new(position - Vector3.new(0, 1, 0)), Life = life + 0.6 })
		VFX.Tween(tip, 0.14, { CFrame = CFrame.new(position + Vector3.new(0, height, 0)) * CFrame.Angles(math.rad(45), 0, math.rad(45)) }, Enum.EasingStyle.Back)
		task.delay(life, function()
			VFX.Tween(tip, 0.4, { CFrame = CFrame.new(position - Vector3.new(0, 2, 0)), Transparency = 1 })
		end)
	end
	task.delay(life, function()
		VFX.Tween(p, 0.4, { CFrame = CFrame.new(position - Vector3.new(0, height / 2 + 1, 0)) * p.CFrame.Rotation, Transparency = 1 })
	end)
	return p
end

local Impact = {}

function Impact.Circle(kind: string, shape, color: Color3, data)
	local c = shape.Center
	if kind == "Meteors" then
		VFX.Projectile(c + Vector3.new(math.random(-20, 20), 90, math.random(-20, 20)), c, color, 4, 0.35, function()
			VFX.Shockwave(c, color, shape.Radius, 0.5)
			VFX.Burst(c + Vector3.new(0, 1, 0), { Color = color, Count = 40, Speed = NumberRange.new(15, 35), Texture = VFX.Textures.Fire, StartSize = 3, Lifetime = 0.8 })
			VFX.Debris(c, { color, Color3.fromRGB(60, 50, 50) }, 6, 45)
			VFX.Shake(1.2, 0.25)
			if data.Burn then
				VFX.Burst(c, { Texture = VFX.Textures.Fire, Color = Color3.fromRGB(255, 120, 30), Count = 25, Lifetime = 2, Speed = NumberRange.new(1, 4), Spread = Vector2.new(40, 40), Acceleration = Vector3.new(0, 6, 0), StartSize = 4 })
			end
		end)
	elseif kind == "Roots" then
		for i = 1, 7 do
			local a = i / 7 * math.pi * 2
			rising(c + Vector3.new(math.cos(a), 0, math.sin(a)) * shape.Radius * 0.55, color, math.random(5, 9), 1.4, 1.4, true)
		end
		rising(c, color:Lerp(Color3.new(0, 0, 0), 0.2), 10, 2.2, 1.4, true)
		VFX.Shockwave(c, color, shape.Radius, 0.4)
		VFX.Shake(0.8, 0.2)
	elseif kind == "Spikes" then
		rising(c, color, math.random(6, 9), shape.Radius * 0.8, 0.9, true)
		VFX.Burst(c, { Color = color, Count = 12, Speed = NumberRange.new(8, 16), StartSize = 1.5, Lifetime = 0.6 })
		VFX.Shake(0.4, 0.1)
	elseif kind == "Cloud" then
		local life = data.Duration or 5
		VFX.Burst(c + Vector3.new(0, 2, 0), {
			Texture = VFX.Textures.Smoke, Color = color, Count = 60, Lifetime = life, Speed = NumberRange.new(1, 3),
			Spread = Vector2.new(90, 90), Acceleration = Vector3.new(0, 0.6, 0), StartSize = shape.Radius * 0.7, LightEmission = 0.3,
			Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.4), NumberSequenceKeypoint.new(0.8, 0.6), NumberSequenceKeypoint.new(1, 1) }),
		})
		local zone = VFX.Part({ Shape = Enum.PartType.Cylinder, Color = color, Transparency = 0.55, Size = Vector3.new(0.3, shape.Radius * 2, shape.Radius * 2), CFrame = CFrame.new(c + Vector3.new(0, 0.3, 0)) * CFrame.Angles(0, 0, math.rad(90)), Life = life + 0.5 })
		task.delay(life - 0.5, function()
			VFX.Tween(zone, 0.5, { Transparency = 1 })
		end)
	elseif kind == "Vortex" then
		VFX.Vortex(c, color, shape.Radius * 0.5, data.Duration or 3)
	else -- Slam / Leap
		local fx = data and data.Fx
		if fx == "Fire" or fx == "Gold" then
			local accent = data.Accent or Color3.new(1, 1, 1)
			-- Bodenrisse (Feuer) bzw. gold-türkise Bögen
			for i = 1, 9 do
				local a = i / 9 * math.pi * 2 + math.random() * 0.3
				local d = Vector3.new(math.cos(a), 0, math.sin(a))
				local len = shape.Radius * (0.7 + math.random() * 0.4)
				local crack = VFX.Part({ Material = Enum.Material.Neon, Color = fx == "Fire" and color or (i % 2 == 0 and accent or color), Size = Vector3.new(0.7, 0.2, 1), CFrame = CFrame.lookAt(c + Vector3.new(0, 0.25, 0), c + d + Vector3.new(0, 0.25, 0)), Life = 3 })
				VFX.Tween(crack, 0.25, { Size = Vector3.new(0.7, 0.2, len), CFrame = CFrame.lookAt(c + d * len / 2 + Vector3.new(0, 0.25, 0), c + d * len + Vector3.new(0, 0.25, 0)) })
				task.delay(1.6, function()
					VFX.Tween(crack, 1, { Transparency = 1 })
				end)
			end
			if fx == "Fire" then
				VFX.Burst(c + Vector3.new(0, 1, 0), { Texture = VFX.Textures.Fire, Color = color, Count = 45, StartSize = 6, Lifetime = 1.1, Speed = NumberRange.new(10, 26), Spread = Vector2.new(90, 25), Acceleration = Vector3.new(0, 10, 0) })
			else
				VFX.Shockwave(c, accent, shape.Radius * 1.35, 0.7, 0.5)
			end
		end
		VFX.Shockwave(c, color, shape.Radius * 1.1, 0.6, 0.6)
		VFX.Shockwave(c, Color3.new(1, 1, 1), shape.Radius * 0.6, 0.35, 0.3)
		VFX.Debris(c, { Color3.fromRGB(120, 110, 100), color }, 14, 55)
		VFX.Burst(c + Vector3.new(0, 1, 0), { Texture = VFX.Textures.Smoke, Color = Color3.fromRGB(200, 190, 170), Count = 30, StartSize = 6, Lifetime = 1.4, Speed = NumberRange.new(10, 24), Spread = Vector2.new(90, 10), LightEmission = 0 })
		VFX.Pillar(c, color, 18, 6, 0.6)
		VFX.Shake(2, 0.4)
	end
end

function Impact.Ring(shape, color: Color3, data)
	local c = shape.Center
	if data and data.Fx == "Sand" then
		local mid = (shape.Inner + shape.Outer) / 2
		for i = 1, 10 do
			local a = i / 10 * math.pi * 2
			VFX.Burst(c + Vector3.new(math.cos(a) * mid, 1.5, math.sin(a) * mid), { Texture = VFX.Textures.Smoke, Color = color, Count = 5, StartSize = 6, Lifetime = 1.1, Speed = NumberRange.new(4, 10), Spread = Vector2.new(70, 20), LightEmission = 0 })
		end
		if data.Accent then
			VFX.Shockwave(c, data.Accent, shape.Outer * 0.9, 0.45, 0.4)
		end
	end
	local mid = (shape.Inner + shape.Outer) / 2
	local count = math.floor(mid * 0.9)
	for i = 1, count do
		local a = i / count * math.pi * 2
		local p = c + Vector3.new(math.cos(a) * mid, 0, math.sin(a) * mid)
		local petal = VFX.Part({ Color = color, Size = Vector3.new(1.6, 0.4, shape.Outer - shape.Inner), CFrame = CFrame.new(p + Vector3.new(0, 0.5, 0)) * CFrame.Angles(0, -a + math.pi / 2, 0), Life = 0.8 })
		VFX.Tween(petal, 0.6, { CFrame = petal.CFrame * CFrame.new(0, 3, 0) * CFrame.Angles(math.random() * 2, 0, 0), Transparency = 1 })
	end
	VFX.Shockwave(c, color, shape.Outer, 0.5, 0.8)
	VFX.Shake(0.7, 0.2)
end

function Impact.Cone(shape, color: Color3, data)
	local dir = Vector3.new(shape.Direction.X, 0, shape.Direction.Z).Unit
	if data and data.Accent then
		-- Schlagspur in Akzentfarbe (z. B. Gold + Türkis)
		local base = CFrame.lookAt(shape.Origin + Vector3.new(0, 5, 0), shape.Origin + Vector3.new(0, 5, 0) + dir)
		for k = 0, 5 do
			task.delay(k * 0.03, function()
				local arc = VFX.Part({ Material = Enum.Material.Neon, Color = k % 2 == 0 and data.Accent or color, Size = Vector3.new(0.4, 0.4, shape.Range * 0.6), CFrame = base * CFrame.Angles(0, math.rad(-30 + k * 12), 0) * CFrame.new(0, -k * 0.5, -shape.Range * 0.35), Life = 0.5 })
				VFX.Tween(arc, 0.4, { Transparency = 1, Size = Vector3.new(0.05, 0.05, shape.Range) })
			end)
		end
	end
	local base = CFrame.lookAt(shape.Origin + Vector3.new(0, 2.5, 0), shape.Origin + Vector3.new(0, 2.5, 0) + dir)
	local half = math.rad(shape.Angle) / 2
	for i = 0, 8 do
		local a = -half + (half * 2) * (i / 8)
		task.delay(i * 0.02, function()
			local slash = VFX.Part({ Color = color:Lerp(Color3.new(1, 1, 1), 0.3), Size = Vector3.new(0.6, 0.4, shape.Range * 0.9), CFrame = base * CFrame.Angles(0, a, 0) * CFrame.new(0, 0, -shape.Range * 0.45), Life = 0.4 })
			VFX.Tween(slash, 0.3, { Transparency = 1, Size = Vector3.new(0.1, 0.1, shape.Range) })
		end)
	end
	VFX.Burst(shape.Origin + dir * shape.Range * 0.5 + Vector3.new(0, 2, 0), { Color = color, Count = 25, Speed = NumberRange.new(10, 25), Lifetime = 0.6 })
	VFX.Shake(0.6, 0.15)
end

function Impact.Line(kind: string, shape, color: Color3, data)
	local dir = Vector3.new(shape.Direction.X, 0, shape.Direction.Z).Unit
	local fx = data and data.Fx
	local accent = data and data.Accent or Color3.new(1, 1, 1)
	if kind == "Charge" and (fx == "Fire" or fx == "Gold") then
		-- Feuer- bzw. Goldwind-Spur hinter dem Boss
		for i = 0, 12 do
			task.delay(i * 0.045, function()
				local p = shape.Origin + dir * shape.Length * (i / 12)
				if fx == "Fire" then
					VFX.Burst(p + Vector3.new(0, 1.5, 0), { Texture = VFX.Textures.Fire, Color = color, Count = 10, StartSize = 5, Lifetime = 0.9, Speed = NumberRange.new(2, 6), Spread = Vector2.new(50, 50), Acceleration = Vector3.new(0, 8, 0) })
					VFX.Burst(p + Vector3.new(0, 1, 0), { Texture = VFX.Textures.Spark, Color = accent, Count = 8, StartSize = 0.8, Lifetime = 0.8, Speed = NumberRange.new(8, 18) })
					local scorch = VFX.Part({ Material = Enum.Material.Neon, Color = color, Size = Vector3.new(shape.Width * 0.5, 0.15, shape.Length / 12 + 1), CFrame = CFrame.lookAt(p + Vector3.new(0, 0.2, 0), p + dir + Vector3.new(0, 0.2, 0)), Life = 3 })
					task.delay(1.5, function()
						VFX.Tween(scorch, 1.2, { Transparency = 1, Color = Color3.fromRGB(40, 30, 30) })
					end)
				else
					for k = -1, 1, 2 do
						local streak = VFX.Part({ Material = Enum.Material.Neon, Color = k < 0 and color or accent, Size = Vector3.new(0.35, 0.35, 9), CFrame = CFrame.lookAt(p + Vector3.new(0, 3 + k * 1.5, 0) + dir:Cross(Vector3.yAxis) * k * shape.Width * 0.45, p + dir * 10 + Vector3.new(0, 3, 0)), Life = 0.8 })
						VFX.Tween(streak, 0.6, { Transparency = 1, Size = Vector3.new(0.05, 0.05, 16) })
					end
					VFX.Burst(p + Vector3.new(0, 1, 0), { Texture = VFX.Textures.Smoke, Color = Color3.fromRGB(190, 180, 160), Count = 4, StartSize = 4, Lifetime = 0.9, Speed = NumberRange.new(3, 8), Spread = Vector2.new(60, 20), LightEmission = 0 })
				end
			end)
		end
		VFX.Shake(1.2, 0.5)
		return
	end
	if kind == "Projectile" then
		VFX.Projectile(shape.Origin + Vector3.new(0, 4, 0), shape.Origin + dir * shape.Length + Vector3.new(0, 2, 0), color, 2.4, 0.45, function()
			VFX.Burst(shape.Origin + dir * shape.Length, { Color = color, Count = 18, Lifetime = 0.6 })
		end)
	else -- Charge: Staubspur
		for i = 0, 10 do
			task.delay(i * 0.05, function()
				local p = shape.Origin + dir * shape.Length * (i / 10)
				VFX.Burst(p + Vector3.new(0, 1, 0), { Texture = VFX.Textures.Smoke, Color = color, Count = 6, StartSize = 5, Lifetime = 1, Speed = NumberRange.new(3, 8), Spread = Vector2.new(60, 20), LightEmission = 0 })
			end)
		end
		VFX.Shake(1, 0.5)
	end
end

local function beams(data, color: Color3)
	local center = data.Center
	local parts = {}
	for i = 1, data.Beams do
		local b = VFX.Part({ Color = color, Size = Vector3.new(data.Width * 0.6, 3, data.Range), Transparency = 0.15, Life = data.Duration + 0.5 })
		local glow = VFX.Part({ Material = Enum.Material.ForceField, Color = color:Lerp(Color3.new(1, 1, 1), 0.4), Size = Vector3.new(data.Width, 5, data.Range), Transparency = 0.2, Life = data.Duration + 0.5 })
		VFX.Light(b, color, 20, 3)
		parts[i] = { b, glow }
	end
	local orb = VFX.Part({ Shape = Enum.PartType.Ball, Color = color, Size = Vector3.one * 7, CFrame = CFrame.new(center + Vector3.new(0, 3, 0)), Life = data.Duration + 0.5 })
	VFX.Light(orb, color, 40, 4)
	local t0 = os.clock()
	local conn
	conn = RunService.RenderStepped:Connect(function()
		local elapsed = os.clock() - t0
		if elapsed > data.Duration then
			conn:Disconnect()
			for _, pair in ipairs(parts) do
				VFX.Tween(pair[1], 0.3, { Transparency = 1 })
				VFX.Tween(pair[2], 0.3, { Transparency = 1 })
			end
			VFX.Tween(orb, 0.3, { Transparency = 1, Size = Vector3.one * 12 })
			return
		end
		for i, pair in ipairs(parts) do
			local ang = math.rad(data.StartAngle + data.RotSpeed * elapsed + (i - 1) * (360 / data.Beams))
			local dir = Vector3.new(math.cos(ang), 0, math.sin(ang))
			local cf = CFrame.lookAt(center + Vector3.new(0, 2, 0) + dir * data.Range / 2, center + Vector3.new(0, 2, 0) + dir * data.Range)
			local flicker = 1 + math.sin(elapsed * 40 + i) * 0.08
			pair[1].CFrame = cf
			pair[1].Size = Vector3.new(data.Width * 0.6 * flicker, 3, data.Range)
			pair[2].CFrame = cf
		end
	end)
end

-- Atem/Strahl aus Maul bzw. Drachenkopf
local function breath(data, color: Color3)
	local shape = data.Shapes[1]
	local boss: Model? = data.Boss
	local src = boss and data.Source and boss:FindFirstChild(data.Source, true) :: BasePart?
	local dir = Vector3.new(shape.Direction.X, 0, shape.Direction.Z).Unit
	local dur = data.Duration or 2
	local accent = data.Accent or Color3.new(1, 1, 1)
	local dragon = data.Fx == "Dragon"
	local core = VFX.Part({ Shape = Enum.PartType.Cylinder, Material = Enum.Material.Neon, Color = color:Lerp(Color3.new(1, 1, 1), 0.45), Size = Vector3.new(shape.Range, 2.2, 2.2), Life = dur + 0.7 })
	local aura = VFX.Part({ Shape = Enum.PartType.Cylinder, Material = Enum.Material.ForceField, Color = dragon and accent or color, Size = Vector3.new(shape.Range, 6, 6), Transparency = 0.15, Life = dur + 0.7 })
	VFX.Light(core, color, 40, 5)
	local t0 = os.clock()
	local nextPuff = 0
	local conn
	conn = RunService.RenderStepped:Connect(function()
		local el = os.clock() - t0
		local from = (src and src.Parent and src.Position) or (shape.Origin + Vector3.new(0, 8, 0))
		local to = shape.Origin + dir * shape.Range + Vector3.new(0, dragon and 4 or 1.5, 0)
		if el > dur then
			conn:Disconnect()
			VFX.Tween(core, 0.35, { Transparency = 1, Size = Vector3.new(shape.Range, 0.2, 0.2) })
			VFX.Tween(aura, 0.35, { Transparency = 1 })
			return
		end
		local len = (to - from).Magnitude
		local cf = CFrame.lookAt((from + to) / 2, to) * CFrame.Angles(0, math.rad(90), 0)
		local pulse = 1 + math.sin(el * 30) * 0.12
		local width = dragon and 2.4 or (1.6 + el / dur * 2)
		core.CFrame = cf
		core.Size = Vector3.new(len, width * pulse, width * pulse)
		aura.CFrame = cf
		aura.Size = Vector3.new(len, width * 2.6, width * 2.6)
		if el >= nextPuff then
			nextPuff = el + 0.07
			local k = math.random()
			local p = from:Lerp(to, k)
			if dragon then
				VFX.Burst(p, { Color = accent, Count = 4, StartSize = 1.2, Lifetime = 0.9, Speed = NumberRange.new(4, 9), Acceleration = Vector3.new(0, 4, 0) })
				VFX.Burst(to, { Texture = VFX.Textures.Spark, Color = color, Count = 6, StartSize = 1.4, Lifetime = 0.5, Speed = NumberRange.new(10, 24) })
			else
				local spread = math.tan(math.rad(shape.Angle / 2)) * (p - from).Magnitude
				VFX.Burst(p + Vector3.new((math.random() - 0.5) * spread, 0, (math.random() - 0.5) * spread), { Texture = VFX.Textures.Fire, Color = k < 0.5 and accent or color, Count = 6, StartSize = 3 + spread * 0.4, Lifetime = 0.7, Speed = NumberRange.new(4, 10), Spread = Vector2.new(40, 40), Acceleration = Vector3.new(0, 6, 0) })
				VFX.Burst(to, { Texture = VFX.Textures.Smoke, Color = Color3.fromRGB(70, 64, 66), Count = 2, StartSize = 6, Lifetime = 1.4, Speed = NumberRange.new(2, 6), LightEmission = 0, Acceleration = Vector3.new(0, 5, 0) })
			end
		end
	end)
	VFX.Shake(dragon and 1.4 or 1.1, dur)
	VFX.Burst(shape.Origin + dir * shape.Range + Vector3.new(0, 1, 0), { Texture = dragon and VFX.Textures.Sparkle or VFX.Textures.Fire, Color = color, Count = 40, StartSize = 4, Lifetime = 1.2, Speed = NumberRange.new(8, 20) })
end

local function onTelegraph(data)
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local origin = data.Shapes[1] and (data.Shapes[1].Center or data.Shapes[1].Origin)
	if hrp and origin and (hrp.Position - origin).Magnitude > 400 then
		return -- zu weit weg
	end
	local color = data.Color or Color3.new(1, 0.3, 0.3)
	local lead = math.max(0.05, data.ImpactAt - serverNow())
	-- Angriffsname kurz über der Boss-Leiste einblenden
	if bar.Holder and bar.Holder.Visible and data.AttackName then
		local flash = UI.Label({ Text = data.AttackName, Size = UDim2.new(1, 0, 0, 26), Position = UDim2.new(0.5, 0, 1, 6), AnchorPoint = Vector2.new(0.5, 0), Color = color:Lerp(Color3.new(1, 1, 1), 0.3), ZIndex = 15, Parent = bar.Holder, MaxTextSize = 24 })
		task.delay(lead + 0.4, function()
			flash:Destroy()
		end)
	end
	-- Lade-Aura am Boss
	local boss = data.Boss
	if boss and boss.PrimaryPart then
		local pos = boss.PrimaryPart.Position
		VFX.Burst(pos, { Color = color, Count = 30, Speed = NumberRange.new(-14, -8), Spread = Vector2.new(180, 180), Lifetime = lead, StartSize = 1.4, Acceleration = Vector3.zero })
	end
	for _, shape in ipairs(data.Shapes) do
		local delayExtra = shape.Delay or 0
		if data.Kind == "Beams" then
			VFX.Telegraph({ Kind = "Circle", Center = shape.Center, Radius = data.Range }, color, lead)
			-- Strahl-Vorschau: dünne Linien in Startrichtung
			for i = 1, data.Beams do
				local ang = math.rad(data.StartAngle + (i - 1) * (360 / data.Beams))
				local dir = Vector3.new(math.cos(ang), 0, math.sin(ang))
				VFX.Telegraph({ Kind = "Line", Origin = shape.Center, Direction = dir, Length = data.Range, Width = data.Width }, color, lead)
			end
		else
			VFX.Telegraph(shape, color, lead + delayExtra)
		end
		task.delay(lead + delayExtra, function()
			if shape.Kind == "Circle" and data.Kind ~= "Beams" then
				Impact.Circle(data.Kind, shape, color, data)
			elseif shape.Kind == "Ring" then
				Impact.Ring(shape, color, data)
			elseif shape.Kind == "Cone" and data.Kind == "Breath" then
				breath(data, color)
			elseif shape.Kind == "Cone" then
				for h = 1, (data.Hits or 1) do
					task.delay((h - 1) * (data.HitGap or 0.4), function()
						Impact.Cone(shape, color, data)
					end)
				end
			elseif shape.Kind == "Line" then
				Impact.Line(data.Kind, shape, color, data)
			end
		end)
	end
	if data.Kind == "Beams" then
		task.delay(lead, function()
			beams(data, color)
		end)
	end
end

----------------------------------------------------------------------------
-- Cutscenes
----------------------------------------------------------------------------
local function letterbox(on: boolean)
	local overlay = ClientState.OverlayGui("OpenWorldCutscene", 60)
	local top = overlay:FindFirstChild("Top") :: Frame?
	local bottom = overlay:FindFirstChild("Bottom") :: Frame?
	if not top then
		top = UI.New("Frame", { Name = "Top", BackgroundColor3 = Color3.new(0, 0, 0), BorderSizePixel = 0, Size = UDim2.new(1, 0, 0.12, 0), Position = UDim2.fromScale(0, -0.12), Parent = overlay })
		bottom = UI.New("Frame", { Name = "Bottom", BackgroundColor3 = Color3.new(0, 0, 0), BorderSizePixel = 0, Size = UDim2.new(1, 0, 0.12, 0), Position = UDim2.fromScale(0, 1), Parent = overlay })
	end
	UI.Tween(top :: Frame, 0.45, { Position = on and UDim2.fromScale(0, 0) or UDim2.fromScale(0, -0.12) })
	UI.Tween(bottom :: Frame, 0.45, { Position = on and UDim2.fromScale(0, 0.88) or UDim2.fromScale(0, 1) })
	return overlay
end

local function titleCard(overlay: ScreenGui, config, subtitle: string?, color: Color3?)
	local c = color or config.Color
	local card = UI.New("Frame", { BackgroundTransparency = 1, Size = UDim2.new(0.6, 0, 0, 150), Position = UDim2.new(-0.6, 0, 0.62, 0), Parent = overlay })
	local line = UI.New("Frame", { BackgroundColor3 = Color3.new(1, 1, 1), Size = UDim2.new(1, 0, 0, 6), Position = UDim2.fromOffset(0, 104), Parent = card })
	UI.New("UIGradient", { Color = ColorSequence.new(c, c:Lerp(Color3.new(1, 1, 1), 0.6)), Transparency = NumberSequence.new(0, 1), Parent = line })
	local name = UI.Label({ Text = "", Size = UDim2.new(1, 0, 0, 80), Position = UDim2.fromOffset(40, 20), XAlign = Enum.TextXAlignment.Left, Color = c:Lerp(Color3.new(1, 1, 1), 0.2), Parent = card, StrokeThickness = 4, MaxTextSize = 72 })
	UI.New("UIGradient", { Color = ColorSequence.new(Color3.new(1, 1, 1), c), Rotation = 90, Parent = name })
	UI.Label({ Text = subtitle or (config.Epithet .. "  ·  LV " .. config.Level), Size = UDim2.new(1, 0, 0, 30), Position = UDim2.fromOffset(44, 114), XAlign = Enum.TextXAlignment.Left, Color = Color3.fromRGB(235, 235, 245), Parent = card, MaxTextSize = 28 })
	UI.Tween(card, 0.5, { Position = UDim2.new(0, 0, 0.62, 0) }, Enum.EasingStyle.Back)
	task.spawn(function()
		local full = config.Name
		for i = 1, utf8.len(full) or #full do
			local ok, prefix = pcall(function()
				return string.sub(full, 1, utf8.offset(full, i + 1) - 1)
			end)
			name.Text = ok and prefix or full
			task.wait(0.04)
		end
		name.Text = full
	end)
	return card
end

local function withCutscene(duration: number, fn: (camera: Camera, finish: () -> ()) -> ())
	if cutsceneActive then
		return
	end
	cutsceneActive = true
	player:SetAttribute("OW_Kino", true) -- Spiel-HUD während der Boss-Szene ausblenden
	local cam = workspace.CurrentCamera
	local ctl = controls()
	if ctl then
		ctl:Disable()
	end
	local savedType = cam.CameraType
	cam.CameraType = Enum.CameraType.Scriptable
	local finished = false
	local function finish()
		if finished then
			return
		end
		finished = true
		cam.CameraType = savedType == Enum.CameraType.Scriptable and Enum.CameraType.Custom or savedType
		if ctl then
			ctl:Enable()
		end
		letterbox(false)
		cutsceneActive = false
		player:SetAttribute("OW_Kino", false)
	end
	-- Überspringen-Button
	local overlay = letterbox(true)
	local skip = UI.Button({ Text = "Überspringen", Color = Color3.fromRGB(70, 72, 96), Size = UDim2.fromOffset(170, 44), Position = UDim2.new(1, -24, 1, -24), AnchorPoint = Vector2.new(1, 1), ZIndex = 70, Parent = overlay, OnClick = finish })
	task.spawn(fn, cam, finish)
	task.delay(duration, finish)
	task.spawn(function()
		while not finished do
			task.wait(0.1)
		end
		skip:Destroy()
	end)
end

local function tweenCam(cam: Camera, cf: CFrame, time: number, style: Enum.EasingStyle?)
	local t = TweenService:Create(cam, TweenInfo.new(time, style or Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), { CFrame = cf })
	t:Play()
	return t
end

-- Weiche Kamerafahrt über Stützpunkte {t, pos, ziel}; Wackeln nur als kleiner Versatz (keine Bildschirm-Tönung)
local function cameraPath(cam: Camera, keys: { any }, shakeAt: { number }?)
	local t0 = os.clock()
	local total = keys[#keys][1]
	local done = false
	local conn
	conn = RunService.RenderStepped:Connect(function()
		if not cutsceneActive then
			conn:Disconnect()
			done = true
			return
		end
		local t = os.clock() - t0
		if t >= total then
			t = total
		end
		local k = 1
		while k < #keys and keys[k + 1][1] < t do
			k += 1
		end
		local a, b = keys[k], keys[math.min(k + 1, #keys)]
		local u = b[1] > a[1] and math.clamp((t - a[1]) / (b[1] - a[1]), 0, 1) or 1
		u = u * u * (3 - 2 * u)
		local pos = a[2]:Lerp(b[2], u)
		local aim = a[3]:Lerp(b[3], u)
		local cf = CFrame.lookAt(pos, aim)
		if shakeAt and t >= shakeAt[1] and t <= shakeAt[2] then
			local f = 1 - (t - shakeAt[1]) / (shakeAt[2] - shakeAt[1])
			local n = os.clock() * 32
			cf *= CFrame.Angles(math.noise(n, 1) * 0.025 * f, math.noise(2, n) * 0.025 * f, math.noise(n, n) * 0.015 * f)
		end
		cam.CFrame = cf
		if t >= total then
			conn:Disconnect()
			done = true
		end
	end)
	return function()
		return done
	end
end

local function playIntro(data)
	local config = Bosses.ById[data.BossId]
	local boss: Model? = data.Boss
	if not config or not boss or not boss.Parent then
		return
	end
	withCutscene(6.6, function(cam, finish)
		local cf, size = boss:GetBoundingBox()
		local center = cf.Position
		local feet = center - Vector3.new(0, size.Y / 2, 0)
		local look = boss.PrimaryPart and boss.PrimaryPart.CFrame.LookVector or Vector3.new(0, 0, -1)
		look = Vector3.new(look.X, 0, look.Z).Unit
		local dist = math.max(size.X, size.Z, size.Y) * 1.25 + 10
		local head = center + Vector3.new(0, size.Y * 0.3, 0)
		local function around(deg: number, r: number, h: number)
			local d = CFrame.Angles(0, math.rad(deg), 0) * look
			return feet + d * r + Vector3.new(0, h, 0)
		end
		local char = player.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		local back = hrp and (hrp.Position - (center - hrp.Position).Unit * 16 + Vector3.new(0, 8, 0)) or around(0, dist * 2, 12)
		local keys = {
			{ 0.0, around(-55, dist * 2.3, size.Y * 0.35), center }, -- weite Fahrt um die Arena
			{ 1.9, around(-18, dist * 1.35, size.Y * 0.18), center + Vector3.new(0, size.Y * 0.1, 0) },
			{ 2.3, around(-6, dist * 0.78, size.Y * 0.2), head }, -- Nahaufnahme von unten aufs Gesicht
			{ 4.4, around(4, dist * 0.6, size.Y * 0.26), head },
			{ 5.8, back, center }, -- zurück hinter den Spieler
		}
		local isDone = cameraPath(cam, keys, { 2.9, 4.3 })
		-- Boden bricht auf, Staub steigt auf
		for i = 1, 10 do
			local a = i / 10 * math.pi * 2
			local dir = Vector3.new(math.cos(a), 0, math.sin(a))
			local crack = VFX.Part({ Color = config.Color, Material = Enum.Material.Neon, Size = Vector3.new(0.6, 0.2, 0.5), CFrame = CFrame.lookAt(feet + dir * 3 + Vector3.new(0, 0.3, 0), feet + dir * 10 + Vector3.new(0, 0.3, 0)), Life = 6 })
			VFX.Tween(crack, 1.6, { Size = Vector3.new(0.6, 0.2, 22), CFrame = CFrame.lookAt(feet + dir * 14 + Vector3.new(0, 0.3, 0), feet + dir * 30 + Vector3.new(0, 0.3, 0)) })
			task.delay(5, function()
				VFX.Tween(crack, 1, { Transparency = 1 })
			end)
		end
		VFX.Burst(feet + Vector3.new(0, 1, 0), { Texture = VFX.Textures.Smoke, Color = Color3.fromRGB(200, 190, 170), Count = 40, StartSize = 7, Lifetime = 2.4, Speed = NumberRange.new(6, 14), Spread = Vector2.new(90, 10), LightEmission = 0 })
		task.wait(2.9)
		if not cutsceneActive then
			return
		end
		-- Brüllen: Schockwellen, Lichtsäule, Funken (kein farbiger Bildschirm)
		for k = 0, 2 do
			task.delay(k * 0.25, function()
				VFX.Shockwave(feet, config.Color, 30 + k * 18, 0.8, 1)
			end)
		end
		VFX.Pillar(feet + look * -6, config.Color, 70, 10, 1.6)
		VFX.Burst(head, { Color = config.Color, Count = 80, Speed = NumberRange.new(20, 45), StartSize = 2, Lifetime = 1.4 })
		local overlay = ClientState.OverlayGui("OpenWorldCutscene", 60)
		local card = titleCard(overlay, config)
		task.wait(2.6)
		UI.Tween(card, 0.4, { Position = UDim2.new(-0.6, 0, 0.62, 0) })
		task.delay(0.5, function()
			card:Destroy()
		end)
		while cutsceneActive and not isDone() do
			task.wait(0.05)
		end
		finish()
	end)
end

local function playPhase2(data)
	local config = Bosses.ById[data.BossId]
	local boss: Model? = data.Boss
	if not config or not boss or not boss.Parent then
		return
	end
	withCutscene(2.8, function(cam, finish)
		local cf, size = boss:GetBoundingBox()
		local center = cf.Position
		local feet = center - Vector3.new(0, size.Y / 2, 0)
		local start = cam.CFrame
		local dir = (start.Position - center)
		dir = Vector3.new(dir.X, 0, dir.Z).Unit
		tweenCam(cam, CFrame.lookAt(center + dir * (size.Y * 0.9) + Vector3.new(0, size.Y * 0.15, 0), center + Vector3.new(0, size.Y * 0.2, 0)), 0.5, Enum.EasingStyle.Quart)
		VFX.Flash(Color3.fromRGB(255, 90, 70), 1.5, 1.2)
		VFX.Pillar(feet, config.Color, 90, size.X * 0.8, 2.2)
		VFX.Shake(4, 1.6)
		for k = 0, 3 do
			task.delay(0.2 + k * 0.3, function()
				VFX.Shockwave(feet, k % 2 == 0 and config.Color or Color3.fromRGB(255, 80, 60), 40 + k * 15, 0.8, 1.2)
			end)
		end
		-- Wut-Aura dauerhaft am Boss (lokal)
		if boss.PrimaryPart and not boss.PrimaryPart:FindFirstChild("RageAura") then
			local att = Instance.new("Attachment")
			att.Name = "RageAura"
			att.Parent = boss.PrimaryPart
			local pe = Instance.new("ParticleEmitter")
			pe.Texture = VFX.Textures.Fire
			pe.Color = ColorSequence.new(config.Color, Color3.fromRGB(255, 60, 40))
			pe.Size = NumberSequence.new(size.X * 0.25, 0)
			pe.Transparency = NumberSequence.new(0.3, 1)
			pe.Rate = 30
			pe.Lifetime = NumberRange.new(0.8, 1.4)
			pe.Speed = NumberRange.new(6, 12)
			pe.SpreadAngle = Vector2.new(180, 180)
			pe.LightEmission = 0.8
			pe.Parent = att
			local l = Instance.new("PointLight")
			l.Color = Color3.fromRGB(255, 80, 60)
			l.Range = 30
			l.Brightness = 2
			l.Parent = att
		end
		local overlay = ClientState.OverlayGui("OpenWorldCutscene", 60)
		local card = titleCard(overlay, config, "WUTENTBRANNT  ·  PHASE 2", Color3.fromRGB(255, 90, 70))
		task.wait(2.2)
		tweenCam(cam, start, 0.5)
		task.wait(0.5)
		card:Destroy()
		finish()
	end)
end

local function playDefeat(data)
	local config = Bosses.ById[data.BossId]
	local boss: Model? = data.Boss
	if not config or not boss or not boss.Parent then
		return
	end
	withCutscene(6.6, function(cam, finish)
		local cf, size = boss:GetBoundingBox()
		local center = cf.Position
		local h = size.Y
		local r = math.max(size.X, size.Z) * 0.9 + 14
		local look = cf.LookVector
		look = Vector3.new(look.X, 0, look.Z)
		look = look.Magnitude > 0.05 and look.Unit or Vector3.new(0, 0, -1)
		local side = look:Cross(Vector3.yAxis).Unit
		local fuss = center - Vector3.new(0, h / 2, 0)
		-- Kamera: Gesicht in Nahaufnahme (Boss bricht zusammen) -> weiter Bogen -> hoch ueber die Truemmer
		cameraPath(cam, {
			{ 0, center + look * (r * 0.75) + side * 4 + Vector3.new(0, h * 0.28, 0), center + Vector3.new(0, h * 0.3, 0) },
			{ 2.0, center + look * (r * 0.95) - side * 6 + Vector3.new(0, h * 0.1, 0), center + Vector3.new(0, h * 0.05, 0) },
			{ 3.4, center + look * r * 1.1 - side * r * 0.6 + Vector3.new(0, h * 0.35, 0), center },
			{ 6.2, center + look * r * 1.3 + side * r * 0.4 + Vector3.new(0, h * 0.9, 0), fuss + Vector3.new(0, 3, 0) },
		}, { 2.1, 2.9 })
		-- 1) leuchtende Risse ueber den ganzen Koerper (Teile glimmen in Bossfarbe auf)
		local teile = {}
		for _, p in ipairs(boss:GetDescendants()) do
			if p:IsA("BasePart") and p.Transparency < 1 and p.Size.Magnitude > 0.8 then
				table.insert(teile, p)
			end
		end
		local glanz = {}
		for i = 1, math.min(#teile, 26) do
			local p = teile[math.random(1, #teile)]
			local riss = VFX.Part({ Material = Enum.Material.Neon, Color = config.Color:Lerp(Color3.new(1, 1, 1), 0.35), Transparency = 1,
				Size = Vector3.new(0.25, math.min(p.Size.Y, 5) * 0.9, 0.25), CFrame = p.CFrame * CFrame.new(0, 0, -p.Size.Z / 2 - 0.05) * CFrame.Angles(0, 0, math.rad(math.random(-40, 40))), Life = 3.2 })
			task.delay(0.15 + i * 0.04, function()
				if riss.Parent then
					UI.Tween(riss, 0.25, { Transparency = 0.05 })
				end
			end)
			table.insert(glanz, riss)
		end
		local licht = VFX.Part({ Transparency = 1, Size = Vector3.one, CFrame = CFrame.new(center), Life = 6 })
		local pl = Instance.new("PointLight")
		pl.Color = config.Color
		pl.Range = 40
		pl.Brightness = 0
		pl.Parent = licht
		UI.Tween(pl, 1.8, { Brightness = 4 })
		task.wait(0.6)
		VFX.Burst(center, { Color = config.Color, Count = 30, Speed = NumberRange.new(4, 10), StartSize = 1, Lifetime = 1.4 })
		task.wait(1.5)
		if not cutsceneActive then
			return
		end
		-- 2) Zerspringen: Teile fliegen als Truemmer auseinander, Schockwellen am Boden
		for _, p in ipairs(teile) do
			if p.Parent and math.random() < 0.55 then
				local c = Instance.new("Part")
				c.Size = p.Size
				c.CFrame = p.CFrame
				c.Color = p.Color
				c.Material = p.Material
				c.CanCollide = true
				c.CanQuery = false
				c.CanTouch = false
				c.CastShadow = false
				c.Anchored = false
				c.Parent = VFX.Folder()
				local dir = (p.Position - center)
				dir = (dir.Magnitude > 0.1 and dir.Unit or Vector3.yAxis)
				c.AssemblyLinearVelocity = dir * math.random(25, 55) + Vector3.new(0, math.random(25, 50), 0)
				c.AssemblyAngularVelocity = Vector3.new(math.random(-8, 8), math.random(-8, 8), math.random(-8, 8))
				task.delay(2.6 + math.random(), function()
					if c.Parent then
						UI.Tween(c, 0.6, { Transparency = 1 })
						task.delay(0.65, function() c:Destroy() end)
					end
				end)
			end
			p.LocalTransparencyModifier = 1
		end
		for _, g in ipairs(glanz) do
			if g.Parent then g:Destroy() end
		end
		pl.Brightness = 10
		UI.Tween(pl, 1.5, { Brightness = 0 })
		VFX.Burst(center, { Color = config.Color, Count = 140, Speed = NumberRange.new(25, 65), StartSize = 2.2, Lifetime = 1.8 })
		VFX.Burst(center, { Color = UI.Colors.Gold, Count = 80, Speed = NumberRange.new(15, 40), StartSize = 1.2, Lifetime = 2.4 })
		for k = 0, 2 do
			task.delay(k * 0.22, function()
				VFX.Shockwave(fuss + Vector3.new(0, 0.4, 0), k == 1 and UI.Colors.Gold or config.Color, 30 + k * 16, 0.9)
			end)
		end
		VFX.Pillar(fuss, UI.Colors.Gold, 90, 4, 1.6)
		VFX.Shake(2.2, 0.8)
		-- 3) Siegertitel
		task.wait(0.7)
		local overlay = ClientState.OverlayGui("OpenWorldCutscene", 60)
		local card = titleCard(overlay, config, "BESIEGT!", UI.Colors.Gold)
		task.wait(2.6)
		card:Destroy()
		finish()
	end)
end

----------------------------------------------------------------------------
-- Beute-Banner: Sieger-Fenster mit Lichtstrahlen, Konfetti und hochzaehlenden Belohnungen
----------------------------------------------------------------------------
local function rewardBanner(data)
	local config = Bosses.ById[data.BossId]
	task.wait(0.3)
	local t0 = os.clock()
	while cutsceneActive and os.clock() - t0 < 8 do
		task.wait(0.1)
	end
	local gui = ClientState.Gui()
	local farbe = config and config.Color or UI.Colors.Gold
	local root = UI.New("Frame", { Name = "BossSieg", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 38, Parent = gui })
	-- dunkler Schleier dahinter (nur leicht)
	local schleier = UI.New("Frame", { BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 38, Parent = root })
	UI.Tween(schleier, 0.4, { BackgroundTransparency = 0.45 })
	-- drehende Lichtstrahlen hinter dem Fenster
	local strahlen = UI.New("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.45), Size = UDim2.fromOffset(10, 10), ZIndex = 39, Parent = root })
	for i = 1, 8 do
		-- je ein Strahl quer durch die Mitte (dreht um seine Mitte = Fenstermitte)
		local st = UI.New("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(i % 2 == 0 and 50 or 28, 900), Rotation = i * 22.5, BackgroundColor3 = i % 2 == 0 and UI.Colors.Gold or farbe, BorderSizePixel = 0, ZIndex = 39, Parent = strahlen })
		UI.New("UIGradient", { Rotation = 90, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.35, 0.5), NumberSequenceKeypoint.new(0.5, 0.3), NumberSequenceKeypoint.new(0.65, 0.5), NumberSequenceKeypoint.new(1, 1) }), Parent = st })
	end
	local splitter = (data.Splitter or 0) > 0
	local holder, body = UI.Panel({ Size = UDim2.fromOffset(470, splitter and 300 or 254), Position = UDim2.fromScale(0.5, 0.45), Top = Color3.fromRGB(70, 56, 24), Bottom = Color3.fromRGB(26, 20, 12), StrokeColor = UI.Colors.Gold, ZIndex = 40, Parent = root })
	-- Krone oben
	local krone = UI.New("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, -6), Size = UDim2.fromOffset(64, 64), ZIndex = 44, Parent = body })
	UI.GlyphIcon("Rank", UI.Colors.Gold, krone, 44)
	local sieg = UI.Label({ Text = "SIEG!", Size = UDim2.new(1, 0, 0, 50), Position = UDim2.fromOffset(0, 22), Color = Color3.new(1, 1, 1), ZIndex = 41, Parent = body, MaxTextSize = 46, StrokeThickness = 4 })
	UI.New("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(255, 250, 210), UI.Colors.Gold), Parent = sieg })
	UI.Label({ Text = (config and config.Name or "") .. " besiegt", Size = UDim2.new(1, 0, 0, 24), Position = UDim2.fromOffset(0, 72), ZIndex = 41, Parent = body, MaxTextSize = 22, Color = farbe:Lerp(Color3.new(1, 1, 1), 0.25) })
	local rows = {
		{ "Coin", UI.Colors.Coins, data.Coins or 0, "Münzen" },
		{ "Gem", UI.Colors.Gems, data.Gems or 0, "Edelsteine" },
		{ "Star", Color3.fromRGB(140, 220, 255), data.XP or 0, "XP" },
		{ "Rank", Color3.fromRGB(200, 150, 255), data.RankPoints or 0, "Rangpunkte" },
	}
	if splitter then
		table.insert(rows, { "Star", Color3.fromRGB(255, 184, 40), data.Splitter, "Sonnensplitter!" })
	end
	for i, r in ipairs(rows) do
		local col = (i - 1) % 2
		local row = (i - 1) // 2
		local cell = UI.New("Frame", { BackgroundColor3 = Color3.fromRGB(20, 16, 10), BackgroundTransparency = 0.35, Size = UDim2.fromOffset(206, 42), Position = UDim2.fromOffset(20 + col * 224, 106 + row * 50), ZIndex = 41, Parent = body })
		UI.Corner(cell, 12)
		UI.Stroke(cell, 2, r[2], 0.3)
		local ic = UI.New("Frame", { BackgroundTransparency = 1, Size = UDim2.fromOffset(34, 34), Position = UDim2.fromOffset(6, 4), ZIndex = 42, Parent = cell })
		UI.GlyphIcon(r[1], r[2], ic, 42)
		local lbl = UI.Label({ Text = "+0 " .. r[4], Size = UDim2.new(1, -50, 1, 0), Position = UDim2.fromOffset(46, 0), XAlign = Enum.TextXAlignment.Left, ZIndex = 42, Parent = cell, MaxTextSize = 20 })
		cell.Visible = false
		task.delay(0.35 + i * 0.18, function()
			cell.Visible = true
			UI.PopIn(cell, 0.3)
			-- Zahl zaehlt hoch
			local ziel = r[3]
			local a0 = os.clock()
			while cell.Parent and os.clock() - a0 < 0.8 do
				local k = (os.clock() - a0) / 0.8
				k = 1 - (1 - k) ^ 3
				lbl.Text = "+" .. UI.FormatNumber(math.floor(ziel * k + 0.5)) .. " " .. r[4]
				task.wait()
			end
			if cell.Parent then
				lbl.Text = "+" .. UI.FormatNumber(ziel) .. " " .. r[4]
			end
		end)
	end
	UI.Label({ Text = string.format("Dein Schaden: %s (%d %%)", UI.FormatNumber(data.Damage or 0), math.floor((data.Share or 0) * 100 + 0.5)), Size = UDim2.new(1, 0, 0, 22), Position = UDim2.new(0, 0, 1, -30), ZIndex = 41, Parent = body, MaxTextSize = 17, Color = UI.Colors.TextDim })
	UI.PopIn(holder, 0.45)
	-- Konfetti
	local farben = { UI.Colors.Gold, farbe, Color3.fromRGB(255, 255, 255), Color3.fromRGB(120, 220, 255), Color3.fromRGB(255, 120, 180) }
	for _ = 1, 70 do
		local f = UI.New("Frame", { BackgroundColor3 = farben[math.random(1, #farben)], BorderSizePixel = 0, Size = UDim2.fromOffset(math.random(6, 12), math.random(10, 18)), Position = UDim2.new(math.random(), 0, -0.05, 0), Rotation = math.random(0, 360), ZIndex = 45, Parent = root })
		local dauer = 2.2 + math.random() * 1.6
		task.delay(math.random() * 0.8, function()
			if f.Parent then
				UI.Tween(f, dauer, { Position = UDim2.new(f.Position.X.Scale + (math.random() - 0.5) * 0.2, 0, 1.05, 0), Rotation = f.Rotation + math.random(-540, 540) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
			end
		end)
	end
	-- Strahlen drehen
	local alive = true
	task.spawn(function()
		while alive and strahlen.Parent do
			strahlen.Rotation = (strahlen.Rotation + 0.6) % 360
			task.wait()
		end
	end)
	task.delay(6.5, function()
		UI.Tween(schleier, 0.35, { BackgroundTransparency = 1 })
		for _, st in ipairs(strahlen:GetChildren()) do
			if st:IsA("GuiObject") then UI.Tween(st, 0.3, { BackgroundTransparency = 1 }) end
		end
		UI.PopOut(holder, 0.3, function()
			alive = false
			root:Destroy()
		end)
	end)
end

function BossController.Init()
	buildBar()
	Net.Event("BossTelegraph").OnClientEvent:Connect(onTelegraph)
	Net.Event("BossCutscene").OnClientEvent:Connect(function(data)
		if data.Kind == "Intro" then
			playIntro(data)
		elseif data.Kind == "Phase2" then
			playPhase2(data)
		elseif data.Kind == "Defeat" then
			playDefeat(data)
		end
	end)
	Net.Event("BossReward").OnClientEvent:Connect(function(data)
		task.spawn(rewardBanner, data)
	end)
	Net.Event("Knockback").OnClientEvent:Connect(function(data)
		local char = player.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not hrp or typeof(data.Velocity) ~= "Vector3" then
			return
		end
		if data.Pull then
			hrp.AssemblyLinearVelocity = hrp.AssemblyLinearVelocity:Lerp(Vector3.new(data.Velocity.X, hrp.AssemblyLinearVelocity.Y, data.Velocity.Z), 0.6)
		else
			hrp.AssemblyLinearVelocity = data.Velocity
			VFX.Shake(1.5, 0.3)
			VFX.Flash(Color3.fromRGB(255, 120, 120), 0.6, 0.3)
		end
	end)
	task.spawn(function()
		while true do
			pcall(updateBar)
			task.wait(0.2)
		end
	end)
end

return BossController
