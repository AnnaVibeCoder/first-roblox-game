--!strict
-- Owns every running duel: Countdown -> Active -> Results -> back to Lobby.
-- All state and timing live here; clients only send requests and draw snapshots.

local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local CutLogic = require(Shared.CutLogic)
local GameConfig = require(Shared.Config.GameConfig)
local HintLogic = require(Shared.HintLogic)
local MatchRules = require(Shared.MatchRules)
local Net = require(Shared.Net)
local Types = require(Shared.Types)

local DebugService = require(script.Parent.DebugService)
local Frames = require(script.Parent.Data.Frames) :: { Types.Frame }
local PassService = require(script.Parent.PassService)
local SolveMonitor = require(script.Parent.SolveMonitor)
local WalletService = require(script.Parent.WalletService)

-- player is nil for the Studio practice opponent.
export type Entrant = { player: Player?, name: string }

type Participant = {
	player: Player?,
	name: string,
	pieces: { Types.Piece },
	nextId: number,
	cuts: number,
	finishedAt: number?,
	-- Upgrades are read once, at the start, so buying one cannot change a running duel.
	extraTime: number,
	deadline: number, -- set when the round becomes Active
	hintsLeft: number,
	hint: Types.Cut?,
	hintOffTrack: boolean,
}

export type Match = {
	id: string,
	frame: Types.Frame,
	phase: Types.Phase,
	phaseEndsAt: number,
	activeSince: number,
	timer: thread?,
	participants: { Participant }, -- always exactly two
	verdict: MatchRules.Verdict?,
}

local MatchService = {}

local matchByPlayer: { [Player]: Match } = {}
local random = Random.new()
local lastFrameIndex = 0

local function now(): number
	return workspace:GetServerTimeNow()
end

