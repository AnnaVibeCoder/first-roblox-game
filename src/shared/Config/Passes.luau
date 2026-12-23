--!strict
-- The game passes on offer. What each one unlocks is listed in Cosmetics, under the same key.
-- Passes are cosmetic only. Upgrades that help in duels are sold for coins: see Upgrades.
-- To put a pass on sale: create it in Creator Hub, paste its id here, set enabled = true.
-- Turning enabled off stops sales, but people who already own the pass keep it.

export type Pass = {
	key: string,
	displayName: string,
	description: string,
	priceRobux: number, -- planning note; the shop shows the real price from Creator Hub
	gamePassId: number?, -- nil until the pass is created
	enabled: boolean,
}

local Passes: { Pass } = {
	{
		key = "SawSkins",
		displayName = "Saw Skins",
		description = "3 colors for your cut line. Only you see it.",
		priceRobux = 49,
		gamePassId = nil,
		enabled = false,
	},
	{
		key = "BoardThemes",
		displayName = "Board Themes",
		description = "3 looks for your board. Only you see them.",
		priceRobux = 99,
		gamePassId = nil,
		enabled = false,
	},
	{
		key = "VictoryEffects",
		displayName = "Victory Effects",
		description = "3 effects for when you win. Your opponent sees them too!",
		priceRobux = 149,
		gamePassId = nil,
		enabled = false,
	},
}

return Passes
