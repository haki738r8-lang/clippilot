--[[
	BossAttacks.lua – Server-autoritative Ausführung aller Boss-Attacken.

	Ablauf jeder Attacke:
	  1. Formen berechnen (Kreise/Linien/Kegel/Ringe) – auf dem Server.
	  2. BossTelegraph an alle Clients: Formen + Zeitplan (ImpactAt in Serverzeit).
	     Clients zeigen Telegraph + VFX exakt synchron an.
	  3. Nach Ablauf: Trefferprüfung auf dem Server (XZ-Ebene + Höhenprüfung),
	     Schaden per Humanoid:TakeDamage (respektiert ForceFields), Knockback/
	     Verlangsamung/Wurzeln.
	Jede Attacke trifft jeden Spieler höchstens einmal pro Treffer-Ereignis.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)

local BossAttacks = {}

local PLAYER_RADIUS = 1.6

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function now(): number
	return workspace:GetServerTimeNow()
end

-- Alle lebenden Spieler im Arena-Umkreis
function BossAttacks.PlayersNear(center: Vector3, radius: number)
	local list = {}
	for _, player in ipairs(Players:GetPlayers()) do
		local char = player.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if hrp and hum and hum.Health > 0 and (flat(hrp.Position) - flat(center)).Magnitude <= radius then
			table.insert(list, { Player = player, Root = hrp, Humanoid = hum })
		end
	end
	return list
end

local function inCircle(pos: Vector3, center: Vector3, radius: number, maxAbove: number?): boolean
	if pos.Y - center.Y > (maxAbove or 12) then
		return false
	end
	return (flat(pos) - flat(center)).Magnitude <= radius + PLAYER_RADIUS
end

local function inRing(pos: Vector3, center: Vector3, inner: number, outer: number): boolean
	if pos.Y - center.Y > 5 then -- Springen über Ringwellen ist erlaubt!
		return false
	end
	local d = (flat(pos) - flat(center)).Magnitude
	return d >= inner - PLAYER_RADIUS and d <= outer + PLAYER_RADIUS
end

local function inLine(pos: Vector3, origin: Vector3, dir: Vector3, length: number, width: number): boolean
	local rel = flat(pos) - flat(origin)
	local along = rel:Dot(dir)
	if along < -PLAYER_RADIUS or along > length + PLAYER_RADIUS then
		return false
	end
	local side = (rel - dir * along).Magnitude
	return side <= width / 2 + PLAYER_RADIUS and pos.Y - origin.Y < 12
end

local function inCone(pos: Vector3, origin: Vector3, dir: Vector3, angleDeg: number, range: number): boolean
	local rel = flat(pos) - flat(origin)
	local dist = rel.Magnitude
	if dist > range + PLAYER_RADIUS or pos.Y - origin.Y > 12 then
		return false
	end
	if dist < 3 then
		return true
	end
	local angle = math.deg(math.acos(math.clamp(rel.Unit:Dot(dir), -1, 1)))
	return angle <= angleDeg / 2
end

-- Schaden + Effekte auf einen Spieler
function BossAttacks.Hit(ctx, target, damage: number, attack, extra: { [string]: any }?)
	local hum: Humanoid = target.Humanoid
	if hum.Health <= 0 then
		return
	end
	local scaled = damage * (ctx.DamageMultiplier or 1)
	local hostHit = (_G :: any).RiftSpielerTreffer
	if type(hostHit) == "function" then
		-- Hauptspiel: Ausweichen/Schild/Admin-Schutz eures Kampfsystems respektieren
		local ok = pcall(hostHit, target.Player, hum, scaled)
		if not ok then
			hum:TakeDamage(scaled)
		end
	else
		hum:TakeDamage(scaled)
	end
	ctx.OnPlayerHit(target.Player, scaled)
	local e = extra or {}
	if attack.Knockback and attack.Knockback > 0 then
		local away = flat(target.Root.Position - (e.From or ctx.Root.Position))
		away = away.Magnitude > 0.1 and away.Unit or Vector3.new(0, 0, 1)
		Net.Event("Knockback"):FireClient(target.Player, { Velocity = away * attack.Knockback + Vector3.new(0, attack.Knockback * 0.45, 0) })
	end
	if attack.Slow then
		BossAttacks.ApplyMoveModifier(hum, attack.Slow, attack.SlowTime or 2)
	end
	if attack.Root and attack.Root > 0 then
		BossAttacks.ApplyMoveModifier(hum, 0, attack.Root)
	end
	if attack.Burn then
		task.spawn(function()
			for _ = 1, 3 do
				task.wait(0.6)
				if hum.Health > 0 then
					hum:TakeDamage(4)
				end
			end
		end)
	end
end

-- Temporäre Bewegungs-Modifikatoren, stapelsicher (stellt Original wieder her)
local modifiers: { [Humanoid]: { base: number, until_: number, factor: number } } = {}
function BossAttacks.ApplyMoveModifier(hum: Humanoid, factor: number, duration: number)
	local entry = modifiers[hum]
	if not entry then
		entry = { base = hum.WalkSpeed, until_ = 0, factor = 1 }
		modifiers[hum] = entry
	end
	entry.factor = math.min(entry.factor, factor)
	entry.until_ = math.max(entry.until_, os.clock() + duration)
	hum.WalkSpeed = entry.base * entry.factor
	task.delay(duration + 0.05, function()
		local current = modifiers[hum]
		if current and os.clock() >= current.until_ then
			if hum.Parent then
				hum.WalkSpeed = current.base
			end
			modifiers[hum] = nil
		end
	end)
end

local function fire(ctx, attack, payload)
	payload.BossId = ctx.Config.Id
	payload.AttackId = attack.Id
	payload.AttackName = attack.Name
	payload.Kind = attack.Kind
	payload.Color = attack.Color
	payload.Telegraph = attack.Telegraph
	payload.Fx = attack.Fx
	payload.Accent = attack.Accent
	payload.ImpactAt = payload.ImpactAt or (now() + attack.Telegraph)
	payload.Boss = ctx.Model
	Net.Event("BossTelegraph"):FireAllClients(payload)
end

local function pickTargets(ctx, count: number)
	local targets = ctx.Targets()
	local picked = {}
	for i = 1, math.min(count, #targets) do
		table.insert(picked, targets[i])
	end
	return picked, targets
end

local function faceTarget(ctx, pos: Vector3)
	local root = ctx.Root
	local look = flat(pos - root.Position)
	if look.Magnitude > 0.5 then
		ctx.FaceDirection(look.Unit)
	end
end

----------------------------------------------------------------------------
-- Attacken-Implementierungen
----------------------------------------------------------------------------
local Kinds = {}

function Kinds.Slam(ctx, a)
	local dir = ctx.Root.CFrame.LookVector
	local center = ctx.GroundAt(ctx.Root.Position + flat(dir) * (a.Offset or 8))
	fire(ctx, a, { Shapes = { { Kind = "Circle", Center = center, Radius = a.Radius } } })
	task.wait(a.Telegraph)
	for _, t in ipairs(ctx.Targets()) do
		if inCircle(t.Root.Position, center, a.Radius) then
			BossAttacks.Hit(ctx, t, a.Damage, a, { From = center })
		end
	end
end

function Kinds.Cone(ctx, a)
	local targets = ctx.Targets()
	if targets[1] then
		faceTarget(ctx, targets[1].Root.Position)
	end
	task.wait(0.1)
	local origin = ctx.GroundAt(ctx.Root.Position)
	local dir = flat(ctx.Root.CFrame.LookVector).Unit
	local hits = a.Hits or 1
	fire(ctx, a, { Shapes = { { Kind = "Cone", Origin = origin, Direction = dir, Angle = a.Angle, Range = a.Range } }, Hits = hits, HitGap = a.HitGap })
	task.wait(a.Telegraph)
	for h = 1, hits do
		for _, t in ipairs(ctx.Targets()) do
			if inCone(t.Root.Position, origin, dir, a.Angle, a.Range) then
				BossAttacks.Hit(ctx, t, a.Damage, a, { From = origin })
			end
		end
		if h < hits then
			task.wait(a.HitGap or 0.4)
		end
	end
end

-- Atem/Strahl aus einem benannten Teil des Bosses (Maul, Drachenkopf):
-- Kegel vor dem Boss, Schaden in Ticks über die Dauer
function Kinds.Breath(ctx, a)
	local targets = ctx.Targets()
	if targets[1] then
		faceTarget(ctx, targets[1].Root.Position)
	end
	task.wait(0.15)
	local origin = ctx.GroundAt(ctx.Root.Position)
	local dir = flat(ctx.Root.CFrame.LookVector).Unit
	fire(ctx, a, {
		Shapes = { { Kind = "Cone", Origin = origin, Direction = dir, Angle = a.Angle, Range = a.Range } },
		Duration = a.Duration, Source = a.Source, Burn = a.Burn,
	})
	task.wait(a.Telegraph)
	local t0 = os.clock()
	local hitAt = {}
	while os.clock() - t0 < a.Duration and ctx.Alive() do
		for _, t in ipairs(ctx.Targets()) do
			if inCone(t.Root.Position, origin, dir, a.Angle, a.Range) and (hitAt[t.Player] or 0) <= os.clock() then
				hitAt[t.Player] = os.clock() + (a.TickRate or 0.25)
				BossAttacks.Hit(ctx, t, a.TickDamage, a, { From = origin })
			end
		end
		task.wait(0.05)
	end
end

function Kinds.RingWave(ctx, a)
	local center = ctx.GroundAt(ctx.Root.Position)
	local shapes = {}
	for i = 1, a.Waves do
		local inner = a.StartRadius + (i - 1) * a.WaveStep
		table.insert(shapes, { Kind = "Ring", Center = center, Inner = inner, Outer = inner + a.RingWidth, Delay = (i - 1) * a.WaveGap })
	end
	fire(ctx, a, { Shapes = shapes })
	task.wait(a.Telegraph)
	for i, shape in ipairs(shapes) do
		if i > 1 then
			task.wait(a.WaveGap)
		end
		for _, t in ipairs(ctx.Targets()) do
			if inRing(t.Root.Position, center, shape.Inner, shape.Outer) then
				BossAttacks.Hit(ctx, t, a.Damage, a, { From = center })
			end
		end
	end
end

function Kinds.Meteors(ctx, a)
	local _, targets = pickTargets(ctx, 99)
	local shapes = {}
	local rng = ctx.Rng
	for i = 1, a.Count do
		local anchor = (targets[((i - 1) % math.max(1, #targets)) + 1] or { Root = ctx.Root }).Root.Position
		local offset = i <= #targets and Vector3.zero or Vector3.new(rng:NextNumber(-a.Spread, a.Spread), 0, rng:NextNumber(-a.Spread, a.Spread))
		local center = ctx.GroundAt(anchor + offset)
		table.insert(shapes, { Kind = "Circle", Center = center, Radius = a.Radius, Delay = (i - 1) * 0.07 })
	end
	fire(ctx, a, { Shapes = shapes, Burn = a.Burn })
	task.wait(a.Telegraph)
	local hitOnce = {}
	for _, shape in ipairs(shapes) do
		for _, t in ipairs(ctx.Targets()) do
			if not hitOnce[t.Player] and inCircle(t.Root.Position, shape.Center, shape.Radius) then
				hitOnce[t.Player] = true
				BossAttacks.Hit(ctx, t, a.Damage, a, { From = shape.Center })
			end
		end
	end
end

function Kinds.Cloud(ctx, a)
	local picked = pickTargets(ctx, a.Count)
	local shapes = {}
	for _, t in ipairs(picked) do
		table.insert(shapes, { Kind = "Circle", Center = ctx.GroundAt(t.Root.Position), Radius = a.Radius })
	end
	if #shapes == 0 then
		table.insert(shapes, { Kind = "Circle", Center = ctx.GroundAt(ctx.Root.Position), Radius = a.Radius })
	end
	fire(ctx, a, { Shapes = shapes, Duration = a.Duration })
	task.wait(a.Telegraph)
	local endTime = os.clock() + a.Duration
	while os.clock() < endTime and ctx.Alive() do
		for _, shape in ipairs(shapes) do
			for _, t in ipairs(ctx.Targets()) do
				if inCircle(t.Root.Position, shape.Center, shape.Radius, 20) then
					BossAttacks.Hit(ctx, t, a.TickDamage, { Id = a.Id })
				end
			end
		end
		task.wait(a.TickRate)
	end
end

function Kinds.Roots(ctx, a)
	local targets = ctx.Targets()
	local shapes = {}
	for _, t in ipairs(targets) do
		table.insert(shapes, { Kind = "Circle", Center = ctx.GroundAt(t.Root.Position), Radius = a.Radius })
	end
	for _ = 1, (a.Extra or 0) do
		local p = ctx.Home.Position + Vector3.new(ctx.Rng:NextNumber(-30, 30), 0, ctx.Rng:NextNumber(-30, 30))
		table.insert(shapes, { Kind = "Circle", Center = ctx.GroundAt(p), Radius = a.Radius })
	end
	fire(ctx, a, { Shapes = shapes })
	task.wait(a.Telegraph)
	local hitOnce = {}
	for _, shape in ipairs(shapes) do
		for _, t in ipairs(ctx.Targets()) do
			if not hitOnce[t.Player] and inCircle(t.Root.Position, shape.Center, shape.Radius) then
				hitOnce[t.Player] = true
				BossAttacks.Hit(ctx, t, a.Damage, a, { From = shape.Center })
			end
		end
	end
end

function Kinds.Charge(ctx, a)
	local targets = ctx.Targets()
	local root = ctx.Root
	local aim = targets[1] and targets[1].Root.Position or (root.Position + root.CFrame.LookVector * a.Length)
	local dir = flat(aim - root.Position)
	dir = dir.Magnitude > 0.1 and dir.Unit or flat(root.CFrame.LookVector).Unit
	faceTarget(ctx, root.Position + dir * 10)
	-- an der Arena-Grenze kürzen
	local length = a.Length
	local origin = ctx.GroundAt(root.Position)
	for step = a.Length, 10, -5 do
		local p = origin + dir * step
		if (flat(p) - flat(ctx.Home.Position)).Magnitude <= ctx.Config.ArenaRadius then
			length = step
			break
		end
	end
	fire(ctx, a, { Shapes = { { Kind = "Line", Origin = origin, Direction = dir, Length = length, Width = a.Width } } })
	task.wait(a.Telegraph)
	-- lang genug, dass man die Laufbewegung sieht (vorher 0.55 s = wie ein geworfener Stein)
	local dashTime = a.DashTime or 0.95
	ctx.DashTo(origin + dir * length, dashTime)
	local hit = {}
	local t0 = os.clock()
	while os.clock() - t0 < dashTime + 0.1 do
		for _, t in ipairs(ctx.Targets()) do
			if not hit[t.Player] and (flat(t.Root.Position) - flat(root.Position)).Magnitude <= a.Width / 2 + 4 then
				hit[t.Player] = true
				BossAttacks.Hit(ctx, t, a.Damage, a, { From = root.Position - dir * 4 })
			end
		end
		task.wait(0.05)
	end
end

function Kinds.Projectile(ctx, a)
	local targets = ctx.Targets()
	local root = ctx.Root
	local aim = targets[1] and targets[1].Root.Position or root.Position + root.CFrame.LookVector * 20
	faceTarget(ctx, aim)
	local origin = ctx.GroundAt(root.Position)
	local base = flat(aim - root.Position)
	base = base.Magnitude > 0.1 and base.Unit or flat(root.CFrame.LookVector).Unit
	local shapes = {}
	local spread = 18
	for i = 1, a.Count do
		local ang = math.rad((i - (a.Count + 1) / 2) * spread)
		local dir = (CFrame.Angles(0, ang, 0) * base).Unit
		table.insert(shapes, { Kind = "Line", Origin = origin, Direction = dir, Length = a.Range, Width = a.Width })
	end
	fire(ctx, a, { Shapes = shapes })
	task.wait(a.Telegraph)
	local hit = {}
	for _, shape in ipairs(shapes) do
		for _, t in ipairs(ctx.Targets()) do
			if not hit[t.Player] and inLine(t.Root.Position, shape.Origin, shape.Direction, shape.Length, shape.Width) then
				hit[t.Player] = true
				BossAttacks.Hit(ctx, t, a.Damage, a, { From = origin })
			end
		end
	end
end

function Kinds.Leap(ctx, a)
	local targets = ctx.Targets()
	local landing = targets[1] and targets[1].Root.Position or ctx.Home.Position
	-- Landepunkt innerhalb der Arena halten
	local rel = flat(landing - ctx.Home.Position)
	if rel.Magnitude > ctx.Config.ArenaRadius - 10 then
		landing = ctx.Home.Position + rel.Unit * (ctx.Config.ArenaRadius - 10)
	end
	local center = ctx.GroundAt(landing)
	faceTarget(ctx, center)
	fire(ctx, a, { Shapes = { { Kind = "Circle", Center = center, Radius = a.Radius } } })
	task.wait(a.Telegraph * 0.45)
	ctx.LeapTo(center, a.Telegraph * 0.55)
	for _, t in ipairs(ctx.Targets()) do
		if inCircle(t.Root.Position, center, a.Radius) then
			BossAttacks.Hit(ctx, t, a.Damage, a, { From = center })
		end
	end
end

function Kinds.Beams(ctx, a)
	local center = ctx.GroundAt(ctx.Root.Position)
	local startAngle = ctx.Rng:NextNumber(0, 360)
	local direction = ctx.Rng:NextInteger(0, 1) == 0 and -1 or 1
	fire(ctx, a, {
		Shapes = { { Kind = "Circle", Center = center, Radius = 6 } },
		Beams = a.Beams, Range = a.Range, Width = a.Width, Duration = a.Duration,
		RotSpeed = a.RotSpeed * direction, StartAngle = startAngle, Center = center,
	})
	task.wait(a.Telegraph)
	local t0 = os.clock()
	while os.clock() - t0 < a.Duration and ctx.Alive() do
		local elapsed = os.clock() - t0
		for _, t in ipairs(ctx.Targets()) do
			local rel = flat(t.Root.Position - center)
			local dist = rel.Magnitude
			if dist <= a.Range and dist > 1 and t.Root.Position.Y - center.Y < 10 then
				local playerAngle = math.deg(math.atan2(rel.Z, rel.X))
				for i = 0, a.Beams - 1 do
					local beamAngle = startAngle + a.RotSpeed * direction * elapsed + i * (360 / a.Beams)
					local diff = math.abs(((playerAngle - beamAngle + 180) % 360) - 180)
					local halfWidthDeg = math.deg(math.atan2(a.Width / 2 + PLAYER_RADIUS, dist))
					if diff <= halfWidthDeg then
						BossAttacks.Hit(ctx, t, a.TickDamage, { Id = a.Id })
						break
					end
				end
			end
		end
		task.wait(a.TickRate)
	end
end

function Kinds.Spikes(ctx, a)
	local targets = ctx.Targets()
	local origin = ctx.GroundAt(ctx.Root.Position)
	local baseDir = targets[1] and flat(targets[1].Root.Position - origin) or flat(ctx.Root.CFrame.LookVector)
	baseDir = baseDir.Magnitude > 0.1 and baseDir.Unit or Vector3.new(0, 0, -1)
	faceTarget(ctx, origin + baseDir * 10)
	local shapes = {}
	local spreadDeg = a.Lines > 1 and math.min(140, 30 * (a.Lines - 1)) or 0
	for l = 1, a.Lines do
		local ang = a.Lines == 1 and 0 or math.rad(-spreadDeg / 2 + (l - 1) * spreadDeg / (a.Lines - 1))
		local dir = (CFrame.Angles(0, ang, 0) * baseDir).Unit
		for s = 1, a.Steps do
			local pos = origin + dir * (6 + s * a.StepDistance)
			table.insert(shapes, { Kind = "Circle", Center = ctx.GroundAt(pos), Radius = a.Radius, Delay = s * a.StepDelay })
		end
	end
	fire(ctx, a, { Shapes = shapes })
	task.wait(a.Telegraph)
	local hit = {}
	local maxDelay = a.Steps * a.StepDelay
	local t0 = os.clock()
	while os.clock() - t0 <= maxDelay + 0.05 do
		local elapsed = os.clock() - t0
		for _, shape in ipairs(shapes) do
			if not shape.Done and elapsed >= shape.Delay then
				shape.Done = true
				for _, t in ipairs(ctx.Targets()) do
					if not hit[t.Player] and inCircle(t.Root.Position, shape.Center, shape.Radius) then
						hit[t.Player] = true
						BossAttacks.Hit(ctx, t, a.Damage, a, { From = shape.Center })
					end
				end
			end
		end
		task.wait(0.03)
	end
end

function Kinds.Vortex(ctx, a)
	local center = ctx.GroundAt(ctx.Root.Position)
	fire(ctx, a, { Shapes = { { Kind = "Circle", Center = center, Radius = a.Radius } }, Duration = a.Duration })
	task.wait(a.Telegraph)
	local t0 = os.clock()
	while os.clock() - t0 < a.Duration and ctx.Alive() do
		for _, t in ipairs(ctx.Targets()) do
			local rel = flat(center - t.Root.Position)
			local dist = rel.Magnitude
			if dist <= a.Radius and dist > 2 then
				Net.Event("Knockback"):FireClient(t.Player, { Velocity = rel.Unit * a.Pull, Pull = true })
				if dist <= a.Radius * 0.3 then
					BossAttacks.Hit(ctx, t, a.TickDamage * 2, { Id = a.Id })
				else
					BossAttacks.Hit(ctx, t, a.TickDamage * 0.5, { Id = a.Id })
				end
			end
		end
		task.wait(a.TickRate)
	end
end

BossAttacks.Kinds = Kinds

function BossAttacks.Execute(ctx, attack)
	local fn = Kinds[attack.Kind]
	if not fn then
		warn("[BossAttacks] Unbekannte Attacke:", attack.Kind)
		return
	end
	local ok, err = pcall(fn, ctx, attack)
	if not ok then
		warn("[BossAttacks] Fehler in", attack.Id, err)
	end
end

return BossAttacks
