--!strict
-- Tunable numbers. Times are in seconds.

export type Limit = { burst: number, perSecond: number }

local GameConfig = {
	Countdown = 3,
	RoundLength = 45,
	ResultsLength = 6,

	-- Coins for a duel. Players who never cut get nothing, so idling does not pay.
	Rewards = { Win = 25, Draw = 15, Lose = 10 },

	RateLimits = {
		Queue = { burst = 4, perSecond = 1 } :: Limit,
		-- Burst stays below the shortest solution, so no puzzle can be solved in one go.
		Cut = { burst = 2, perSecond = 3 } :: Limit,
		Reset = { burst = 2, perSecond = 0.5 } :: Limit,
		Equip = { burst = 5, perSecond = 2 } :: Limit,
		Upgrade = { burst = 6, perSecond = 1 } :: Limit,
		Hint = { burst = 2, perSecond = 1 } :: Limit,
	},

	-- Only ever used when running inside Roblox Studio.
	Debug = {
		PracticeOpponent = true,
		PracticeOpponentWait = 8, -- time alone in the queue before it steps in
		PracticeOpponentCutInterval = 9,
		LogMatches = true,
		UnlockUnreleasedPasses = true, -- try cosmetics whose pass has no id yet
		-- Coins and upgrades start fresh each time and are never saved. Turn this off to test
		-- real saving in Studio (also needs Game Settings > Security > API services).
		TemporaryWallets = true,
		TemporaryCoins = 1000,
	},
}

return GameConfig
