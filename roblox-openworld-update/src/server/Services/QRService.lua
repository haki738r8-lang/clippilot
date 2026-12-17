--[[
	QRService.lua – QR-Schatzsuche (nur im RunenRift-Hauptspiel)
	Stellt in jedem Biom ein QR-Schild mit einem echten, scanbaren QR-Code auf
	und prüft Scans serverseitig (Entfernung, schon gefunden, Spam-Schutz).
	Gefundene Codes werden im Profil (PlayerData) gespeichert.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local QR = require(ReplicatedStorage.Shared.Config.QR)
local QRMatrix = require(ReplicatedStorage.Shared.Util.QRMatrix)
local Anchors = require(script.Parent.Parent.Util.Anchors)
local PlayerData = require(script.Parent.PlayerData)

local QRService = {}

local plaques: { [number]: { Position: Vector3, Name: string } } = {}
local total = 0
local lastScan: { [Player]: number } = {}

local function part(props: { [string]: any }, parent: Instance): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = true
	p.CanTouch = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = Enum.Material.SmoothPlastic
	for k, v in pairs(props) do
		(p :: any)[k] = v
	end
	p.Parent = parent
	return p
end

-- Schild: Steinsockel, zwei Pfosten, Tafel mit QR-Code (SurfaceGui, vorne und hinten)
local function buildPlaque(id: number, pos: Vector3, lookAt: Vector3, biomeName: string, parent: Instance)
	local m = Instance.new("Model")
	m.Name = "QRSchild_" .. id
	local flatLook = Vector3.new(lookAt.X, pos.Y, lookAt.Z)
	if (flatLook - pos).Magnitude < 1 then
		flatLook = pos + Vector3.new(0, 0, -1)
	end
	local base = CFrame.lookAt(pos, flatLook)
	-- OpenWorldUpdate: Runen-Schrein statt Holzschild – Stufensockel, Säulen mit Goldkapitell und Runenbändern,
	-- Bogen mit Juwel, goldener Rahmen mit Eckornamenten, schwebender Kristall, Leuchtring am Boden
	local STEIN, STEIN2, GOLD, RUNE = Color3.fromRGB(88, 84, 100), Color3.fromRGB(120, 116, 134), Color3.fromRGB(240, 196, 80), Color3.fromRGB(120, 230, 255)
	local function deko(props)
		props.CanCollide = false
		props.CanQuery = false
		props.CastShadow = false
		return part(props, m)
	end
	part({ Name = "Sockel", Size = Vector3.new(10, 0.8, 5), CFrame = base * CFrame.new(0, 0.4, 0), Color = STEIN, Material = Enum.Material.Slate }, m)
	part({ Name = "Sockel", Size = Vector3.new(8.6, 0.7, 4), CFrame = base * CFrame.new(0, 1.15, 0), Color = STEIN2, Material = Enum.Material.Slate }, m)
	deko({ Name = "Kante", Size = Vector3.new(8.8, 0.14, 4.2), CFrame = base * CFrame.new(0, 1.52, 0), Color = GOLD, Material = Enum.Material.Metal })
	for side = -1, 1, 2 do
		local x = side * 3.6
		part({ Name = "Pfosten", Size = Vector3.new(1.2, 8.4, 1.2), CFrame = base * CFrame.new(x, 5.7, 0), Color = STEIN2, Material = Enum.Material.Slate }, m)
		deko({ Name = "Fuss", Size = Vector3.new(1.7, 0.6, 1.7), CFrame = base * CFrame.new(x, 1.8, 0), Color = STEIN, Material = Enum.Material.Slate })
		deko({ Name = "Kapitell", Size = Vector3.new(1.8, 0.5, 1.8), CFrame = base * CFrame.new(x, 10.0, 0), Color = GOLD, Material = Enum.Material.Metal })
		for k = 0, 2 do
			deko({ Name = "Runenband", Size = Vector3.new(1.3, 0.16, 1.3), CFrame = base * CFrame.new(x, 3.4 + k * 2.2, 0), Color = RUNE, Material = Enum.Material.Neon })
		end
		deko({ Name = "Rune", Size = Vector3.new(0.5, 0.5, 0.1), CFrame = base * CFrame.new(x, 6.6, -0.62) * CFrame.Angles(0, 0, math.rad(45)), Color = RUNE, Material = Enum.Material.Neon })
	end
	-- Bogen oben (Stufen) + Juwel
	part({ Name = "Bogen", Size = Vector3.new(9, 0.8, 1.6), CFrame = base * CFrame.new(0, 10.6, 0), Color = STEIN2, Material = Enum.Material.Slate }, m)
	deko({ Name = "Bogen", Size = Vector3.new(6.4, 0.7, 1.4), CFrame = base * CFrame.new(0, 11.35, 0), Color = STEIN, Material = Enum.Material.Slate })
	deko({ Name = "Bogen", Size = Vector3.new(3.4, 0.6, 1.2), CFrame = base * CFrame.new(0, 12.0, 0), Color = STEIN2, Material = Enum.Material.Slate })
	deko({ Name = "Goldleiste", Size = Vector3.new(9.1, 0.14, 1.7), CFrame = base * CFrame.new(0, 10.24, 0), Color = GOLD, Material = Enum.Material.Metal })
	deko({ Name = "Juwel", Size = Vector3.new(0.9, 0.9, 0.3), CFrame = base * CFrame.new(0, 11.4, -0.75) * CFrame.Angles(0, 0, math.rad(45)), Color = RUNE, Material = Enum.Material.Neon })
	deko({ Name = "Fassung", Size = Vector3.new(1.3, 1.3, 0.2), CFrame = base * CFrame.new(0, 11.4, -0.66) * CFrame.Angles(0, 0, math.rad(45)), Color = GOLD, Material = Enum.Material.Metal })
	local board = part({ Name = "QRTafel", Size = Vector3.new(5.6, 5.6, 0.4), CFrame = base * CFrame.new(0, 5.9, 0), Color = Color3.new(1, 1, 1) }, m)
	board:SetAttribute("QRId", id)
	part({ Name = "Rahmen", Size = Vector3.new(6.4, 6.4, 0.34), CFrame = base * CFrame.new(0, 5.9, 0.06), Color = Color3.fromRGB(34, 28, 46) }, m)
	-- goldener Rahmen + Eckornamente (vorne und hinten)
	for _, z in ipairs({ -0.22, 0.22 }) do
		for _, sy in ipairs({ -1, 1 }) do
			deko({ Name = "Goldrahmen", Size = Vector3.new(6.5, 0.22, 0.12), CFrame = base * CFrame.new(0, 5.9 + sy * 3.12, z), Color = GOLD, Material = Enum.Material.Metal })
			deko({ Name = "Goldrahmen", Size = Vector3.new(0.22, 6.5, 0.12), CFrame = base * CFrame.new(sy * 3.12, 5.9, z), Color = GOLD, Material = Enum.Material.Metal })
			for _, sx in ipairs({ -1, 1 }) do
				deko({ Name = "Ecke", Size = Vector3.new(0.55, 0.55, 0.14), CFrame = base * CFrame.new(sx * 3.12, 5.9 + sy * 3.12, z) * CFrame.Angles(0, 0, math.rad(45)), Color = RUNE, Material = Enum.Material.Neon })
			end
		end
	end
	-- schwebender Kristall ueber dem Bogen (dreht sich clientseitig nicht: einfach schraeg gestellt + Leuchten)
	local kristall = deko({ Name = "Kristall", Size = Vector3.new(0.9, 1.8, 0.9), CFrame = base * CFrame.new(0, 13.8, 0) * CFrame.Angles(0, math.rad(45), 0), Color = RUNE, Material = Enum.Material.Neon })
	kristall.Transparency = 0.15
	deko({ Name = "KristallSpitze", Size = Vector3.new(0.6, 0.6, 0.6), CFrame = base * CFrame.new(0, 14.9, 0) * CFrame.Angles(math.rad(45), 0, math.rad(45)), Color = Color3.new(1, 1, 1), Material = Enum.Material.Neon })
	local kl = Instance.new("PointLight"); kl.Color = RUNE; kl.Range = 16; kl.Brightness = 1.5; kl.Parent = kristall
	local att = Instance.new("Attachment"); att.Parent = kristall
	local pe = Instance.new("ParticleEmitter")
	pe.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	pe.Color = ColorSequence.new(RUNE, GOLD)
	pe.LightEmission = 1
	pe.Rate = 6
	pe.Lifetime = NumberRange.new(1.5, 2.5)
	pe.Speed = NumberRange.new(0.5, 1.5)
	pe.SpreadAngle = Vector2.new(180, 180)
	pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.4), NumberSequenceKeypoint.new(1, 0) })
	pe.Parent = att
	-- Leuchtring am Boden
	local ring = deko({ Name = "Leuchtring", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.1, 13, 13), CFrame = base * CFrame.new(0, 0.06, 0) * CFrame.Angles(0, 0, math.rad(90)), Color = RUNE, Material = Enum.Material.Neon })
	ring.Transparency = 0.7
	deko({ Name = "Leuchtring", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.12, 12, 12), CFrame = base * CFrame.new(0, 0.07, 0) * CFrame.Angles(0, 0, math.rad(90)), Color = STEIN, Material = Enum.Material.Slate })
	local light = Instance.new("PointLight")
	light.Range = 14
	light.Brightness = 1.2
	light.Color = Color3.fromRGB(150, 230, 255)
	light.Parent = board

	local matrix = QRMatrix[((id - 1) % #QRMatrix) + 1]
	local n = #matrix
	for _, face in ipairs({ Enum.NormalId.Front, Enum.NormalId.Back }) do
		local gui = Instance.new("SurfaceGui")
		gui.Face = face
		gui.CanvasSize = Vector2.new(250, 250)
		gui.LightInfluence = 0
		gui.Parent = board
		local bg = Instance.new("Frame")
		bg.Size = UDim2.fromScale(1, 1)
		bg.BackgroundColor3 = Color3.new(1, 1, 1)
		bg.BorderSizePixel = 0
		bg.Parent = gui
		-- Ruhezone 2 Module ringsum
		local cell = 1 / (n + 4)
		for y = 1, n do
			local row = matrix[y]
			local x = 1
			while x <= n do
				if string.sub(row, x, x) == "1" then
					-- zusammenhängende schwarze Module einer Zeile als EIN Rahmen (weniger Instanzen)
					local x2 = x
					while x2 < n and string.sub(row, x2 + 1, x2 + 1) == "1" do
						x2 += 1
					end
					local f = Instance.new("Frame")
					f.BorderSizePixel = 0
					f.BackgroundColor3 = Color3.fromRGB(14, 12, 22)
					f.Position = UDim2.fromScale((x + 1) * cell, (y + 1) * cell)
					f.Size = UDim2.fromScale((x2 - x + 1) * cell + 0.002, cell + 0.002)
					f.Parent = bg
					x = x2 + 1
				else
					x += 1
				end
			end
		end
	end
	-- Schrift über dem Schild
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(240, 52)
	bb.StudsOffset = Vector3.new(0, 10.6, 0)
	bb.MaxDistance = 90
	bb.LightInfluence = 0
	bb.Parent = board
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.Font = Enum.Font.FredokaOne
	t.TextScaled = true
	t.Text = "QR-CODE  #" .. id .. "\n" .. biomeName
	t.TextColor3 = Color3.fromRGB(255, 236, 150)
	t.TextStrokeTransparency = 1
	t.Parent = bb
	local tst = Instance.new("UIStroke"); tst.Color = Color3.fromRGB(40, 24, 60); tst.Thickness = 2.5; tst.Parent = t
	local tg = Instance.new("UIGradient"); tg.Rotation = 90; tg.Color = ColorSequence.new(Color3.fromRGB(255, 250, 220), Color3.fromRGB(255, 200, 80)); tg.Parent = t

	m.PrimaryPart = board
	m.Parent = parent
	CollectionService:AddTag(m, "RunenQR")
	m:SetAttribute("QRId", id)
	return board.Position
end

local function profileList(player: Player): { [string]: boolean }?
	local p = PlayerData.Get(player)
	if not p then
		return nil
	end
	if type(p.QRGefunden) ~= "table" then
		p.QRGefunden = {}
	end
	return p.QRGefunden
end

local function count(t: { [string]: boolean }): number
	local n = 0
	for k, v in pairs(t) do
		if v and plaques[tonumber(k) or 0] then
			n += 1
		end
	end
	return n
end

local function give(player: Player, g)
	local bridge = (_G :: any).OpenWorldWaehrung
	if type(bridge) == "table" and type(bridge.Geben) == "function" then
		pcall(bridge.Geben, player, g, true)
	end
end

function QRService.Build()
	local okW, WD = pcall(function()
		return require(ReplicatedStorage:WaitForChild("WeltDaten", 30))
	end)
	if not okW or type(WD) ~= "table" or type(WD.biome) ~= "table" then
		warn("[QRService] keine WeltDaten – QR-Schatzsuche aus")
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = "QRSchatzsuche"
	folder.Parent = workspace
	local id = 0
	for _, b in ipairs(WD.biome) do
		if typeof(b.stein) == "Vector3" then
			id += 1
			-- an einem Sehenswürdigkeits-Punkt des Bioms (nicht direkt am Teleport-Stein -> man muss suchen)
			local spot = b.stein + Vector3.new(18, 0, 10)
			if type(b.punkte) == "table" and #b.punkte > 0 then
				local pick = b.punkte[((id * 3) % #b.punkte) + 1]
				if typeof(pick) == "Vector3" then
					spot = pick
				end
			end
			local ground = Anchors.GroundAt(spot.X, spot.Z, spot.Y + 120)
			local pos = buildPlaque(id, ground, b.stein, tostring(b.name or ""), folder)
			plaques[id] = { Position = pos, Name = tostring(b.name or "") }
		end
	end
	total = id
	workspace:SetAttribute("QRGesamt", total)
	print("[OpenWorldUpdate] QR-Schatzsuche: " .. total .. " QR-Schilder aufgestellt")
end

function QRService.Init()
	Net.Function("QRStatus").OnServerInvoke = function(player: Player)
		local list = profileList(player)
		local copy = {}
		for k, v in pairs(list or {}) do
			copy[tostring(k)] = v == true
		end
		return list and count(list) or 0, total, copy
	end
	Net.Function("QRScan").OnServerInvoke = function(player: Player, qrId: any)
		local now = os.clock()
		if lastScan[player] and now - lastScan[player] < 0.8 then
			return false, "Langsam!"
		end
		lastScan[player] = now
		qrId = tonumber(qrId)
		local plaque = qrId and plaques[qrId]
		if not plaque then
			return false, "Unbekannter Code"
		end
		local char = player.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not hrp or (hrp.Position - plaque.Position).Magnitude > QR.ScanRange + 15 then
			return false, "Zu weit weg – geh näher ran!"
		end
		local list = profileList(player)
		if not list then
			return false, "Profil lädt noch …"
		end
		local key = tostring(qrId)
		if list[key] then
			return false, "Diesen QR-Code hast du schon gescannt", nil, count(list), total
		end
		local before = count(list)
		list[key] = true
		local reward = QR.Reward(before + 1)
		give(player, reward)
		local found = count(list)
		local complete = found >= total and total > 0
		if complete then
			give(player, QR.CompleteBonus)
		end
		PlayerData.MarkChanged(player)
		return true, plaque.Name, reward, found, total, complete and QR.CompleteBonus or nil
	end
	Players.PlayerRemoving:Connect(function(p)
		lastScan[p] = nil
	end)
end

return QRService
