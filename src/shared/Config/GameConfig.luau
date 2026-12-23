--!strict
-- Tunable numbers. Times are in seconds.

export type Limit = { burst: number, perSecond: number }

local GameConfig = {
	Countdown = 3,
	RoundLength = 45,
	ResultsLength = 6,

	RateLimits = {
		Queue = { burst = 4, perSecond = 1 } :: Limit,
		-- Burst stays below the shortest solution, so no puzzle can be solved in one go.
		Cut = { burst = 2, perSecond = 3 } :: Limit,
		Reset = { burst = 2, perSecond = 0.5 } :: Limit,
	},

	-- Only ever used when running inside Roblox Studio.
	Debug = {
		PracticeOpponent = true,
		PracticeOpponentWait = 8, -- time alone in the queue before it steps in
		PracticeOpponentCutInterval = 9,
		LogMatches = true,
	},
}

return GameConfig
