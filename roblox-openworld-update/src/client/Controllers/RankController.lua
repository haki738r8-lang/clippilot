--[[
	RankController.lua – Rang-Panel, Rangliste (Server / Global) und Rang-Aufstieg.

	* Ränge sind 3D-Embleme aus Einzelteilen (RankIcon) – beim Aufstieg setzen sich
	  Basis, Rand, Edelstein, Flügel, Krone, Splitter ... Stück für Stück zusammen.
	* Neuer Rang „Special“ (lila-goldener Stern) erscheint überall: Panel, Leiter,
	  Rangliste, Aufstiegs-Animation (mit eigener Gold-/Lila-Sequenz).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")

local Net = require(ReplicatedStorage.Shared.Net)
local UI = require(ReplicatedStorage.Shared.UI.UI)
local RankIcon = require(ReplicatedStorage.Shared.UI.RankIcon)
local Ranks = require(ReplicatedStorage.Shared.Config.Ranks)
local ClientState = require(script.Parent.ClientState)

local RankController = {}

local panel: Frame? = nil
local content: Frame? = nil
local tab = "Rang"
local scope = "Server"
local icons: { any } = {}
local animating = false

local function clearIcons()
	for _, c in ipairs(icons) do
		c.Destroy()
	end
	table.clear(icons)
end

local function currentPoints(): (number, any)
	local p = ClientState.Profile
	local points = p and p.RankPoints or 0
	local tier = p and p.RankTier and Ranks.ById[p.RankTier] or Ranks.GetTierForPoints(points)
	return points, tier
end

----------------------------------------------------------------------------
-- Tab „Mein Rang“
----------------------------------------------------------------------------
local function renderRank()
	local root = content :: Frame
	local points, tier = currentPoints()
	local progress, _, nextTier = Ranks.GetProgress(points)
	if tier.IsSpecial then
		progress, nextTier = 1, nil
	end

	local left = UI.New("Frame", { BackgroundColor3 = UI.Colors.PanelDark, BackgroundTransparency = 0.2, Size = UDim2.new(0.42, -8, 1, -120), ZIndex = 5, Parent = root })
	UI.Corner(left, 16)
	UI.Stroke(left, 3, tier.Glow, 0.2)
	local _, ctl = RankIcon.Create(left, tier.Id, { Size = UDim2.fromScale(0.78, 0.62), Position = UDim2.fromScale(0.5, 0.04), AnchorPoint = Vector2.new(0.5, 0), ZIndex = 6, Spin = true })
	table.insert(icons, ctl)
	local name = UI.Label({ Text = tier.Name, Size = UDim2.new(0.9, 0, 0.12, 0), Position = UDim2.fromScale(0.5, 0.68), AnchorPoint = Vector2.new(0.5, 0), Color = tier.Glow, ZIndex = 6, Parent = left, StrokeThickness = 3, MaxTextSize = 40 })
	if tier.IsSpecial then
		UI.New("UIGradient", { Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(190, 120, 255)), ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 220, 120)), ColorSequenceKeypoint.new(1, Color3.fromRGB(190, 120, 255)) }), Parent = name })
	end
	UI.Label({ Text = UI.FormatNumber(points) .. " Rangpunkte", Size = UDim2.new(0.9, 0, 0.07, 0), Position = UDim2.fromScale(0.5, 0.81), AnchorPoint = Vector2.new(0.5, 0), ZIndex = 6, Parent = left, MaxTextSize = 22, Color = UI.Colors.TextDim })
	-- Fortschritt
	local barBack = UI.New("Frame", { BackgroundColor3 = Color3.fromRGB(14, 14, 22), Size = UDim2.new(0.86, 0, 0, 22), Position = UDim2.fromScale(0.5, 0.91), AnchorPoint = Vector2.new(0.5, 0), ZIndex = 6, Parent = left })
	UI.Corner(barBack, UDim.new(1, 0))
	UI.Stroke(barBack, 2.5, UI.Colors.Stroke)
	local fill = UI.New("Frame", { BackgroundColor3 = Color3.new(1, 1, 1), Size = UDim2.fromScale(0, 1), ZIndex = 7, Parent = barBack })
	UI.Corner(fill, UDim.new(1, 0))
	UI.Gradient(fill, tier.Glow, tier.Primary, 0)
	UI.Tween(fill, 0.8, { Size = UDim2.fromScale(math.max(0.02, progress), 1) })
	UI.Label({ Text = nextTier and string.format("%s / %s  »  %s", UI.FormatNumber(points), UI.FormatNumber(nextTier.MinPoints), nextTier.Name) or "Höchster Rang erreicht", Size = UDim2.new(1, -10, 1, -4), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5), ZIndex = 8, Parent = barBack, MaxTextSize = 15 })

	-- Rechte Seite: Punktequellen
	local right = UI.New("Frame", { BackgroundColor3 = UI.Colors.PanelDark, BackgroundTransparency = 0.2, Size = UDim2.new(0.58, -8, 1, -120), Position = UDim2.new(0.42, 8, 0, 0), ZIndex = 5, Parent = root })
	UI.Corner(right, 16)
	UI.Label({ Text = "So verdienst du Rangpunkte", Size = UDim2.new(1, -30, 0, 34), Position = UDim2.fromOffset(15, 12), XAlign = Enum.TextXAlignment.Left, ZIndex = 6, Parent = right, MaxTextSize = 26 })
	local sources = {
		{ "Sword", "PvP-Sieg", "+" .. Ranks.PointSources.PvPWin },
		{ "Sword", "PvP-Niederlage", tostring(Ranks.PointSources.PvPLoss) },
		{ "Skull", "Open-World-PvP-Kill", "+" .. Ranks.PointSources.OpenWorldPvPKill },
		{ "Skull", "Weltboss besiegt", "+" .. Ranks.PointSources.BossKill .. " (× Boss-Bonus)" },
		{ "Cards", "Karten (Seltene Drops)", "variabel" },
	}
	for i, s in ipairs(sources) do
		local row = UI.New("Frame", { BackgroundColor3 = Color3.fromRGB(36, 38, 60), Size = UDim2.new(1, -30, 0, 48), Position = UDim2.fromOffset(15, 54 + (i - 1) * 56), ZIndex = 6, Parent = right })
		UI.Corner(row, 12)
		local ic = UI.New("Frame", { BackgroundTransparency = 1, Size = UDim2.fromOffset(36, 36), Position = UDim2.fromOffset(8, 6), ZIndex = 7, Parent = row })
		UI.GlyphIcon(s[1], tier.Glow, ic, 7)
		UI.Label({ Text = s[2], Size = UDim2.new(0.6, -50, 0.6, 0), Position = UDim2.new(0, 52, 0.2, 0), XAlign = Enum.TextXAlignment.Left, ZIndex = 7, Parent = row, MaxTextSize = 20 })
		UI.Label({ Text = s[3], Size = UDim2.new(0.4, -12, 0.6, 0), Position = UDim2.new(0.6, 0, 0.2, 0), XAlign = Enum.TextXAlignment.Right, ZIndex = 7, Parent = row, MaxTextSize = 20, Color = s[3]:sub(1, 1) == "-" and UI.Colors.Red or UI.Colors.Green })
	end

	-- Leiter aller Ränge unten (inkl. Special)
	local ladder = UI.New("ScrollingFrame", { BackgroundTransparency = 1, BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, 108), Position = UDim2.new(0, 0, 1, -108), ScrollingDirection = Enum.ScrollingDirection.X, ScrollBarThickness = 4, AutomaticCanvasSize = Enum.AutomaticSize.X, CanvasSize = UDim2.new(), ZIndex = 5, Parent = root })
	UI.New("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder, Parent = ladder })
	for i, t in ipairs(Ranks.Tiers) do
		local reached = t.Index <= tier.Index
		local cell = UI.New("Frame", { BackgroundColor3 = t.Id == tier.Id and Color3.fromRGB(60, 64, 98) or Color3.fromRGB(30, 32, 50), Size = UDim2.fromOffset(84, 100), LayoutOrder = i, ZIndex = 6, Parent = ladder })
		UI.Corner(cell, 12)
		UI.Stroke(cell, t.Id == tier.Id and 3 or 2, t.Id == tier.Id and t.Glow or UI.Colors.Stroke)
		local _, c = RankIcon.Create(cell, t.Id, { Size = UDim2.fromOffset(64, 64), Position = UDim2.new(0.5, 0, 0, 4), AnchorPoint = Vector2.new(0.5, 0), ZIndex = 7, Spin = t.Id == tier.Id })
		table.insert(icons, c)
		if not reached then
			c.Viewport.ImageTransparency = 0.55
			c.Viewport.ImageColor3 = Color3.fromRGB(120, 120, 140)
		end
		UI.Label({ Text = t.Name, Size = UDim2.new(1, -6, 0, 16), Position = UDim2.new(0.5, 0, 0, 68), AnchorPoint = Vector2.new(0.5, 0), ZIndex = 7, Parent = cell, MaxTextSize = 14, Color = reached and t.Glow or UI.Colors.TextDim })
		UI.Label({ Text = UI.FormatNumber(t.MinPoints), Size = UDim2.new(1, -6, 0, 12), Position = UDim2.new(0.5, 0, 0, 84), AnchorPoint = Vector2.new(0.5, 0), ZIndex = 7, Parent = cell, MaxTextSize = 12, Color = UI.Colors.TextDim, Stroke = false })
	end
end

----------------------------------------------------------------------------
-- Tab „Rangliste“
----------------------------------------------------------------------------
local leaderboardCache: { [string]: any }? = nil
local leaderboardAt = 0

local function renderLeaderboard()
	local root = content :: Frame
	local scopes = UI.New("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 40), ZIndex = 5, Parent = root })
	UI.New("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8), Parent = scopes })
	for _, s in ipairs({ { "Server", "Dieser Server" }, { "Global", "Global (Top 50)" } }) do
		local active = scope == s[1]
		local chip = UI.New("TextButton", { AutoButtonColor = false, Text = s[2], Font = UI.Font, TextScaled = true, TextColor3 = UI.Colors.Text, BackgroundColor3 = active and Color3.fromRGB(90, 96, 140) or Color3.fromRGB(40, 42, 64), Size = UDim2.new(0, 170, 1, 0), ZIndex = 6, Parent = scopes })
		UI.Corner(chip, UDim.new(1, 0))
		UI.Stroke(chip, 2, active and Color3.new(1, 1, 1) or UI.Colors.Stroke)
		UI.Padding(chip, 7)
		chip.Activated:Connect(function()
			scope = s[1]
			RankController.Render()
		end)
	end
	local list = UI.New("ScrollingFrame", { BackgroundTransparency = 1, BorderSizePixel = 0, Size = UDim2.new(1, 0, 1, -52), Position = UDim2.fromOffset(0, 52), ScrollBarThickness = 6, AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(), ZIndex = 5, Parent = root })
	UI.New("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder, Parent = list })
	local loading = UI.Label({ Text = "Lade Rangliste ...", Size = UDim2.new(1, 0, 0, 30), ZIndex = 6, Parent = list, Color = UI.Colors.TextDim })

	task.spawn(function()
		if not leaderboardCache or os.clock() - leaderboardAt > 20 then
			local ok, data = pcall(function()
				return Net.Function("GetLeaderboard"):InvokeServer()
			end)
			if ok and data then
				leaderboardCache, leaderboardAt = data, os.clock()
			end
		end
		if not list.Parent then
			return
		end
		loading:Destroy()
		local entries = leaderboardCache and leaderboardCache[scope] or {}
		if #entries == 0 then
			UI.Label({ Text = "Noch keine Einträge.", Size = UDim2.new(1, 0, 0, 30), ZIndex = 6, Parent = list, Color = UI.Colors.TextDim })
			return
		end
		local me = Players.LocalPlayer.UserId
		for i, e in ipairs(entries) do
			local t = Ranks.ById[e.Tier] or Ranks.GetTierForPoints(e.Points or 0)
			local podium = ({ UI.Colors.Gold, Color3.fromRGB(210, 220, 235), Color3.fromRGB(220, 140, 80) })[i]
			local row = UI.New("Frame", { BackgroundColor3 = e.UserId == me and Color3.fromRGB(58, 62, 100) or Color3.fromRGB(34, 36, 56), Size = UDim2.new(1, -10, 0, 56), LayoutOrder = i, ZIndex = 6, Parent = list })
			UI.Corner(row, 12)
			UI.Stroke(row, 2.5, podium or (t.IsSpecial and t.Glow) or UI.Colors.Stroke)
			UI.Label({ Text = "#" .. i, Size = UDim2.new(0, 56, 0.6, 0), Position = UDim2.new(0, 8, 0.2, 0), ZIndex = 7, Parent = row, Color = podium or UI.Colors.TextDim, MaxTextSize = 24 })
			if i <= 15 then
				local _, c = RankIcon.Create(row, t.Id, { Size = UDim2.fromOffset(50, 50), Position = UDim2.new(0, 66, 0.5, 0), AnchorPoint = Vector2.new(0, 0.5), ZIndex = 7, Spin = false })
				table.insert(icons, c)
			else
				local ic = UI.New("Frame", { BackgroundTransparency = 1, Size = UDim2.fromOffset(36, 36), Position = UDim2.new(0, 72, 0.5, 0), AnchorPoint = Vector2.new(0, 0.5), ZIndex = 7, Parent = row })
				UI.GlyphIcon("Rank", t.Glow, ic, 7)
			end
			UI.Label({ Text = e.Name or ("Spieler " .. tostring(e.UserId)), Size = UDim2.new(0.5, -130, 0.6, 0), Position = UDim2.new(0, 126, 0.2, 0), XAlign = Enum.TextXAlignment.Left, ZIndex = 7, Parent = row, MaxTextSize = 22 })
			UI.Label({ Text = t.Name, Size = UDim2.new(0.25, 0, 0.6, 0), Position = UDim2.new(0.5, 0, 0.2, 0), ZIndex = 7, Parent = row, Color = t.Glow, MaxTextSize = 20 })
			UI.Label({ Text = UI.FormatNumber(e.Points or 0), Size = UDim2.new(0.25, -16, 0.6, 0), Position = UDim2.new(0.75, 0, 0.2, 0), XAlign = Enum.TextXAlignment.Right, ZIndex = 7, Parent = row, MaxTextSize = 22 })
		end
	end)
end

----------------------------------------------------------------------------
-- Panel
----------------------------------------------------------------------------
local tabButtons = {}
function RankController.Render()
	if not content then
		return
	end
	clearIcons()
	for _, c in ipairs((content :: Frame):GetChildren()) do
		c:Destroy()
	end
	for id, api in pairs(tabButtons) do
		api.SetColor(id == tab and UI.Colors.Purple or Color3.fromRGB(70, 72, 96))
	end
	if tab == "Rang" then
		renderRank()
	else
		renderLeaderboard()
	end
end

function RankController.Open()
	if panel then
		return
	end
	local gui = ClientState.Gui()
	local holder, body = UI.Panel({ Name = "Rank", Size = UDim2.fromScale(0.66, 0.76), Position = UDim2.fromScale(0.5, 0.52), ZIndex = 30, Parent = gui })
	UI.New("UISizeConstraint", { MinSize = Vector2.new(540, 420), MaxSize = Vector2.new(1040, 720), Parent = holder })
	panel = holder
	UI.Label({ Text = "RANG", Size = UDim2.new(0, 160, 0, 44), Position = UDim2.fromOffset(22, 14), XAlign = Enum.TextXAlignment.Left, ZIndex = 32, Parent = body, Color = UI.Colors.Purple, MaxTextSize = 40, StrokeThickness = 3 })
	table.clear(tabButtons)
	for i, t in ipairs({ { "Rang", "Mein Rang" }, { "Liste", "Rangliste" } }) do
		local _, api = UI.Button({ Text = t[2], Size = UDim2.fromOffset(170, 46), Position = UDim2.new(0.5, (i - 1.5) * 184, 0, 14), AnchorPoint = Vector2.new(0.5, 0), ZIndex = 32, Parent = body, MaxTextSize = 22, Color = Color3.fromRGB(70, 72, 96), OnClick = function()
			tab = t[1]
			RankController.Render()
		end })
		tabButtons[t[1]] = api
	end
	UI.Button({ Text = "X", Size = UDim2.fromOffset(48, 48), Position = UDim2.new(1, -14, 0, 14), AnchorPoint = Vector2.new(1, 0), ZIndex = 32, Parent = body, Color = UI.Colors.Red, OnClick = function()
		RankController.Close()
	end })
	content = UI.New("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, -40, 1, -94), Position = UDim2.fromOffset(20, 78), ZIndex = 31, Parent = body })
	RankController.Render()
	UI.PopIn(holder, 0.3)
end

function RankController.Close()
	clearIcons()
	if panel then
		local p = panel
		panel, content = nil, nil
		UI.PopOut(p, 0.2, function()
			p:Destroy()
		end)
	end
end

----------------------------------------------------------------------------
-- Rang-Aufstieg (Vollbild)
----------------------------------------------------------------------------
function RankController.PlayRankUp(oldId: string, newId: string)
	if animating then
		return
	end
	animating = true
	local newTier = Ranks.ById[newId]
	local oldTier = Ranks.ById[oldId] or Ranks.Tiers[1]
	if not newTier then
		animating = false
		return
	end
	local special = newTier.IsSpecial
	local overlay = ClientState.OverlayGui("OpenWorldRankUp", 70)
	local root = UI.New("Frame", { BackgroundColor3 = Color3.fromRGB(6, 6, 12), BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = overlay })
	UI.Tween(root, 0.35, { BackgroundTransparency = 0.25 })
	local center = UDim2.fromScale(0.5, 0.44)

	-- rotierende Strahlen
	local rayHolder = UI.New("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1.6, 1.6), SizeConstraint = Enum.SizeConstraint.RelativeYY, Position = center, AnchorPoint = Vector2.new(0.5, 0.5), Parent = root })
	for i = 1, 16 do
		-- GUI-Rotation dreht um die Elementmitte -> pro Strahl ein voller Halter, der Balken reicht von der Mitte nach oben
		local arm = UI.New("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5), Rotation = i * (360 / 16), Parent = rayHolder })
		local ray = UI.New("Frame", { BackgroundColor3 = (special and i % 2 == 0) and Color3.fromRGB(255, 214, 110) or newTier.Glow, BackgroundTransparency = 1, BorderSizePixel = 0, Size = UDim2.new(i % 2 == 0 and 0.05 or 0.03, 0, 0.5, 0), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 1), Parent = arm })
		UI.New("UIGradient", { Transparency = NumberSequence.new(1, 0.25), Rotation = 90, Parent = ray })
		task.delay(0.4, function()
			UI.Tween(ray, 0.6, { BackgroundTransparency = 0 })
		end)
	end
	local spinConn = RunService.RenderStepped:Connect(function(dt)
		rayHolder.Rotation += dt * (special and 24 or 14)
	end)

	-- altes Emblem zerbricht
	local _, oldCtl = RankIcon.Create(root, oldTier.Id, { Size = UDim2.fromScale(0.36, 0.36), Position = center, AnchorPoint = Vector2.new(0.5, 0.5), ZIndex = 3, Spin = false })
	oldCtl.Viewport.SizeConstraint = Enum.SizeConstraint.RelativeYY
	oldCtl.Viewport.Visible = true
	task.wait(0.7)
	for _, d in ipairs(oldCtl.Model:GetDescendants()) do
		if d:IsA("BasePart") then
			local dir = (d.Position.Magnitude > 0.1 and d.Position.Unit or Vector3.new(0, 1, 0))
			UI.Tween(d, 0.5, { CFrame = d.CFrame + dir * 12 + Vector3.new(0, 0, 4), Transparency = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		end
	end
	-- Blitz
	local flash = UI.New("Frame", { BackgroundColor3 = special and Color3.fromRGB(255, 236, 180) or Color3.new(1, 1, 1), BackgroundTransparency = 0.1, Size = UDim2.fromScale(1, 1), ZIndex = 10, Parent = root })
	UI.Tween(flash, 0.7, { BackgroundTransparency = 1 })
	task.wait(0.4)
	oldCtl.Destroy()

	-- neues Emblem setzt sich zusammen
	local _, newCtl = RankIcon.Create(root, newTier.Id, { Size = UDim2.fromScale(0.46, 0.46), Position = center, AnchorPoint = Vector2.new(0.5, 0.5), ZIndex = 4, Spin = true })
	newCtl.Viewport.SizeConstraint = Enum.SizeConstraint.RelativeYY
	newCtl.SpinSpeed = 1.2
	local assembleTime = newCtl.Assemble(special and 3 or 2.2) or 2.4

	-- 2D-Funken
	local sparkConn
	local sparkUntil = os.clock() + assembleTime + 1.5
	sparkConn = RunService.Heartbeat:Connect(function()
		if os.clock() > sparkUntil then
			sparkConn:Disconnect()
			return
		end
		if math.random() < 0.5 then
			local a = math.random() * math.pi * 2
			local s = math.random(6, 14)
			local spark = UI.New("Frame", { BackgroundColor3 = (special and math.random() < 0.5) and Color3.fromRGB(255, 214, 110) or newTier.Glow, BorderSizePixel = 0, Size = UDim2.fromOffset(s, s), Rotation = 45, Position = center, AnchorPoint = Vector2.new(0.5, 0.5), ZIndex = 5, Parent = root })
			UI.Tween(spark, 1.1, { Position = UDim2.new(0.5, math.cos(a) * math.random(180, 420), 0.44, math.sin(a) * math.random(160, 360)), BackgroundTransparency = 1, Rotation = 225, Size = UDim2.fromOffset(2, 2) })
			task.delay(1.15, function()
				spark:Destroy()
			end)
		end
	end)

	task.wait(assembleTime * 0.7)
	-- Texte
	local head = UI.Label({ Text = special and "SPECIAL-RANG ERREICHT!" or "RANG AUFGESTIEGEN!", Size = UDim2.new(0.7, 0, 0.08, 0), Position = UDim2.fromScale(0.5, 0.76), AnchorPoint = Vector2.new(0.5, 0.5), ZIndex = 6, Parent = root, StrokeThickness = 4, MaxTextSize = 64, Color = special and Color3.fromRGB(255, 220, 120) or UI.Colors.Text })
	local nameLbl = UI.Label({ Text = newTier.Name, Size = UDim2.new(0.6, 0, 0.07, 0), Position = UDim2.fromScale(0.5, 0.85), AnchorPoint = Vector2.new(0.5, 0.5), ZIndex = 6, Parent = root, StrokeThickness = 3, MaxTextSize = 52, Color = newTier.Glow })
	if special then
		local g = UI.New("UIGradient", { Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(170, 100, 255)), ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 226, 130)), ColorSequenceKeypoint.new(1, Color3.fromRGB(170, 100, 255)) }), Parent = nameLbl })
		task.spawn(function()
			while nameLbl.Parent do
				g.Offset = Vector2.new(math.sin(os.clock() * 2) * 0.5, 0)
				task.wait()
			end
		end)
	end
	UI.PopIn(head, 0.4)
	UI.PopIn(nameLbl, 0.5)
	UI.Label({ Text = oldTier.Name .. "  »  " .. newTier.Name, Size = UDim2.new(0.5, 0, 0.035, 0), Position = UDim2.fromScale(0.5, 0.92), AnchorPoint = Vector2.new(0.5, 0.5), ZIndex = 6, Parent = root, MaxTextSize = 26, Color = UI.Colors.TextDim })

	local closed = false
	local close = function()
		if closed then
			return
		end
		closed = true
		spinConn:Disconnect()
		UI.Tween(root, 0.35, { BackgroundTransparency = 1 })
		for _, d in ipairs(root:GetDescendants()) do
			if d:IsA("TextLabel") then
				UI.Tween(d, 0.3, { TextTransparency = 1 })
			elseif d:IsA("ViewportFrame") then
				UI.Tween(d, 0.3, { ImageTransparency = 1 })
			elseif d:IsA("Frame") and d ~= root then
				UI.Tween(d, 0.3, { BackgroundTransparency = 1 })
			end
		end
		task.delay(0.4, function()
			newCtl.Destroy()
			root:Destroy()
			animating = false
		end)
	end
	local btn = UI.New("TextButton", { BackgroundTransparency = 1, Text = "", Size = UDim2.fromScale(1, 1), ZIndex = 20, Parent = root })
	task.delay(1, function()
		btn.Activated:Connect(close)
	end)
	task.delay(special and 7 or 5.5, close)
	if panel then
		RankController.Render()
	end
end

function RankController.Init()
	ClientState.Bus.OpenRank.Event:Connect(function()
		if panel then
			RankController.Close()
		else
			RankController.Open()
		end
	end)
	ClientState.Bus.CloseAll.Event:Connect(RankController.Close)
	Net.Event("RankChanged").OnClientEvent:Connect(function(data)
		if data.Direction == "Up" then
			task.spawn(RankController.PlayRankUp, data.Old, data.New)
		else
			local t = Ranks.ById[data.New]
			ClientState.Notify({ Text = "Rang gesunken: " .. (t and t.Name or data.New), Color = UI.Colors.Red, Icon = "Rank" })
		end
	end)
	ClientState.Changed:Connect(function()
		if panel and tab == "Rang" and not animating then
			-- Punkte live aktualisieren
			RankController.Render()
		end
	end)
end

return RankController
