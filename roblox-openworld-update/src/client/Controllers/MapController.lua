--[[
	MapController.lua – Große Open-World-Karte.

	* Zoom: Mausrad (um den Mauszeiger), Pinch (Touch), Buttons + / −
	* Pan: Ziehen mit Maus oder Finger, Button „Zu mir“
	* Ebenen: Biome (Studs-Stil mit Detailpunkten), Schlucht + Himmelsinseln,
	  Weltbosse (Icon, Name, Level, Status/Respawn), Golems (live), Truhen,
	  Mitspieler, eigener Pfeil
	* Tooltips beim Überfahren/Antippen eines Markers, Legende zum Ein-/Ausblenden
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local UI = require(ReplicatedStorage.Shared.UI.UI)
local World = require(ReplicatedStorage.Shared.Config.World)
local Bosses = require(ReplicatedStorage.Shared.Config.Bosses)
local Golems = require(ReplicatedStorage.Shared.Config.Golems)
local ClientState = require(script.Parent.ClientState)

local MapController = {}

local player = Players.LocalPlayer
local MIN_ZOOM, MAX_ZOOM = 1, 7
local WORLD_MIN = World.MapBounds.Min
local WORLD_SIZE = World.MapBounds.Max - World.MapBounds.Min

local state = {
	Open = false,
	Zoom = 1,
	Pan = Vector2.zero, -- Pixelversatz des Canvas-Mittelpunkts
	Layers = { Bosses = true, Golems = true, Players = true, Chests = true },
}
local ui: { [string]: any } = {}
local conns: { RBXScriptConnection } = {}

local function toUV(x: number, z: number): Vector2
	return Vector2.new((x - WORLD_MIN.X) / WORLD_SIZE.X, (z - WORLD_MIN.Y) / WORLD_SIZE.Y)
end

----------------------------------------------------------------------------
-- Canvas-Geometrie
----------------------------------------------------------------------------
local function baseSize(): Vector2
	local view = ui.View.AbsoluteSize
	-- Karte passt bei Zoom 1 vollständig in die Ansicht (Seitenverhältnis der Welt)
	local aspect = WORLD_SIZE.X / WORLD_SIZE.Y
	local w = math.min(view.X, view.Y * aspect)
	return Vector2.new(w, w / aspect)
end

local function clampPan()
	local view = ui.View.AbsoluteSize
	local size = baseSize() * state.Zoom
	local maxX = math.max(0, (size.X - view.X) / 2 + view.X * 0.25)
	local maxY = math.max(0, (size.Y - view.Y) / 2 + view.Y * 0.25)
	state.Pan = Vector2.new(math.clamp(state.Pan.X, -maxX, maxX), math.clamp(state.Pan.Y, -maxY, maxY))
end

local function applyCanvas(smooth: boolean?)
	clampPan()
	local size = baseSize() * state.Zoom
	local goal = {
		Size = UDim2.fromOffset(size.X, size.Y),
		Position = UDim2.new(0.5, state.Pan.X, 0.5, state.Pan.Y),
	}
	if smooth then
		UI.Tween(ui.Canvas, 0.2, goal)
	else
		ui.Canvas.Size = goal.Size
		ui.Canvas.Position = goal.Position
	end
	ui.ZoomLabel.Text = string.format("%.1fx", state.Zoom)
	-- Detailstufe: Beschriftungen erst ab Zoom einblenden
	for _, lbl in ipairs(ui.DetailLabels) do
		lbl.Visible = state.Zoom >= 1.8
	end
end

-- Zoom um einen Bildschirmpunkt (bleibt unter dem Cursor fixiert)
local function zoomAt(newZoom: number, screenPoint: Vector2?)
	newZoom = math.clamp(newZoom, MIN_ZOOM, MAX_ZOOM)
	local view = ui.View
	local center = view.AbsolutePosition + view.AbsoluteSize / 2
	local p = screenPoint or center
	local rel = p - (center + state.Pan)
	local factor = newZoom / state.Zoom
	state.Pan = state.Pan - rel * (factor - 1)
	state.Zoom = newZoom
	applyCanvas(false)
end

local function centerOn(x: number, z: number)
	local uv = toUV(x, z)
	local size = baseSize() * state.Zoom
	state.Pan = Vector2.new((0.5 - uv.X) * size.X, (0.5 - uv.Y) * size.Y)
	applyCanvas(true)
end

----------------------------------------------------------------------------
-- Tooltip
----------------------------------------------------------------------------
local function showTooltip(lines: { { any } }, anchor: GuiObject)
	local tip = ui.Tooltip :: Frame
	for _, c in ipairs(tip:GetChildren()) do
		if c:IsA("TextLabel") then
			c:Destroy()
		end
	end
	for i, line in ipairs(lines) do
		UI.Label({ Text = line[1], Size = UDim2.new(1, -20, 0, i == 1 and 26 or 20), Position = UDim2.fromOffset(10, i == 1 and 8 or 12 + (i - 1) * 22), XAlign = Enum.TextXAlignment.Left, Color = line[2] or UI.Colors.Text, ZIndex = 61, Parent = tip, MaxTextSize = i == 1 and 22 or 17 })
	end
	tip.Size = UDim2.fromOffset(250, 20 + #lines * 22)
	local a = anchor.AbsolutePosition - ui.Root.AbsolutePosition
	tip.Position = UDim2.fromOffset(a.X + anchor.AbsoluteSize.X + 8, a.Y - 6)
	tip.Visible = true
end

local function hideTooltip()
	ui.Tooltip.Visible = false
end

----------------------------------------------------------------------------
-- Marker
----------------------------------------------------------------------------
local function marker(props: { [string]: any })
	local holder = UI.New("TextButton", {
		Name = props.Name or "Marker", AutoButtonColor = false, Text = "", BackgroundColor3 = props.Bg or Color3.fromRGB(24, 24, 36),
		Size = UDim2.fromOffset(props.Size or 40, props.Size or 40), AnchorPoint = Vector2.new(0.5, 0.5), ZIndex = props.ZIndex or 20, Parent = ui.Canvas,
	})
	UI.Corner(holder, UDim.new(1, 0))
	UI.Stroke(holder, 3, props.Ring or Color3.new(1, 1, 1))
	local ic = UI.New("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(0.72, 0.72), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5), ZIndex = (props.ZIndex or 20) + 1, Parent = holder })
	UI.GlyphIcon(props.Icon, props.IconColor or Color3.new(1, 1, 1), ic, (props.ZIndex or 20) + 1)
	if props.Label then
		local lbl = UI.Label({ Text = props.Label, Size = UDim2.fromOffset(160, 20), Position = UDim2.new(0.5, 0, 1, 4), AnchorPoint = Vector2.new(0.5, 0), ZIndex = (props.ZIndex or 20) + 2, Parent = holder, MaxTextSize = 16, Color = props.LabelColor or UI.Colors.Text })
		if props.DetailLabel then
			table.insert(ui.DetailLabels, lbl)
		end
	end
	local scale = UI.New("UIScale", { Parent = holder })
	holder.MouseEnter:Connect(function()
		UI.Tween(scale, 0.12, { Scale = 1.2 })
		if props.Tooltip then
			showTooltip(props.Tooltip(), holder)
		end
	end)
	holder.MouseLeave:Connect(function()
		UI.Tween(scale, 0.12, { Scale = 1 })
		hideTooltip()
	end)
	holder.Activated:Connect(function()
		if props.Tooltip then
			showTooltip(props.Tooltip(), holder)
		end
		if props.OnClick then
			props.OnClick()
		end
	end)
	return holder
end

local function placeAt(gui: GuiObject, x: number, z: number)
	local uv = toUV(x, z)
	gui.Position = UDim2.fromScale(uv.X, uv.Y)
end

----------------------------------------------------------------------------
-- Aufbau
----------------------------------------------------------------------------
local function drawBiomes()
	for idx, biome in ipairs(World.Biomes) do
		local uv = toUV(biome.Center.X, biome.Center.Y)
		local sz = biome.Size / WORLD_SIZE
		local f = UI.New("Frame", { Name = biome.Id, BackgroundColor3 = Color3.new(1, 1, 1), Size = UDim2.fromScale(sz.X, sz.Y), Position = UDim2.fromScale(uv.X, uv.Y), AnchorPoint = Vector2.new(0.5, 0.5), ZIndex = biome.Id == "Himmelsinseln" and 3 or 2, Parent = ui.Canvas })
		UI.Corner(f, UDim.new(0.08, 0))
		UI.Gradient(f, biome.Color:Lerp(Color3.new(1, 1, 1), 0.12), biome.Color:Lerp(Color3.new(0, 0, 0), 0.18))
		UI.Stroke(f, 2.5, biome.Color:Lerp(Color3.new(0, 0, 0), 0.5), 0.2)
		if biome.Id == "Himmelsinseln" then
			f.BackgroundTransparency = 0.35
		end
		-- Detailpunkte (Studs-Stil): Bäume, Blüten, Steine ...
		local rng = Random.new(idx * 977)
		for _ = 1, 26 do
			local c = biome.Detail[rng:NextInteger(1, #biome.Detail)]
			local s = rng:NextNumber(0.025, 0.06)
			local dot = UI.New("Frame", { BackgroundColor3 = c, BorderSizePixel = 0, Size = UDim2.fromScale(s, s), SizeConstraint = Enum.SizeConstraint.RelativeXX, Position = UDim2.fromScale(rng:NextNumber(0.06, 0.94), rng:NextNumber(0.08, 0.92)), AnchorPoint = Vector2.new(0.5, 0.5), ZIndex = 3, Parent = f })
			UI.Corner(dot, UDim.new(0.3, 0))
		end
		local lbl = UI.Label({ Text = biome.Name, Size = UDim2.new(0.9, 0, 0, 22), Position = UDim2.fromScale(0.5, 0.08), AnchorPoint = Vector2.new(0.5, 0), ZIndex = 4, Parent = f, MaxTextSize = 20, Color = Color3.fromRGB(255, 255, 245) })
		lbl.Visible = true
	end
	-- Schlucht durch das Südgebirge
	local status = ReplicatedStorage:FindFirstChild("WorldStatus")
	local canyon = World.Canyon
	local cx = status and status:GetAttribute("CanyonX") or canyon.Entrance.Position.X
	local cz = status and status:GetAttribute("CanyonZ") or canyon.Entrance.Position.Z
	local look = canyon.Entrance.LookVector
	local mid = Vector3.new(cx, 0, cz) + look * canyon.Length / 2
	local uv = toUV(mid.X, mid.Z)
	local path = UI.New("Frame", { Name = "Canyon", BackgroundColor3 = Color3.fromRGB(176, 140, 96), Size = UDim2.fromScale(canyon.Width / WORLD_SIZE.X * 1.4, canyon.Length / WORLD_SIZE.Y), Position = UDim2.fromScale(uv.X, uv.Y), AnchorPoint = Vector2.new(0.5, 0.5), Rotation = math.deg(math.atan2(look.X, look.Z)) * -1, ZIndex = 4, Parent = ui.Canvas })
	UI.Corner(path, UDim.new(0.4, 0))
	UI.Stroke(path, 2, Color3.fromRGB(90, 70, 50))
	local dashes = UI.New("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(0.2, 1), Position = UDim2.fromScale(0.5, 0), AnchorPoint = Vector2.new(0.5, 0), ZIndex = 5, Parent = path })
	UI.New("UIListLayout", { Padding = UDim.new(0.06, 0), HorizontalAlignment = Enum.HorizontalAlignment.Center, Parent = dashes })
	for _ = 1, 7 do
		local d = UI.New("Frame", { BackgroundColor3 = Color3.fromRGB(255, 240, 200), BorderSizePixel = 0, Size = UDim2.fromScale(1, 0.08), ZIndex = 5, Parent = dashes })
		UI.Corner(d, UDim.new(1, 0))
	end
	local m = marker({ Name = "CanyonMarker", Icon = "Map", Ring = Color3.fromRGB(230, 200, 150), Bg = Color3.fromRGB(120, 90, 60), Size = 34, Label = "Schlucht", DetailLabel = true, Tooltip = function()
		return { { "Schlucht ins Tal", Color3.fromRGB(255, 220, 160) }, { "Weg durch das Südgebirge" }, { "Am Ende: Klippe mit Blick auf die Himmelsinseln", UI.Colors.TextDim } }
	end })
	placeAt(m, cx, cz)
	local sx = status and status:GetAttribute("SkyX") or World.BiomeById.Himmelsinseln.Center.X
	local sz = status and status:GetAttribute("SkyZ") or World.BiomeById.Himmelsinseln.Center.Y
	local sky = marker({ Name = "SkyMarker", Icon = "Chest", Ring = Color3.fromRGB(200, 236, 255), Bg = Color3.fromRGB(70, 130, 200), Size = 40, Label = "Himmelsinseln", Tooltip = function()
		return { { "Himmelsinseln", Color3.fromRGB(170, 220, 255) }, { "Fünf schwebende Inseln mit Brücken" }, { "Belohnungstruhen (alle " .. World.SkyIslands.ChestCooldownHours .. " Std.)", UI.Colors.Gold }, { "Boss-Arena vorbereitet", UI.Colors.TextDim } }
	end })
	placeAt(sky, sx, sz)
end

local bossMarkers = {}
local function drawBosses()
	if ReplicatedStorage:FindFirstChild("WeltDaten") then
		return -- im Hauptspiel: alte Update-Bosse/Golems entfernt
	end
	local statusFolder = ReplicatedStorage:FindFirstChild("BossStatus")
	for _, config in ipairs(Bosses.List) do
		local function status()
			return statusFolder and statusFolder:FindFirstChild(config.Id)
		end
		local function tooltip()
			local s = status()
			local lines = { { config.Name, config.Color:Lerp(Color3.new(1, 1, 1), 0.2) }, { config.Epithet, UI.Colors.TextDim }, { "Level " .. config.Level } }
			if s and s:GetAttribute("Alive") then
				local hp, max = s:GetAttribute("Health") or 0, s:GetAttribute("MaxHealth") or 1
				table.insert(lines, { string.format("Lebt · %d %% LP%s", math.floor(hp / max * 100 + 0.5), s:GetAttribute("Phase") == 2 and " · Phase 2" or ""), UI.Colors.Green })
			elseif s then
				local wait = math.max(0, (s:GetAttribute("RespawnAt") or 0) - workspace:GetServerTimeNow())
				table.insert(lines, { "Besiegt · Rückkehr in " .. UI.FormatTime(wait), UI.Colors.Red })
			end
			local attackNames = {}
			for _, a in ipairs(config.Attacks) do
				table.insert(attackNames, a.Name)
			end
			table.insert(lines, { "Angriffe: " .. table.concat(attackNames, ", "), UI.Colors.TextDim })
			return lines
		end
		local m = marker({ Name = "Boss_" .. config.Id, Icon = "Skull", IconColor = config.AccentColor or Color3.new(1, 1, 1), Ring = config.Color, Bg = config.Color:Lerp(Color3.new(0, 0, 0), 0.55), Size = 46, ZIndex = 30, Label = config.Name .. "  Lv " .. config.Level, LabelColor = config.Color:Lerp(Color3.new(1, 1, 1), 0.3), Tooltip = tooltip })
		-- pulsierender Ring
		local pulse = UI.New("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5), ZIndex = 29, Parent = m })
		UI.Corner(pulse, UDim.new(1, 0))
		local pStroke = UI.Stroke(pulse, 3, config.Color)
		bossMarkers[config.Id] = { Marker = m, Pulse = pulse, Stroke = pStroke, Status = status, Config = config, Tooltip = tooltip }
		local biome = World.BiomeById[config.Biome]
		placeAt(m, biome and biome.Center.X or 0, biome and biome.Center.Y or 0)
	end
end

local golemMarkers = {}
local function drawGolems()
	if ReplicatedStorage:FindFirstChild("WeltDaten") then
		return -- im Hauptspiel: alte Update-Bosse/Golems entfernt
	end
	for _, config in ipairs(Golems.List) do
		local m = marker({ Name = "Golem_" .. config.Id, Icon = "Golem", IconColor = Color3.fromRGB(200, 255, 170), Ring = config.Color, Bg = Color3.fromRGB(50, 90, 50), Size = 30, ZIndex = 25, Label = config.Name, DetailLabel = true, Tooltip = function()
			local claims = ClientState.Profile and ClientState.Profile.GolemClaims or {}
			local claimed = claims[config.Id] == Golems.DayKey()
			local lines = { { config.Name, config.Color }, { config.Title, UI.Colors.TextDim } }
			table.insert(lines, claimed and { "Tagesbeute: abgeholt (Reset in " .. UI.FormatTime(Golems.SecondsUntilReset()) .. ")", UI.Colors.TextDim } or { "Tagesbeute verfügbar!", UI.Colors.Gold })
			if config.Rideable then
				table.insert(lines, { "Reitbar [R]", UI.Colors.Green })
			end
			return lines
		end })
		m.Visible = false
		golemMarkers[config.Id] = m
	end
end

local chestMarkers = {}
local function drawChests()
	for _, chest in ipairs(workspace:GetDescendants()) do
		if chest:IsA("Model") and chest:GetAttribute("ChestId") then
			local id = chest:GetAttribute("ChestId")
			local m = marker({ Name = "Chest_" .. id, Icon = "Chest", IconColor = UI.Colors.Gold, Ring = UI.Colors.Gold, Bg = Color3.fromRGB(90, 66, 30), Size = 24, ZIndex = 22, Tooltip = function()
				local claims = ClientState.Profile and ClientState.Profile.ChestClaims or {}
				local last = claims[id] or 0
				local ready = World.SkyIslands.ChestCooldownHours * 3600 - (ClientState.ServerNow() - last)
				return { { "Himmelstruhe", UI.Colors.Gold }, ready > 0 and { "Wieder bereit in " .. UI.FormatTime(ready), UI.Colors.TextDim } or { "Bereit zum Öffnen!", UI.Colors.Green } }
			end })
			local pivot = chest:GetPivot().Position
			placeAt(m, pivot.X, pivot.Z)
			table.insert(chestMarkers, m)
		end
	end
end

local playerDots: { [Player]: Frame } = {}
local function updateDynamic()
	-- Bosse: Status + Heimposition
	local t = os.clock()
	for _, bm in pairs(bossMarkers) do
		local s = bm.Status()
		bm.Marker.Visible = state.Layers.Bosses
		if s then
			placeAt(bm.Marker, s:GetAttribute("HomeX") or 0, s:GetAttribute("HomeZ") or 0)
			local alive = s:GetAttribute("Alive")
			bm.Marker.BackgroundTransparency = alive and 0 or 0.5
			local k = (t * 1.2) % 1
			bm.Pulse.Size = UDim2.fromScale(1 + k * (alive and 0.9 or 0), 1 + k * (alive and 0.9 or 0))
			bm.Stroke.Transparency = alive and k or 1
		end
	end
	-- Golems live
	local folder = workspace:FindFirstChild("SpawnGolems")
	for id, m in pairs(golemMarkers) do
		local model = folder and folder:FindFirstChild(id)
		if model and model:IsA("Model") and state.Layers.Golems then
			local p = model:GetPivot().Position
			placeAt(m, p.X, p.Z)
			m.Visible = true
		else
			m.Visible = false
		end
	end
	for _, m in ipairs(chestMarkers) do
		m.Visible = state.Layers.Chests
	end
	-- Spieler
	for _, other in ipairs(Players:GetPlayers()) do
		local char = other.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		local dot = playerDots[other]
		if hrp then
			if not dot then
				if other == player then
					dot = UI.New("Frame", { BackgroundTransparency = 1, Size = UDim2.fromOffset(34, 34), AnchorPoint = Vector2.new(0.5, 0.5), ZIndex = 40, Parent = ui.Canvas })
					local arrow = UI.New("Frame", { BackgroundColor3 = Color3.fromRGB(255, 255, 255), Size = UDim2.fromScale(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.55), AnchorPoint = Vector2.new(0.5, 0.5), Rotation = 45, ZIndex = 41, Parent = dot })
					UI.Stroke(arrow, 3, UI.Colors.Stroke)
					local tip = UI.New("Frame", { BackgroundColor3 = UI.Colors.Blue, Size = UDim2.fromScale(0.5, 0.5), Position = UDim2.fromScale(0, 0), ZIndex = 42, Parent = arrow })
					UI.Corner(tip, 2)
					UI.Label({ Text = "DU", Size = UDim2.fromOffset(40, 16), Position = UDim2.new(0.5, 0, 1, 2), AnchorPoint = Vector2.new(0.5, 0), ZIndex = 42, Parent = dot, MaxTextSize = 14, Color = UI.Colors.Blue })
				else
					dot = UI.New("Frame", { BackgroundColor3 = UI.Colors.Gold, Size = UDim2.fromOffset(12, 12), AnchorPoint = Vector2.new(0.5, 0.5), ZIndex = 35, Parent = ui.Canvas })
					UI.Corner(dot, UDim.new(1, 0))
					UI.Stroke(dot, 2, UI.Colors.Stroke)
				end
				playerDots[other] = dot
			end
			placeAt(dot, hrp.Position.X, hrp.Position.Z)
			if other == player then
				local look = hrp.CFrame.LookVector
				dot.Rotation = math.deg(math.atan2(look.X, -look.Z))
				dot.Visible = true
			else
				dot.Visible = state.Layers.Players
			end
		elseif dot then
			dot.Visible = false
		end
	end
	for p, dot in pairs(playerDots) do
		if not p.Parent then
			dot:Destroy()
			playerDots[p] = nil
		end
	end
	-- Koordinaten
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if hrp then
		local here = "Wildnis"
		for _, b in ipairs(World.Biomes) do
			local d = Vector2.new(hrp.Position.X, hrp.Position.Z) - b.Center
			if math.abs(d.X) <= b.Size.X / 2 and math.abs(d.Y) <= b.Size.Y / 2 then
				here = b.Name
				break
			end
		end
		ui.Location.Text = string.format("%s  ·  X %d  Z %d", here, hrp.Position.X, hrp.Position.Z)
	end
end

local function build()
	local gui = ClientState.Gui()
	local holder, body = UI.Panel({ Name = "WorldMap", Size = UDim2.fromScale(0.9, 0.88), Position = UDim2.fromScale(0.5, 0.52), ZIndex = 40, Parent = gui })
	UI.New("UISizeConstraint", { MinSize = Vector2.new(480, 360), Parent = holder })
	ui.Root = holder
	ui.DetailLabels = {}
	UI.Label({ Text = "WELTKARTE", Size = UDim2.new(0, 220, 0, 44), Position = UDim2.fromOffset(22, 12), XAlign = Enum.TextXAlignment.Left, ZIndex = 42, Parent = body, Color = UI.Colors.Blue, MaxTextSize = 40, StrokeThickness = 3 })
	ui.Location = UI.Label({ Text = "", Size = UDim2.new(0.5, 0, 0, 24), Position = UDim2.new(0.5, 0, 0, 22), AnchorPoint = Vector2.new(0.5, 0), ZIndex = 42, Parent = body, MaxTextSize = 20, Color = UI.Colors.TextDim })
	UI.Button({ Text = "X", Size = UDim2.fromOffset(48, 48), Position = UDim2.new(1, -14, 0, 12), AnchorPoint = Vector2.new(1, 0), ZIndex = 42, Parent = body, Color = UI.Colors.Red, OnClick = function()
		MapController.Close()
	end })

	local view = UI.New("Frame", { Name = "View", BackgroundColor3 = Color3.fromRGB(70, 140, 200), ClipsDescendants = true, Size = UDim2.new(1, -230, 1, -84), Position = UDim2.fromOffset(16, 70), ZIndex = 41, Parent = body })
	UI.Corner(view, 14)
	UI.Stroke(view, 3, UI.Colors.Stroke)
	UI.Gradient(view, Color3.fromRGB(90, 170, 230), Color3.fromRGB(40, 100, 170))
	ui.View = view
	local canvas = UI.New("Frame", { Name = "Canvas", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), ZIndex = 1, Parent = view })
	ui.Canvas = canvas
	-- Steuerung rechts unten im Kartenbereich
	local ctl = UI.New("Frame", { BackgroundTransparency = 1, Size = UDim2.fromOffset(56, 200), Position = UDim2.new(1, -12, 1, -12), AnchorPoint = Vector2.new(1, 1), ZIndex = 50, Parent = view })
	UI.Button({ Text = "+", Size = UDim2.fromOffset(52, 48), ZIndex = 50, Parent = ctl, Color = UI.Colors.Blue, OnClick = function()
		zoomAt(state.Zoom * 1.4)
	end })
	ui.ZoomLabel = UI.Label({ Text = "1.0x", Size = UDim2.fromOffset(56, 22), Position = UDim2.fromOffset(0, 58), ZIndex = 50, Parent = ctl, MaxTextSize = 18 })
	UI.Button({ Text = "–", Size = UDim2.fromOffset(52, 48), Position = UDim2.fromOffset(0, 86), ZIndex = 50, Parent = ctl, Color = UI.Colors.Blue, OnClick = function()
		zoomAt(state.Zoom / 1.4)
	end })
	UI.Button({ Text = "Ich", MaxTextSize = 18, Size = UDim2.fromOffset(52, 48), Position = UDim2.fromOffset(0, 146), ZIndex = 50, Parent = ctl, Color = UI.Colors.Green, OnClick = function()
		local char = player.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if hrp then
			if state.Zoom < 2.5 then
				state.Zoom = 2.5
			end
			centerOn(hrp.Position.X, hrp.Position.Z)
		end
	end })

	-- Legende / Ebenen
	local side = UI.New("Frame", { BackgroundColor3 = UI.Colors.PanelDark, BackgroundTransparency = 0.2, Size = UDim2.new(0, 196, 1, -84), Position = UDim2.new(1, -16, 0, 70), AnchorPoint = Vector2.new(1, 0), ZIndex = 41, Parent = body })
	UI.Corner(side, 14)
	UI.Label({ Text = "Ebenen", Size = UDim2.new(1, -20, 0, 28), Position = UDim2.fromOffset(10, 8), XAlign = Enum.TextXAlignment.Left, ZIndex = 42, Parent = side, MaxTextSize = 22 })
	local layers = { { "Bosses", "Weltbosse", "Skull", UI.Colors.Red }, { "Golems", "Golems", "Golem", UI.Colors.Green }, { "Chests", "Truhen", "Chest", UI.Colors.Gold }, { "Players", "Spieler", "Star", UI.Colors.Blue } }
	for i, l in ipairs(layers) do
		local row = UI.New("TextButton", { AutoButtonColor = false, Text = "", BackgroundColor3 = Color3.fromRGB(40, 42, 64), Size = UDim2.new(1, -20, 0, 40), Position = UDim2.fromOffset(10, 42 + (i - 1) * 46), ZIndex = 42, Parent = side })
		UI.Corner(row, 10)
		local stroke = UI.Stroke(row, 2, l[4])
		local ic = UI.New("Frame", { BackgroundTransparency = 1, Size = UDim2.fromOffset(28, 28), Position = UDim2.fromOffset(6, 6), ZIndex = 43, Parent = row })
		UI.GlyphIcon(l[3], l[4], ic, 43)
		local lbl = UI.Label({ Text = l[2], Size = UDim2.new(1, -46, 0.6, 0), Position = UDim2.new(0, 40, 0.2, 0), XAlign = Enum.TextXAlignment.Left, ZIndex = 43, Parent = row, MaxTextSize = 18 })
		row.Activated:Connect(function()
			state.Layers[l[1]] = not state.Layers[l[1]]
			stroke.Transparency = state.Layers[l[1]] and 0 or 0.8
			lbl.TextTransparency = state.Layers[l[1]] and 0 or 0.5
		end)
	end
	-- Boss-Liste (Klick = Karte dorthin)
	UI.Label({ Text = "Weltbosse", Size = UDim2.new(1, -20, 0, 26), Position = UDim2.fromOffset(10, 236), XAlign = Enum.TextXAlignment.Left, ZIndex = 42, Parent = side, MaxTextSize = 20 })
	local list = UI.New("ScrollingFrame", { BackgroundTransparency = 1, BorderSizePixel = 0, Size = UDim2.new(1, -12, 1, -276), Position = UDim2.fromOffset(6, 266), ScrollBarThickness = 4, AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(), ZIndex = 42, Parent = side })
	UI.New("UIListLayout", { Padding = UDim.new(0, 6), Parent = list })
	for _, config in ipairs(Bosses.List) do
		local row = UI.New("TextButton", { AutoButtonColor = false, Text = "", BackgroundColor3 = config.Color:Lerp(Color3.fromRGB(30, 30, 46), 0.7), Size = UDim2.new(1, -6, 0, 40), ZIndex = 43, Parent = list })
		UI.Corner(row, 10)
		UI.Stroke(row, 2, config.Color)
		UI.Label({ Text = config.Name, Size = UDim2.new(1, -54, 0.55, 0), Position = UDim2.new(0, 8, 0.06, 0), XAlign = Enum.TextXAlignment.Left, ZIndex = 44, Parent = row, MaxTextSize = 16 })
		UI.Label({ Text = "Lv " .. config.Level, Size = UDim2.new(0, 44, 0.5, 0), Position = UDim2.new(1, -50, 0.25, 0), ZIndex = 44, Parent = row, MaxTextSize = 15, Color = UI.Colors.Gold })
		local biome = World.BiomeById[config.Biome]
		UI.Label({ Text = biome and biome.Name or "", Size = UDim2.new(1, -54, 0.35, 0), Position = UDim2.new(0, 8, 0.6, 0), XAlign = Enum.TextXAlignment.Left, ZIndex = 44, Parent = row, MaxTextSize = 12, Color = UI.Colors.TextDim, Stroke = false })
		row.Activated:Connect(function()
			local bm = bossMarkers[config.Id]
			local s = bm and bm.Status()
			local x = s and s:GetAttribute("HomeX") or (biome and biome.Center.X or 0)
			local z = s and s:GetAttribute("HomeZ") or (biome and biome.Center.Y or 0)
			state.Zoom = math.max(state.Zoom, 3)
			centerOn(x, z)
			if bm then
				task.delay(0.25, function()
					if bm.Marker.Parent then
						showTooltip(bm.Tooltip(), bm.Marker)
					end
				end)
			end
		end)
	end

	-- Tooltip
	local tip = UI.New("Frame", { Name = "Tooltip", BackgroundColor3 = Color3.fromRGB(16, 16, 26), BackgroundTransparency = 0.05, Size = UDim2.fromOffset(250, 80), Visible = false, ZIndex = 60, Parent = holder })
	UI.Corner(tip, 10)
	UI.Stroke(tip, 2.5, Color3.fromRGB(200, 200, 230))
	ui.Tooltip = tip

	drawBiomes()
	drawBosses()
	drawGolems()
	drawChests()
	ui.Holder = holder

	-- Eingaben: Rad-Zoom, Ziehen, Pinch
	local dragging: InputObject? = nil
	local lastPos = Vector2.zero
	table.insert(conns, view.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			if not dragging then
				dragging = input
				lastPos = Vector2.new(input.Position.X, input.Position.Y)
				hideTooltip()
			end
		end
	end))
	table.insert(conns, UserInputService.InputChanged:Connect(function(input)
		if not state.Open then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseWheel then
			local m = UserInputService:GetMouseLocation()
			local inset = game:GetService("GuiService"):GetGuiInset()
			local p = Vector2.new(m.X, m.Y) - inset
			local vp, vs = view.AbsolutePosition, view.AbsoluteSize
			if p.X >= vp.X and p.Y >= vp.Y and p.X <= vp.X + vs.X and p.Y <= vp.Y + vs.Y then
				zoomAt(state.Zoom * (input.Position.Z > 0 and 1.18 or 1 / 1.18), p)
			end
		elseif dragging and (input == dragging or (dragging.UserInputType == Enum.UserInputType.MouseButton1 and input.UserInputType == Enum.UserInputType.MouseMovement)) then
			local pos = Vector2.new(input.Position.X, input.Position.Y)
			state.Pan += pos - lastPos
			lastPos = pos
			applyCanvas(false)
		end
	end))
	table.insert(conns, UserInputService.InputEnded:Connect(function(input)
		if dragging and (input == dragging or input.UserInputType == Enum.UserInputType.MouseButton1) then
			dragging = nil
		end
	end))
	local pinchStart = 1
	table.insert(conns, UserInputService.TouchPinch:Connect(function(positions, scale, _, inputState)
		if not state.Open then
			return
		end
		if inputState == Enum.UserInputState.Begin then
			pinchStart = state.Zoom
			dragging = nil
		end
		local mid = #positions >= 2 and (positions[1] + positions[2]) / 2 or nil
		zoomAt(pinchStart * scale, mid)
	end))
	table.insert(conns, view:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		applyCanvas(false)
	end))
	table.insert(conns, RunService.Heartbeat:Connect(function()
		if state.Open then
			updateDynamic()
		end
	end))
end

function MapController.Open()
	if state.Open then
		return
	end
	state.Open = true
	player:SetAttribute("OW_Kino", true) -- Spiel-HUD ausblenden, solange die Karte offen ist
	build()
	applyCanvas(false)
	updateDynamic()
	-- beim Öffnen auf den Spieler zentrieren (leicht gezoomt)
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if hrp then
		state.Zoom = 1.6
		centerOn(hrp.Position.X, hrp.Position.Z)
	end
	UI.PopIn(ui.Holder, 0.3)
end

function MapController.Close()
	if not state.Open then
		return
	end
	state.Open = false
	player:SetAttribute("OW_Kino", false)
	for _, c in ipairs(conns) do
		c:Disconnect()
	end
	table.clear(conns)
	table.clear(bossMarkers)
	table.clear(golemMarkers)
	table.clear(chestMarkers)
	table.clear(playerDots)
	local h = ui.Holder
	ui = {}
	if h then
		UI.PopOut(h, 0.2, function()
			h:Destroy()
		end)
	end
end

function MapController.Init()
	ClientState.Bus.OpenMap.Event:Connect(function()
		if state.Open then
			MapController.Close()
		else
			MapController.Open()
		end
	end)
	ClientState.Bus.CloseAll.Event:Connect(MapController.Close)
end

return MapController
