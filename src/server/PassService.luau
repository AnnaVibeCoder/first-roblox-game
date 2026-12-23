--!strict
-- Decides who owns which game pass and what they have equipped.
-- Ownership always comes from Roblox, never from the client. The purchase-finished event
-- can be faked by an exploiter, so it only ever prompts a fresh ownership check.
-- Access is per session: Roblox remembers purchases (and ends free trials) for us, so there
-- is nothing to save. Do not grant anything permanent from here without GetPassOwnershipAsync.

local MarketplaceService = game:GetService("MarketplaceService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Cosmetics = require(Shared.Config.Cosmetics)
local Net = require(Shared.Net)
local Passes = require(Shared.Config.Passes)

local DebugService = require(script.Parent.DebugService)

local ATTEMPTS = 4 -- waits 1, 2, then 3 seconds between tries

local PassService = {}

local states: { [Player]: Cosmetics.ShopState } = {}
-- Passes being confirmed, so that faked events cannot pile up requests to Roblox.
local confirming: { [Player]: { [string]: boolean } } = {}

local function sendState(player: Player)
	local state = states[player]
	if state then
		Net.getRemote("ShopUpdate"):FireClient(player, state)
	end
end

-- Yields. With expectOwned, "no" is retried too, as a new purchase can take a moment to show.
local function ownsPass(player: Player, gamePassId: number, expectOwned: boolean): boolean
	for attempt = 1, ATTEMPTS do
		local ok, result = pcall(function()
			return MarketplaceService:UserOwnsGamePassAsync(player.UserId, gamePassId)
		end)
		if ok and (result or not expectOwned) then
			return result
		end
		if not ok then
			warn(`[FairCut] pass {gamePassId} check failed for {player.UserId}: {result}`)
		end
		if attempt < ATTEMPTS then
			task.wait(attempt)
		end
		if not states[player] then
			return false -- they left while we waited
		end
	end
	return false
end

local function unlock(player: Player, key: string)
	local state = states[player]
	if state and not state.owned[key] then
		Cosmetics.unlock(state, key)
		sendState(player)
	end
end

local function confirmPurchase(player: Player, gamePassId: number)
	local pending = confirming[player]
	if not pending then
		return
	end
	for _, pass in Passes do
		if pass.gamePassId == gamePassId and not pending[pass.key] then
			pending[pass.key] = true
			if ownsPass(player, gamePassId, true) then
				unlock(player, pass.key)
			else
				warn(`[FairCut] unconfirmed purchase: userId={player.UserId} pass={pass.key}`)
			end
			pending[pass.key] = nil
		end
	end
end

-- Call once, at startup.
function PassService.start()
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(
		function(player: Player, gamePassId: number, wasPurchased: boolean)
			if wasPurchased then
				confirmPurchase(player, gamePassId)
			end
		end
	)
end

function PassService.addPlayer(player: Player)
	if states[player] then
		return
	end
	states[player] = { owned = {}, loadout = {} }
	confirming[player] = {}
	sendState(player)

	for _, pass in Passes do
		local gamePassId = pass.gamePassId
		task.spawn(function()
			local owns = if gamePassId
				then ownsPass(player, gamePassId, false)
				else DebugService.unlocksUnreleasedPasses()
			if owns then
				unlock(player, pass.key)
			end
		end)
	end
end

function PassService.removePlayer(player: Player)
	states[player] = nil
	confirming[player] = nil
end

function PassService.requestEquip(player: Player, request: Net.EquipRequest)
	local state = states[player]
	if state and Cosmetics.canEquip(state.owned, request.key, request.optionId) then
		state.loadout[request.key] = request.optionId
		sendState(player)
	end
end

function PassService.equippedId(player: Player, key: string): string?
	local state = states[player]
	return if state then state.loadout[key] else nil
end

return PassService
