--!strict
-- Token bucket per player: allows short bursts, then a steady rate.

type Bucket = { tokens: number, updatedAt: number }

export type RateLimiter = {
	allow: (player: Player, now: number) -> boolean,
	clear: (player: Player) -> (),
}

local RateLimiter = {}

function RateLimiter.new(burst: number, perSecond: number): RateLimiter
	local buckets: { [Player]: Bucket } = {}

	local function allow(player: Player, now: number): boolean
		local bucket = buckets[player] or { tokens = burst, updatedAt = now }
		buckets[player] = bucket
		bucket.tokens = math.min(burst, bucket.tokens + (now - bucket.updatedAt) * perSecond)
		bucket.updatedAt = now
		if bucket.tokens < 1 then
			return false
		end
		bucket.tokens -= 1
		return true
	end

	local function clear(player: Player)
		buckets[player] = nil
	end

	return { allow = allow, clear = clear }
end

return RateLimiter
