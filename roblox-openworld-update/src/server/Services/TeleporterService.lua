--[[
	TeleporterService.lua – Stabile Teleporter für ALLE Teleporter des Spiels.

	FIX „Spieler wird direkt wieder in die Lobby geworfen“. Ursachen + Lösung:
	  1) StreamingEnabled: Ziel war beim Teleport noch nicht geladen -> Spieler fiel
	     durch die Welt, starb und respawnte in der Lobby.
	     -> RequestStreamAroundAsync + Wurzel verankert, bis der Client meldet,
	        dass der Boden unter ihm geladen ist (Server/Client-Synchronisation).
	  2) Touched feuerte mehrfach / Ankunftspunkt lag in einer anderen Teleport-
	     Zone (z. B. Rückkehr-Portal) -> Ping-Pong.
	     -> Pro-Spieler-Sperre (Debounce), 3 s Teleport-Schutz nach Ankunft,
	        Ankunftspunkt wird automatisch aus allen Zonen herausgeschoben.
	  3) Tod kurz nach dem Teleport -> Respawn in der Lobby.
	     -> RespawnLocation wird auf den Ziel-Spawn gesetzt (falls vorhanden).

	Alte Teleporter anbinden: Part taggen mit "Teleporter" und Attribute setzen:
	  Destination = "<Anchor-Name in WorldAnchors>"  ODER  PlaceId = 123
	  optional Label = "Text", SpawnName = "<SpawnLocation-Name>"
	(Alte Teleport-Skripte dieser Parts bitte deaktivieren – sonst greifen beide.)
]]

local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TeleportService = game:GetService("TeleportService")

local Net = require(ReplicatedStorage.Shared.Net)
local Anchors = require(script.Parent.Parent.Util.Anchors)

local TeleporterService = {}

local IMMUNITY = 3.0
local GROUND_TIMEOUT = 4.0

local zones: { [BasePart]: { [string]: any } } = {}
local locks: { [Player]: boolean } = {}
local immuneUntil: { [Player]: number } = {}
local pendingAcks: { [Player]: { Token: string, Done: boolean } } = {}
local JUMP_DISTANCE = 120
local lastPos: { [Player]: Vector3 } = {}
local guardArrival: { [Player]: { Pos: Vector3, Until: number } } = {}

local function insideZone(pos: Vector3, zone: BasePart, margin: number): boolean
	local rel = zone.CFrame:PointToObjectSpace(pos)
	local half = zone.Size / 2 + Vector3.new(margin, margin, margin)
	return math.abs(rel.X) <= half.X and math.abs(rel.Y) <= half.Y + 6 and math.abs(rel.Z) <= half.Z
end

-- Ankunftspunkt aus allen Teleport-Zonen herausschieben
local function safeArrival(target: CFrame): CFrame
	local pos = target.Position
	for _ = 1, 6 do
		local blocked = nil
		for zone in pairs(zones) do
			if zone.Parent and insideZone(pos, zone, 5) then
				blocked = zone
				break
			end
		end
		if not blocked then
			break
		end
		local away = Vector3.new(pos.X - blocked.Position.X, 0, pos.Z - blocked.Position.Z)
		if away.Magnitude < 0.5 then
			away = -blocked.CFrame.LookVector
		end
		pos += away.Unit * (math.max(blocked.Size.X, blocked.Size.Z) / 2 + 8)
	end
	return CFrame.new(pos) * target.Rotation
end

local function resolveDestination(dest): (CFrame?, string?)
	if dest.Type == "Anchor" then
		local anchor = Anchors.Get(dest.Name)
		if not anchor then
			return nil, "Ziel '" .. tostring(dest.Name) .. "' fehlt in WorldAnchors."
		end
		return anchor.CFrame, nil
	elseif dest.Type == "Position" then
		local ground = Anchors.GroundAt(dest.Position.X, dest.Position.Z)
		return CFrame.new(ground + Vector3.new(0, 3, 0)), nil
	elseif dest.Type == "CFrame" then
		return dest.CFrame, nil
	end
	return nil, "Unbekannter Zieltyp."
end

local function teleportToPlace(player: Player, placeId: number)
	for attempt = 1, 3 do
		local ok, err = pcall(function()
			TeleportService:TeleportAsync(placeId, { player })
		end)
		if ok then
			return true
		end
		warn("[Teleporter] TeleportAsync fehlgeschlagen:", attempt, err)
		task.wait(attempt)
	end
	return false
end

