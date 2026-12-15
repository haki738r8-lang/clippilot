--[[
	RankIcon.lua – 3D-Rang-Embleme in ViewportFrames, aufgebaut aus Einzelteilen.

	Die Rank-Referenzen (Münzen, Edelstein-Plaketten, Flügel-Wappen, Kristallstern)
	sind hier in ihre Einzelteile zerlegt. Jedes Teil liegt in einem Layer-Ordner
	(Base, Rim, Gem, Spikes, Ears, Studs, Wings, Crown, Star, Shards, Filigree),
	damit die Aufstiegs-Animation die Teile nacheinander „zusammensetzen“ kann.
	Vorderseite zeigt nach +Z (Kamera schaut entlang -Z).
]]

local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Ranks = require(script.Parent.Parent.Config.Ranks)

local RankIcon = {}

local LAYER_ORDER = { "Base", "Rim", "Studs", "Gem", "Ears", "Spikes", "Wings", "Crown", "Shards", "Filigree", "Star" }
RankIcon.LayerOrder = LAYER_ORDER

local function lighten(c: Color3, k: number)
	return c:Lerp(Color3.new(1, 1, 1), k)
end
local function darken(c: Color3, k: number)
	return c:Lerp(Color3.new(0, 0, 0), k)
end

local Builder = {}
Builder.__index = Builder

function Builder.new(tier)
	local self = setmetatable({}, Builder)
	self.Tier = tier
	self.Model = Instance.new("Model")
	self.Model.Name = "RankIcon_" .. tier.Id
	self.Layers = {}
	return self
end

function Builder:Layer(name: string): Folder
	local f = self.Layers[name]
	if not f then
		f = Instance.new("Folder")
		f.Name = name
		f.Parent = self.Model
		self.Layers[name] = f
	end
	return f
end

function Builder:Part(layer: string, size: Vector3, cf: CFrame, color: Color3, opts: { [string]: any }?)
	local o = opts or {}
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = o.Material or Enum.Material.SmoothPlastic
	p.Transparency = o.Transparency or 0
	p.Reflectance = o.Reflectance or 0
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if o.Shape then
		p.Shape = o.Shape
	end
	p:SetAttribute("FinalCFrame", cf)
	p:SetAttribute("FinalTransparency", p.Transparency)
	p.Parent = self:Layer(layer)
	return p
end

-- Raute (um 45° gedrehtes Quadrat), facettiert in 3 Tönen
function Builder:Diamond(layer: string, size: number, cf: CFrame, color: Color3, depth: number?)
	local d = depth or 0.6
	self:Part(layer, Vector3.new(size, size, d), cf * CFrame.Angles(0, 0, math.rad(45)), darken(color, 0.15))
	self:Part(layer, Vector3.new(size * 0.72, size * 0.72, d + 0.15), cf * CFrame.Angles(0, 0, math.rad(45)), color)
	self:Part(layer, Vector3.new(size * 0.36, size * 0.36, d + 0.3), cf * CFrame.new(-size * 0.08, size * 0.08, 0) * CFrame.Angles(0, 0, math.rad(45)), lighten(color, 0.45))
	self:Part(layer, Vector3.new(size * 0.12, size * 0.12, d + 0.4), cf * CFrame.new(-size * 0.18, size * 0.2, 0) * CFrame.Angles(0, 0, math.rad(45)), Color3.new(1, 1, 1))
end

-- Sechseck aus drei gedrehten Rechtecken
function Builder:Hex(layer: string, radius: number, cf: CFrame, color: Color3, depth: number)
	for i = 0, 2 do
		self:Part(layer, Vector3.new(radius * 1.732, radius, depth), cf * CFrame.Angles(0, 0, math.rad(i * 60 + 90)), color)
	end
end

-- Kristall-/Metallzacke: Schaft + Rautenspitze (spitz ohne Keil-Geometrie)
function Builder:Spike(layer: string, width: number, length: number, cf: CFrame, color: Color3, depth: number?, opts: { [string]: any }?)
	local d = depth or 0.5
	self:Part(layer, Vector3.new(width, length, d), cf * CFrame.new(0, length / 2, 0), color, opts)
	local tip = width / math.sqrt(2)
	self:Part(layer, Vector3.new(tip, tip, d), cf * CFrame.new(0, length, 0) * CFrame.Angles(0, 0, math.rad(45)), color, opts)
	-- Facettenlicht auf der linken Hälfte
	self:Part(layer, Vector3.new(width * 0.4, length * 0.9, d + 0.08), cf * CFrame.new(-width * 0.22, length * 0.48, 0), lighten(color, 0.35), opts)
end

