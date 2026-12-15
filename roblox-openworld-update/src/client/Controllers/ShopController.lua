--[[
	ShopController.lua – Überarbeiteter Shop.

	Fix „obere Kategorie-Leiste“: statt vieler kleiner, uneinheitlicher Icons gibt es
	genau 4 Hauptkategorien (Karten · Ausrüstung · Kosmetik · Premium) mit einheitlichen
	Glyph-Icons. Feinere Unterteilung = Filter-Chips innerhalb der Kategorie.

	Karten: Detailansicht mit drehender Kartenvorschau, Drop-Raten, Mengenauswahl
	(1x/2x/5x/10x/20x oder freie Menge), Preis inkl. Mengenrabatt (gleiche Formel wie
	der Server), Kauf -> Server prüft Währung/Limit -> 3D-Kartenöffnung.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Net = require(ReplicatedStorage.Shared.Net)
local UI = require(ReplicatedStorage.Shared.UI.UI)
local Cards = require(ReplicatedStorage.Shared.Config.Cards)
local Shop = require(ReplicatedStorage.Shared.Config.Shop)
local ClientState = require(script.Parent.ClientState)
local CardOpeningController = require(script.Parent.CardOpeningController)

local ShopController = {}

local panel: Frame? = nil
local body: Frame? = nil
local content: Frame? = nil
local tabs = {}
local currentCategory = "Karten"
local currentFilter: string? = nil
local selectedCard = Cards.List[1].Id
local amount = 1
local purchasing = false
local spinConns: { RBXScriptConnection } = {}

local function clearSpins()
	for _, c in ipairs(spinConns) do
		c:Disconnect()
	end
	table.clear(spinConns)
end

local function currencyIcon(currency: string): (string, Color3)
	if currency == "Gems" then
		return "Gem", UI.Colors.Gems
	end
	return "Coin", UI.Colors.Coins
end

local function balance(currency: string): number
	local p = ClientState.Profile
	return p and p[currency] or 0
end

----------------------------------------------------------------------------
-- 2D-Kartenvorschau mit Dreh-Illusion (ohne Hände!)
----------------------------------------------------------------------------
local function cardPreview(parent: Instance, card, z: number, spin: boolean)
	local pal = card.Palette
	local holder = UI.New("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = z, Parent = parent })
	UI.New("UIAspectRatioConstraint", { AspectRatio = 4 / 5.6, Parent = holder })
	local glow = UI.New("ImageLabel", { BackgroundTransparency = 1, Image = "rbxasset://textures/particles/sparkles_main.dds", ImageColor3 = pal.Glow, ImageTransparency = 0.35, Size = UDim2.fromScale(1.9, 1.6), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5), ZIndex = z, Parent = holder })
	local face = UI.New("Frame", { BackgroundColor3 = Color3.new(1, 1, 1), Size = UDim2.fromScale(1, 1), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5), ZIndex = z + 1, Parent = holder })
	UI.Corner(face, 10)
	UI.New("UIGradient", { Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, pal.BackLight), ColorSequenceKeypoint.new(0.55, pal.Back), ColorSequenceKeypoint.new(1, pal.Space) }), Rotation = 60, Parent = face })
	UI.Stroke(face, 4, pal.Trim)
	if card.ArtImageId ~= "" then
		UI.New("ImageLabel", { BackgroundTransparency = 1, Image = card.ArtImageId, ScaleType = Enum.ScaleType.Crop, Size = UDim2.new(1, -12, 1, -12), Position = UDim2.fromOffset(6, 6), ZIndex = z + 2, Parent = face })
	else
		local emblem = UI.New("Frame", { BackgroundColor3 = pal.Trim, Size = UDim2.fromScale(0.42, 0.42), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5), Rotation = 45, SizeConstraint = Enum.SizeConstraint.RelativeXX, ZIndex = z + 2, Parent = face })
		UI.Corner(emblem, 6)
		UI.Stroke(emblem, 3, UI.Colors.Stroke)
		local core = UI.New("Frame", { BackgroundColor3 = card.Layout == "Circle" and pal.Glow or Color3.new(1, 1, 1), Size = UDim2.fromScale(0.45, 0.45), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5), ZIndex = z + 3, Parent = emblem })
		UI.Corner(core, card.Layout == "Circle" and UDim.new(1, 0) or UDim.new(0, 4))
		if card.Layout == "Circle" then
			local ring = UI.New("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(0.78, 0.78), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5), SizeConstraint = Enum.SizeConstraint.RelativeXX, ZIndex = z + 2, Parent = face })
			UI.Corner(ring, UDim.new(1, 0))
			UI.Stroke(ring, 3, pal.Trim)
		end
	end
	if spin then
		local t0 = os.clock() + math.random() * 3
		table.insert(spinConns, RunService.RenderStepped:Connect(function()
			local t = os.clock() - t0
			local c = math.cos(t * 1.4)
			face.Size = UDim2.fromScale(math.max(0.04, math.abs(c)), 1)
			face.Position = UDim2.fromScale(0.5, 0.5 + math.sin(t * 2) * 0.025)
			face.Rotation = math.sin(t * 1.1) * 4
			glow.Rotation = t * 20
		end))
	end
	return holder
end

----------------------------------------------------------------------------
-- Karten-Kategorie
----------------------------------------------------------------------------
local function renderCards()
	local root = content :: Frame
	local card = Cards.ById[selectedCard]
	-- linke Spalte: Kartenauswahl
	local list = UI.New("Frame", { BackgroundTransparency = 1, Size = UDim2.new(0.3, -10, 1, 0), ZIndex = 5, Parent = root })
	UI.New("UIListLayout", { Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder, Parent = list })
	for i, c in ipairs(Cards.List) do
		local selected = c.Id == selectedCard
		local tile = UI.New("TextButton", { AutoButtonColor = false, Text = "", BackgroundColor3 = Color3.new(1, 1, 1), Size = UDim2.new(1, 0, 0.32, -7), LayoutOrder = i, ZIndex = 5, Parent = list })
		UI.Corner(tile, 14)
		UI.Gradient(tile, c.Palette.Back:Lerp(Color3.new(1, 1, 1), selected and 0.15 or 0), c.Palette.Space)
		UI.Stroke(tile, selected and 4 or 2.5, selected and c.Palette.Trim or UI.Colors.Stroke)
		local prev = UI.New("Frame", { BackgroundTransparency = 1, Size = UDim2.new(0.3, 0, 0.84, 0), Position = UDim2.new(0, 8, 0.08, 0), ZIndex = 6, Parent = tile })
		cardPreview(prev, c, 6, false)
		UI.Label({ Text = c.Name, Size = UDim2.new(0.66, -8, 0.38, 0), Position = UDim2.new(0.33, 0, 0.12, 0), XAlign = Enum.TextXAlignment.Left, ZIndex = 7, Parent = tile, MaxTextSize = 22 })
		local priceRow = UI.New("Frame", { BackgroundTransparency = 1, Size = UDim2.new(0.66, -8, 0.32, 0), Position = UDim2.new(0.33, 0, 0.56, 0), ZIndex = 7, Parent = tile })
		local icon, color = currencyIcon(c.Currency)
		local ic = UI.New("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), SizeConstraint = Enum.SizeConstraint.RelativeYY, ZIndex = 7, Parent = priceRow })
		UI.GlyphIcon(icon, color, ic, 7)
		UI.Label({ Text = UI.FormatNumber(c.Price), Size = UDim2.new(1, -34, 1, 0), Position = UDim2.fromOffset(34, 0), XAlign = Enum.TextXAlignment.Left, ZIndex = 7, Parent = priceRow, Color = color, MaxTextSize = 20 })
		tile.Activated:Connect(function()
			selectedCard = c.Id
			ShopController.Render()
		end)
	end

	-- rechte Seite: Detail
	local detail = UI.New("Frame", { BackgroundColor3 = UI.Colors.PanelDark, BackgroundTransparency = 0.2, Size = UDim2.new(0.7, 0, 1, 0), Position = UDim2.new(0.3, 0, 0, 0), ZIndex = 5, Parent = root })
	UI.Corner(detail, 16)
	UI.Stroke(detail, 2.5, card.Palette.Trim, 0.3)
	local big = UI.New("Frame", { BackgroundTransparency = 1, Size = UDim2.new(0.34, 0, 0.62, 0), Position = UDim2.new(0.03, 0, 0.05, 0), ZIndex = 6, Parent = detail })
	cardPreview(big, card, 6, true)
	UI.Label({ Text = card.Name, Size = UDim2.new(0.6, 0, 0, 38), Position = UDim2.new(0.39, 0, 0.04, 0), XAlign = Enum.TextXAlignment.Left, ZIndex = 6, Parent = detail, Color = card.Palette.Trim, MaxTextSize = 34 })
	local desc = UI.Label({ Text = card.Description, Size = UDim2.new(0.58, 0, 0, 44), Position = UDim2.new(0.39, 0, 0.04, 42), XAlign = Enum.TextXAlignment.Left, YAlign = Enum.TextYAlignment.Top, ZIndex = 6, Parent = detail, Color = UI.Colors.TextDim, MaxTextSize = 16, Stroke = false, Font = UI.FontBody })
	desc.TextWrapped = true

	-- Drop-Raten
	local rates = UI.New("Frame", { BackgroundTransparency = 1, Size = UDim2.new(0.58, 0, 0.36, 0), Position = UDim2.new(0.39, 0, 0.04, 96), ZIndex = 6, Parent = detail })
	UI.New("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder, Parent = rates })
	local chances = Cards.GetRarityChances(card.Id)
	for i, rarity in ipairs(Cards.Rarities) do
		local chance = chances[rarity.Id]
		if chance then
			local row = UI.New("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0.18, -4), LayoutOrder = i, ZIndex = 6, Parent = rates })
			UI.Label({ Text = rarity.Name, Size = UDim2.new(0.3, 0, 1, 0), XAlign = Enum.TextXAlignment.Left, ZIndex = 7, Parent = row, Color = rarity.Color, MaxTextSize = 16 })
			local barBack = UI.New("Frame", { BackgroundColor3 = Color3.fromRGB(20, 20, 30), Size = UDim2.new(0.5, 0, 0.5, 0), Position = UDim2.new(0.3, 0, 0.25, 0), ZIndex = 7, Parent = row })
			UI.Corner(barBack, UDim.new(1, 0))
			local fill = UI.New("Frame", { BackgroundColor3 = rarity.Color, Size = UDim2.fromScale(0, 1), ZIndex = 8, Parent = barBack })
			UI.Corner(fill, UDim.new(1, 0))
			UI.Tween(fill, 0.5, { Size = UDim2.fromScale(math.max(0.03, math.sqrt(chance)), 1) })
			UI.Label({ Text = string.format(chance < 0.01 and "%.2f %%" or "%.1f %%", chance * 100), Size = UDim2.new(0.2, 0, 1, 0), Position = UDim2.new(0.8, 0, 0, 0), XAlign = Enum.TextXAlignment.Right, ZIndex = 7, Parent = row, MaxTextSize = 16 })
		end
	end

	-- Mengenauswahl
	local qty = UI.New("Frame", { BackgroundTransparency = 1, Size = UDim2.new(0.94, 0, 0, 52), Position = UDim2.new(0.03, 0, 0.7, 0), ZIndex = 6, Parent = detail })
	UI.New("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8), VerticalAlignment = Enum.VerticalAlignment.Center, SortOrder = Enum.SortOrder.LayoutOrder, Parent = qty })
	local priceLabel, discountLabel, buyApi
	local amountBox: TextBox
	local quickButtons = {}

	local function refresh()
		local price = Cards.GetPrice(card.Id, amount)
		local discount = Cards.GetDiscount(amount)
		local afford = price ~= nil and balance(card.Currency) >= price
		priceLabel.Text = price and UI.FormatNumber(price) or "–"
		priceLabel.TextColor3 = afford and UI.Colors.Text or UI.Colors.Red
		discountLabel.Text = discount > 0 and string.format("-%d %% Mengenrabatt", math.floor(discount * 100 + 0.5)) or ""
		amountBox.Text = tostring(amount)
		buyApi.SetText(purchasing and "..." or (afford and string.format("%dx kaufen", amount) or "Zu wenig"))
		buyApi.SetEnabled(afford and not purchasing)
		for q, b in pairs(quickButtons) do
			b.SetColor(q == amount and card.Palette.BackLight or Color3.fromRGB(70, 72, 96))
		end
	end

	for i, q in ipairs(Cards.QuickAmounts) do
		local _, api = UI.Button({ Text = q .. "x", Size = UDim2.new(0, 64, 0, 44), LayoutOrder = i, ZIndex = 7, Parent = qty, MaxTextSize = 22, Color = Color3.fromRGB(70, 72, 96), OnClick = function()
			amount = q
			refresh()
		end })
		quickButtons[q] = api
	end
	-- freie Menge: -  [n]  +
	local free = UI.New("Frame", { BackgroundTransparency = 1, Size = UDim2.new(0, 150, 0, 44), LayoutOrder = 10, ZIndex = 7, Parent = qty })
	UI.Button({ Text = "–", Size = UDim2.fromOffset(40, 44), ZIndex = 7, Parent = free, Color = UI.Colors.Red, OnClick = function()
		amount = math.max(1, amount - 1)
		refresh()
	end })
	amountBox = UI.New("TextBox", { Text = "1", PlaceholderText = "Menge", ClearTextOnFocus = true, Font = UI.Font, TextScaled = true, TextColor3 = UI.Colors.Text, BackgroundColor3 = Color3.fromRGB(20, 20, 32), Size = UDim2.fromOffset(58, 44), Position = UDim2.fromOffset(46, 0), ZIndex = 8, Parent = free }) :: TextBox
	UI.Corner(amountBox, 10)
	UI.Stroke(amountBox, 2.5, UI.Colors.Stroke)
	UI.Button({ Text = "+", Size = UDim2.fromOffset(40, 44), Position = UDim2.fromOffset(110, 0), ZIndex = 7, Parent = free, Color = UI.Colors.Green, OnClick = function()
		amount = math.min(Cards.MaxPerPurchase, amount + 1)
		refresh()
	end })
	amountBox.FocusLost:Connect(function()
		local n = tonumber((amountBox.Text:gsub("%D", "")))
		amount = math.clamp(math.floor(n or amount), 1, Cards.MaxPerPurchase)
		refresh()
	end)

	-- Preis + Kaufen
	local priceRow = UI.New("Frame", { BackgroundTransparency = 1, Size = UDim2.new(0.45, 0, 0, 52), Position = UDim2.new(0.03, 0, 0.84, 0), ZIndex = 6, Parent = detail })
	local icon, color = currencyIcon(card.Currency)
	local ic = UI.New("Frame", { BackgroundTransparency = 1, Size = UDim2.fromOffset(44, 44), Position = UDim2.fromOffset(0, 4), ZIndex = 7, Parent = priceRow })
	UI.GlyphIcon(icon, color, ic, 7)
	priceLabel = UI.Label({ Text = "", Size = UDim2.new(1, -54, 0, 34), Position = UDim2.fromOffset(52, 0), XAlign = Enum.TextXAlignment.Left, ZIndex = 7, Parent = priceRow, MaxTextSize = 32 })
	discountLabel = UI.Label({ Text = "", Size = UDim2.new(1, -54, 0, 18), Position = UDim2.fromOffset(52, 34), XAlign = Enum.TextXAlignment.Left, ZIndex = 7, Parent = priceRow, Color = UI.Colors.Green, MaxTextSize = 16 })
	local _, api = UI.Button({ Text = "Kaufen", Size = UDim2.new(0.4, 0, 0, 58), Position = UDim2.new(0.97, 0, 0.84, 0), AnchorPoint = Vector2.new(1, 0), ZIndex = 7, Parent = detail, Color = UI.Colors.Green, MaxTextSize = 30, OnClick = function()
		if purchasing then
			return
		end
		purchasing = true
		refresh()
		local ok, result = pcall(function()
			return Net.Function("PurchaseCards"):InvokeServer(card.Id, amount)
		end)
		purchasing = false
		if not ok or type(result) ~= "table" then
			ClientState.Notify({ Text = "Kauf fehlgeschlagen – bitte erneut versuchen.", Color = UI.Colors.Red })
			if panel then
				refresh()
			end
			return
		end
		if not result.Ok then
			ClientState.Notify({ Text = result.Error or "Kauf nicht möglich.", Color = UI.Colors.Red })
			if panel then
				refresh()
			end
			return
		end
		if result.Balance then
			ClientState.SetProfile(result.Balance)
		end
		ShopController.Close()
		CardOpeningController.Play(result.CardId, result.Results)
	end })
	buyApi = api
	refresh()
	-- Kontostand-Updates
	local conn = ClientState.Changed:Connect(function()
		if priceLabel.Parent then
			refresh()
		end
	end)
	table.insert(spinConns, conn)
end

----------------------------------------------------------------------------
-- Artikel-Kategorien
----------------------------------------------------------------------------
local function renderItems(category: string)
	local root = content :: Frame
	local items = {}
	local filters = {}
	for _, item in ipairs(Shop.Items) do
		if item.Category == category then
			if not table.find(filters, item.Filter) then
				table.insert(filters, item.Filter)
			end
			if not currentFilter or item.Filter == currentFilter then
				table.insert(items, item)
			end
		end
	end
	-- Filter-Chips
	local chips = UI.New("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 36), ZIndex = 5, Parent = root })
	UI.New("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder, Parent = chips })
	local all = { "Alle" }
	for _, f in ipairs(filters) do
		table.insert(all, f)
	end
	for i, f in ipairs(all) do
		local active = (f == "Alle" and currentFilter == nil) or f == currentFilter
		local chip = UI.New("TextButton", { AutoButtonColor = false, Text = f, Font = UI.Font, TextScaled = true, TextColor3 = UI.Colors.Text, BackgroundColor3 = active and Color3.fromRGB(90, 96, 140) or Color3.fromRGB(40, 42, 64), Size = UDim2.new(0, 110, 1, 0), LayoutOrder = i, ZIndex = 6, Parent = chips })
		UI.Corner(chip, UDim.new(1, 0))
		UI.Stroke(chip, 2, active and Color3.new(1, 1, 1) or UI.Colors.Stroke)
		UI.Padding(chip, 6)
		chip.Activated:Connect(function()
			currentFilter = f ~= "Alle" and f or nil
			ShopController.Render()
		end)
	end

	local grid = UI.New("ScrollingFrame", { BackgroundTransparency = 1, BorderSizePixel = 0, Size = UDim2.new(1, 0, 1, -48), Position = UDim2.fromOffset(0, 48), ScrollBarThickness = 6, AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(), ZIndex = 5, Parent = root })
	UI.New("UIGridLayout", { CellSize = UDim2.fromOffset(196, 236), CellPadding = UDim2.fromOffset(12, 12), SortOrder = Enum.SortOrder.LayoutOrder, Parent = grid })
	UI.Padding(grid, 6)
	local owned = (ClientState.Profile and ClientState.Profile.Items) or {}
	for i, item in ipairs(items) do
		local tile = UI.New("Frame", { BackgroundColor3 = Color3.new(1, 1, 1), LayoutOrder = i, ZIndex = 6, Parent = grid })
		UI.Corner(tile, 16)
		UI.Gradient(tile, item.Color:Lerp(UI.Colors.PanelLight, 0.55), UI.Colors.PanelDark)
		UI.Stroke(tile, 3, UI.Colors.Stroke)
		local ic = UI.New("Frame", { BackgroundTransparency = 1, Size = UDim2.fromOffset(86, 86), Position = UDim2.new(0.5, 0, 0, 16), AnchorPoint = Vector2.new(0.5, 0), ZIndex = 7, Parent = tile })
		local glyph = ({ Ausruestung = "Sword", Kosmetik = "Star", Premium = "Gem" })[item.Category] or "Star"
		UI.GlyphIcon(glyph, item.Color, ic, 7)
		UI.Label({ Text = item.Name, Size = UDim2.new(1, -16, 0, 44), Position = UDim2.new(0.5, 0, 0, 108), AnchorPoint = Vector2.new(0.5, 0), ZIndex = 7, Parent = tile, MaxTextSize = 18 })
		local isOwned = item.Kind == "Item" and (owned[item.Id] or 0) > 0
		local icon, color = currencyIcon(item.Currency)
		local _, api
		_, api = UI.Button({ Text = isOwned and "Im Besitz" or UI.FormatNumber(item.Price), Size = UDim2.new(1, -24, 0, 46), Position = UDim2.new(0.5, 0, 1, -58), AnchorPoint = Vector2.new(0.5, 0), ZIndex = 7, Parent = tile, Color = isOwned and Color3.fromRGB(80, 84, 110) or color:Lerp(UI.Colors.Green, 0.5), MaxTextSize = 22, OnClick = function()
			if isOwned or purchasing then
				return
			end
			purchasing = true
			api.SetEnabled(false)
			local ok, result = pcall(function()
				return Net.Function("ShopPurchase"):InvokeServer(item.Id)
			end)
			purchasing = false
			if ok and type(result) == "table" and result.Ok then
				if result.Balance then
					ClientState.SetProfile(result.Balance)
				end
				ClientState.Notify({ Text = item.Name .. " gekauft!", Color = item.Color, Icon = glyph })
				ShopController.Render()
			else
				api.SetEnabled(true)
				ClientState.Notify({ Text = (ok and type(result) == "table" and result.Error) or "Kauf fehlgeschlagen.", Color = UI.Colors.Red })
			end
		end })
		if not isOwned then
			local ci = UI.New("Frame", { BackgroundTransparency = 1, Size = UDim2.fromOffset(26, 26), Position = UDim2.new(0, 22, 1, -48), ZIndex = 11, Parent = tile })
			UI.GlyphIcon(icon, color, ci, 11)
		else
			api.SetEnabled(false)
		end
	end
	if #items == 0 then
		UI.Label({ Text = "Keine Artikel in dieser Kategorie.", Size = UDim2.new(1, 0, 0, 30), Position = UDim2.fromScale(0, 0.4), ZIndex = 6, Parent = root, Color = UI.Colors.TextDim })
	end
end

----------------------------------------------------------------------------
-- Rahmen + Tabs
----------------------------------------------------------------------------
function ShopController.Render()
	if not content then
		return
	end
	clearSpins()
	for _, child in ipairs((content :: Frame):GetChildren()) do
		child:Destroy()
	end
	for id, tab in pairs(tabs) do
		local active = id == currentCategory
		local cat = tab.Category
		tab.Frame.BackgroundColor3 = active and cat.Color or Color3.fromRGB(40, 42, 64)
		tab.Stroke.Color = active and Color3.new(1, 1, 1) or UI.Colors.Stroke
		UI.Tween(tab.Scale, 0.15, { Scale = active and 1.06 or 1 })
	end
	if currentCategory == "Karten" then
		renderCards()
	else
		renderItems(currentCategory)
	end
end

local function build()
	local gui = ClientState.Gui()
	local holder, b = UI.Panel({ Name = "Shop", Size = UDim2.fromScale(0.74, 0.78), Position = UDim2.fromScale(0.5, 0.52), ZIndex = 30, Parent = gui })
	UI.New("UISizeConstraint", { MinSize = Vector2.new(560, 380), MaxSize = Vector2.new(1180, 760), Parent = holder })
	panel, body = holder, b
	UI.Label({ Text = "SHOP", Size = UDim2.new(0, 160, 0, 44), Position = UDim2.fromOffset(22, 14), XAlign = Enum.TextXAlignment.Left, ZIndex = 32, Parent = b, Color = UI.Colors.Gold, MaxTextSize = 40, StrokeThickness = 3 })
	-- Tabs: exakt 4 Hauptkategorien, gleich groß, gleiches Icon-System
	local tabBar = UI.New("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, -300, 0, 52), Position = UDim2.new(0.5, 0, 0, 12), AnchorPoint = Vector2.new(0.5, 0), ZIndex = 31, Parent = b })
	UI.New("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, Padding = UDim.new(0, 10), Parent = tabBar })
	for i, cat in ipairs(Shop.Categories) do
		local tab = UI.New("TextButton", { AutoButtonColor = false, Text = "", BackgroundColor3 = Color3.fromRGB(40, 42, 64), Size = UDim2.new(0.25, -8, 1, 0), LayoutOrder = i, ZIndex = 32, Parent = tabBar })
		UI.Corner(tab, 14)
		local stroke = UI.Stroke(tab, 3, UI.Colors.Stroke)
		local scale = UI.New("UIScale", { Parent = tab })
		local ic = UI.New("Frame", { BackgroundTransparency = 1, Size = UDim2.fromOffset(36, 36), Position = UDim2.new(0, 10, 0.5, 0), AnchorPoint = Vector2.new(0, 0.5), ZIndex = 33, Parent = tab })
		UI.GlyphIcon(cat.Icon, Color3.new(1, 1, 1), ic, 33)
		UI.Label({ Text = cat.Name, Size = UDim2.new(1, -58, 0.6, 0), Position = UDim2.new(0, 52, 0.2, 0), XAlign = Enum.TextXAlignment.Left, ZIndex = 33, Parent = tab, MaxTextSize = 22 })
		tab.Activated:Connect(function()
			currentCategory = cat.Id
			currentFilter = nil
			ShopController.Render()
		end)
		tabs[cat.Id] = { Frame = tab, Stroke = stroke, Scale = scale, Category = cat }
	end
	UI.Button({ Text = "X", Size = UDim2.fromOffset(48, 48), Position = UDim2.new(1, -14, 0, 14), AnchorPoint = Vector2.new(1, 0), ZIndex = 32, Parent = b, Color = UI.Colors.Red, OnClick = function()
		ShopController.Close()
	end })
	content = UI.New("Frame", { Name = "Content", BackgroundTransparency = 1, Size = UDim2.new(1, -40, 1, -94), Position = UDim2.fromOffset(20, 78), ZIndex = 31, Parent = b })
end

function ShopController.Open(category: string?)
	if CardOpeningController.IsPlaying() then
		return
	end
	if category then
		currentCategory = category
	end
	if panel then
		panel.Visible = true
	else
		build()
	end
	ShopController.Render()
	UI.PopIn(panel :: Frame, 0.3)
end

function ShopController.Close()
	clearSpins()
	if panel then
		local p = panel
		panel, body, content = nil, nil, nil
		table.clear(tabs)
		UI.PopOut(p, 0.2, function()
			p:Destroy()
		end)
	end
end

function ShopController.Toggle()
	if panel then
		ShopController.Close()
	else
		ShopController.Open()
	end
end

function ShopController.Init()
	ClientState.Bus.OpenShop.Event:Connect(ShopController.Toggle)
	ClientState.Bus.CloseAll.Event:Connect(ShopController.Close)
end

return ShopController
