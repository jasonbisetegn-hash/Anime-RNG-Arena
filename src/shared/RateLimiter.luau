--!strict
-- Token-bucket rate limiter keyed by any string. Pure apart from the injected clock.

export type RateLimiter = {
	allow: (self: RateLimiter, key: string) -> boolean,
	forget: (self: RateLimiter, prefix: string) -> (),
}

type Bucket = { Tokens: number, Updated: number }

local RateLimiter = {}

function RateLimiter.new(capacity: number, perSecond: number, clock: (() -> number)?): RateLimiter
	local now = clock or os.clock
	local buckets: { [string]: Bucket } = {}

	local limiter = {}

	function limiter.allow(_self: RateLimiter, key: string): boolean
		local t = now()
		local bucket = buckets[key]
		if bucket == nil then
			bucket = { Tokens = capacity, Updated = t }
			buckets[key] = bucket
		else
			bucket.Tokens = math.min(capacity, bucket.Tokens + (t - bucket.Updated) * perSecond)
			bucket.Updated = t
		end
		if bucket.Tokens >= 1 then
			bucket.Tokens -= 1
			return true
		end
		return false
	end

	-- Drops every bucket whose key starts with `prefix` (call when a player leaves).
	function limiter.forget(_self: RateLimiter, prefix: string)
		for key in buckets do
			if string.sub(key, 1, #prefix) == prefix then
				buckets[key] = nil
			end
		end
	end

	return (limiter :: any) :: RateLimiter
end

return RateLimiter