function RankIcon.BuildModel(tierId: string): Model
	local tier = Ranks.ById[tierId] or Ranks.Tiers[1]
	local L = tier.Layers
	local b = Builder.new(tier)
	local P, S, Acc = tier.Primary, tier.Secondary, tier.Accent
	local O = CFrame.new()

	if L.Base then
		-- Münze: Zylinder mit Rand, eingelassener Fläche und Prägepunkt
		b:Part("Base", Vector3.new(0.9, 7, 7), O * CFrame.Angles(0, math.rad(90), 0), darken(P, 0.2), { Shape = Enum.PartType.Cylinder, Reflectance = 0.05 })
		b:Part("Base", Vector3.new(1, 5.8, 5.8), O * CFrame.Angles(0, math.rad(90), 0), P, { Shape = Enum.PartType.Cylinder, Reflectance = 0.08 })
		b:Part("Base", Vector3.new(1.1, 4.6, 4.6), O * CFrame.new(0, 0, 0.05) * CFrame.Angles(0, math.rad(90), 0), lighten(P, 0.12), { Shape = Enum.PartType.Cylinder })
	end
	if L.Rim == true then
		b:Part("Rim", Vector3.new(0.7, 7.6, 7.6), O * CFrame.new(0, 0, -0.15) * CFrame.Angles(0, math.rad(90), 0), S, { Shape = Enum.PartType.Cylinder })
		for i = 0, 11 do -- Riffelung des Randes
			local a = i / 12 * math.pi * 2
			b:Part("Rim", Vector3.new(0.5, 0.5, 0.9), O * CFrame.new(math.cos(a) * 3.55, math.sin(a) * 3.55, 0), lighten(S, 0.25))
		end
	elseif L.Rim == "Diamond" then
		b:Part("Rim", Vector3.new(6.4, 6.4, 0.6), O * CFrame.new(0, 0, -0.3) * CFrame.Angles(0, 0, math.rad(45)), S)
		b:Part("Rim", Vector3.new(5.6, 5.6, 0.7), O * CFrame.new(0, 0, -0.2) * CFrame.Angles(0, 0, math.rad(45)), lighten(S, 0.25))
		for i = 0, 3 do -- Eckklammern
			local a = i * math.pi / 2
			b:Part("Rim", Vector3.new(1.1, 1.1, 1), O * CFrame.new(math.cos(a) * 4.4, math.sin(a) * 4.4, 0) * CFrame.Angles(0, 0, math.rad(45)), darken(S, 0.15))
		end
	elseif L.Rim == "Hex" then
		b:Hex("Rim", 4.2, O * CFrame.new(0, 0, -0.35), S, 0.6)
		b:Hex("Rim", 3.7, O * CFrame.new(0, 0, -0.25), lighten(S, 0.3), 0.7)
		b:Hex("Rim", 3.3, O * CFrame.new(0, 0, -0.15), darken(S, 0.2), 0.8)
	end
	if L.Studs then
		for i = 0, 3 do
			local a = i * math.pi / 2 + math.pi / 4
			b:Part("Studs", Vector3.new(0.6, 0.9, 0.9), O * CFrame.new(math.cos(a) * 2.6, math.sin(a) * 2.6, 0.55) * CFrame.Angles(0, math.rad(90), 0), lighten(S, 0.4), { Shape = Enum.PartType.Cylinder })
		end
	end
	if L.Gem == "Small" then
		b:Diamond("Gem", 2.6, O * CFrame.new(0, 0, 0.7), lighten(P, 0.25), 0.5)
	elseif L.Gem == "Large" then
		b:Diamond("Gem", 4.4, O * CFrame.new(0, 0, 0.4), P, 0.8)
	elseif L.Gem == "Hex" then
		b:Hex("Gem", 2.7, O * CFrame.new(0, 0, 0.3), darken(P, 0.2), 0.9)
		b:Hex("Gem", 2.1, O * CFrame.new(0, 0, 0.45), P, 1)
		b:Hex("Gem", 1.2, O * CFrame.new(-0.3, 0.3, 0.6), lighten(P, 0.45), 1.1)
		b:Part("Gem", Vector3.new(0.4, 0.4, 1.3), O * CFrame.new(-0.7, 0.8, 0) * CFrame.Angles(0, 0, math.rad(45)), Color3.new(1, 1, 1))
	end
	if L.Ears then
		for side = -1, 1, 2 do
			b:Spike("Ears", 1.4, 2.2, O * CFrame.new(side * 2.4, 2.4, -0.1) * CFrame.Angles(0, 0, -side * math.rad(28)), lighten(P, 0.1), 0.8)
		end
	end
	if L.Spikes and L.Spikes > 0 then
		local n = L.Spikes
		for i = 1, n do
			local spread = n == 1 and 0 or ((i - 1) / (n - 1) - 0.5) * 1.1
			b:Spike("Spikes", 0.9, 2.4 - math.abs(spread) * 0.8, O * CFrame.new(spread * 3.4, 3.4, -0.2) * CFrame.Angles(0, 0, -spread * 0.9), lighten(P, 0.2), 0.5, { Material = Enum.Material.Glass, Transparency = 0.15 })
		end
	end
	if L.Wings then
		local wc = L.Wings == "Gold" and Color3.fromRGB(246, 196, 70) or Color3.fromRGB(226, 230, 245)
		for side = -1, 1, 2 do
			for f = 1, 4 do
				local len = 2 + f * 0.9
				local ang = math.rad(55 + f * 12)
				b:Spike("Wings", 1.1, len, O * CFrame.new(side * (3 + f * 0.25), 0.8 - f * 0.55, -0.3 - f * 0.05) * CFrame.Angles(0, 0, -side * ang), f % 2 == 0 and lighten(wc, 0.25) or wc, 0.6)
			end
			b:Part("Wings", Vector3.new(1.6, 1.6, 0.9), O * CFrame.new(side * 3.4, 0.6, 0) * CFrame.Angles(0, 0, math.rad(45)), Acc)
		end
	end
	if L.Crown then
		local gold = Color3.fromRGB(246, 196, 70)
		b:Part("Crown", Vector3.new(4.6, 0.9, 0.8), O * CFrame.new(0, 4.1, 0), gold)
		for i = -1, 1 do
			b:Spike("Crown", 0.9, i == 0 and 1.8 or 1.2, O * CFrame.new(i * 1.7, 4.4, 0), gold, 0.7)
			b:Part("Crown", Vector3.new(0.6, 0.6, 1), O * CFrame.new(i * 1.7, 4.1, 0.2) * CFrame.Angles(0, 0, math.rad(45)), Acc, { Material = Enum.Material.Neon })
		end
		for side = -1, 1, 2 do -- kleine Flügel an der Krone
			b:Spike("Crown", 0.7, 1.6, O * CFrame.new(side * 2.6, 4, -0.1) * CFrame.Angles(0, 0, -side * math.rad(60)), Color3.fromRGB(236, 238, 250), 0.5)
		end
	end
	if L.Shards then
		-- Kristallflügel hinter dem Stern (lila, durchscheinend)
		for side = -1, 1, 2 do
			for f = 1, 5 do
				local ang = math.rad(35 + f * 16)
				local len = 3 + (f % 3) * 0.9
				b:Spike("Shards", 1.3, len, O * CFrame.new(side * (1.8 + f * 0.25), -0.2 + f * 0.1, -0.8 - f * 0.08) * CFrame.Angles(0, 0, -side * ang),
					f % 2 == 0 and Color3.fromRGB(196, 170, 255) or Color3.fromRGB(150, 120, 240), 0.5, { Material = Enum.Material.Glass, Transparency = 0.25 })
			end
		end
	end
	if L.Filigree then
		-- goldene Schwünge (Kette kleiner Segmente entlang einer Kurve)
		local gold = Color3.fromRGB(236, 200, 120)
		for side = -1, 1, 2 do
			for arc = 1, 2 do
				local r = arc == 1 and 2.6 or 3.6
				local start = arc == 1 and 200 or 230
				for k = 0, 9 do
					local a = math.rad(start + k * 13)
					local x, y = math.cos(a) * r * side * -1, math.sin(a) * r + (arc == 1 and 0.4 or 1.4)
					local nextA = math.rad(start + (k + 1) * 13)
					local nx, ny = math.cos(nextA) * r * side * -1, math.sin(nextA) * r + (arc == 1 and 0.4 or 1.4)
					local rot = math.atan2(ny - y, nx - x)
					local thick = 0.55 - k * 0.03
					b:Part("Filigree", Vector3.new(0.75, thick, 0.6), O * CFrame.new(x, y, 0.3) * CFrame.Angles(0, 0, rot), k % 2 == 0 and gold or lighten(gold, 0.3), { Reflectance = 0.1 })
				end
			end
		end
	end
	if L.Star then
		-- vierzackiger Kristallstern (zwei Hälften pro Zacke = Facetten)
		local light, dark = Color3.fromRGB(176, 150, 255), Color3.fromRGB(110, 70, 230)
		for i = 0, 3 do
			local rot = CFrame.Angles(0, 0, i * math.pi / 2)
			local len = (i % 2 == 0) and 4.6 or 3.4
			b:Part("Star", Vector3.new(0.9, len, 0.9), O * rot * CFrame.new(-0.45, len / 2, 0.6), light, { Material = Enum.Material.Glass, Transparency = 0.05 })
			b:Part("Star", Vector3.new(0.9, len, 0.9), O * rot * CFrame.new(0.45, len / 2, 0.6), dark, { Material = Enum.Material.Glass, Transparency = 0.05 })
			b:Part("Star", Vector3.new(1.27, 1.27, 0.9), O * rot * CFrame.new(0, len, 0.6) * CFrame.Angles(0, 0, math.rad(45)), lighten(light, 0.2), { Material = Enum.Material.Glass })
		end
		b:Part("Star", Vector3.new(2.4, 2.4, 1.2), O * CFrame.new(0, 0, 0.7) * CFrame.Angles(0, 0, math.rad(45)), Color3.fromRGB(150, 110, 255), { Material = Enum.Material.Glass })
		b:Part("Star", Vector3.new(1, 1, 1.4), O * CFrame.new(-0.25, 0.25, 0.7) * CFrame.Angles(0, 0, math.rad(45)), Color3.fromRGB(240, 230, 255), { Material = Enum.Material.Neon })
		-- goldene Fassung unten
		for side = -1, 1, 2 do
			b:Spike("Star", 0.8, 2.8, O * CFrame.new(side * 1.1, -0.6, 0.2) * CFrame.Angles(0, 0, side * math.rad(150)), Color3.fromRGB(236, 200, 120), 0.7)
		end
	end
	return b.Model
