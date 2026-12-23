--!strict
-- Planned game passes. This is data only: nothing reads it and no purchase code exists.
-- Keep passes cosmetic. Extra time, cuts or hints would make the duel unfair.

export type Pass = {
	key: string,
	displayName: string,
	priceRobux: number, -- planning note; the real price is set in Creator Hub
	gamePassId: number?, -- nil until the pass is created
	enabled: boolean,
}

local Passes: { Pass } = {
	{
		key = "SawSkins",
		displayName = "Saw Skins",
		priceRobux = 49,
		gamePassId = nil,
		enabled = false,
	},
	{
		key = "BoardThemes",
		displayName = "Board Themes",
		priceRobux = 99,
		gamePassId = nil,
		enabled = false,
	},
	{
		key = "VictoryEffects",
		displayName = "Victory Effects",
		priceRobux = 149,
		gamePassId = nil,
		enabled = false,
	},
}

return Passes
