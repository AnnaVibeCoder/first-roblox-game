--!strict
-- Loads, changes and saves coins and upgrades. The save itself is the only authority:
-- every change is one atomic UpdateAsync, and memory just keeps a copy to show and read.
-- So nothing is lost if the server crashes, and two servers can never overwrite each other,
-- without needing session locks.

local DataStoreService = game:GetService("DataStoreService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local GameConfig = require(Shared.Config.GameConfig)
local Net = require(Shared.Net)
local Types = require(Shared.Types)
local Upgrades = require(Shared.Config.Upgrades)

local DebugService = require(script.Parent.DebugService)
local Wallet = require(script.Parent.Wallet)

type Result = "Applied" | "Refused" | "Failed"

local STORE_NAME = "Wallets"
local ATTEMPTS = 5 -- waits 1, 2, 4, then 8 seconds between tries
local SHUTDOWN_WAIT = 25 -- Roblox stops the server after 30

local WalletService = {}

local wallets: { [number]: Wallet.Wallet } = {} -- by UserId, for players in this server
local buying: { [number]: boolean } = {}
local pendingSaves = 0

local function send(userId: number)
	local player = Players:GetPlayerByUserId(userId)
	local wallet = wallets[userId]
	if player and wallet then
		local view: Types.WalletView = { coins = wallet.coins, levels = wallet.levels }
		Net.getRemote("WalletUpdate"):FireClient(player, view)
	end
end

local function remember(userId: number, wallet: Wallet.Wallet)
	local known = wallets[userId]
	if Players:GetPlayerByUserId(userId) and (not known or wallet.revision >= known.revision) then
		wallets[userId] = wallet
		send(userId)
	end
end

-- Runs request until it works. Yields.
local function withRetries(what: string, userId: number, request: () -> ()): boolean
	for attempt = 1, ATTEMPTS do
		local ok, problem = pcall(request)
		if ok then
			return true
		end
		warn(`[FairCut] {what} failed for {userId} (try {attempt}): {problem}`)
		if attempt < ATTEMPTS then
			task.wait(2 ^ (attempt - 1))
		end
	end
	return false
end

-- Applies one change to a player's save. Yields. The player may be offline.
-- change can run more than once, so it must only touch the wallet it is given.
local function transact(userId: number, change: (Wallet.Wallet) -> boolean): Result
	if DebugService.usesTemporaryWallets() then
		local wallet = Wallet.read(wallets[userId])
		local applied = change(wallet)
		if applied then
			wallet.revision += 1
			remember(userId, wallet)
		end
		return if applied then "Applied" else "Refused"
	end

	local latest: Wallet.Wallet? = nil
	local applied = false
	pendingSaves += 1
	local saved = withRetries("saving coins", userId, function()
		local store = DataStoreService:GetDataStore(STORE_NAME)
		store:UpdateAsync(tostring(userId), function(raw: any)
			local wallet = Wallet.read(raw)
			applied = change(wallet)
			latest = wallet
			if not applied then
				return nil -- leaves the save as it is
			end
			wallet.revision += 1
			return wallet, { userId } -- lets Roblox find the data for erasure requests
		end)
	end)
	pendingSaves -= 1

	if not saved then
		return "Failed"
	end
	if latest then
		remember(userId, latest)
	end
	return if applied then "Applied" else "Refused"
end

local function load(player: Player)
	local userId = player.UserId
	if DebugService.usesTemporaryWallets() then
		local wallet = Wallet.read(nil)
		wallet.coins = GameConfig.Debug.TemporaryCoins
		remember(userId, wallet)
		return
	end
	withRetries("loading coins", userId, function()
		local raw = DataStoreService:GetDataStore(STORE_NAME):GetAsync(tostring(userId))
		remember(userId, Wallet.read(raw))
	end)
end

-- Roblox calls this for every Robux purchase, and again later until we say it was granted.
-- So say so only once the coins are safely saved.
local function processReceipt(receipt: { [string]: any }): Enum.ProductPurchaseDecision
	local pack = Upgrades.packForProduct(receipt.ProductId)
	if not pack then
		warn(`[FairCut] receipt {receipt.PurchaseId} is for unknown product {receipt.ProductId}`)
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local result = transact(receipt.PlayerId, function(wallet)
		return Wallet.addPurchase(wallet, receipt.PurchaseId, pack.coins)
	end)
	-- "Refused" means an earlier try already paid it out.
	return if result == "Failed"
		then Enum.ProductPurchaseDecision.NotProcessedYet
		else Enum.ProductPurchaseDecision.PurchaseGranted
end

-- Call once, at startup. Nothing else may set ProcessReceipt.
function WalletService.start()
	MarketplaceService.ProcessReceipt = processReceipt
	game:BindToClose(function()
		local deadline = os.clock() + SHUTDOWN_WAIT
		while pendingSaves > 0 and os.clock() < deadline do
			task.wait(0.1)
		end
	end)
end

function WalletService.addPlayer(player: Player)
	task.spawn(load, player)
end

function WalletService.removePlayer(player: Player)
	wallets[player.UserId] = nil
	buying[player.UserId] = nil
end

-- What the player's upgrade gives right now. 0 if they have none or it has not loaded.
function WalletService.upgradeValue(player: Player, key: string): number
	local wallet = wallets[player.UserId]
	return if wallet then Upgrades.value(key, wallet.levels[key] or 0) else 0
end

function WalletService.rewardMatch(player: Player, matchId: string, coins: number)
	local userId = player.UserId
	task.spawn(transact, userId, function(wallet: Wallet.Wallet)
		return Wallet.addReward(wallet, matchId, coins)
	end)
end

-- The price and level come from here, never from the client.
function WalletService.requestUpgrade(player: Player, key: string)
	local userId = player.UserId
	local wallet = wallets[userId]
	local upgrade = Upgrades.find(key)
	if not wallet or not upgrade or buying[userId] then
		return
	end
	local level = wallet.levels[key] or 0
	local price = upgrade.prices[level + 1]
	if not price then
		return
	end
	buying[userId] = true
	transact(userId, function(current)
		return Wallet.buyLevel(current, key, level, price)
	end)
	buying[userId] = nil
	send(userId) -- even if refused, so the shop button wakes up again
end

return WalletService
