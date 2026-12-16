--[[
	Economy.lua – Einziger Ort, an dem Währungen/XP/Items verändert werden.

	ADAPTER: Habt ihr bereits ein eigenes Währungssystem?
	  Mode = "Internal"     -> nutzt PlayerData-Profil (Standard, voll gespeichert)
	  Mode = "Leaderstats"  -> liest/schreibt player.leaderstats[<Name>] (IntValue/NumberValue),
	                           euer bestehendes Speichersystem bleibt zuständig.
	Für ein komplett eigenes Backend: GetBalance/SetBalance unten anpassen.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PlayerData = require(script.Parent.PlayerData)
local Net = require(ReplicatedStorage.Shared.Net)
local Ranks = require(ReplicatedStorage.Shared.Config.Ranks)

local Economy = {}

-- "Auto": nutzt automatisch eure vorhandenen leaderstats-Währungen (falls gefunden),
-- sonst das eigene gespeicherte Profil. Nichts einzustellen.
Economy.Mode = "Auto"
Economy.LeaderstatNames = {
	Coins = { "Coins", "Münzen", "Muenzen", "Coin", "Money", "Geld", "Cash", "Gold" },
	Gems = { "Gems", "Edelsteine", "Gem", "Diamonds", "Diamanten", "Diamantes", "Crystals", "Kristalle" },
}

local VALID_CURRENCIES = { Coins = true, Gems = true }

local rankHook: ((Player, number) -> ())? = nil
function Economy.SetRankHook(fn)
	rankHook = fn
end

local function leaderstat(player: Player, currency: string): ValueBase?
	if Economy.Mode == "Internal" then
		return nil
	end
	local ls = player:FindFirstChild("leaderstats")
	if not ls then
		return nil
	end
	local configured = Economy.LeaderstatNames[currency]
	local names: { string } = if type(configured) == "string" then { configured } elseif type(configured) == "table" then configured else { currency }
	for _, name in ipairs(names) do
		local v = ls:FindFirstChild(name)
		if v and (v:IsA("IntValue") or v:IsA("NumberValue")) then
			return v
		end
	end
	-- Groß-/Kleinschreibung ignorieren
	for _, v in ipairs(ls:GetChildren()) do
		if v:IsA("IntValue") or v:IsA("NumberValue") then
			for _, name in ipairs(names) do
				if string.lower(v.Name) == string.lower(name) then
					return v
				end
			end
		end
	end
	return nil
end

-- Brücke zum Hauptspiel: Stellt euer Server-Script _G.OpenWorldWaehrung bereit
-- (Get(player, "Coins"/"Gems") / Set(player, currency, value)), wird DAS benutzt.
-- So schreibt das Update direkt in euer gespeichertes Profil statt in leaderstats.
local function hostBridge(): any
	local b = (_G :: any).OpenWorldWaehrung
	if type(b) == "table" and type(b.Get) == "function" and type(b.Set) == "function" then
		return b
	end
	return nil
end

function Economy.GetBalance(player: Player, currency: string): number
	local bridge = hostBridge()
	if bridge then
		local ok, value = pcall(bridge.Get, player, currency)
		if ok and type(value) == "number" then
			return value
		end
	end
	local v = leaderstat(player, currency)
	if v then
		return (v :: any).Value
	end
	if Economy.Mode == "Leaderstats" then
		return 0
	end
	local profile = PlayerData.Get(player)
	return profile and profile[currency] or 0
end

local function setBalance(player: Player, currency: string, value: number)
	local bridge = hostBridge()
	if bridge then
		local ok, done = pcall(bridge.Set, player, currency, value)
		if ok and done ~= false then
			return
		end
	end
	local v = leaderstat(player, currency)
	if v then
		(v :: any).Value = value
		return
	end
	if Economy.Mode == "Leaderstats" then
		return
	end
	local profile = PlayerData.Get(player)
	if profile then
		profile[currency] = value
	end
end

-- Aktiver Boost-Multiplikator (Shop-Boosts, Runensegen)
function Economy.GetMultiplier(player: Player, stat: string): number
	local profile = PlayerData.Get(player)
	if not profile then
		return 1
	end
	local boost = profile.Boosts[stat]
	local mult = 1
	if boost and boost.Expires > os.time() then
		mult *= boost.Multiplier
	end
	local blessing = profile.Boosts["Blessing_" .. stat]
	if blessing and blessing.Expires > os.time() then
		mult *= blessing.Multiplier
	end
	return mult
end

function Economy.Push(player: Player)
	local profile = PlayerData.Get(player)
	if not profile then
		return
	end
	Net.Event("ProfileUpdated"):FireClient(player, Economy.Snapshot(player))
	PlayerData.MarkChanged(player)
end

function Economy.Snapshot(player: Player)
	local profile = PlayerData.Get(player)
	if not profile then
		return nil
	end
	local tier = profile.ForcedSpecial and Ranks.ById.Special or Ranks.GetTierForPoints(profile.RankPoints)
	return {
		Coins = Economy.GetBalance(player, "Coins"),
		Gems = Economy.GetBalance(player, "Gems"),
		XP = profile.XP,
		RankPoints = profile.RankPoints,
		RankTier = tier.Id,
		Items = profile.Items,
		GolemClaims = profile.GolemClaims,
		GolemBlessing = profile.GolemBlessing,
		ChestClaims = profile.ChestClaims,
		Boosts = profile.Boosts,
		ServerTime = os.time(),
	}
end

-- Zieht Betrag ab, wenn genug vorhanden ist (atomar im Server-Thread)
function Economy.TrySpend(player: Player, currency: string, amount: number): boolean
	if not VALID_CURRENCIES[currency] or type(amount) ~= "number" or amount < 0 or amount ~= amount then
		return false
	end
	local balance = Economy.GetBalance(player, currency)
	if balance < amount then
		return false
	end
	setBalance(player, currency, balance - amount)
	return true
end

function Economy.AddCurrency(player: Player, currency: string, amount: number, applyBoost: boolean?)
	if not VALID_CURRENCIES[currency] or amount <= 0 then
		return 0
	end
	local final = math.floor(amount * (applyBoost and Economy.GetMultiplier(player, currency) or 1) + 0.5)
	setBalance(player, currency, Economy.GetBalance(player, currency) + final)
	return final
end

function Economy.AddXP(player: Player, amount: number)
	local profile = PlayerData.Get(player)
	if not profile or amount <= 0 then
		return 0
	end
	local final = math.floor(amount * Economy.GetMultiplier(player, "XP") + 0.5)
	profile.XP += final
	local bridge = hostBridge()
	if bridge and type(bridge.Geben) == "function" then
		pcall(bridge.Geben, player, { xp = final }, true)
	end
	-- Anschluss an euer Level-System: hier euer XP-Event feuern, z. B.
	-- ServerStorage.Events.GrantXP:Fire(player, final)
	return final
end

function Economy.AddRankPoints(player: Player, amount: number)
	local profile = PlayerData.Get(player)
	if not profile then
		return 0
	end
	local before = profile.RankPoints
	profile.RankPoints = math.max(0, before + math.floor(amount))
	if rankHook then
		rankHook(player, before)
	end
	return profile.RankPoints - before
end

function Economy.GrantItem(player: Player, itemId: string, count: number?)
	local profile = PlayerData.Get(player)
	if not profile then
		return
	end
	profile.Items[itemId] = (profile.Items[itemId] or 0) + (count or 1)
	-- Anschluss an euer Inventar: z. B. InventoryService.Give(player, itemId)
end

--[[
	Vergibt eine Belohnungs-Definition ({ Type, Min, Max | ItemId }) und liefert
	das aufgelöste Ergebnis zurück ({ Type, Amount, ItemId, Name }).
	rng: Random-Instanz des Servers (niemals vom Client).
]]
function Economy.GrantReward(player: Player, reward: { [string]: any }, rng: Random)
	local kind = reward.Type
	if kind == "Item" then
		Economy.GrantItem(player, reward.ItemId, 1)
		return { Type = "Item", Amount = 1, ItemId = reward.ItemId, Name = reward.Name }
	end
	local amount = reward.Amount or rng:NextInteger(reward.Min or 1, reward.Max or reward.Min or 1)
	if kind == "Coins" or kind == "Gems" then
		amount = Economy.AddCurrency(player, kind, amount, true)
	elseif kind == "XP" then
		amount = Economy.AddXP(player, amount)
	elseif kind == "RankPoints" then
		amount = Economy.AddRankPoints(player, amount)
	elseif kind == "Splitter" then
		-- Sonnensplitter (sehr seltene Währung des Hauptspiels)
		local b = (_G :: any).OpenWorldWaehrung
		if type(b) == "table" and type(b.Geben) == "function" then
			pcall(b.Geben, player, { s = amount }, true)
		end
	end
	return { Type = kind, Amount = amount }
end

function Economy.Init()
	Net.Function("GetProfile").OnServerInvoke = function(player)
		PlayerData.WaitFor(player, 15)
		return Economy.Snapshot(player)
	end
	PlayerData.Loaded:Connect(function(player)
		Economy.Push(player)
	end)
	-- Änderungen an euren leaderstats sofort im neuen HUD/Shop anzeigen
	local function watch(player: Player)
		local function hook(ls: Instance)
			if ls.Name ~= "leaderstats" then
				return
			end
			local function onValue(v: Instance)
				if v:IsA("IntValue") or v:IsA("NumberValue") then
					(v :: IntValue).Changed:Connect(function()
						if PlayerData.Get(player) then
							Economy.Push(player)
						end
					end)
				end
			end
			for _, v in ipairs(ls:GetChildren()) do
				onValue(v)
			end
			ls.ChildAdded:Connect(onValue)
		end
		local existing = player:FindFirstChild("leaderstats")
		if existing then
			hook(existing)
		end
		player.ChildAdded:Connect(hook)
	end
	Players.PlayerAdded:Connect(watch)
	for _, p in ipairs(Players:GetPlayers()) do
		watch(p)
	end
end

return Economy