end

--[[
	Erstellt ein ViewportFrame mit drehendem 3D-Emblem.
	opts: { Size: UDim2, Position, AnchorPoint, Spin: boolean, ZIndex }
	Rückgabe: viewport, controller { SetTier, Destroy, Model, Assemble }
]]
function RankIcon.Create(parent: Instance, tierId: string, opts: { [string]: any }?)
	local o = opts or {}
	local vp = Instance.new("ViewportFrame")
	vp.Name = "RankIcon"
	vp.BackgroundTransparency = 1
	vp.Size = o.Size or UDim2.fromOffset(64, 64)
	vp.Position = o.Position or UDim2.new()
	vp.AnchorPoint = o.AnchorPoint or Vector2.zero
	vp.ZIndex = o.ZIndex or 3
	vp.Ambient = Color3.fromRGB(170, 170, 185)
	vp.LightColor = Color3.fromRGB(255, 250, 240)
	vp.LightDirection = Vector3.new(-0.6, -0.8, -1)
	vp.Parent = parent
	local cam = Instance.new("Camera")
	cam.FieldOfView = 30
	cam.CFrame = CFrame.lookAt(Vector3.new(0, 0, 26), Vector3.zero)
	cam.Parent = vp
	vp.CurrentCamera = cam

	local controller = { Viewport = vp, Model = nil :: Model?, Angle = 0, Spin = o.Spin ~= false }
	local conn: RBXScriptConnection? = nil

	function controller.SetTier(id: string)
		if controller.Model then
			controller.Model:Destroy()
		end
		local model = RankIcon.BuildModel(id)
		model.Parent = vp
		controller.Model = model
		controller.Tier = id
	end

	function controller.Destroy()
		if conn then
			conn:Disconnect()
		end
		vp:Destroy()
	end

	-- Aufstiegs-Animation: Einzelteile fliegen von außen herein und rasten ein
	function controller.Assemble(totalTime: number?)
		local model = controller.Model
		if not model then
			return
		end
		local time = totalTime or 2.2
		local present = {}
		for _, name in ipairs(LAYER_ORDER) do
			local f = model:FindFirstChild(name)
			if f then
				table.insert(present, f)
			end
		end
		local step = time / math.max(1, #present)
		for index, layer in ipairs(present) do
			for _, part in ipairs(layer:GetChildren()) do
				if part:IsA("BasePart") then
					local final: CFrame = part:GetAttribute("FinalCFrame")
					local dir = final.Position.Magnitude > 0.1 and final.Position.Unit or Vector3.new(0, 0, 1)
					part.CFrame = CFrame.new(final.Position + dir * 9 + Vector3.new(0, 0, 10)) * final.Rotation * CFrame.Angles(math.random() * 3, math.random() * 3, 0)
					part.Transparency = 1
					task.delay((index - 1) * step + math.random() * step * 0.4, function()
						if not part.Parent then
							return
						end
						TweenService:Create(part, TweenInfo.new(step * 1.4, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
							CFrame = final, Transparency = part:GetAttribute("FinalTransparency"),
						}):Play()
					end)
				end
			end
		end
		return time + step
	end

	controller.SetTier(tierId)
	if controller.Spin then
		conn = RunService.RenderStepped:Connect(function(dt)
			if not vp.Parent then
				if conn then
					conn:Disconnect()
				end
				return
			end
			if not vp.Visible then
				return
			end
			controller.Angle += dt * (controller.SpinSpeed or 0.9)
			local model = controller.Model
			if model then
				local swing = math.sin(controller.Angle) * 0.55
				cam.CFrame = CFrame.Angles(0, swing, 0) * CFrame.new(0, 0, 26)
				cam.CFrame = CFrame.lookAt(cam.CFrame.Position, Vector3.zero)
			end
		end)
	end
	return vp, controller
end

return RankIcon
