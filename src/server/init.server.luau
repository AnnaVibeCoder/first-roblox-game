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
local QueueService = require(script.QueueService)
local RateLimiter = require(script.RateLimiter)
local SolveMonitor = require(script.SolveMonitor)

Net.createRemotes()

local limits = GameConfig.RateLimits
local queueLimiter = RateLimiter.new(limits.Queue.burst, limits.Queue.perSecond)
local cutLimiter = RateLimiter.new(limits.Cut.burst, limits.Cut.perSecond)
local resetLimiter = RateLimiter.new(limits.Reset.burst, limits.Reset.perSecond)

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

Players.PlayerRemoving:Connect(function(player: Player)
	leaveQueue(player)
	MatchService.playerLeft(player)
	queueLimiter.clear(player)
	cutLimiter.clear(player)
	resetLimiter.clear(player)
	SolveMonitor.clear(player)
end)
