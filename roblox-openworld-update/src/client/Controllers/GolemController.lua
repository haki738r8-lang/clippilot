--[[
	GolemController.lua – Client der drei Spawn-Golems + Himmelsinsel-Truhen.

	* Reiten (Moosbrocken): Sitzt der Spieler im „RideSeat“, werden ThrottleFloat/SteerFloat
	  des VehicleSeats (Tastatur, Gamepad, Touch-Stick) gedrosselt an den Server gesendet.
	  Der Server bewegt den Golem (keine Animationskonflikte – der Golem animiert sich
	  selbst über AnimState, der Reiter sitzt).
	* Tagesbeute: Belohnungs-Banner + VFX am Golem
	* Truhen: Öffnungs-VFX bzw. Hinweis mit Restzeit
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Net = require(ReplicatedStorage.Shared.Net)
local UI = require(ReplicatedStorage.Shared.UI.UI)
local VFX = require(ReplicatedStorage.Shared.VFX)
local Golems = require(ReplicatedStorage.Shared.Config.Golems)
local ClientState = require(script.Parent.ClientState)

local GolemController = {}

local player = Players.LocalPlayer
local SEND_INTERVAL = 0.1

local function rewardLine(r): (string, string, Color3)
	if r.Type == "Coins" then
		return "Coin", "+" .. UI.FormatNumber(r.Amount) .. " Münzen", UI.Colors.Coins
	elseif r.Type == "Gems" then
		return "Gem", "+" .. UI.FormatNumber(r.Amount) .. " Edelsteine", UI.Colors.Gems
	elseif r.Type == "XP" then
		return "Star", "+" .. UI.FormatNumber(r.Amount) .. " XP", Color3.fromRGB(140, 220, 255)
	elseif r.Type == "RankPoints" then
		return "Rank", "+" .. UI.FormatNumber(r.Amount) .. " Rangpunkte", Color3.fromRGB(200, 150, 255)
	end
	return "Chest", r.Name or r.ItemId or "Gegenstand", UI.Colors.Gold
end

local function lootBanner(title: string, subtitle: string, color: Color3, results: { any })
	local gui = ClientState.Gui()
	local height = 110 + #results * 42
	local holder, body = UI.Panel({ Size = UDim2.fromOffset(400, height), Position = UDim2.new(0.5, 0, 0.42, 0), Top = color:Lerp(UI.Colors.PanelLight, 0.6), Bottom = UI.Colors.PanelDark, StrokeColor = color, ZIndex = 45, Parent = gui })
	UI.Label({ Text = title, Size = UDim2.new(1, -20, 0, 40), Position = UDim2.fromOffset(10, 10), ZIndex = 46, Parent = body, Color = color, MaxTextSize = 34 })
	UI.Label({ Text = subtitle, Size = UDim2.new(1, -20, 0, 22), Position = UDim2.fromOffset(10, 52), ZIndex = 46, Parent = body, MaxTextSize = 18, Color = UI.Colors.TextDim })
	for i, r in ipairs(results) do
		local icon, text, c = rewardLine(r)
		local row = UI.New("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, -60, 0, 36), Position = UDim2.fromOffset(30, 80 + (i - 1) * 42), ZIndex = 46, Parent = body, Visible = false })
		local ic = UI.New("Frame", { BackgroundTransparency = 1, Size = UDim2.fromOffset(34, 34), ZIndex = 47, Parent = row })
		UI.GlyphIcon(icon, c, ic, 47)
		UI.Label({ Text = text, Size = UDim2.new(1, -44, 1, 0), Position = UDim2.fromOffset(44, 0), XAlign = Enum.TextXAlignment.Left, ZIndex = 47, Parent = row, MaxTextSize = 22 })
		task.delay(0.25 + i * 0.18, function()
			row.Visible = true
			UI.PopIn(row, 0.25)
		end)
	end
	UI.PopIn(holder, 0.35)
	task.delay(4.5 + #results * 0.2, function()
		UI.PopOut(holder, 0.25, function()
			holder:Destroy()
		end)
	end)
end

local function lootVFX(position: Vector3, color: Color3)
	VFX.Pillar(position, color, 26, 4, 1.2)
	VFX.Shockwave(position, color, 14, 0.6)
	VFX.Burst(position + Vector3.new(0, 3, 0), { Color = color, Count = 50, Speed = NumberRange.new(10, 22), Lifetime = 1.4, StartSize = 0.8 })
	-- Münzregen
	for k = 1, 10 do
		task.delay(k * 0.05, function()
			local start = position + Vector3.new(math.random(-3, 3), 6, math.random(-3, 3))
			local coin = VFX.Part({ Shape = Enum.PartType.Cylinder, Color = UI.Colors.Coins, Material = Enum.Material.Neon, Size = Vector3.new(0.25, 1, 1), CFrame = CFrame.new(start), Life = 1.2 })
			VFX.Tween(coin, 0.9, { CFrame = CFrame.new(start + Vector3.new(math.random(-4, 4), -6, math.random(-4, 4))) * CFrame.Angles(math.random() * 6, math.random() * 6, 0), Transparency = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		end)
	end
end

----------------------------------------------------------------------------
-- Reiten
----------------------------------------------------------------------------
local rideHud: Frame? = nil
local function showRideHud(golemName: string, on: boolean)
	if on and not rideHud then
		local gui = ClientState.Gui()
		local holder, body = UI.Panel({ Size = UDim2.fromOffset(340, 70), Position = UDim2.new(0.5, 0, 1, -120), Radius = 16, ZIndex = 20, Parent = gui })
		local ic = UI.New("Frame", { BackgroundTransparency = 1, Size = UDim2.fromOffset(46, 46), Position = UDim2.fromOffset(12, 12), ZIndex = 21, Parent = body })
		UI.GlyphIcon("Golem", UI.Colors.Green, ic, 21)
		UI.Label({ Text = "Du reitest " .. golemName, Size = UDim2.new(1, -80, 0, 28), Position = UDim2.fromOffset(68, 8), XAlign = Enum.TextXAlignment.Left, ZIndex = 21, Parent = body, MaxTextSize = 22 })
		UI.Label({ Text = "WASD / Stick lenken · Springen = absteigen", Size = UDim2.new(1, -80, 0, 18), Position = UDim2.fromOffset(68, 40), XAlign = Enum.TextXAlignment.Left, ZIndex = 21, Parent = body, MaxTextSize = 14, Color = UI.Colors.TextDim })
		UI.PopIn(holder, 0.3)
		rideHud = holder
	elseif not on and rideHud then
		local h = rideHud
		rideHud = nil
		UI.PopOut(h, 0.2, function()
			h:Destroy()
		end)
	end
end

local function watchCharacter(char: Model)
	local hum = char:WaitForChild("Humanoid", 10) :: Humanoid?
	if not hum then
		return
	end
	local rideConn: RBXScriptConnection? = nil
	local function stopRide()
		if rideConn then
			rideConn:Disconnect()
			rideConn = nil
		end
		showRideHud("", false)
	end
	hum.Seated:Connect(function(active, seat)
		stopRide()
		if not active or not seat or not seat:IsA("VehicleSeat") or seat.Name ~= "RideSeat" then
			return
		end
		local model = seat:FindFirstAncestorOfClass("Model")
		while model and not model:GetAttribute("GolemId") do
			model = model.Parent and model.Parent:FindFirstAncestorOfClass("Model")
		end
		if not model then
			return
		end
		local golemId = model:GetAttribute("GolemId")
		local config = Golems.ById and Golems.ById[golemId]
		showRideHud(config and config.Name or golemId, true)
		local remote = Net.Event("GolemRideInput")
		local lastSent = 0
		local lastT, lastS = 0, 0
		rideConn = RunService.Heartbeat:Connect(function()
			local now = os.clock()
			local t, s = seat.ThrottleFloat, seat.SteerFloat
			-- nur senden, wenn sich etwas ändert, plus Herzschlag alle 0,5 s
			if now - lastSent >= SEND_INTERVAL and (math.abs(t - lastT) > 0.05 or math.abs(s - lastS) > 0.05 or now - lastSent > 0.5) then
				lastSent, lastT, lastS = now, t, s
				remote:FireServer(golemId, t, s)
			end
		end)
	end)
	hum.Died:Connect(stopRide)
end

function GolemController.Init()
	Net.Event("GolemLoot").OnClientEvent:Connect(function(data)
		local config = Golems.ById and Golems.ById[data.GolemId]
		local color = config and config.Color or UI.Colors.Gold
		local model = data.Golem
		if model and model.Parent then
			lootVFX(model:GetPivot().Position, color)
		end
		lootBanner("Tagesbeute!", (config and config.Name or "Golem") .. " · nächste Beute in " .. UI.FormatTime(data.NextReset or 0), color, data.Results or {})
	end)
	Net.Event("ChestOpened").OnClientEvent:Connect(function(data)
		local chest = data.Chest
		if data.Locked then
			ClientState.Notify({ Text = "Diese Truhe ist wieder bereit in " .. UI.FormatTime(data.ReadyIn or 0) .. ".", Color = UI.Colors.TextDim, Icon = "Chest" })
			return
		end
		if chest and chest.Parent then
			local pos = chest:GetPivot().Position
			lootVFX(pos, UI.Colors.Gold)
			-- Deckel lokal aufklappen
			local lid = chest:FindFirstChild("Lid", true)
			if lid and lid:IsA("BasePart") then
				local original = lid.CFrame
				lid.LocalTransparencyModifier = 0
				VFX.Tween(lid, 0.4, { CFrame = original * CFrame.new(0, 0.6, 0.8) * CFrame.Angles(math.rad(-70), 0, 0) }, Enum.EasingStyle.Back)
				task.delay(3, function()
					if lid.Parent then
						VFX.Tween(lid, 0.4, { CFrame = original })
					end
				end)
			end
		end
		lootBanner("Himmelstruhe!", "Wieder bereit in " .. UI.FormatTime(require(ReplicatedStorage.Shared.Config.World).SkyIslands.ChestCooldownHours * 3600), UI.Colors.Gold, data.Results or {})
	end)
	if player.Character then
		task.spawn(watchCharacter, player.Character)
	end
	player.CharacterAdded:Connect(watchCharacter)
end

return GolemController
