--!strict
-- Server entry point: creates remotes, checks every request, and pairs up players.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local GameConfig = require(Shared.Config.GameConfig)
local Net = require(Shared.Net)
local Types = require(Shared.Types)

local DebugService = require(script.DebugService)
local MatchService = require(script.MatchService)
local PassService = require(script.PassService)
local QueueService = require(script.QueueService)
local RateLimiter = require(script.RateLimiter)
local SolveMonitor = require(script.SolveMonitor)
local WalletService = require(script.WalletService)

Net.createRemotes()
PassService.start()
WalletService.start()

local limits = GameConfig.RateLimits
local queueLimiter = RateLimiter.new(limits.Queue.burst, limits.Queue.perSecond)
local cutLimiter = RateLimiter.new(limits.Cut.burst, limits.Cut.perSecond)
local resetLimiter = RateLimiter.new(limits.Reset.burst, limits.Reset.perSecond)
local equipLimiter = RateLimiter.new(limits.Equip.burst, limits.Equip.perSecond)
local upgradeLimiter = RateLimiter.new(limits.Upgrade.burst, limits.Upgrade.perSecond)
local hintLimiter = RateLimiter.new(limits.Hint.burst, limits.Hint.perSecond)

local stateUpdate = Net.getRemote("StateUpdate")

local function sendPhase(player: Player, phase: Types.Phase)
	local snapshot: Types.Snapshot = { phase = phase }
	stateUpdate:FireClient(player, snapshot)
end

local function entrant(player: Player): MatchService.Entrant
	return { player = player, name = player.DisplayName }
end

local function startPracticeMatch(player: Player)
	if not QueueService.contains(player) then
		return
	end
	QueueService.leave(player)
	local match = MatchService.start(entrant(player), { player = nil, name = "Practice Bot" })
	DebugService.playSolution(match.frame.solution, function(cut)
		return MatchService.applyCut(match, 2, cut)
	end)
end

local function joinQueue(player: Player)
	QueueService.join(player)
	sendPhase(player, "Queued")

	local first, second = QueueService.takePair()
	if first and second then
		DebugService.cancelOffer(first)
		DebugService.cancelOffer(second)
		MatchService.start(entrant(first), entrant(second))
	else
		DebugService.offerOpponent(player, function()
			startPracticeMatch(player)
		end)
	end
end

local function leaveQueue(player: Player)
	DebugService.cancelOffer(player)
	QueueService.leave(player)
end

Net.getRemote("QueueRequest").OnServerEvent:Connect(function(player: Player, payload: unknown)
	local wantsToJoin = Net.parseQueue(payload)
	if wantsToJoin == nil or not queueLimiter.allow(player, os.clock()) then
		return
	end
	if MatchService.isInMatch(player) then
		return
	end
	if wantsToJoin then
		joinQueue(player)
	else
		leaveQueue(player)
		sendPhase(player, "Lobby")
	end
end)

Net.getRemote("CutRequest").OnServerEvent:Connect(function(player: Player, payload: unknown)
	local request = Net.parseCut(payload)
	if request and cutLimiter.allow(player, os.clock()) then
		MatchService.requestCut(player, request)
	end
end)

Net.getRemote("ResetRequest").OnServerEvent:Connect(function(player: Player, payload: unknown)
	local matchId = Net.parseMatchId(payload)
	if matchId and resetLimiter.allow(player, os.clock()) then
		MatchService.requestReset(player, matchId)
	end
end)

Net.getRemote("EquipRequest").OnServerEvent:Connect(function(player: Player, payload: unknown)
	local request = Net.parseEquip(payload)
	if request and equipLimiter.allow(player, os.clock()) then
		PassService.requestEquip(player, request)
	end
end)

Net.getRemote("UpgradeRequest").OnServerEvent:Connect(function(player: Player, payload: unknown)
	local key = Net.parseUpgradeKey(payload)
	if key and upgradeLimiter.allow(player, os.clock()) then
		WalletService.requestUpgrade(player, key)
	end
end)

Net.getRemote("HintRequest").OnServerEvent:Connect(function(player: Player, payload: unknown)
	local matchId = Net.parseMatchId(payload)
	if matchId and hintLimiter.allow(player, os.clock()) then
		MatchService.requestHint(player, matchId)
	end
end)

local function addPlayer(player: Player)
	PassService.addPlayer(player)
	WalletService.addPlayer(player)
end

Players.PlayerAdded:Connect(addPlayer)
for _, player in Players:GetPlayers() do
	addPlayer(player)
end

Players.PlayerRemoving:Connect(function(player: Player)
	leaveQueue(player)
	MatchService.playerLeft(player)
	queueLimiter.clear(player)
	cutLimiter.clear(player)
	resetLimiter.clear(player)
	equipLimiter.clear(player)
	upgradeLimiter.clear(player)
	hintLimiter.clear(player)
	PassService.removePlayer(player)
	WalletService.removePlayer(player)
	SolveMonitor.clear(player)
end)
