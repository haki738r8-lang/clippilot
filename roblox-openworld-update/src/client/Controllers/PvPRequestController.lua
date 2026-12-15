--[[
	PvPRequestController.lua – Überarbeitete PvP-Anfrage-UI.

	Vorher: unübersichtliches Fenster ohne klare Zustände.
	Jetzt:
	  * Eingehende Anfrage = Karte rechts: Avatar, Name, 3D-Rang-Emblem, Countdown-Leiste,
	    große Buttons „Annehmen“ / „Ablehnen“ (+ Tasten Y / N), Einblend-/Ausblend-Tweens.
	  * Ausgehende Anfrage = Status-Pille oben mit Countdown + „Abbrechen“.
	  * Klare Zustände: Ausstehend · Angenommen · Abgelehnt · Abgelaufen · Abgebrochen · Nicht möglich
	  * Der eigene „PvP anfragen“-Prompt wird lokal ausgeblendet (man kann sich nicht selbst fordern).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Net = require(ReplicatedStorage.Shared.Net)
local UI = require(ReplicatedStorage.Shared.UI.UI)
local RankIcon = require(ReplicatedStorage.Shared.UI.RankIcon)
local Ranks = require(ReplicatedStorage.Shared.Config.Ranks)
local ClientState = require(script.Parent.ClientState)

local PvPRequestController = {}

local player = Players.LocalPlayer

local STATUS_TEXT = {
	Accepted = { "Angenommen – der Kampf beginnt!", UI.Colors.Green },
	Declined = { "Abgelehnt", UI.Colors.Red },
	Expired = { "Abgelaufen", UI.Colors.TextDim },
	Cancelled = { "Abgebrochen", UI.Colors.TextDim },
}

local incoming: { [string]: any }? = nil
local outgoing: { [string]: any }? = nil

----------------------------------------------------------------------------
-- Eingehende Anfrage
----------------------------------------------------------------------------
local function closeIncoming(statusText: string?, color: Color3?)
	local card = incoming
	if not card then
		return
	end
	incoming = nil
	card.Conn:Disconnect()
	if statusText then
		card.Status.Text = statusText
		card.Status.TextColor3 = color or UI.Colors.Text
		card.Status.Visible = true
		card.Buttons.Visible = false
	end
	task.delay(statusText and 1.4 or 0, function()
		UI.Tween(card.Holder, 0.35, { Position = UDim2.new(1, 420, 0.5, 0) }, Enum.EasingStyle.Back, Enum.EasingDirection.In)
		task.delay(0.4, function()
			card.Icon.Destroy()
			card.Holder:Destroy()
		end)
	end)
end

local function respond(accept: boolean)
	local card = incoming
	if not card or card.Answered then
		return
	end
	card.Answered = true
	Net.Event("PvPRespond"):FireServer(card.Id, accept)
	card.Buttons.Visible = false
	card.Status.Text = accept and "Wird angenommen ..." or "Wird abgelehnt ..."
	card.Status.Visible = true
end

local function showIncoming(data)
	if incoming then
		closeIncoming()
	end
	local gui = ClientState.Gui()
	local tier = Ranks.ById[data.FromTier] or Ranks.Tiers[1]
	local holder, body = UI.Panel({ Name = "PvPRequest", Size = UDim2.fromOffset(380, 220), Position = UDim2.new(1, 420, 0.5, 0), AnchorPoint = Vector2.new(1, 0.5), Top = Color3.fromRGB(70, 30, 40), Bottom = Color3.fromRGB(26, 14, 20), StrokeColor = UI.Colors.Red, ZIndex = 35, Parent = gui })
	UI.Tween(holder, 0.45, { Position = UDim2.new(1, -24, 0.5, 0) }, Enum.EasingStyle.Back)

	-- Kopfzeile
	local head = UI.New("Frame", { BackgroundColor3 = UI.Colors.Red, Size = UDim2.new(1, -24, 0, 34), Position = UDim2.fromOffset(12, 12), ZIndex = 36, Parent = body })
	UI.Corner(head, 10)
	UI.Gradient(head, Color3.fromRGB(255, 110, 110), UI.Colors.RedDark)
	local swords = UI.New("Frame", { BackgroundTransparency = 1, Size = UDim2.fromOffset(26, 26), Position = UDim2.fromOffset(6, 4), ZIndex = 37, Parent = head })
	UI.GlyphIcon("Sword", Color3.new(1, 1, 1), swords, 37)
	UI.Label({ Text = "PVP-HERAUSFORDERUNG", Size = UDim2.new(1, -44, 0.8, 0), Position = UDim2.new(0, 38, 0.1, 0), XAlign = Enum.TextXAlignment.Left, ZIndex = 37, Parent = head, MaxTextSize = 20 })

	-- Avatar
	local avatar = UI.New("ImageLabel", { BackgroundColor3 = Color3.fromRGB(40, 30, 40), Size = UDim2.fromOffset(84, 84), Position = UDim2.fromOffset(14, 56), ZIndex = 36, Parent = body })
	UI.Corner(avatar, 14)
	UI.Stroke(avatar, 3, tier.Glow)
	task.spawn(function()
		local ok, img = pcall(function()
			return Players:GetUserThumbnailAsync(data.FromUserId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size150x150)
		end)
		if ok and avatar.Parent then
			avatar.Image = img
		end
	end)
	UI.Label({ Text = data.FromName or "Spieler", Size = UDim2.new(1, -190, 0, 30), Position = UDim2.fromOffset(108, 58), XAlign = Enum.TextXAlignment.Left, ZIndex = 36, Parent = body, MaxTextSize = 26 })
	UI.Label({ Text = "fordert dich zum Duell heraus!", Size = UDim2.new(1, -190, 0, 18), Position = UDim2.fromOffset(108, 90), XAlign = Enum.TextXAlignment.Left, ZIndex = 36, Parent = body, MaxTextSize = 16, Color = UI.Colors.TextDim })
	UI.Label({ Text = tier.Name, Size = UDim2.new(1, -190, 0, 20), Position = UDim2.fromOffset(108, 112), XAlign = Enum.TextXAlignment.Left, ZIndex = 36, Parent = body, MaxTextSize = 18, Color = tier.Glow })
	local _, icon = RankIcon.Create(body, tier.Id, { Size = UDim2.fromOffset(70, 70), Position = UDim2.new(1, -14, 0, 56), AnchorPoint = Vector2.new(1, 0), ZIndex = 36, Spin = true })

	-- Countdown
	local barBack = UI.New("Frame", { BackgroundColor3 = Color3.fromRGB(20, 10, 14), Size = UDim2.new(1, -28, 0, 10), Position = UDim2.fromOffset(14, 148), ZIndex = 36, Parent = body })
	UI.Corner(barBack, UDim.new(1, 0))
	local fill = UI.New("Frame", { BackgroundColor3 = UI.Colors.Gold, Size = UDim2.fromScale(1, 1), ZIndex = 37, Parent = barBack })
	UI.Corner(fill, UDim.new(1, 0))

	-- Buttons
	local buttons = UI.New("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, -28, 0, 46), Position = UDim2.fromOffset(14, 166), ZIndex = 36, Parent = body })
	UI.Button({ Text = "Annehmen [Y]", Size = UDim2.new(0.5, -6, 1, 0), ZIndex = 37, Parent = buttons, Color = UI.Colors.Green, MaxTextSize = 20, OnClick = function()
		respond(true)
	end })
	UI.Button({ Text = "Ablehnen [N]", Size = UDim2.new(0.5, -6, 1, 0), Position = UDim2.new(0.5, 6, 0, 0), ZIndex = 37, Parent = buttons, Color = UI.Colors.Red, MaxTextSize = 20, OnClick = function()
		respond(false)
	end })
	local status = UI.Label({ Text = "", Size = UDim2.new(1, -28, 0, 40), Position = UDim2.fromOffset(14, 168), ZIndex = 37, Parent = body, MaxTextSize = 24 })
	status.Visible = false

	local conn = RunService.Heartbeat:Connect(function()
		local left = (data.ExpiresAt or 0) - workspace:GetServerTimeNow()
		local frac = math.clamp(left / (data.Duration or 15), 0, 1)
		fill.Size = UDim2.fromScale(frac, 1)
		fill.BackgroundColor3 = frac > 0.35 and UI.Colors.Gold or UI.Colors.Red
	end)
	incoming = { Id = data.Id, Holder = holder, Conn = conn, Status = status, Buttons = buttons, Icon = icon, Answered = false }
end

----------------------------------------------------------------------------
-- Ausgehende Anfrage
----------------------------------------------------------------------------
local function closeOutgoing(text: string?, color: Color3?)
	local pill = outgoing
	if not pill then
		return
	end
	outgoing = nil
	pill.Conn:Disconnect()
	if text then
		pill.Label.Text = text
		pill.Label.TextColor3 = color or UI.Colors.Text
		pill.Cancel.Visible = false
	end
	task.delay(text and 1.6 or 0, function()
		UI.Tween(pill.Holder, 0.3, { Position = UDim2.new(0.5, 0, 0, -80) }, Enum.EasingStyle.Back, Enum.EasingDirection.In)
		task.delay(0.35, function()
			pill.Holder:Destroy()
		end)
	end)
end

local function showOutgoing(data)
	if outgoing then
		closeOutgoing()
	end
	local gui = ClientState.Gui()
	local holder, body = UI.Panel({ Name = "PvPOutgoing", Size = UDim2.fromOffset(440, 64), Position = UDim2.new(0.5, 0, 0, -80), AnchorPoint = Vector2.new(0.5, 0), Radius = 18, StrokeColor = UI.Colors.Red, ZIndex = 34, Parent = gui })
	UI.Tween(holder, 0.4, { Position = UDim2.new(0.5, 0, 0, 24) }, Enum.EasingStyle.Back)
	local ic = UI.New("Frame", { BackgroundTransparency = 1, Size = UDim2.fromOffset(38, 38), Position = UDim2.fromOffset(12, 13), ZIndex = 35, Parent = body })
	UI.GlyphIcon("Sword", UI.Colors.Red, ic, 35)
	local label = UI.Label({ Text = "", Size = UDim2.new(1, -190, 0, 26), Position = UDim2.fromOffset(58, 8), XAlign = Enum.TextXAlignment.Left, ZIndex = 35, Parent = body, MaxTextSize = 20 })
	local timer = UI.Label({ Text = "", Size = UDim2.new(1, -190, 0, 18), Position = UDim2.fromOffset(58, 36), XAlign = Enum.TextXAlignment.Left, ZIndex = 35, Parent = body, MaxTextSize = 15, Color = UI.Colors.TextDim })
	label.Text = "Anfrage an " .. (data.ToName or "?")
	local cancel = UI.Button({ Text = "Abbrechen", Size = UDim2.fromOffset(120, 42), Position = UDim2.new(1, -12, 0.5, -2), AnchorPoint = Vector2.new(1, 0.5), ZIndex = 35, Parent = body, Color = Color3.fromRGB(90, 92, 120), MaxTextSize = 18, OnClick = function()
		Net.Event("PvPCancel"):FireServer()
	end })
	local dots = 0
	local conn = RunService.Heartbeat:Connect(function()
		local left = math.max(0, (data.ExpiresAt or 0) - workspace:GetServerTimeNow())
		dots = (dots + 1) % 90
		timer.Text = string.format("Warte auf Antwort%s  %ds", string.rep(".", 1 + dots // 30), math.ceil(left))
	end)
	outgoing = { Id = data.Id, Holder = holder, Conn = conn, Label = label, Cancel = cancel }
end

----------------------------------------------------------------------------
-- Eigener Prompt ausblenden
----------------------------------------------------------------------------
local function hideOwnPrompt(char: Model)
	local hrp = char:WaitForChild("HumanoidRootPart", 10)
	if not hrp then
		return
	end
	local function check(inst: Instance)
		if inst:IsA("ProximityPrompt") and inst.Name == "PvPChallenge" and inst:GetAttribute("OwnerUserId") == player.UserId then
			inst.Enabled = false
		end
	end
	for _, c in ipairs(hrp:GetChildren()) do
		check(c)
	end
	hrp.ChildAdded:Connect(check)
end

function PvPRequestController.Init()
	Net.Event("PvPRequestIncoming").OnClientEvent:Connect(showIncoming)
	Net.Event("PvPRequestState").OnClientEvent:Connect(function(data)
		local status = data.Status
		if status == "Pending" then
			showOutgoing(data)
			return
		end
		if status == "Denied" then
			ClientState.Notify({ Text = data.Text or "Anfrage nicht möglich.", Color = UI.Colors.Red, Icon = "Sword" })
			return
		end
		local info = STATUS_TEXT[status]
		local text, color = info and info[1] or status, info and info[2] or UI.Colors.Text
		if incoming and incoming.Id == data.Id then
			closeIncoming(text, color)
		end
		if outgoing and outgoing.Id == data.Id then
			closeOutgoing(status == "Declined" and ((data.ToName or "Gegner") .. " hat abgelehnt") or text, color)
		end
		if status == "Accepted" then
			ClientState.Notify({ Text = "Duell gegen " .. (data.FromUserId == player.UserId and data.ToName or data.FromName) .. " startet!", Color = UI.Colors.Green, Icon = "Sword", Big = true })
		end
	end)
	UserInputService.InputBegan:Connect(function(input, processed)
		if processed or not incoming then
			return
		end
		if input.KeyCode == Enum.KeyCode.Y then
			respond(true)
		elseif input.KeyCode == Enum.KeyCode.N then
			respond(false)
		end
	end)
	if player.Character then
		task.spawn(hideOwnPrompt, player.Character)
	end
	player.CharacterAdded:Connect(hideOwnPrompt)
end

return PvPRequestController
