--!strict
-- Duel upgrades sold for coins, and the coin packs sold for Robux.
-- These DO help in duels, on purpose. Keep the steps small so new players can still win.

export type Upgrade = {
	key: string,
	displayName: string,
	description: string,
	prices: { number }, -- coins for level 1, 2, ...
	values: { number }, -- what each level gives
	unit: string, -- shown after the value
}

-- To sell a pack: create a developer product in Creator Hub, paste its id, set enabled = true.
-- Never reuse or remove the id of a pack that has been on sale: late receipts still need it.
export type CoinPack = {
	coins: number,
	priceRobux: number, -- planning note; the shop shows the real price from Creator Hub
	productId: number?,
	enabled: boolean,
}

local LIST: { Upgrade } = {
	{
		key = "ExtraTime",
		displayName = "Extra Time",
		description = "Keep cutting after the clock runs out for everyone else.",
		prices = { 100, 200, 400, 700 },
		values = { 3, 6, 9, 12 },
		unit = "seconds per duel",
	},
	{
		key = "Hints",
		displayName = "Hints",
		description = "Shows you a perfect next cut when you press Hint.",
		-- The shortest puzzles take 3 cuts. Three hints would solve them outright.
		prices = { 300, 800 },
		values = { 1, 2 },
		unit = "per duel",
	},
}

local COIN_PACKS: { CoinPack } = {
	{ coins = 100, priceRobux = 25, productId = nil, enabled = false },
	{ coins = 500, priceRobux = 99, productId = nil, enabled = false },
	{ coins = 1200, priceRobux = 199, productId = nil, enabled = false },
}

local Upgrades = {
	List = LIST,
	CoinPacks = COIN_PACKS,
}

function Upgrades.find(key: string): Upgrade?
	for _, upgrade in LIST do
		if upgrade.key == key then
			return upgrade
		end
	end
	return nil
end

-- What a level gives: 0 for level 0 or an unknown upgrade.
function Upgrades.value(key: string, level: number): number
	local upgrade = Upgrades.find(key)
	return if upgrade then upgrade.values[math.min(level, #upgrade.values)] or 0 else 0
end

function Upgrades.packForProduct(productId: number): CoinPack?
	for _, pack in COIN_PACKS do
		if pack.productId == productId then
			return pack
		end
	end
	return nil
end

return Upgrades
