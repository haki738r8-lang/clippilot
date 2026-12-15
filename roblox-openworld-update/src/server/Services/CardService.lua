--[[
	CardService.lua – Kauf & Ziehen der drei neuen Karten (Mengenauswahl).

	Sicherheit:
	  * Client sendet NUR (cardId, amount). Preis, Rabatt, Ziehung und Belohnung
	    berechnet ausschließlich der Server.
	  * amount muss Ganzzahl in [1, Cards.MaxPerPurchase] sein.
	  * Rate-Limit + Kauf-Sperre pro Spieler (kein Doppelkauf durch Spam).
	  * Abbuchung vor Ziehung; schlägt etwas fehl, wird erstattet.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local Cards = require(ReplicatedStorage.Shared.Config.Cards)
local PlayerData = require(script.Parent.PlayerData)
local Economy = require(script.Parent.Economy)
local RateLimiter = require(script.Parent.Parent.Util.RateLimiter)

local CardService = {}

local limiter = RateLimiter.new(2, 0.5)
local busy: { [Player]: boolean } = {}
local rng = Random.new()

local function rollDrop(card)
	local roll = rng:NextNumber(0, card.TotalWeight)
	local acc = 0
	for _, drop in ipairs(card.Drops) do
		acc += drop.Weight
		if roll <= acc then
			return drop
		end
	end
	return card.Drops[#card.Drops]
end

local function purchase(player: Player, cardId: any, amount: any)
	if type(cardId) ~= "string" or type(amount) ~= "number" then
		return { Ok = false, Error = "Ungültige Anfrage." }
	end
	local card = Cards.ById[cardId]
	if not card then
		return { Ok = false, Error = "Unbekannte Karte." }
	end
	local price = Cards.GetPrice(cardId, amount)
	if not price then
		return { Ok = false, Error = string.format("Menge muss zwischen 1 und %d liegen.", Cards.MaxPerPurchase) }
	end
	if not limiter:Allow(player) then
		return { Ok = false, Error = "Nicht so schnell!" }
	end
	if busy[player] then
		return { Ok = false, Error = "Kauf läuft bereits." }
	end
	local profile = PlayerData.Get(player)
	if not profile then
		return { Ok = false, Error = "Profil noch nicht geladen." }
	end

	busy[player] = true
	local spent = false
	local ok, result = pcall(function()
		if not Economy.TrySpend(player, card.Currency, price) then
			return { Ok = false, Error = string.format("Nicht genug %s (benötigt: %d).", card.Currency == "Gems" and "Edelsteine" or "Münzen", price) }
		end
		spent = true
		local results = {}
		for i = 1, amount do
			local drop = rollDrop(card)
			local granted = Economy.GrantReward(player, drop.Reward, rng)
			granted.Rarity = drop.Rarity
			granted.Index = i
			results[i] = granted
		end
		profile.Stats.CardsOpened = (profile.Stats.CardsOpened or 0) + amount
		Economy.Push(player)
		return {
			Ok = true, CardId = cardId, Amount = amount, Price = price, Currency = card.Currency,
			Results = results, Balance = Economy.Snapshot(player),
		}
	end)
	busy[player] = nil
	if not ok then
		warn("[CardService] Fehler beim Kauf:", result)
		-- Erstattung, falls bereits abgebucht wurde
		if spent then
			Economy.AddCurrency(player, card.Currency, price, false)
			Economy.Push(player)
			return { Ok = false, Error = "Interner Fehler – Betrag wurde erstattet." }
		end
		return { Ok = false, Error = "Interner Fehler." }
	end
	return result
end

function CardService.Init()
	Net.Function("PurchaseCards").OnServerInvoke = purchase
end

return CardService
