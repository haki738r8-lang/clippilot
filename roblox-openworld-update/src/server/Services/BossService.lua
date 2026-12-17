--[[
	BossService.lua – Spawnt die Biom-Bosse an ihren FESTEN Plätzen,
	steuert KI, Phasen, Cutscene-Trigger, Beute und Respawn.

	Schaden an Bossen:
	  * Euer bestehendes Kampfsystem kann einfach Humanoid:TakeDamage() nutzen.
	    Wer getroffen hat, wird über ein ObjectValue "creator" am Boss-Humanoid
	    erkannt (klassische Roblox-Konvention) – oder ihr ruft direkt
	    BossService.DamageBoss(player, bossModel, amount) auf (empfohlen).
	Status für Karte/HUD: ReplicatedStorage/BossStatus/<BossId> (Attribute).
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Net = require(ReplicatedStorage.Shared.Net)
local Bosses = require(ReplicatedStorage.Shared.Config.Bosses)
local Ranks = require(ReplicatedStorage.Shared.Config.Ranks)
local BossRigs = require(ReplicatedStorage.Shared.Rigs.BossRigs)
local TextSanitizer = require(ReplicatedStorage.Shared.TextSanitizer)
local Anchors = require(script.Parent.Parent.Util.Anchors)
local BossAttacks = require(script.Parent.BossAttacks)
local PlayerData = require(script.Parent.PlayerData)
local Economy = require(script.Parent.Economy)

local BossService = {}

local bossFolder: Folder
local statusFolder: Folder
local active: { [string]: any } = {}

local function now()
	return workspace:GetServerTimeNow()
end

local function flat(v: Vector3)
	return Vector3.new(v.X, 0, v.Z)
end

local function setAnim(model: Model, state: string, pose: string?, duration: number?, windup: number?)
	model:SetAttribute("AnimState", state)
	model:SetAttribute("AnimPose", pose or "")
	model:SetAttribute("AnimT0", now())
	model:SetAttribute("AnimDur", duration or 1)
	model:SetAttribute("AnimWindup", windup or 0.55)
end

-- Saubere Namensplakette (KEIN Emoji mehr -> kein „▯“-Ersatzkästchen)
local function buildNameplate(model: Model, config, height: number)
	local head = model:FindFirstChild("HumanoidRootPart") :: BasePart
	local gui = Instance.new("BillboardGui")
	gui.Name = "BossNameplate"
	gui.Size = UDim2.fromOffset(300, 74)
	gui.StudsOffsetWorldSpace = Vector3.new(0, height, 0)
	gui.AlwaysOnTop = false
	gui.MaxDistance = 220
	gui.LightInfluence = 0
	gui.Adornee = head
	gui.Parent = model

	local tag = Instance.new("TextLabel")
	tag.Name = "Tag"
	tag.BackgroundColor3 = Color3.fromRGB(20, 20, 30)
	tag.BackgroundTransparency = 0.25
	tag.Size = UDim2.new(0, 120, 0, 20)
	tag.Position = UDim2.new(0.5, 0, 0, 0)
	tag.AnchorPoint = Vector2.new(0.5, 0)
	tag.Font = Enum.Font.FredokaOne
	tag.TextScaled = true
	tag.Text = TextSanitizer.Clean("BOSS · LV " .. config.Level)
	tag.TextColor3 = Color3.fromRGB(255, 220, 120)
	tag.Parent = gui
	local tc = Instance.new("UICorner")
	tc.CornerRadius = UDim.new(1, 0)
	tc.Parent = tag

	local name = Instance.new("TextLabel")
	name.Name = "BossName"
	name.BackgroundTransparency = 1
	name.Size = UDim2.new(1, 0, 0, 30)
	name.Position = UDim2.fromOffset(0, 20)
	name.Font = Enum.Font.FredokaOne
	name.TextScaled = true
	name.Text = TextSanitizer.Clean(config.Name)
	name.TextColor3 = config.Color
	name.Parent = gui
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 3
	stroke.Color = Color3.fromRGB(12, 12, 18)
	stroke.Parent = name

	local barBack = Instance.new("Frame")
	barBack.Name = "Bar"
	barBack.BackgroundColor3 = Color3.fromRGB(16, 16, 22)
	barBack.Size = UDim2.new(0.8, 0, 0, 12)
	barBack.Position = UDim2.new(0.1, 0, 0, 54)
	barBack.Parent = gui
	local bc = Instance.new("UICorner")
	bc.CornerRadius = UDim.new(1, 0)
	bc.Parent = barBack
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.BackgroundColor3 = config.AccentColor:Lerp(Color3.fromRGB(120, 230, 90), 0.5)
	fill.Size = UDim2.fromScale(1, 1)
	fill.Parent = barBack
	local fc = Instance.new("UICorner")
	fc.CornerRadius = UDim.new(1, 0)
	fc.Parent = fill
	return fill
end

local function statusFor(config)
	local s = statusFolder:FindFirstChild(config.Id) :: Configuration?
	if not s then
		s = Instance.new("Configuration")
		s.Name = config.Id
		s.Parent = statusFolder
	end
	return s :: Configuration
end

local function grantRewards(state)
	local config = state.Config
	local total = 0
	for _, dmg in pairs(state.Contrib) do
		total += dmg
	end
	local eligible = {}
	for player, dmg in pairs(state.Contrib) do
		if player.Parent and dmg >= config.MaxHealth * Bosses.MinContribution then
			table.insert(eligible, player)
		end
	end
	-- Fallback: kein Tracking möglich (fremdes Kampfsystem ohne creator-Tag) -> alle in der Arena
	if #eligible == 0 then
		for _, t in ipairs(BossAttacks.PlayersNear(state.Home.Position, config.ArenaRadius)) do
			table.insert(eligible, t.Player)
		end
	end
	local bridge = (_G :: any).OpenWorldWaehrung
	local hostGeben = type(bridge) == "table" and type(bridge.Geben) == "function" and bridge.Geben or nil
	for _, player in ipairs(eligible) do
		if hostGeben then
			-- Hauptspiel: Münzen, Kristalle, XP und Rangpunkte direkt in euer Profil (inkl. Level-Up/Rang-Popups)
			local rp = math.floor(Ranks.PointSources.BossKill * (config.RankMultiplier or 1))
			local gift = { c = config.Rewards.Coins, g = config.Rewards.Gems or 0, xp = config.Rewards.XP, rp = rp }
			local splitter = 0
			if math.random() < (config.Rewards.SplitterChance or 0) then
				splitter = 1
				gift.s = 1
			end
			pcall(hostGeben, player, gift)
			Net.Event("BossReward"):FireClient(player, {
				BossId = config.Id, Coins = gift.c, Gems = gift.g, XP = gift.xp, RankPoints = rp, Splitter = splitter,
				Damage = math.floor(state.Contrib[player] or 0), Share = total > 0 and (state.Contrib[player] or 0) / total or 0,
			})
			continue
		end
		local profile = PlayerData.Get(player)
		if profile then
			local coins = Economy.AddCurrency(player, "Coins", config.Rewards.Coins, true)
			local gems = Economy.AddCurrency(player, "Gems", config.Rewards.Gems or 0, false)
			local xp = Economy.AddXP(player, config.Rewards.XP)
			local rp = Economy.AddRankPoints(player, math.floor(Ranks.PointSources.BossKill * (config.RankMultiplier or 1)))
			profile.BossKills[config.Id] = (profile.BossKills[config.Id] or 0) + 1
			Economy.Push(player)
			Net.Event("BossReward"):FireClient(player, {
				BossId = config.Id, Coins = coins, Gems = gems, XP = xp, RankPoints = rp,
				Damage = math.floor(state.Contrib[player] or 0), Share = total > 0 and (state.Contrib[player] or 0) / total or 0,
			})
		end
	end
end

local function spawnBoss(config)
	local home = Anchors.BossHome(config.Id, config.Biome)
	local model, humanoid = BossRigs.Build(config.Rig, config.Scale)
	local root = model.PrimaryPart :: BasePart
	local _, size = model:GetBoundingBox()
	-- Modell-Raum: Füße bei y≈0, Wurzel auf Hüfthöhe -> auf Bodenhöhe setzen
	local rootHeight = root.Position.Y
	model:PivotTo(CFrame.new(home.Position + Vector3.new(0, rootHeight + 0.2, 0)) * home.Rotation)
	model.Name = config.Id
	model:SetAttribute("BossId", config.Id)
	model:SetAttribute("ConfigKind", "Boss")
	model:SetAttribute("AnimStyle", config.Style)
	model:SetAttribute("WalkRef", config.WalkSpeed)
	model:SetAttribute("Level", config.Level)
	model:SetAttribute("Phase", 1)
	humanoid.MaxHealth = config.MaxHealth
	humanoid.Health = config.MaxHealth
	humanoid.WalkSpeed = config.WalkSpeed
	humanoid.NameDisplayDistance = 0
	setAnim(model, "Idle")
	-- Streaming: ganzes Modell auf einmal laden, sonst fehlen dem Client Gelenke -> Boss bleibt starr
	pcall(function() model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic end)
	model.Parent = bossFolder
	root:SetNetworkOwner(nil)
	CollectionService:AddTag(model, "OpenWorldBoss")
	CollectionService:AddTag(model, "ProcAnimRig")
	local hpFill = buildNameplate(model, config, size.Y * 0.62)

	-- Bewegung im Kampf über AlignOrientation (Blickrichtung) + Humanoid:MoveTo
	local att = Instance.new("Attachment")
	att.Parent = root
	local align = Instance.new("AlignOrientation")
	align.Mode = Enum.OrientationAlignmentMode.OneAttachment
	align.Attachment0 = att
	align.Responsiveness = 18
	align.MaxTorque = math.huge
	align.Enabled = false
	align.Parent = root

	local status = statusFor(config)
	status:SetAttribute("Alive", true)
	status:SetAttribute("HomeX", home.Position.X)
	status:SetAttribute("HomeZ", home.Position.Z)
	status:SetAttribute("Health", config.MaxHealth)
	status:SetAttribute("MaxHealth", config.MaxHealth)
	status:SetAttribute("Phase", 1)
	status:SetAttribute("RespawnAt", 0)

	local state = {
		Config = config, Model = model, Humanoid = humanoid, Root = root, Home = home,
		Contrib = {}, SeenIntro = {}, Phase = 1, Cooldowns = {}, Busy = false,
		LastCombat = 0, Rng = Random.new(), HpFill = hpFill, Status = status, LastHealth = config.MaxHealth,
	}
	active[config.Id] = state

	-- Kontext für BossAttacks
	local ctx = {
		Config = config, Model = model, Root = root, Home = home, Rng = state.Rng, DamageMultiplier = 1,
	}
	function ctx.Targets()
		local list = BossAttacks.PlayersNear(home.Position, config.ArenaRadius)
		table.sort(list, function(a, b)
			return (a.Root.Position - root.Position).Magnitude < (b.Root.Position - root.Position).Magnitude
		end)
		return list
	end
	function ctx.Alive()
		return humanoid.Health > 0 and model.Parent ~= nil
	end
	function ctx.GroundAt(pos: Vector3)
		return Anchors.GroundAt(pos.X, pos.Z, pos.Y + 40)
	end
	function ctx.FaceDirection(dir: Vector3)
		align.CFrame = CFrame.lookAt(Vector3.zero, dir)
		align.Enabled = true
	end
	function ctx.OnPlayerHit(_player: Player, _damage: number) end
	function ctx.DashTo(target: Vector3, time: number)
		local dist = (flat(target) - flat(root.Position)).Magnitude
		humanoid.WalkSpeed = math.max(config.WalkSpeed, dist / time)
		humanoid:MoveTo(target)
		task.delay(time + 0.1, function()
			humanoid.WalkSpeed = config.WalkSpeed
			humanoid:MoveTo(root.Position)
		end)
	end
	function ctx.LeapTo(target: Vector3, time: number)
		-- Parabel-Sprung: Root kurz verankern und per CFrame bewegen
		local start = root.CFrame
		local hip = humanoid.HipHeight + root.Size.Y / 2
		local finish = CFrame.new(target + Vector3.new(0, hip, 0)) * start.Rotation
		local apex = math.max(20, (finish.Position - start.Position).Magnitude * 0.45)
		root.Anchored = true
		local t0 = os.clock()
		while os.clock() - t0 < time do
			local k = (os.clock() - t0) / time
			local pos = start.Position:Lerp(finish.Position, k) + Vector3.new(0, math.sin(k * math.pi) * apex, 0)
			root.CFrame = CFrame.new(pos) * start.Rotation
			task.wait()
		end
		root.CFrame = finish
		root.Anchored = false
	end
	state.Ctx = ctx

	-- Schadens-Tracking (creator-Tag) + HP-Anzeige + Phasenwechsel
	humanoid.HealthChanged:Connect(function(health)
		local delta = state.LastHealth - health
		state.LastHealth = health
		if delta > 0 then
			state.LastCombat = os.clock()
			-- Angreifer bestimmen: creator-Tag (Standard) > Attribut > nächster Spieler.
			-- So zählt Schaden aus JEDEM Kampfsystem, ohne Anpassung.
			local attacker: Player? = nil
			for _, name in ipairs({ "creator", "Creator", "Attacker", "LastHit" }) do
				local tag = humanoid:FindFirstChild(name)
				if tag and tag:IsA("ObjectValue") and tag.Value and tag.Value:IsA("Player") then
					attacker = tag.Value :: Player
					break
				end
			end
			if not attacker then
				local id = humanoid:GetAttribute("LastAttacker")
				if type(id) == "number" then
					attacker = Players:GetPlayerByUserId(id)
				end
			end
			if not attacker then
				local best, bestDist = nil, math.huge
				local rootPos = (model.PrimaryPart :: BasePart).Position
				for _, p in ipairs(Players:GetPlayers()) do
					local c = p.Character
					local r = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
					local h = c and c:FindFirstChildOfClass("Humanoid")
					if r and h and h.Health > 0 then
						local d = (r.Position - rootPos).Magnitude
						if d < bestDist and d <= config.ArenaRadius + 20 then
							best, bestDist = p, d
						end
					end
				end
				attacker = best
			end
			if attacker then
				state.Contrib[attacker] = (state.Contrib[attacker] or 0) + delta
			end
		end
		local frac = math.clamp(health / config.MaxHealth, 0, 1)
		TweenService:Create(hpFill, TweenInfo.new(0.25), { Size = UDim2.fromScale(frac, 1) }):Play()
		status:SetAttribute("Health", math.floor(health))
		if state.Phase == 1 and frac <= Bosses.Phase2Threshold and health > 0 then
			state.Phase = 2
			state.PendingPhase2 = true
		end
	end)

	humanoid.Died:Connect(function()
		state.Dead = true
		align.Enabled = false
		setAnim(model, "Dead", nil, 2)
		status:SetAttribute("Alive", false)
		status:SetAttribute("Health", 0)
		local respawnAt = os.time() + config.RespawnSeconds
		status:SetAttribute("RespawnAt", respawnAt)
		for _, t in ipairs(BossAttacks.PlayersNear(home.Position, config.ArenaRadius + 40)) do
			Net.Event("BossCutscene"):FireClient(t.Player, { Kind = "Defeat", BossId = config.Id, Boss = model })
		end
		task.spawn(grantRewards, state)
		task.delay(7, function()
			model:Destroy()
		end)
		task.delay(config.RespawnSeconds, function()
			active[config.Id] = nil
			spawnBoss(config)
		end)
	end)

	task.spawn(BossService.RunAI, state)
	return state
end

local function chooseAttack(state)
	local config = state.Config
	local options = {}
	local t = os.clock()
	local cdMult = state.Phase == 2 and 0.75 or 1
	for _, attack in ipairs(config.Attacks) do
		if t >= (state.Cooldowns[attack.Id] or 0) then
			table.insert(options, attack)
		end
	end
	local enrage = config.EnrageAttack
	if state.Phase == 2 and t >= (state.Cooldowns[enrage.Id] or 0) then
		-- Enrage-Attacke bevorzugt
		return enrage, cdMult
	end
	if #options == 0 then
		return nil, cdMult
	end
	return options[state.Rng:NextInteger(1, #options)], cdMult
end

local function playPhase2(state)
	local config, model, humanoid = state.Config, state.Model, state.Humanoid
	state.PendingPhase2 = false
	model:SetAttribute("Phase", 2)
	state.Status:SetAttribute("Phase", 2)
	local ff = Instance.new("ForceField")
	ff.Visible = false
	ff.Parent = model
	humanoid:MoveTo(state.Root.Position)
	setAnim(model, "Attack", "Roar", 2.6, 0.35)
	for _, t in ipairs(BossAttacks.PlayersNear(state.Home.Position, config.ArenaRadius + 30)) do
		Net.Event("BossCutscene"):FireClient(t.Player, { Kind = "Phase2", BossId = config.Id, Boss = model })
	end
	task.wait(2.6)
	ff:Destroy()
	state.Ctx.DamageMultiplier = 1.25
	humanoid.WalkSpeed = config.WalkSpeed * 1.2
end

function BossService.RunAI(state)
	local config, model, humanoid, root = state.Config, state.Model, state.Humanoid, state.Root
	local ctx = state.Ctx
	local nextAttack = os.clock() + 2
	while model.Parent and not state.Dead do
		local targets = ctx.Targets()
		-- Intro-Cutscene für Spieler, die zum ersten Mal den Aggro-Radius betreten
		for _, t in ipairs(BossAttacks.PlayersNear(root.Position, config.AggroRadius)) do
			if not state.SeenIntro[t.Player] then
				state.SeenIntro[t.Player] = true
				Net.Event("BossCutscene"):FireClient(t.Player, { Kind = "Intro", BossId = config.Id, Boss = model })
				if not state.Engaged then
					state.Engaged = true
					-- Brüllen genau dann, wenn die Intro-Kamera nah am Gesicht ist (ab ~2 s)
					task.delay(1.6, function()
						if model.Parent and not state.Dead then
							setAnim(model, "Intro", "Roar", 3.2, 0.4)
						end
					end)
					nextAttack = os.clock() + 6
				end
			end
		end

		if state.PendingPhase2 then
			playPhase2(state)
			nextAttack = os.clock() + 1
		elseif #targets == 0 then
			-- Niemand da: zurück zum festen Platz, nach 12 s voll regenerieren
			state.Engaged = false
			local distHome = (flat(root.Position) - flat(state.Home.Position)).Magnitude
			ctx.FaceDirection(state.Home.LookVector)
			if distHome > 4 then
				humanoid:MoveTo(state.Home.Position)
				model:SetAttribute("AnimState", "Walk")
			else
				model:SetAttribute("AnimState", "Idle")
			end
			if os.clock() - state.LastCombat > 12 and humanoid.Health < humanoid.MaxHealth then
				humanoid.Health = humanoid.MaxHealth
				state.Contrib = {}
				state.SeenIntro = {}
				state.Phase = 1
				state.Ctx.DamageMultiplier = 1
				model:SetAttribute("Phase", 1)
				state.Status:SetAttribute("Phase", 1)
			end
		else
			state.LastCombat = math.max(state.LastCombat, os.clock() - 8)
			local target = targets[1]
			local toTarget = flat(target.Root.Position - root.Position)
			local dist = toTarget.Magnitude
			if dist > 1 then
				ctx.FaceDirection(toTarget.Unit)
			end
			if os.clock() >= nextAttack then
				local attack, cdMult = chooseAttack(state)
				if attack then
					humanoid:MoveTo(root.Position)
					local animDur = attack.Telegraph + math.max(0.5, math.min(attack.Duration or 0.5, 3))
					setAnim(model, "Attack", attack.Anim, animDur, math.clamp(attack.Telegraph / animDur, 0.25, 0.8))
					BossAttacks.Execute(ctx, attack)
					state.Cooldowns[attack.Id] = os.clock() + attack.Cooldown * cdMult
					setAnim(model, "Idle")
					nextAttack = os.clock() + (state.Phase == 2 and 1.1 or 1.8)
				else
					nextAttack = os.clock() + 0.5
				end
			else
				-- Verfolgen, aber an die Arena gebunden
				local desired = target.Root.Position
				local rel = flat(desired - state.Home.Position)
				if rel.Magnitude > config.ArenaRadius - 6 then
					desired = state.Home.Position + rel.Unit * (config.ArenaRadius - 6)
				end
				if dist > 9 then
					humanoid:MoveTo(desired)
					model:SetAttribute("AnimState", "Walk")
				else
					humanoid:MoveTo(root.Position)
					model:SetAttribute("AnimState", "Idle")
				end
			end
		end
		task.wait(0.15)
	end
end

-- Öffentliche API für euer Kampfsystem
function BossService.DamageBoss(player: Player, model: Model, amount: number)
	if type(amount) ~= "number" or amount <= 0 or amount ~= amount then
		return
	end
	local id = model:GetAttribute("BossId")
	local state = id and active[id]
	if not state or state.Model ~= model or state.Dead then
		return
	end
	-- Plausibilität: Angreifer muss in der Arena sein
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hrp or (flat(hrp.Position) - flat(state.Home.Position)).Magnitude > state.Config.ArenaRadius + 30 then
		return
	end
	if model:FindFirstChildOfClass("ForceField") then
		return
	end
	state.Contrib[player] = (state.Contrib[player] or 0) + math.min(amount, state.Humanoid.Health)
	state.LastCombat = os.clock()
	state.LastHealth = state.Humanoid.Health - amount
	state.Humanoid:TakeDamage(amount)
end

-- Trifft alle lebenden Bosse im Radius (für Kampfsysteme ohne Humanoid-Suche).
-- Gibt (Anzahl Treffer, { {Model, Position, Damage, Crit} }) zurück.
function BossService.HitInRadius(player: Player, pos: Vector3, radius: number, damage: () -> (number, boolean?))
	local hits = 0
	local list = {}
	for _, state in pairs(active) do
		if not state.Dead and state.Model.Parent and state.Root.Parent then
			local size = state.Model:GetExtentsSize()
			local bodyRadius = math.max(size.X, size.Z) * 0.5
			if (flat(state.Root.Position) - flat(pos)).Magnitude <= radius + bodyRadius then
				local ok, amount, crit = pcall(damage)
				if ok and type(amount) == "number" and amount > 0 then
					local before = state.Humanoid.Health
					BossService.DamageBoss(player, state.Model, amount)
					if state.Humanoid.Health < before then
						hits += 1
						table.insert(list, { Model = state.Model, Position = state.Root.Position, Damage = amount, Crit = crit == true })
					end
				end
			end
		end
	end
	return hits, list
end

-- Anteil der max. Lebenspunkte abziehen (Himmelswaffe-Ulti)
function BossService.HitFraction(player: Player, pos: Vector3, radius: number, frac: number)
	local hits, list = 0, {}
	for _, state in pairs(active) do
		if not state.Dead and state.Model.Parent and state.Root.Parent then
			local size = state.Model:GetExtentsSize()
			local bodyRadius = math.max(size.X, size.Z) * 0.5
			if (flat(state.Root.Position) - flat(pos)).Magnitude <= radius + bodyRadius then
				local amount = math.floor(state.Config.MaxHealth * frac)
				local before = state.Humanoid.Health
				BossService.DamageBoss(player, state.Model, amount)
				if state.Humanoid.Health < before then
					hits += 1
					table.insert(list, { Model = state.Model, Position = state.Root.Position, Damage = math.floor(before - state.Humanoid.Health), Crit = true })
				end
			end
		end
	end
	return hits, list
end

-- Nächster lebender Boss in Reichweite (Auto-Zielen des Hauptspiels)
function BossService.NearestTarget(pos: Vector3, extra: number?): Vector3?
	local best, bestDist = nil, math.huge
	for _, state in pairs(active) do
		if not state.Dead and state.Model.Parent and state.Root.Parent then
			local d = (flat(state.Root.Position) - flat(pos)).Magnitude
			if d <= state.Config.ArenaRadius + (extra or 40) and d < bestDist then
				best, bestDist = state.Root.Position, d
			end
		end
	end
	return best
end

function BossService.GetHome(bossId: string): CFrame?
	local s = active[bossId]
	return s and s.Home
end

function BossService.Init()
	bossFolder = Instance.new("Folder")
	bossFolder.Name = "OpenWorldBosses"
	bossFolder.Parent = workspace
	Anchors.AddRaycastIgnore(bossFolder)
	statusFolder = Instance.new("Folder")
	statusFolder.Name = "BossStatus"
	statusFolder.Parent = ReplicatedStorage
	Players.PlayerRemoving:Connect(function(p)
		for _, state in pairs(active) do
			state.Contrib[p] = nil
			state.SeenIntro[p] = nil
		end
	end)
end

function BossService.Start()
	for _, config in ipairs(Bosses.List) do
		task.spawn(function()
			local ok, err = pcall(spawnBoss, config)
			if not ok then
				warn("[BossService] Spawn fehlgeschlagen:", config.Id, err)
			end
		end)
	end
end

return BossService
