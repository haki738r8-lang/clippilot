--[[
	TeleportController.lua – Client-Teil des Teleporter-Fixes.

	Ursache des „zurück in die Lobby“-Bugs: Der Charakter wurde ans Ziel gesetzt, bevor
	der Boden dort gestreamt war -> Fall durch die Welt -> Tod -> Respawn in der Lobby
	(bzw. Ankunft direkt in einer anderen Teleporter-Zone -> Ping-Pong).

	Ablauf jetzt:
	  1. Server: TeleportBegin -> hier Überblendung in Portalfarbe
	  2. Server verankert den Charakter am Ziel
	  3. Client prüft per Raycast, ob der Boden am Ziel geladen ist -> TeleportGroundReady(token)
	  4. Server löst die Verankerung, setzt 3 s Teleport-Schutz -> TeleportArrived -> Ausblendung
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Net = require(ReplicatedStorage.Shared.Net)
local UI = require(ReplicatedStorage.Shared.UI.UI)
local ClientState = require(script.Parent.ClientState)

local TeleportController = {}

local player = Players.LocalPlayer
local screen: Frame? = nil
local spinConn: RBXScriptConnection? = nil
local activeToken: string? = nil

local function buildScreen(color: Color3, label: string?)
	local overlay = ClientState.OverlayGui("OpenWorldTeleport", 90)
	if screen then
		screen:Destroy()
	end
	local root = UI.New("Frame", { BackgroundColor3 = color:Lerp(Color3.new(0, 0, 0), 0.75), BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = overlay })
	screen = root
	-- Portal-Wirbel aus Ringen
	local swirl = UI.New("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(0.5, 0.5), SizeConstraint = Enum.SizeConstraint.RelativeYY, Position = UDim2.fromScale(0.5, 0.45), AnchorPoint = Vector2.new(0.5, 0.5), Parent = root })
	local rings = {}
	for i = 1, 5 do
		local r = UI.New("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1 - i * 0.16, 1 - i * 0.16), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5), Parent = swirl })
		UI.Corner(r, UDim.new(0.3 + i * 0.04, 0))
		local s = UI.Stroke(r, 8 - i, color:Lerp(Color3.new(1, 1, 1), i * 0.12), 1)
		rings[i] = { Frame = r, Stroke = s }
		UI.Tween(s, 0.4, { Transparency = 0.1 })
	end
	local title = UI.Label({ Text = label or "Teleport", Size = UDim2.new(0.6, 0, 0, 50), Position = UDim2.fromScale(0.5, 0.78), AnchorPoint = Vector2.new(0.5, 0.5), Parent = root, Color = color:Lerp(Color3.new(1, 1, 1), 0.4), StrokeThickness = 4, MaxTextSize = 46 })
	title.TextTransparency = 1
	UI.Tween(title, 0.4, { TextTransparency = 0 })
	local sub = UI.Label({ Text = "Welt wird geladen ...", Size = UDim2.new(0.5, 0, 0, 26), Position = UDim2.fromScale(0.5, 0.85), AnchorPoint = Vector2.new(0.5, 0.5), Parent = root, Color = UI.Colors.TextDim, MaxTextSize = 22 })
	if spinConn then
		spinConn:Disconnect()
	end
	local t0 = os.clock()
	spinConn = RunService.RenderStepped:Connect(function()
		local t = os.clock() - t0
		for i, r in ipairs(rings) do
			r.Frame.Rotation = t * (40 + i * 25) * (i % 2 == 0 and -1 or 1)
		end
		swirl.Size = UDim2.fromScale(0.5 + math.sin(t * 3) * 0.02, 0.5 + math.sin(t * 3) * 0.02)
	end)
	UI.Tween(root, 0.35, { BackgroundTransparency = 0 })
	return sub
end

local function hideScreen(delayTime: number?)
	local root = screen
	if not root then
		return
	end
	screen = nil
	task.delay(delayTime or 0, function()
		for _, d in ipairs(root:GetDescendants()) do
			if d:IsA("TextLabel") then
				UI.Tween(d, 0.4, { TextTransparency = 1 })
			elseif d:IsA("UIStroke") then
				UI.Tween(d, 0.4, { Transparency = 1 })
			end
		end
		UI.Tween(root, 0.5, { BackgroundTransparency = 1 })
		task.delay(0.55, function()
			if spinConn and not screen then
				spinConn:Disconnect()
				spinConn = nil
			end
			root:Destroy()
		end)
	end)
end

-- Boden am Ziel geladen? (Raycast ohne eigenen Charakter)
local function waitForGround(target: Vector3, token: string)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local deadline = os.clock() + 9
	while os.clock() < deadline and activeToken == token do
		local char = player.Character
		params.FilterDescendantsInstances = { char, workspace:FindFirstChild("ClientVFX") }
		local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		-- erst prüfen, wenn der Server den Charakter versetzt hat
		if hrp and (hrp.Position - target).Magnitude < 40 then
			local hit = workspace:Raycast(target + Vector3.new(0, 8, 0), Vector3.new(0, -40, 0), params)
			if hit and hit.Instance and (hit.Instance.CanCollide or hit.Instance:IsA("Terrain")) then
				Net.Event("TeleportGroundReady"):FireServer(token)
				return
			end
		end
		task.wait(0.1)
	end
end

function TeleportController.Init()
	Net.Event("TeleportBegin").OnClientEvent:Connect(function(data)
		if data.Silent then
			-- Teleport-Guard (fremder Teleporter): ohne Überblendung nur Boden bestätigen
			if data.Token and typeof(data.Target) == "Vector3" then
				activeToken = data.Token
				task.spawn(waitForGround, data.Target, data.Token)
			end
			return
		end
		local sub = buildScreen(data.Color or UI.Colors.Blue, data.Label)
		if data.External then
			sub.Text = "Verbinde mit Server ..."
			return
		end
		if data.Token and typeof(data.Target) == "Vector3" then
			activeToken = data.Token
			task.spawn(waitForGround, data.Target, data.Token)
		end
	end)
	Net.Event("TeleportArrived").OnClientEvent:Connect(function(data)
		activeToken = nil
		if data.Silent then
			return
		end
		if data.Failed then
			hideScreen(0)
			return
		end
		hideScreen(0.15)
		if data.Label then
			ClientState.Notify({ Text = "Angekommen: " .. data.Label, Color = UI.Colors.Blue, Icon = "Portal", Duration = 2.5 })
		end
	end)
	-- Sicherheitsnetz: Überblendung nie hängen lassen
	player.CharacterAdded:Connect(function()
		activeToken = nil
		hideScreen(0.3)
	end)
end

return TeleportController
