--[[
	PvPRequestService.lua – Herausforderungen zwischen Spielern (überarbeitet).
	  * Jeder Charakter bekommt einen ProximityPrompt „PvP anfragen“.
	  * Zustände: Pending -> Accepted | Declined | Expired | Cancelled | Busy
	  * Validierung: kein Selbst-Request, max. 1 offene ausgehende Anfrage,
	    Ziel nicht schon in einer Anfrage, 8 s Cooldown pro Paar, Ablauf 15 s.
	  * Bei Annahme: BindableEvent ServerStorage/PvPEvents/MatchAccepted(a, b)
	    -> dort euer bestehendes PvP-System starten.
]]

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local Ranks = require(ReplicatedStorage.Shared.Config.Ranks)
local PlayerData = require(script.Parent.PlayerData)
local RateLimiter = require(script.Parent.Parent.Util.RateLimiter)

local PvPRequestService = {}

local EXPIRE = 15
local PAIR_COOLDOWN = 8

local requests: { [string]: { [string]: any } } = {}
local outgoing: { [Player]: string } = {}
local incoming: { [Player]: string } = {}
local pairCooldown: { [string]: number } = {}
local limiter = RateLimiter.new(3, 0.5)

local matchAccepted: BindableEvent

local function pairKey(a: Player, b: Player)
	return a.UserId < b.UserId and (a.UserId .. "_" .. b.UserId) or (b.UserId .. "_" .. a.UserId)
end

local function tierOf(player: Player)
	local profile = PlayerData.Get(player)
	return profile and Ranks.GetTierForPoints(profile.RankPoints).Id or "Bronze"
end

local function close(id: string, status: string)
	local req = requests[id]
	if not req then
		return
	end
	requests[id] = nil
	if outgoing[req.From] == id then
		outgoing[req.From] = nil
	end
	if incoming[req.To] == id then
		incoming[req.To] = nil
	end
	local payload = { Id = id, Status = status, FromName = req.From.DisplayName, ToName = req.To.DisplayName, FromUserId = req.From.UserId, ToUserId = req.To.UserId }
	if req.From.Parent then
		Net.Event("PvPRequestState"):FireClient(req.From, payload)
	end
	if req.To.Parent then
		Net.Event("PvPRequestState"):FireClient(req.To, payload)
	end
	if status == "Accepted" then
		matchAccepted:Fire(req.From, req.To)
	end
end

function PvPRequestService.Send(from: Player, to: Player)
	if from == to or not to.Parent then
		return
	end
	if not limiter:Allow(from) then
		return
	end
	local function deny(text)
		Net.Event("PvPRequestState"):FireClient(from, { Status = "Denied", Text = text, ToName = to.DisplayName })
	end
	if outgoing[from] then
		return deny("Du hast bereits eine offene Anfrage.")
	end
	if incoming[to] or outgoing[to] then
		return deny(to.DisplayName .. " ist gerade beschäftigt.")
	end
	if to:GetAttribute("InPvP") or from:GetAttribute("InPvP") then
		return deny("Einer von euch ist bereits im Kampf.")
	end
	local key = pairKey(from, to)
	if (pairCooldown[key] or 0) > os.clock() then
		return deny("Bitte kurz warten, bevor du erneut herausforderst.")
	end
	pairCooldown[key] = os.clock() + PAIR_COOLDOWN
	local id = HttpService:GenerateGUID(false)
	local expiresAt = workspace:GetServerTimeNow() + EXPIRE
	requests[id] = { From = from, To = to, Expires = expiresAt }
	outgoing[from] = id
	incoming[to] = id
	Net.Event("PvPRequestIncoming"):FireClient(to, {
		Id = id, FromUserId = from.UserId, FromName = from.DisplayName, FromTier = tierOf(from), ExpiresAt = expiresAt, Duration = EXPIRE,
	})
	Net.Event("PvPRequestState"):FireClient(from, { Id = id, Status = "Pending", ToName = to.DisplayName, ToUserId = to.UserId, ExpiresAt = expiresAt, Duration = EXPIRE })
	task.delay(EXPIRE, function()
		if requests[id] then
			close(id, "Expired")
		end
	end)
end

local function attachPrompt(player: Player, character: Model)
	local hrp = character:WaitForChild("HumanoidRootPart", 10)
	if not hrp then
		return
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "PvPChallenge"
	prompt.ActionText = "PvP anfragen"
	prompt.ObjectText = player.DisplayName
	prompt.KeyboardKeyCode = Enum.KeyCode.T
	prompt.HoldDuration = 0.4
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	prompt.Exclusivity = Enum.ProximityPromptExclusivity.OnePerButton
	prompt:SetAttribute("OwnerUserId", player.UserId)
	prompt.Parent = hrp
	prompt.Triggered:Connect(function(challenger)
		PvPRequestService.Send(challenger, player)
	end)
end

function PvPRequestService.Init()
	local events = ServerStorage:FindFirstChild("PvPEvents") or Instance.new("Folder")
	events.Name = "PvPEvents"
	events.Parent = ServerStorage
	matchAccepted = events:FindFirstChild("MatchAccepted") or Instance.new("BindableEvent")
	matchAccepted.Name = "MatchAccepted"
	matchAccepted.Parent = events

	Net.Event("PvPRespond").OnServerEvent:Connect(function(player, id, accept)
		if type(id) ~= "string" or type(accept) ~= "boolean" then
			return
		end
		local req = requests[id]
		if not req or req.To ~= player then
			return
		end
		if workspace:GetServerTimeNow() > req.Expires then
			close(id, "Expired")
			return
		end
		close(id, accept and "Accepted" or "Declined")
	end)
	Net.Event("PvPCancel").OnServerEvent:Connect(function(player)
		local id = outgoing[player]
		if id then
			close(id, "Cancelled")
		end
	end)

	local function onPlayer(player: Player)
		player.CharacterAdded:Connect(function(char)
			attachPrompt(player, char)
		end)
		if player.Character then
			task.spawn(attachPrompt, player, player.Character)
		end
	end
	Players.PlayerAdded:Connect(onPlayer)
	for _, p in ipairs(Players:GetPlayers()) do
		onPlayer(p)
	end
	Players.PlayerRemoving:Connect(function(player)
		for id, req in pairs(requests) do
			if req.From == player or req.To == player then
				close(id, "Cancelled")
			end
		end
	end)
end

return PvPRequestService
