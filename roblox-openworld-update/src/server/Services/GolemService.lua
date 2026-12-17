--[[
	GolemService.lua – Drei friedliche Golems NUR in der Spawn-/Gras-Map.
	  * Wandern (Humanoid:MoveTo) innerhalb der Spawn-Map-Grenzen
	  * Täglicher Loot per ProximityPrompt (UTC-Tagesreset, im Profil gespeichert)
	  * Moosbrocken: reitbar (VehicleSeat + Eingabe über Remote, Server bewegt)
	  * Runenkoloss: Runensegen (Buff 1x täglich), Schulterplatz, Weisheit
	Die Geh-Animation läuft über die Geschwindigkeit -> Reiten und Wandern nutzen
	dieselbe Gangart, es gibt keinen Animationskonflikt.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Net = require(ReplicatedStorage.Shared.Net)
local Golems = require(ReplicatedStorage.Shared.Config.Golems)
local GolemRigs = require(ReplicatedStorage.Shared.Rigs.GolemRigs)
local Anchors = require(script.Parent.Parent.Util.Anchors)
local PlayerData = require(script.Parent.PlayerData)
local Economy = require(script.Parent.Economy)
local RateLimiter = require(script.Parent.Parent.Util.RateLimiter)

local GolemService = {}

local folder: Folder
local states: { [string]: any } = {}
local rng = Random.new()
local promptLimiter = RateLimiter.new(4, 1)
local rideLimiter = RateLimiter.new(30, 20)

local function flat(v: Vector3)
	return Vector3.new(v.X, 0, v.Z)
end

local function randomPointInSpawnMap(radius: number): Vector3
	local center, size = Anchors.SpawnMapRegion()
	local half = Vector2.new(math.min(size.X / 2 - 12, radius), math.min(size.Y / 2 - 12, radius))
	local x = center.X + rng:NextNumber(-half.X, half.X)
	local z = center.Z + rng:NextNumber(-half.Y, half.Y)
	return Anchors.GroundAt(x, z)
end

local function insideSpawnMap(pos: Vector3): boolean
	local center, size = Anchors.SpawnMapRegion()
	return math.abs(pos.X - center.X) <= size.X / 2 and math.abs(pos.Z - center.Z) <= size.Y / 2
end

local function makePrompt(parent: Instance, name: string, action: string, object: string, key: Enum.KeyCode, hold: number?, offset: Vector2?)
	local p = Instance.new("ProximityPrompt")
	p.Name = name
	p.ActionText = action
	p.ObjectText = object
	p.KeyboardKeyCode = key
	p.HoldDuration = hold or 0
	p.MaxActivationDistance = 16
	p.RequiresLineOfSight = false
	p.Style = Enum.ProximityPromptStyle.Default
	p.UIOffset = offset or Vector2.zero
	p.Parent = parent
	return p
end

local function grantDailyLoot(player: Player, config)
	local profile = PlayerData.Get(player)
	if not profile then
		return
	end
	local today = Golems.DayKey()
	if profile.GolemClaims[config.Id] == today then
		Net.Event("Notify"):FireClient(player, {
			Text = string.format("%s hat heute schon geteilt. Neuer Loot in %s.", config.Name, string.format("%d:%02d h",
				Golems.SecondsUntilReset() // 3600, (Golems.SecondsUntilReset() % 3600) // 60)),
			Color = Color3.fromRGB(255, 200, 90), Icon = "Golem",
		})
		return
	end
	profile.GolemClaims[config.Id] = today
	local results = {}
	for _, reward in ipairs(config.Loot) do
		table.insert(results, Economy.GrantReward(player, reward, rng))
	end
	if config.BonusLoot and rng:NextNumber() < config.BonusLoot.Chance then
		local r = Economy.GrantReward(player, config.BonusLoot.Reward, rng)
		r.Bonus = true
		table.insert(results, r)
	end
	Economy.Push(player)
	local state = states[config.Id]
	Net.Event("GolemLoot"):FireClient(player, { GolemId = config.Id, Results = results, Golem = state and state.Model, NextReset = Golems.SecondsUntilReset() })
end

local function grantBlessing(player: Player, config)
	local profile = PlayerData.Get(player)
	if not profile then
		return
	end
	local today = Golems.DayKey()
	if profile.GolemBlessing == today then
		Net.Event("Notify"):FireClient(player, { Text = "Der Runensegen ruht bis morgen.", Color = Color3.fromRGB(255, 214, 90), Icon = "Golem" })
		return
	end
	profile.GolemBlessing = today
	local b = config.Blessing
	local expires = os.time() + b.DurationMinutes * 60
	profile.Boosts.Blessing_XP = { Multiplier = b.XPMultiplier, Expires = expires }
	Economy.Push(player)
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if hum then
		hum:SetAttribute("BlessingSpeedUntil", expires)
		local base = hum.WalkSpeed
		hum.WalkSpeed = base + b.SpeedBonus
		task.delay(b.DurationMinutes * 60, function()
			if hum.Parent and (hum:GetAttribute("BlessingSpeedUntil") or 0) <= os.time() then
				hum.WalkSpeed = math.max(base, hum.WalkSpeed - b.SpeedBonus)
			end
		end)
	end
	Net.Event("Notify"):FireClient(player, {
		Text = string.format("Runensegen! +%d %% XP und schnelleres Laufen für %d Minuten.", math.floor((b.XPMultiplier - 1) * 100), b.DurationMinutes),
		Color = Color3.fromRGB(255, 214, 90), Icon = "Golem", Big = true,
	})
end

local function spawnGolem(config)
	local model, humanoid = GolemRigs.Build(config.Rig, 1)
	local root = model.PrimaryPart :: BasePart
	local rootHeight = root.Position.Y
	local start = randomPointInSpawnMap(config.WanderRadius * 0.5)
	model:PivotTo(CFrame.new(start + Vector3.new(0, rootHeight + 0.2, 0)) * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0))
	model.Name = config.Id
	model:SetAttribute("GolemId", config.Id)
	model:SetAttribute("ConfigKind", "Golem")
	model:SetAttribute("AnimStyle", config.Style)
	model:SetAttribute("WalkRef", config.WalkSpeed)
	model:SetAttribute("AnimState", "Idle")
	humanoid.WalkSpeed = config.WalkSpeed
	humanoid.MaxHealth = math.huge
	humanoid.Health = math.huge
	pcall(function() model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic end)
	model.Parent = folder
	root:SetNetworkOwner(nil)
	CollectionService:AddTag(model, "SpawnGolem")
	CollectionService:AddTag(model, "ProcAnimRig")
	-- unverwundbar (keine Bosse!)
	local ff = Instance.new("ForceField")
	ff.Visible = false
	ff.Parent = model

	local state = { Config = config, Model = model, Humanoid = humanoid, Root = root, Rider = nil, Input = Vector2.zero, Heading = 0 }
	states[config.Id] = state

	-- Interaktionen
	local loot = makePrompt(root, "DailyLoot", "Täglichen Loot", config.Name, Enum.KeyCode.E, 0.6)
	loot.MaxActivationDistance = config.Style == "Giant" and 30 or 16
	loot.Triggered:Connect(function(player)
		if promptLimiter:Allow(player) then
			grantDailyLoot(player, config)
		end
	end)
	if config.Rideable then
		local seat = model:FindFirstChild("RideSeat") :: VehicleSeat
		local ride = makePrompt(root, "Ride", "Reiten", config.Name, Enum.KeyCode.R, 0, Vector2.new(0, 70))
		ride.Triggered:Connect(function(player)
			local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
			if hum and not seat.Occupant and hum.Health > 0 then
				seat:Sit(hum)
			end
		end)
		local att = Instance.new("Attachment")
		att.Parent = root
		local align = Instance.new("AlignOrientation")
		align.Mode = Enum.OrientationAlignmentMode.OneAttachment
		align.Attachment0 = att
		align.Responsiveness = 25
		align.MaxTorque = math.huge
		align.Enabled = false
		align.Parent = root
		state.Align = align
		seat:GetPropertyChangedSignal("Occupant"):Connect(function()
			local occ = seat.Occupant
			local player = occ and Players:GetPlayerFromCharacter(occ.Parent)
			state.Rider = player
			state.Input = Vector2.zero
			ride.Enabled = occ == nil
			loot.Enabled = occ == nil
			if player then
				state.Heading = math.atan2(-root.CFrame.LookVector.X, -root.CFrame.LookVector.Z)
				humanoid.AutoRotate = false
				align.Enabled = true
				humanoid.WalkSpeed = config.RideSpeed
				model:SetAttribute("Rider", player.UserId)
			else
				humanoid.AutoRotate = true
				align.Enabled = false
				humanoid.WalkSpeed = config.WalkSpeed
				humanoid:Move(Vector3.zero)
				model:SetAttribute("Rider", nil)
			end
		end)
	end
	if config.Blessing then
		local bless = makePrompt(root, "Blessing", "Runensegen", config.Name, Enum.KeyCode.F, 1.2, Vector2.new(0, 70))
		bless.MaxActivationDistance = 30
		bless.Triggered:Connect(function(player)
			if promptLimiter:Allow(player) then
				grantBlessing(player, config)
			end
		end)
		local wisdom = makePrompt(root, "Wisdom", "Weisheit hören", config.Name, Enum.KeyCode.G, 0, Vector2.new(0, 140))
		wisdom.MaxActivationDistance = 30
		wisdom.Triggered:Connect(function(player)
			if promptLimiter:Allow(player) then
				local line = config.Wisdom[rng:NextInteger(1, #config.Wisdom)]
				Net.Event("Notify"):FireClient(player, { Text = config.Name .. ": „" .. line .. "“", Color = Color3.fromRGB(190, 230, 255), Icon = "Golem", Duration = 6 })
			end
		end)
		local seat = model:FindFirstChild("ShoulderSeat") :: Seat
		local climb = makePrompt(root, "Shoulder", "Auf die Schulter", config.Name, Enum.KeyCode.R, 0.4, Vector2.new(0, 210))
		climb.MaxActivationDistance = 30
		climb.Triggered:Connect(function(player)
			local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
			if hum and seat and not seat.Occupant and hum.Health > 0 then
				seat:Sit(hum)
			end
		end)
		if seat then
			seat:GetPropertyChangedSignal("Occupant"):Connect(function()
				climb.Enabled = seat.Occupant == nil
			end)
		end
	end

	task.spawn(GolemService.Wander, state)
	return state
end

function GolemService.Wander(state)
	local config, humanoid, root, model = state.Config, state.Humanoid, state.Root, state.Model
	while model.Parent do
		if state.Rider then
			task.wait(0.5)
			continue
		end
		local target = randomPointInSpawnMap(config.WanderRadius)
		model:SetAttribute("AnimState", "Walk")
		humanoid:MoveTo(target)
		local reached = false
		local conn = humanoid.MoveToFinished:Connect(function()
			reached = true
		end)
		local deadline = os.clock() + 25
		while not reached and os.clock() < deadline and not state.Rider do
			task.wait(0.25)
		end
		conn:Disconnect()
		if not state.Rider then
			model:SetAttribute("AnimState", "Idle")
			humanoid:MoveTo(root.Position)
			task.wait(rng:NextNumber(config.IdleTime[1], config.IdleTime[2]))
		end
	end
end

-- Server-Schritt fürs Reiten: Eingabe des Reiters in Bewegung umsetzen
local function rideStep(dt: number)
	for _, state in pairs(states) do
		if state.Rider and state.Align then
			local config = state.Config
			local input: Vector2 = state.Input
			state.Heading -= input.X * math.rad(config.RideTurnSpeed) * dt
			local rot = CFrame.Angles(0, state.Heading, 0)
			state.Align.CFrame = rot
			local forward = rot.LookVector
			local move = forward * math.clamp(input.Y, -0.5, 1)
			-- nicht aus der Spawn-Map herausreiten
			local nextPos = state.Root.Position + move * config.RideSpeed * 0.5
			if not insideSpawnMap(nextPos) then
				move = Vector3.zero
			end
			state.Humanoid:Move(move, false)
		end
	end
end

function GolemService.Init()
	folder = Instance.new("Folder")
	folder.Name = "SpawnGolems"
	folder.Parent = workspace
	Anchors.AddRaycastIgnore(folder)

	Net.Event("GolemRideInput").OnServerEvent:Connect(function(player, golemId, throttle, steer)
		if not rideLimiter:Allow(player) then
			return
		end
		if type(golemId) ~= "string" or type(throttle) ~= "number" or type(steer) ~= "number" then
			return
		end
		if throttle ~= throttle or steer ~= steer then
			return
		end
		local state = states[golemId]
		if not state or state.Rider ~= player then
			return
		end
		state.Input = Vector2.new(math.clamp(steer, -1, 1), math.clamp(throttle, -1, 1))
	end)
	RunService.Heartbeat:Connect(rideStep)
end

function GolemService.Start()
	for _, config in ipairs(Golems.List) do
		task.spawn(function()
			local ok, err = pcall(spawnGolem, config)
			if not ok then
				warn("[GolemService] Spawn fehlgeschlagen:", config.Id, err)
			end
		end)
	end
end

return GolemService
