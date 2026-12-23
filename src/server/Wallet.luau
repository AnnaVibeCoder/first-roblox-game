--!strict
-- Pure rules for a player's saved coins and upgrade levels.
-- Every change returns false, and changes nothing, if it is not allowed or already happened.
-- That makes them safe to run again when a save has to be retried.
-- This file has no requires so that it loads both in Roblox and in Lune.

export type Wallet = {
	revision: number, -- goes up with every save, so an older copy is easy to spot
	coins: number,
	levels: { [string]: number },
	receipts: { string }, -- the latest Robux purchases already paid out
	lastMatchId: string?,
}

local MAX_RECEIPTS = 100

local Wallet = {}

-- Reads whatever is in the save, filling in anything missing.
function Wallet.read(saved: any): Wallet
	local data = if type(saved) == "table" then saved else {}
	return {
		revision = data.revision or 0,
		coins = data.coins or 0,
		levels = table.clone(data.levels or {}),
		receipts = table.clone(data.receipts or {}),
		lastMatchId = data.lastMatchId,
	}
end

function Wallet.addPurchase(wallet: Wallet, purchaseId: string, coins: number): boolean
	if table.find(wallet.receipts, purchaseId) then
		return false
	end
	wallet.coins += coins
	table.insert(wallet.receipts, purchaseId)
	if #wallet.receipts > MAX_RECEIPTS then
		table.remove(wallet.receipts, 1)
	end
	return true
end

function Wallet.addReward(wallet: Wallet, matchId: string, coins: number): boolean
	if wallet.lastMatchId == matchId then
		return false
	end
	wallet.coins += coins
	wallet.lastMatchId = matchId
	return true
end

-- fromLevel is the level the buyer had, so one purchase can never count twice.
function Wallet.buyLevel(wallet: Wallet, key: string, fromLevel: number, price: number): boolean
	if (wallet.levels[key] or 0) ~= fromLevel or wallet.coins < price then
		return false
	end
	wallet.coins -= price
	wallet.levels[key] = fromLevel + 1
	return true
end

return Wallet
