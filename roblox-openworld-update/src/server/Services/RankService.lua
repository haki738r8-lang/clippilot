--[[
	RankService.lua – Rangberechnung (inkl. „Special“), Rang-Anzeigen,
	Aufstiegs-Events, Bestenliste (Server + global via OrderedDataStore).
]]

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local Ranks = require(ReplicatedStorage.Shared.Config.Ranks)
local PlayerData = require(script.Parent.PlayerData)
local Economy = require(script.Parent.Economy)
local RateLimiter = require(script.Parent.Parent.Util.RateLimiter)

local RankService = {}

-- Admins (UserIds), die „Special“ manuell vergeben dürfen
RankService.AdminUserIds = {}

local ordered = nil
pcall(function()
	ordered = DataStoreService:GetOrderedDataStore("RankedPoints_v1")
end)

local globalCache = { Time = 0, Entries = {} }
local limiter = RateLimiter.new(3, 0.2)

local function applyDisplay(player: Player)
	local profile = PlayerData.Get(player)
	if not profile then
		return
	end
	local tier = Ranks.GetTierForPoints(profile.RankPoints)
	if profile.ForcedSpecial then
		tier = Ranks.ById.Special
	end
	player:SetAttribute("RankTier", tier.Id)
	player:SetAttribute("RankPoints", profile.RankPoints)
	local ls = player:FindFirstChild("leaderstats")
	if not ls then
		ls = Instance.new("Folder")
		ls.Name = "leaderstats"
		ls.Parent = player
	end
	local rankValue = ls:FindFirstChild("Rang") :: StringValue?
	if not rankValue then
		rankValue = Instance.new("StringValue")
		rankValue.Name = "Rang"
		rankValue.Parent = ls
	end
	rankValue.Value = tier.Name
	return tier
end

local function onRankPointsChanged(player: Player, before: number)
	local profile = PlayerData.Get(player)
	if not profile then
		return
	end
	local oldTier = Ranks.GetTierForPoints(before)
	local newTier = applyDisplay(player)
	if newTier and newTier.Id ~= oldTier.Id then
		Net.Event("RankChanged"):FireClient(player, {
			Old = oldTier.Id,
			New = newTier.Id,
			Points = profile.RankPoints,
			Direction = newTier.Index > oldTier.Index and "Up" or "Down",
		})
		if newTier.Index > oldTier.Index then
			-- allen Spielern einen kurzen Hinweis zeigen (ab Gold)
			if newTier.Index >= 4 then
				Net.Event("Notify"):FireAllClients({
					Text = string.format("%s ist zum Rang %s aufgestiegen!", player.DisplayName, newTier.Name),
					Color = newTier.Glow, Icon = "Rank",
				})
			end
		end
	end
end

function RankService.AddPoints(player: Player, amount: number)
	Economy.AddRankPoints(player, amount)
	Economy.Push(player)
end

function RankService.GrantSpecial(admin: Player?, target: Player)
	if admin and not table.find(RankService.AdminUserIds, admin.UserId) then
		return false
	end
	local profile = PlayerData.Get(target)
	if not profile then
		return false
	end
	local special = Ranks.ById.Special
	local before = profile.RankPoints
	profile.ForcedSpecial = Ranks.SpecialAdminOnly or nil
	profile.RankPoints = math.max(profile.RankPoints, special.MinPoints)
	onRankPointsChanged(target, before)
	Economy.Push(target)
	return true
end

local function refreshGlobal()
	if not ordered or os.clock() - globalCache.Time < 120 then
		return
	end
	globalCache.Time = os.clock()
	local ok, pages = pcall(function()
		return ordered:GetSortedAsync(false, 50)
	end)
	if not ok or not pages then
		return
	end
	local entries = {}
	for rank, entry in ipairs(pages:GetCurrentPage()) do
		local userId = tonumber(string.match(entry.key, "%d+"))
		local name = "?"
		pcall(function()
			name = Players:GetNameFromUserIdAsync(userId)
		end)
		local tier = Ranks.GetTierForPoints(entry.value)
		table.insert(entries, { Rank = rank, UserId = userId, Name = name, Points = entry.value, Tier = tier.Id })
	end
	globalCache.Entries = entries
end

function RankService.Init()
	Economy.SetRankHook(onRankPointsChanged)
	PlayerData.Loaded:Connect(function(player)
		applyDisplay(player)
	end)

	Net.Function("GetLeaderboard").OnServerInvoke = function(player)
		if not limiter:Allow(player) then
			return nil
		end
		task.spawn(refreshGlobal)
		local server = {}
		for _, p in ipairs(Players:GetPlayers()) do
			local profile = PlayerData.Get(p)
			if profile then
				local tier = Ranks.GetTierForPoints(profile.RankPoints)
				table.insert(server, { UserId = p.UserId, Name = p.DisplayName, Points = profile.RankPoints, Tier = tier.Id })
			end
		end
		table.sort(server, function(a, b)
			return a.Points > b.Points
		end)
		return { Server = server, Global = globalCache.Entries }
	end

	-- globale Bestenliste regelmäßig aktualisieren
	task.spawn(function()
		while true do
			task.wait(300)
			if ordered then
				for _, p in ipairs(Players:GetPlayers()) do
					local profile = PlayerData.Get(p)
					if profile then
						pcall(function()
							ordered:SetAsync("U" .. p.UserId, profile.RankPoints)
						end)
					end
				end
			end
		end
	end)
end

return RankService
