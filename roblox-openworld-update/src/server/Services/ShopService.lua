--[[
	ShopService.lua – Käufe der Kategorien Ausrüstung / Kosmetik / Premium.
	Preise kommen ausschließlich aus Config/Shop.lua (Server-seitig).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local Shop = require(ReplicatedStorage.Shared.Config.Shop)
local PlayerData = require(script.Parent.PlayerData)
local Economy = require(script.Parent.Economy)
local RateLimiter = require(script.Parent.Parent.Util.RateLimiter)

local ShopService = {}
local limiter = RateLimiter.new(3, 1)

local function purchase(player: Player, itemId: any)
	if type(itemId) ~= "string" then
		return { Ok = false, Error = "Ungültige Anfrage." }
	end
	local item = Shop.ItemById[itemId]
	if not item then
		return { Ok = false, Error = "Unbekannter Artikel." }
	end
	if not limiter:Allow(player) then
		return { Ok = false, Error = "Nicht so schnell!" }
	end
	local profile = PlayerData.Get(player)
	if not profile then
		return { Ok = false, Error = "Profil noch nicht geladen." }
	end
	if item.Kind == "Item" and (profile.Items[item.Id] or 0) > 0 then
		return { Ok = false, Error = "Bereits im Besitz." }
	end
	if not Economy.TrySpend(player, item.Currency, item.Price) then
		return { Ok = false, Error = "Nicht genug " .. (item.Currency == "Gems" and "Edelsteine." or "Münzen.") }
	end
	if item.Kind == "Item" then
		Economy.GrantItem(player, item.Id, 1)
	elseif item.Kind == "Boost" then
		local b = item.Boost
		local current = profile.Boosts[b.Stat]
		local base = (current and current.Expires > os.time()) and current.Expires or os.time()
		profile.Boosts[b.Stat] = { Multiplier = b.Multiplier, Expires = base + b.Minutes * 60 }
	end
	Economy.Push(player)
	return { Ok = true, ItemId = item.Id, Balance = Economy.Snapshot(player) }
end

function ShopService.Init()
	Net.Function("ShopPurchase").OnServerInvoke = purchase
end

return ShopService