function TeleporterService.Teleport(player: Player, dest, info: { [string]: any }?)
	if locks[player] then
		return false
	end
	if (immuneUntil[player] or 0) > os.clock() then
		return false
	end
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hrp or not hum or hum.Health <= 0 then
		return false
	end
	locks[player] = true
	local i = info or {}

	if dest.Type == "Place" then
		Net.Event("TeleportBegin"):FireClient(player, { Label = i.Label, Color = i.Color, External = true })
		local ok = teleportToPlace(player, dest.PlaceId)
		if not ok then
			Net.Event("TeleportArrived"):FireClient(player, { Failed = true })
			Net.Event("Notify"):FireClient(player, { Text = "Teleport fehlgeschlagen – bitte erneut versuchen.", Color = Color3.fromRGB(255, 90, 90) })
			immuneUntil[player] = os.clock() + IMMUNITY
		end
		locks[player] = nil
		return ok
	end

	local target, err = resolveDestination(dest)
	if not target then
		warn("[Teleporter]", err)
		locks[player] = nil
		return false
	end
	target = safeArrival(target)
	local token = HttpService:GenerateGUID(false)
	pendingAcks[player] = { Token = token, Done = false }

	Net.Event("TeleportBegin"):FireClient(player, { Label = i.Label, Color = i.Color, Target = target.Position, Token = token })
	task.wait(0.35) -- Einblendung

	pcall(function()
		player:RequestStreamAroundAsync(target.Position, 6)
	end)
	if not hrp.Parent or hum.Health <= 0 then
		locks[player] = nil
		pendingAcks[player] = nil
		return false
	end
	hrp.Anchored = true
	hrp.AssemblyLinearVelocity = Vector3.zero
	char:PivotTo(target + Vector3.new(0, 3, 0))
	lastPos[player] = (target + Vector3.new(0, 3, 0)).Position

	-- warten, bis der Client den Boden geladen hat
	local deadline = os.clock() + GROUND_TIMEOUT
	while os.clock() < deadline and pendingAcks[player] and not pendingAcks[player].Done do
		task.wait(0.05)
	end
	pendingAcks[player] = nil
	if hrp.Parent then
		hrp.Anchored = false
	end
	immuneUntil[player] = os.clock() + IMMUNITY
	guardArrival[player] = { Pos = target.Position + Vector3.new(0, 3, 0), Until = os.clock() + 8 }
	player:SetAttribute("TeleportImmune", true)
	task.delay(IMMUNITY, function()
		if player.Parent then
			player:SetAttribute("TeleportImmune", nil)
		end
	end)
	if i.SpawnName then
		local spawn = workspace:FindFirstChild(i.SpawnName, true)
		if spawn and spawn:IsA("SpawnLocation") then
			player.RespawnLocation = spawn
		end
	end
	Net.Event("TeleportArrived"):FireClient(player, { Label = i.Label })
	locks[player] = nil
	return true
end

--[[
	Registriert ein Teleport-Zonen-Part.
	dest = { Type = "Anchor"|"Position"|"CFrame"|"Place", ... }
]]
function TeleporterService.Register(zone: BasePart, dest, info: { [string]: any }?)
	zone.CanTouch = true
	zones[zone] = { Dest = dest, Info = info }
	zone.Touched:Connect(function(hit)
		local char = hit.Parent
		local player = char and Players:GetPlayerFromCharacter(char)
		if not player and char and char.Parent then
			player = Players:GetPlayerFromCharacter(char.Parent) -- Accessoires
		end
		if not player or locks[player] or (immuneUntil[player] or 0) > os.clock() then
			return
		end
		local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		-- nur auslösen, wenn der Spieler wirklich IN der Zone steht (keine Streif-Treffer)
		if not hrp or not insideZone(hrp.Position, zone, 1.5) then
			return
		end
		task.spawn(TeleporterService.Teleport, player, dest, info)
	end)
	zone.Destroying:Connect(function()
		zones[zone] = nil
	end)
end

local function registerTagged(part: Instance)
	if not part:IsA("BasePart") or zones[part] then
		return
	end
	local placeId = part:GetAttribute("PlaceId")
	local destName = part:GetAttribute("Destination")
	local dest
	if type(placeId) == "number" and placeId > 0 then
		dest = { Type = "Place", PlaceId = placeId }
	elseif type(destName) == "string" then
		dest = { Type = "Anchor", Name = destName }
	else
		warn("[Teleporter] Getaggtes Part ohne Destination/PlaceId:", part:GetFullName())
		return
	end
	TeleporterService.Register(part, dest, { Label = part:GetAttribute("Label"), SpawnName = part:GetAttribute("SpawnName") })
