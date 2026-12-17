--[[
	QRController.lua – QR-Scanner (Open World)
	Knopf „QR“ rechts am Rand öffnet den Scanner: Sucher in der Bildschirmmitte,
	auf ein QR-Schild zielen und kurz halten -> Scan, Belohnung, Fortschritt.
	Zeigt auch, wie weit der nächste noch nicht gefundene QR-Code entfernt ist.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Net = require(ReplicatedStorage.Shared.Net)
local QR = require(ReplicatedStorage.Shared.Config.QR)

local QRController = {}

local player = Players.LocalPlayer
local ZONE_WELT = 102

local GOLD = Color3.fromRGB(255, 205, 70)
local GREEN = Color3.fromRGB(80, 240, 140)
local CYAN = Color3.fromRGB(110, 225, 255)
local DARK = Color3.fromRGB(20, 14, 34)

local found, total, foundList = 0, 0, {}

local function new(class: string, props: { [string]: any }, parent: Instance?): any
	local o = Instance.new(class)
	for k, v in pairs(props) do
		(o :: any)[k] = v
	end
	if parent then
		o.Parent = parent
	end
	return o
end
local function corner(o: Instance, r: number?)
	new("UICorner", { CornerRadius = UDim.new(0, r or 12) }, o)
end
local function stroke(o: Instance, c: Color3, t: number)
	new("UIStroke", { Color = c, Thickness = t, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, o)
end
local function label(parent: Instance, text: string, size: number, props: { [string]: any }?)
	local l = new("TextLabel", {
		BackgroundTransparency = 1, Font = Enum.Font.FredokaOne, Text = text, TextSize = size,
		TextColor3 = Color3.new(1, 1, 1), TextWrapped = true,
	}, parent)
	new("UIStroke", { Color = DARK, Thickness = 2.5 }, l)
	for k, v in pairs(props or {}) do
		(l :: any)[k] = v
	end
	return l
end
local function tween(o: Instance, t: number, goal: { [string]: any }, style: Enum.EasingStyle?)
	local tw = TweenService:Create(o, TweenInfo.new(t, style or Enum.EasingStyle.Quad, Enum.EasingDirection.Out), goal)
	tw:Play()
	return tw
end
local function fmt(n: number): string
	local s = tostring(math.floor(n))
	local out = s:reverse():gsub("(%d%d%d)", "%1."):reverse()
	if out:sub(1, 1) == "." then
		out = out:sub(2)
	end
	return out
end
local function ping(pitch: number)
	local s = new("Sound", { SoundId = "rbxasset://sounds/electronicpingshort.wav", Volume = 0.6, PlaybackSpeed = pitch }, workspace)
	s:Play()
	task.delay(2, function()
		s:Destroy()
	end)
end

function QRController.Init()
	if not ReplicatedStorage:FindFirstChild("WeltDaten") then
		return
	end
	local gui = new("ScreenGui", { Name = "QRScanner", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 6, ZIndexBehavior = Enum.ZIndexBehavior.Sibling }, player:WaitForChild("PlayerGui"))

	----------------------------------------------------------------- Knopf
	local btn = new("TextButton", {
		Text = "", AutoButtonColor = false, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -16, 0.5, -20),
		Size = UDim2.fromOffset(66, 66), BackgroundColor3 = Color3.new(1, 1, 1), Visible = false,
	}, gui)
	corner(btn, 18)
	new("UIGradient", { Color = ColorSequence.new(Color3.fromRGB(120, 235, 255), Color3.fromRGB(40, 110, 220)), Rotation = 90 }, btn)
	stroke(btn, DARK, 3)
	-- kleines QR-Symbol aus Quadraten
	local icon = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.42), Size = UDim2.fromOffset(34, 34), BackgroundColor3 = Color3.new(1, 1, 1) }, btn)
	corner(icon, 5)
	for _, c in ipairs({ { 0, 0 }, { 1, 0 }, { 0, 1 } }) do
		local f = new("Frame", { AnchorPoint = Vector2.new(c[1], c[2]), Position = UDim2.fromScale(c[1] * 0.92 + 0.04, c[2] * 0.92 + 0.04), Size = UDim2.fromOffset(12, 12), BackgroundColor3 = DARK }, icon)
		new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(6, 6), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0 }, f).BorderSizePixel = 0
		new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(3, 3), BackgroundColor3 = DARK, BorderSizePixel = 0 }, f)
		f.BorderSizePixel = 0
	end
	for _, c in ipairs({ { 0.62, 0.62 }, { 0.8, 0.72 }, { 0.68, 0.84 }, { 0.86, 0.9 } }) do
		new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(c[1], c[2]), Size = UDim2.fromOffset(5, 5), BackgroundColor3 = DARK, BorderSizePixel = 0 }, icon)
	end
	local btnLabel = label(btn, "QR", 13, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -2), Size = UDim2.new(1, 0, 0, 15) })
	local counter = label(btn, "0/0", 13, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 1, 3), Size = UDim2.new(1, 30, 0, 16), TextColor3 = GOLD })
	local _ = btnLabel
	local btnScale = new("UIScale", { Scale = 1 }, btn)
	btn.MouseEnter:Connect(function()
		tween(btnScale, 0.15, { Scale = 1.08 }, Enum.EasingStyle.Back)
	end)
	btn.MouseLeave:Connect(function()
		tween(btnScale, 0.15, { Scale = 1 }, Enum.EasingStyle.Back)
	end)

	----------------------------------------------------------------- Sucher
	local scan = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false }, gui)
	-- dunkler Rand
	for _, r in ipairs({
		{ UDim2.fromScale(0, 0), UDim2.new(1, 0, 0.5, -150) },
		{ UDim2.new(0, 0, 0.5, 150), UDim2.new(1, 0, 0.5, -150) },
		{ UDim2.new(0, 0, 0.5, -150), UDim2.new(0.5, -150, 0, 300) },
		{ UDim2.new(0.5, 150, 0.5, -150), UDim2.new(0.5, -150, 0, 300) },
	}) do
		new("Frame", { Position = r[1], Size = r[2], BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.55, BorderSizePixel = 0 }, scan)
	end
	local box = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(300, 300), BackgroundTransparency = 1, ClipsDescendants = true }, scan)
	local boxScale = new("UIScale", { Scale = 1 }, box)
	local brackets = {}
	for _, c in ipairs({ { 0, 0 }, { 1, 0 }, { 0, 1 }, { 1, 1 } }) do
		local h = new("Frame", { AnchorPoint = Vector2.new(c[1], c[2]), Position = UDim2.fromScale(c[1], c[2]), Size = UDim2.fromOffset(64, 8), BackgroundColor3 = CYAN, BorderSizePixel = 0 }, box)
		local v = new("Frame", { AnchorPoint = Vector2.new(c[1], c[2]), Position = UDim2.fromScale(c[1], c[2]), Size = UDim2.fromOffset(8, 64), BackgroundColor3 = CYAN, BorderSizePixel = 0 }, box)
		corner(h, 4)
		corner(v, 4)
		table.insert(brackets, h)
		table.insert(brackets, v)
	end
	local laser = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.1), Size = UDim2.new(0.86, 0, 0, 4), BackgroundColor3 = Color3.fromRGB(255, 70, 90), BorderSizePixel = 0 }, box)
	new("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0), NumberSequenceKeypoint.new(1, 1) }) }, laser)
	local glow = new("Frame", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 0), Size = UDim2.new(0.86, 0, 0, 40), BackgroundColor3 = Color3.fromRGB(255, 70, 90), BackgroundTransparency = 0.6, BorderSizePixel = 0 }, laser)
	new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new(1, 0.4) }, glow)
	local barBg = new("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.5, 166), Size = UDim2.fromOffset(260, 14), BackgroundColor3 = DARK, BackgroundTransparency = 0.2 }, scan)
	corner(barBg, 7)
	stroke(barBg, Color3.new(1, 1, 1), 2)
	local bar = new("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = GREEN, BorderSizePixel = 0 }, barBg)
	corner(bar, 7)
	local hint = label(scan, "Ziele auf einen QR-Code", 24, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 0.5, -166), Size = UDim2.fromOffset(500, 30) })
	local dist = label(scan, "", 18, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.5, 190), Size = UDim2.fromOffset(500, 24), TextColor3 = GOLD })
	local close = new("TextButton", { Text = "✕", Font = Enum.Font.GothamBlack, TextSize = 26, TextColor3 = Color3.new(1, 1, 1), AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -20, 0, 70), Size = UDim2.fromOffset(52, 52), BackgroundColor3 = Color3.fromRGB(220, 50, 70) }, scan)
	corner(close, 14)
	stroke(close, DARK, 3)

	----------------------------------------------------------------- Ergebnis-Karte
	local function result(ok: boolean, title: string, lines: { string }, color: Color3)
		local card = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(420, 120 + #lines * 30), BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = 20 }, gui)
		corner(card, 22)
		new("UIGradient", { Color = ColorSequence.new(Color3.fromRGB(60, 40, 110), DARK), Rotation = 90 }, card)
		stroke(card, color, 4)
		local sc = new("UIScale", { Scale = 0.3 }, card)
		label(card, title, 34, { Position = UDim2.fromOffset(0, 18), Size = UDim2.new(1, 0, 0, 42), TextColor3 = color, ZIndex = 21 })
		for i, l in ipairs(lines) do
			label(card, l, 22, { Position = UDim2.fromOffset(10, 62 + (i - 1) * 30), Size = UDim2.new(1, -20, 0, 28), ZIndex = 21 })
		end
		if ok then
			local flash = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.25, ZIndex = 19, BorderSizePixel = 0 }, gui)
			tween(flash, 0.5, { BackgroundTransparency = 1 })
			task.delay(0.55, function()
				flash:Destroy()
			end)
			-- Funken
			for i = 1, 18 do
				local a = i / 18 * math.pi * 2
				local s = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(10, 10), Rotation = 45, BackgroundColor3 = i % 2 == 0 and GOLD or color, ZIndex = 22, BorderSizePixel = 0 }, gui)
				tween(s, 0.7, { Position = UDim2.new(0.5, math.cos(a) * 260, 0.5, math.sin(a) * 200), BackgroundTransparency = 1, Rotation = 225 })
				task.delay(0.75, function()
					s:Destroy()
				end)
			end
		end
		tween(sc, 0.4, { Scale = 1 }, Enum.EasingStyle.Back)
		task.delay(ok and 3.2 or 1.6, function()
			tween(sc, 0.25, { Scale = 0.2 })
			tween(card, 0.25, { BackgroundTransparency = 1 })
			task.delay(0.27, function()
				card:Destroy()
			end)
		end)
	end

	----------------------------------------------------------------- Zustand
	local function updateCounter()
		counter.Text = found .. "/" .. total
	end
	local function refresh()
		local ok, f, t, list = pcall(function()
			return Net.Function("QRStatus"):InvokeServer()
		end)
		if ok and type(f) == "number" then
			found, total = f, t or 0
			foundList = type(list) == "table" and list or foundList
			updateCounter()
		end
	end
	task.spawn(refresh)

	local open = false
	local progress, lockedId, busy = 0, nil, false
	local function setOpen(v: boolean)
		open = v
		scan.Visible = v
		progress, lockedId = 0, nil
		bar.Size = UDim2.fromScale(0, 1)
		if v then
			boxScale.Scale = 1.3
			tween(boxScale, 0.3, { Scale = 1 }, Enum.EasingStyle.Back)
			task.spawn(refresh)
		end
	end
	btn.MouseButton1Click:Connect(function()
		setOpen(not open)
	end)
	close.MouseButton1Click:Connect(function()
		setOpen(false)
	end)

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include

	local function nearestUnfound(): number?
		local folder = workspace:FindFirstChild("QRSchatzsuche")
		local char = player.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not folder or not hrp then
			return nil
		end
		local best = nil
		for _, m in ipairs(folder:GetChildren()) do
			local id = m:GetAttribute("QRId")
			if id and not foundList[tostring(id)] and m.PrimaryPart then
				local d = (m.PrimaryPart.Position - hrp.Position).Magnitude
				if not best or d < best then
					best = d
				end
			end
		end
		return best
	end

	local function doScan(id: number)
		busy = true
		local ok, okScan, msg, reward, f, t, bonus = pcall(function()
			return Net.Function("QRScan"):InvokeServer(id)
		end)
		busy = false
		progress, lockedId = 0, nil
		if not ok then
			return
		end
		if type(f) == "number" then
			found, total = f, t or total
			updateCounter()
		end
		if okScan then
			foundList[tostring(id)] = true
			ping(1.2)
			local lines = {
				tostring(msg or ""),
				"+" .. fmt(reward and reward.c or 0) .. " Münzen   +" .. fmt(reward and reward.g or 0) .. " Kristalle",
				found .. " / " .. total .. " QR-Codes gefunden",
			}
			if bonus then
				table.insert(lines, "ALLE GEFUNDEN!  +" .. fmt(bonus.c or 0) .. " Münzen")
				table.insert(lines, "+" .. fmt(bonus.g or 0) .. " Kristalle  +" .. (bonus.s or 0) .. " Sonnensplitter")
			end
			result(true, bonus and "QR-MEISTER!" or "QR-CODE GEFUNDEN!", lines, GREEN)
		else
			if msg == "Diesen QR-Code hast du schon gescannt" then
				foundList[tostring(id)] = true
			end
			ping(0.7)
			result(false, "HMM …", { tostring(msg or "") }, GOLD)
		end
	end

	RunService.RenderStepped:Connect(function(dt)
		local zone = player:GetAttribute("Zone")
		local inWorld = zone == ZONE_WELT and player:GetAttribute("OW_Kino") ~= true
		btn.Visible = inWorld and total > 0
		if not inWorld and open then
			setOpen(false)
		end
		if not open then
			return
		end
		-- Laser fährt auf und ab
		local u = (math.sin(os.clock() * 2.4) + 1) / 2
		laser.Position = UDim2.fromScale(0.5, 0.06 + u * 0.88)

		local d = nearestUnfound()
		dist.Text = d and ("Nächster unentdeckter QR-Code: " .. math.floor(d) .. " Studs") or (total > 0 and found >= total and "Du hast alle QR-Codes gefunden!" or "")

		local folder = workspace:FindFirstChild("QRSchatzsuche")
		local cam = workspace.CurrentCamera
		local targetId, tooFar = nil, false
		if folder and cam then
			params.FilterDescendantsInstances = { folder }
			local vp = cam.ViewportSize
			local ray = cam:ViewportPointToRay(vp.X / 2, vp.Y / 2)
			local hit = workspace:Raycast(ray.Origin, ray.Direction * 200, params)
			local char = player.Character
			local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
			if hit and hrp then
				local m = hit.Instance:FindFirstAncestorWhichIsA("Model")
				local id = m and m:GetAttribute("QRId")
				if id and (hit.Position - hrp.Position).Magnitude <= QR.ScanRange then
					targetId = id
				elseif id then
					tooFar = true
				end
			end
		end
		if busy then
			hint.Text = "Lese Code …"
		elseif targetId then
			if lockedId ~= targetId then
				lockedId = targetId
				progress = 0
			end
			progress = math.min(1, progress + dt / QR.HoldTime)
			hint.Text = "Scanne …  halt still!"
			if progress >= 1 then
				task.spawn(doScan, targetId)
			end
		else
			lockedId = nil
			progress = math.max(0, progress - dt * 2)
			hint.Text = tooFar and "Zu weit weg – geh näher ran!" or "Ziele auf einen QR-Code"
		end
		bar.Size = UDim2.fromScale(progress, 1)
		local col = targetId and CYAN:Lerp(GREEN, progress) or CYAN
		for _, b in ipairs(brackets) do
			b.BackgroundColor3 = col
		end
		boxScale.Scale = targetId and (1 - 0.06 * progress + math.sin(os.clock() * 18) * 0.01 * progress) or 1
	end)
end

return QRController
