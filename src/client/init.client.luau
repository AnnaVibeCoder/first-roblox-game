--!strict
-- Client entry point: sends requests and draws whatever the server last reported.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Cosmetics = require(Shared:WaitForChild("Config"):WaitForChild("Cosmetics"))
local LobbyLayout = require(Shared:WaitForChild("Config"):WaitForChild("LobbyLayout"))
local Net = require(Shared:WaitForChild("Net"))
local Types = require(Shared:WaitForChild("Types"))

local DuelView = require(script:WaitForChild("DuelView"))
local LobbyAmbience = require(script:WaitForChild("LobbyAmbience"))
local ShopView = require(script:WaitForChild("ShopView"))
local UpgradeShopView = require(script:WaitForChild("UpgradeShopView"))

local queueRequest = Net.getRemote("QueueRequest")
local cutRequest = Net.getRemote("CutRequest")
local resetRequest = Net.getRemote("ResetRequest")
local equipRequest = Net.getRemote("EquipRequest")
local upgradeRequest = Net.getRemote("UpgradeRequest")
local hintRequest = Net.getRemote("HintRequest")
local stateUpdate = Net.getRemote("StateUpdate")
local shopUpdate = Net.getRemote("ShopUpdate")
local walletUpdate = Net.getRemote("WalletUpdate")

local localPlayer = Players.LocalPlayer
local playerGui = localPlayer:WaitForChild("PlayerGui")

local view = DuelView.new(playerGui, {
	onQueue = function(join: boolean)
		queueRequest:FireServer(join)
	end,
	onCut = function(matchId: string, cut: Types.Cut)
		local request: Types.CutRequest = { matchId = matchId, cut = cut }
		cutRequest:FireServer(request)
	end,
	onReset = function(matchId: string)
		resetRequest:FireServer(matchId)
	end,
	onHint = function(matchId: string)
		hintRequest:FireServer(matchId)
	end,
})

local shop = ShopView.new(playerGui, {
	-- Roblox runs the whole purchase. The server then checks ownership for itself.
	onBuy = function(gamePassId: number)
		MarketplaceService:PromptGamePassPurchase(localPlayer, gamePassId)
	end,
	onEquip = function(key: string, optionId: string)
		local request: Net.EquipRequest = { key = key, optionId = optionId }
		equipRequest:FireServer(request)
	end,
})

local upgradeShop = UpgradeShopView.new(playerGui, {
	onUpgrade = function(key: string)
		upgradeRequest:FireServer(key)
	end,
	-- The server pays the coins out when Roblox sends it the receipt.
	onBuyCoins = function(productId: number)
		MarketplaceService:PromptProductPurchase(localPlayer, productId)
	end,
})

ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt)
	if prompt.Name == LobbyLayout.UpgradePromptName then
		upgradeShop.open()
	end
end)

local ambience = LobbyAmbience.new()
ambience.setActive(true)

stateUpdate.OnClientEvent:Connect(function(snapshot: Types.Snapshot)
	view.render(snapshot)
	shop.setAvailable(snapshot.match == nil)
	upgradeShop.setAvailable(snapshot.match == nil)
	ambience.setActive(snapshot.match == nil) -- the duel covers the lobby
end)

shopUpdate.OnClientEvent:Connect(function(state: Cosmetics.ShopState)
	shop.render(state)
	view.setLoadout(state.loadout)
end)

walletUpdate.OnClientEvent:Connect(function(wallet: Types.WalletView)
	upgradeShop.render(wallet)
end)

-- The view lives for the whole session, so this loop does too.
while true do
	view.updateTimer(workspace:GetServerTimeNow())
	task.wait(0.1)
end
