--[[
	HudController.lua – Kompakte HUD-Erweiterung (oben rechts unter der Levelleiste):
	Währungen + runde Buttons SHOP / RANG / KARTE im Stil der bestehenden
	Aktionsbuttons (dunkler Kreis, weißes Symbol, Beschriftung darunter).
	Tastatur: B = Shop, M = Karte, J = Rang.
]]

local ContextActionService = game:GetService("ContextActionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local UI = require(ReplicatedStorage.Shared.UI.UI)
local RankIcon = require(ReplicatedStorage.Shared.UI.RankIcon)
local ClientState = require(script.Parent.ClientState)

local HudController = {}
HudController.ShowButtons = true

local function roundButton(parent: Instance, glyph: string, label: string, color: Color3, order: number, onClick: () -> ())
	local holder = UI.New("Frame", { BackgroundTransparency = 1, Size = UDim2.fromOffset(74, 92), LayoutOrder = order, Parent = parent })
	local btn = UI.New("TextButton", {
		Text = "", AutoButtonColor = false, BackgroundColor3 = Color3.fromRGB(30, 32, 44), BackgroundTransparency = 0.25,
		Size = UDim2.fromOffset(68, 68), Position = UDim2.new(0.5, 0, 0, 0), AnchorPoint = Vector2.new(0.5, 0), Parent = holder,
	})
	UI.Corner(btn, UDim.new(1, 0))
	local stroke = UI.Stroke(btn, 3, Color3.fromRGB(230, 230, 240), 0.35)
	local icon = UI.New("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(0.62, 0.62), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5), Parent = btn })
	UI.GlyphIcon(glyph, color, icon, 3)
	UI.Label({ Text = label, Size = UDim2.new(1, 10, 0, 20), Position = UDim2.new(0.5, 0, 0, 70), AnchorPoint = Vector2.new(0.5, 0), Parent = holder, MaxTextSize = 18 })
	local scale = UI.New("UIScale", { Parent = btn })
	btn.MouseEnter:Connect(function()
		UI.Tween(scale, 0.12, { Scale = 1.08 })
		UI.Tween(stroke, 0.12, { Color = color, Transparency = 0 })
	end)
	btn.MouseLeave:Connect(function()
		UI.Tween(scale, 0.12, { Scale = 1 })
		UI.Tween(stroke, 0.12, { Color = Color3.fromRGB(230, 230, 240), Transparency = 0.35 })
	end)
	btn.Activated:Connect(function()
		UI.Tween(scale, 0.06, { Scale = 0.9 })
		task.delay(0.06, function()
			UI.Tween(scale, 0.2, { Scale = 1 }, Enum.EasingStyle.Back)
		end)
		onClick()
	end)
	return holder
end

local function currencyPill(parent: Instance, glyph: string, color: Color3, order: number)
	local holder, body = UI.Panel({ Size = UDim2.fromOffset(150, 40), Position = UDim2.new(), AnchorPoint = Vector2.zero, Radius = 20, Top = Color3.fromRGB(40, 42, 60), Bottom = Color3.fromRGB(24, 25, 38), Parent = parent })
	holder.LayoutOrder = order
	local icon = UI.New("Frame", { BackgroundTransparency = 1, Size = UDim2.fromOffset(34, 34), Position = UDim2.fromOffset(4, 3), ZIndex = 2, Parent = body })
	UI.GlyphIcon(glyph, color, icon, 3)
	local label = UI.Label({ Text = "0", Size = UDim2.new(1, -48, 1, -8), Position = UDim2.fromOffset(42, 4), XAlign = Enum.TextXAlignment.Left, ZIndex = 3, Parent = body, MaxTextSize = 22 })
	return label
end

function HudController.Init()
	local gui = ClientState.Gui()
	local root = UI.New("Frame", {
		Name = "HudExtension", BackgroundTransparency = 1, Size = UDim2.fromOffset(330, 170),
		Position = UDim2.new(1, -24, 0, 300), AnchorPoint = Vector2.new(1, 0), Parent = gui,
	})
	local pills = UI.New("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 42), Parent = root })
	UI.New("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Right, Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder, Parent = pills })
	local coins = currencyPill(pills, "Coin", UI.Colors.Coins, 1)
	local gems = currencyPill(pills, "Gem", UI.Colors.Gems, 2)

	local buttons = UI.New("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 96), Position = UDim2.fromOffset(0, 54), Parent = root })
	UI.New("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Right, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder, Parent = buttons })
	roundButton(buttons, "Cards", (ReplicatedStorage:FindFirstChild("WeltDaten") and "KARTEN" or "SHOP"), Color3.fromRGB(190, 140, 255), 1, function()
		ClientState.Bus.OpenShop:Fire()
	end)
	local rankBtn = roundButton(buttons, "Rank", "RANG", Color3.fromRGB(255, 210, 90), 2, function()
		ClientState.Bus.OpenRank:Fire()
	end)
	local isHost = ReplicatedStorage:FindFirstChild("WeltDaten") ~= nil
	if not isHost then
		roundButton(buttons, "Map", "KARTE", Color3.fromRGB(120, 220, 140), 3, function()
			ClientState.Bus.OpenMap:Fire()
		end)
	else
		-- RunenRift: Münzen/Kristalle zeigt euer HUD schon; euer KARTE-Knopf öffnet die neue Karte.
		-- SHOP + RANG stehen als Spalte neben LOBBY/KARTE (frei von FLIEGEN/BOOST/Kampfknöpfen).
		pills.Visible = false
		root.Size = UDim2.fromOffset(80, 190)
		root.AnchorPoint = Vector2.new(0, 0.5)
		root.Position = UDim2.new(0, 96, 0.5, 0)
		buttons.Position = UDim2.fromOffset(0, 0)
		buttons.Size = UDim2.new(1, 0, 1, 0)
		local layout = buttons:FindFirstChildOfClass("UIListLayout")
		if layout then
			layout.FillDirection = Enum.FillDirection.Vertical
			layout.HorizontalAlignment = Enum.HorizontalAlignment.Left
			layout.Padding = UDim.new(0, 4)
		end
	end
	buttons.Visible = HudController.ShowButtons

	-- kleines 3D-Rang-Emblem über dem RANG-Button
	local _, rankCtl = RankIcon.Create(rankBtn, "Bronze", { Size = UDim2.fromOffset(40, 40), Position = UDim2.new(1, -6, 0, -10), AnchorPoint = Vector2.new(0.5, 0), ZIndex = 6, Spin = true })
	local currentTier = "Bronze"

	local displayed = { Coins = 0, Gems = 0 }
	local function animateNumber(label: TextLabel, key: string, target: number)
		local start = displayed[key]
		displayed[key] = target
		if start == target then
			label.Text = UI.FormatNumber(target)
			return
		end
		local t0 = os.clock()
		task.spawn(function()
			while os.clock() - t0 < 0.5 do
				local k = (os.clock() - t0) / 0.5
				label.Text = UI.FormatNumber(start + (target - start) * (1 - (1 - k) ^ 3))
				task.wait()
			end
			label.Text = UI.FormatNumber(target)
		end)
		if target > start then
			local s = label.Parent and label.Parent.Parent and label.Parent.Parent:FindFirstChildOfClass("UIScale") or UI.New("UIScale", { Parent = label.Parent.Parent })
			UI.Tween(s, 0.1, { Scale = 1.12 })
			task.delay(0.1, function()
				UI.Tween(s, 0.25, { Scale = 1 }, Enum.EasingStyle.Back)
			end)
		end
	end

	ClientState.Changed:Connect(function(p)
		animateNumber(coins, "Coins", p.Coins or 0)
		animateNumber(gems, "Gems", p.Gems or 0)
		if p.RankTier and p.RankTier ~= currentTier then
			currentTier = p.RankTier
			rankCtl.SetTier(currentTier)
		end
	end)

	ContextActionService:BindAction("OW_OpenShop", function(_, state)
		if state == Enum.UserInputState.Begin then
			ClientState.Bus.OpenShop:Fire()
		end
		return Enum.ContextActionResult.Pass
	end, false, Enum.KeyCode.B)
	ContextActionService:BindAction("OW_OpenMap", function(_, state)
		if state == Enum.UserInputState.Begin then
			ClientState.Bus.OpenMap:Fire()
		end
		return Enum.ContextActionResult.Pass
	end, false, Enum.KeyCode.M)
	ContextActionService:BindAction("OW_OpenRank", function(_, state)
		if state == Enum.UserInputState.Begin then
			ClientState.Bus.OpenRank:Fire()
		end
		return Enum.ContextActionResult.Pass
	end, false, Enum.KeyCode.J)
end

return HudController