local function pickFrame(): Types.Frame
	local index = random:NextInteger(1, #Frames)
	if index == lastFrameIndex then
		index = index % #Frames + 1
	end
	lastFrameIndex = index
	return Frames[index]
end

local function newParticipant(entrant: Entrant, frame: Types.Frame): Participant
	local player = entrant.player
	return {
		player = player,
		name = entrant.name,
		pieces = CutLogic.newBoard(frame.board, 1),
		nextId = 2,
		cuts = 0,
		finishedAt = nil,
		extraTime = if player then WalletService.upgradeValue(player, "ExtraTime") else 0,
		deadline = 0,
		hintsLeft = if player then WalletService.upgradeValue(player, "Hints") else 0,
		hint = nil,
		hintOffTrack = false,
	}
end

local function outcomeFor(verdict: MatchRules.Verdict, index: number): Types.Outcome
	if verdict.winner then
		return if verdict.winner == index then "Win" else "Lose"
	end
	return "Draw"
end

local function coinsFor(match: Match, index: number, verdict: MatchRules.Verdict): number
	if match.participants[index].cuts == 0 then
		return 0
	end
	return GameConfig.Rewards[outcomeFor(verdict, index)]
end

local function hasTime(match: Match, participant: Participant): boolean
	return match.phase == "Active" and now() < participant.deadline
end

local function resultFor(match: Match, index: number): Types.ResultView?
	local verdict = match.verdict
	if not verdict then
		return nil
	end
	local winner = if verdict.winner then match.participants[verdict.winner].player else nil
	return {
		outcome = outcomeFor(verdict, index),
		reason = verdict.reason,
		par = #match.frame.solution,
		winnerEffect = if winner then PassService.equippedId(winner, "VictoryEffects") else nil,
		coins = coinsFor(match, index, verdict),
	}
end

local function viewFor(match: Match, index: number): Types.MatchView
	local me = match.participants[index]
	local rival = match.participants[3 - index]
	local revealed = match.phase ~= "Countdown"
	return {
		matchId = match.id,
		phaseEndsAt = if match.phase == "Active" then me.deadline else match.phaseEndsAt,
		board = if revealed then match.frame.board else nil,
		slots = if revealed then match.frame.slots else {},
		pieces = if revealed then me.pieces else {},
		cuts = me.cuts,
		finished = me.finishedAt ~= nil,
		timeUp = match.phase == "Active" and not hasTime(match, me),
		hintsLeft = me.hintsLeft,
		hint = me.hint,
		hintOffTrack = me.hintOffTrack,
		opponent = {
			name = rival.name,
			cuts = rival.cuts,
			finished = rival.finishedAt ~= nil,
		},
		result = resultFor(match, index),
	}
end

local function send(player: Player, snapshot: Types.Snapshot)
	Net.getRemote("StateUpdate"):FireClient(player, snapshot)
end

local function broadcast(match: Match)
	for index, participant in match.participants do
		if participant.player then
			send(participant.player, { phase = match.phase, match = viewFor(match, index) })
		end
	end
end

-- Moves to a phase and schedules what follows, replacing any earlier timer.
local function enterPhase(match: Match, phase: Types.Phase, length: number, onEnd: () -> ())
	if match.timer then
		task.cancel(match.timer)
	end
	match.phase = phase
	match.phaseEndsAt = now() + length
	match.timer = task.delay(length, function()
		-- Clear first: a thread must not cancel itself in the next enterPhase.
		match.timer = nil
		onEnd()
	end)
	broadcast(match)
end

local function close(match: Match)
	for _, participant in match.participants do
		local player = participant.player
		if player then
			matchByPlayer[player] = nil
			send(player, { phase = "Lobby" })
		end
	end
end

local function finish(match: Match, verdict: MatchRules.Verdict)
	match.verdict = verdict
	for index, participant in match.participants do
		local player = participant.player
		local coins = coinsFor(match, index, verdict)
		if player and coins > 0 then
			WalletService.rewardMatch(player, match.id, coins)
		end
	end
	DebugService.log(`match {match.id} over: winner={verdict.winner} reason={verdict.reason}`)
	enterPhase(match, "Results", GameConfig.ResultsLength, function()
		close(match)
	end)
end

local function decide(match: Match)
	finish(match, MatchRules.decide(match.participants[1], match.participants[2]))
end

local function canAct(match: Match, participant: Participant): boolean
	return hasTime(match, participant) and participant.finishedAt == nil
end

-- Extra Time gives players different deadlines, so the round runs in stages: up to the next
-- deadline that still matters, then on again if someone can still cut.
local function continueRound(match: Match)
	local nextDeadline = math.huge
	for _, participant in match.participants do
		if canAct(match, participant) then
			nextDeadline = math.min(nextDeadline, participant.deadline)
		end
	end
	if nextDeadline == math.huge then
		decide(match)
	else
		enterPhase(match, "Active", nextDeadline - now(), function()
			continueRound(match)
		end)
	end
end

local function beginRound(match: Match)
	match.phase = "Active"
	match.activeSince = now()
	for _, participant in match.participants do
		participant.deadline = match.activeSince + GameConfig.RoundLength + participant.extraTime
	end
	continueRound(match)
end

local function isOver(match: Match): boolean
	local first, second = match.participants[1], match.participants[2]
	return MatchRules.isSettled(first, second)
		or not (canAct(match, first) or canAct(match, second))
end

function MatchService.start(first: Entrant, second: Entrant): Match
	local frame = pickFrame()
	local match: Match = {
		id = HttpService:GenerateGUID(false),
		frame = frame,
		phase = "Countdown",
		phaseEndsAt = 0,
		activeSince = 0,
		timer = nil,
		participants = { newParticipant(first, frame), newParticipant(second, frame) },
		verdict = nil,
	}
	for _, participant in match.participants do
		if participant.player then
			matchByPlayer[participant.player] = match
		end
	end

	DebugService.log(`match {match.id}: {first.name} vs {second.name} on {frame.id}`)
	enterPhase(match, "Countdown", GameConfig.Countdown, function()
		beginRound(match)
	end)
	return match
end

function MatchService.isInMatch(player: Player): boolean
	return matchByPlayer[player] ~= nil
end

local function recordSolve(match: Match, participant: Participant, finishedAt: number)
	local player = participant.player
	if player then
		local par = #match.frame.solution
		SolveMonitor.record(
			player,
			match.frame.id,
			participant.cuts,
			par,
			finishedAt - match.activeSince
		)
	end
end

-- Returns false, changing nothing, if the cut is not allowed right now.
function MatchService.applyCut(match: Match, index: number, cut: Types.Cut): boolean
	local participant = match.participants[index]
	if not canAct(match, participant) then
		return false
	end
	local pieces = CutLogic.applyCut(participant.pieces, cut, participant.nextId)
	if not pieces then
		return false
	end

	participant.pieces = pieces
	participant.nextId += 2
	participant.cuts += 1
	participant.hint = nil
	participant.hintOffTrack = false
	if CutLogic.isComplete(pieces, match.frame.slots) then
		local finishedAt = now()
		participant.finishedAt = finishedAt
		recordSolve(match, participant, finishedAt)
	end

	if isOver(match) then
		decide(match)
	else
		broadcast(match)
	end
	return true
end

-- Looks up the caller's own seat, so a client can never act for someone else.
local function findSeat(player: Player, matchId: string): (Match?, number)
	local match = matchByPlayer[player]
	if match and match.id == matchId then
		for index, participant in match.participants do
			if participant.player == player then
				return match, index
			end
		end
	end
	return nil, 0
end

function MatchService.requestCut(player: Player, request: Types.CutRequest)
	local match, index = findSeat(player, request.matchId)
	if match then
		MatchService.applyCut(match, index, request.cut)
	end
end

-- Hands out a fresh board. The cut count is kept on purpose: mistakes still cost.
function MatchService.requestReset(player: Player, matchId: string)
	local match, index = findSeat(player, matchId)
	if not match then
		return
	end
	local participant = match.participants[index]
	if #participant.pieces > 1 and canAct(match, participant) then
		-- Ids keep counting up, so late cuts aimed at the old board are refused.
		participant.pieces = CutLogic.newBoard(match.frame.board, participant.nextId)
		participant.nextId += 1
		participant.hint = nil
		participant.hintOffTrack = false
		broadcast(match)
	end
end

-- Sends the player one good cut. Asking again before using it is free.
function MatchService.requestHint(player: Player, matchId: string)
	local match, index = findSeat(player, matchId)
	if not match then
		return
	end
	local participant = match.participants[index]
	if participant.hintsLeft < 1 or participant.hint or not canAct(match, participant) then
		return
	end
	local hint = HintLogic.nextCut(match.frame, participant.pieces)
	if hint then
		participant.hint = hint
		participant.hintsLeft -= 1
	else
		participant.hintOffTrack = true -- not charged for
	end
	broadcast(match)
end

function MatchService.playerLeft(player: Player)
	local match = matchByPlayer[player]
	if not match then
		return
	end
	matchByPlayer[player] = nil
	for index, participant in match.participants do
		if participant.player == player then
			participant.player = nil
			if match.phase ~= "Results" then
				finish(match, { winner = 3 - index, reason = "Forfeit" })
			end
			return
		end
	end
end

return MatchService
