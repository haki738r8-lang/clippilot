--[[
	RateLimiter.lua – Token-Bucket pro Spieler und Schlüssel.
	limiter:Allow(player, "PurchaseCards") -> true/false
]]

local Players = game:GetService("Players")

local RateLimiter = {}
RateLimiter.__index = RateLimiter

function RateLimiter.new(capacity: number, refillPerSecond: number)
	local self = setmetatable({}, RateLimiter)
	self.Capacity = capacity
	self.Refill = refillPerSecond
	self.Buckets = {} :: { [Player]: { tokens: number, last: number } }
	Players.PlayerRemoving:Connect(function(p)
		self.Buckets[p] = nil
	end)
	return self
end

function RateLimiter:Allow(player: Player, cost: number?): boolean
	local now = os.clock()
	local bucket = self.Buckets[player]
	if not bucket then
		bucket = { tokens = self.Capacity, last = now }
		self.Buckets[player] = bucket
	end
	bucket.tokens = math.min(self.Capacity, bucket.tokens + (now - bucket.last) * self.Refill)
	bucket.last = now
	local c = cost or 1
	if bucket.tokens >= c then
		bucket.tokens -= c
		return true
	end
	return false
end

return RateLimiter