end


----------------------------------------------------------------------------
-- TELEPORT-GUARD: sichert auch eure ALTEN Teleporter ab, ohne sie umzubauen.
-- Erkennt jeden Sprung des Charakters (> 120 Studs in einem Frame, egal welches
-- Skript ihn ausgelöst hat), verankert den Spieler am Ankunftsort, lädt die Welt
-- dort (Streaming) und gibt ihn erst frei, wenn der Client Boden meldet.
-- Fällt der Spieler danach trotzdem in die Tiefe, wird er zurückgesetzt,
-- statt zu sterben und in der Lobby zu respawnen.
----------------------------------------------------------------------------

local function guardTeleport(player: Player, hrp: BasePart, arrival: Vector3, isRecovery: boolean?)
	if locks[player] then
		return
	end
	locks[player] = true
	local token = HttpService:GenerateGUID(false)
	pendingAcks[player] = { Token = token, Done = false }
	hrp.Anchored = true
	hrp.AssemblyLinearVelocity = Vector3.zero
	Net.Event("TeleportBegin"):FireClient(player, { Target = arrival, Token = token, Silent = true })
	pcall(function()
		player:RequestStreamAroundAsync(arrival, 6)
	end)
	local deadline = os.clock() + GROUND_TIMEOUT
	while os.clock() < deadline and pendingAcks[player] and not pendingAcks[player].Done do
		task.wait(0.05)
	end
	pendingAcks[player] = nil
	if hrp.Parent then
		hrp.Anchored = false
	end
	immuneUntil[player] = os.clock() + IMMUNITY
	if not isRecovery then
		guardArrival[player] = { Pos = arrival, Until = os.clock() + 8 }
	end
	Net.Event("TeleportArrived"):FireClient(player, { Silent = true })
	locks[player] = nil
end

local function guardStep()
	local voidY = workspace.FallenPartsDestroyHeight
	for _, player in ipairs(Players:GetPlayers()) do
		local char = player.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if hrp and hum and hum.Health > 0 then
			local pos = hrp.Position
			local prev = lastPos[player]
			lastPos[player] = pos
			if prev and not locks[player] and not hrp.Anchored and (pos - prev).Magnitude > JUMP_DISTANCE then
				task.spawn(guardTeleport, player, hrp, pos)
			end
			-- Absturz kurz nach einem Teleport abfangen
			local arrival = guardArrival[player]
			if arrival and os.clock() < arrival.Until and pos.Y < math.min(arrival.Pos.Y - 60, voidY + 80) then
				-- nur EIN Rettungsversuch pro Teleport (kein Endlos-Zurücksetzen)
				guardArrival[player] = nil
				hrp.AssemblyLinearVelocity = Vector3.zero
				char:PivotTo(CFrame.new(arrival.Pos + Vector3.new(0, 4, 0)))
				lastPos[player] = arrival.Pos + Vector3.new(0, 4, 0)
				task.spawn(guardTeleport, player, hrp, arrival.Pos + Vector3.new(0, 4, 0), true)
			end
		else
			lastPos[player] = nil
		end
	end
end

function TeleporterService.Init()
	Net.Event("TeleportGroundReady").OnServerEvent:Connect(function(player, token)
		local pending = pendingAcks[player]
		if pending and type(token) == "string" and pending.Token == token then
			pending.Done = true
		end
	end)
	Players.PlayerRemoving:Connect(function(p)
		locks[p] = nil
		immuneUntil[p] = nil
		pendingAcks[p] = nil
		lastPos[p] = nil
		guardArrival[p] = nil
	end)
	game:GetService("RunService").Heartbeat:Connect(guardStep)
	-- Respawn-Schutz: wer innerhalb der Schutzzeit stirbt, wird nicht erneut teleportiert
	local function onPlayer(player: Player)
		player.CharacterAdded:Connect(function()
			immuneUntil[player] = os.clock() + IMMUNITY
			lastPos[player] = nil
			guardArrival[player] = nil
		end)
	end
	Players.PlayerAdded:Connect(onPlayer)
	for _, p in ipairs(Players:GetPlayers()) do
		onPlayer(p)
	end
	for _, part in ipairs(CollectionService:GetTagged("Teleporter")) do
		registerTagged(part)
	end
	CollectionService:GetInstanceAddedSignal("Teleporter"):Connect(registerTagged)
end

return TeleporterService
