--!strict
-- Rule and puzzle tests. Run from the project folder: lune run tests/run

local process = require("@lune/process")

local CutLogic = require("../src/shared/CutLogic")
local Frames = require("../src/server/Data/Frames")
local GameConfig = require("../src/shared/Config/GameConfig")
local MatchRules = require("../src/shared/MatchRules")
local Net = require("../src/shared/Net")
local RateLimiter = require("../src/server/RateLimiter")
local SolveMonitor = require("../src/server/SolveMonitor")
local Solver = require("./Solver")

local passed, failed = 0, 0

local function test(name: string, body: () -> ())
	local ok, problem = pcall(body)
	if ok then
		passed += 1
		print(`PASS  {name}`)
	else
		failed += 1
		print(`FAIL  {name}\n      {problem}`)
	end
end

local function equal(actual: any, expected: any)
	if actual ~= expected then
		error(`expected {expected}, got {actual}`, 2)
	end
end

test("a cut splits one piece into two that cover the same area", function()
	local pieces = CutLogic.applyCut(
		CutLogic.newBoard({ w = 6, h = 4 }, 1),
		{ pieceId = 1, axis = "X", offset = 2 },
		2
	)
	assert(pieces, "a legal cut was refused")
	equal(#pieces, 2)
	equal(pieces[1].w, 2)
	equal(pieces[2].x, 2)
	equal(pieces[2].w, 4)
	equal(pieces[2].id, 3)
end)

test("illegal cuts are refused", function()
	local board = CutLogic.newBoard({ w = 6, h = 4 }, 1)
	equal(CutLogic.applyCut(board, { pieceId = 9, axis = "X", offset = 1 }, 2), nil)
	for _, offset in { -1, 0, 1.5, 4, 5 } do
		equal(CutLogic.applyCut(board, { pieceId = 1, axis = "Y", offset = offset }, 2), nil)
	end
	equal(#board, 1)
end)

test("slots accept rotated pieces, and one piece cannot fill two slots", function()
	local pieces = CutLogic.newBoard({ w = 2, h = 5 }, 1)
	equal(CutLogic.isComplete(pieces, { { w = 5, h = 2 } }), true)
	equal(CutLogic.isComplete(pieces, { { w = 5, h = 2 }, { w = 2, h = 5 } }), false)
end)

test("winner order: finishing, then cuts, then time", function()
	local function check(a: any, b: any, winner: number?, reason: string)
		local verdict = MatchRules.decide(a, b)
		equal(verdict.winner, winner)
		equal(verdict.reason, reason)
	end
	check({ cuts = 9, finishedAt = 40 }, { cuts = 1 }, 1, "OnlyFinisher")
	check({ cuts = 1 }, { cuts = 9, finishedAt = 40 }, 2, "OnlyFinisher")
	check({ cuts = 4, finishedAt = 5 }, { cuts = 3, finishedAt = 40 }, 2, "FewerCuts")
	check({ cuts = 3, finishedAt = 5 }, { cuts = 3, finishedAt = 6 }, 1, "Faster")
	check({ cuts = 3, finishedAt = 5 }, { cuts = 3, finishedAt = 5 }, nil, "Tie")
	check({ cuts = 3 }, { cuts = 0 }, nil, "NobodyFinished")
end)

test("the round ends early only when the trailing player cannot win", function()
	equal(MatchRules.isSettled({ cuts = 4, finishedAt = 5 }, { cuts = 2 }), false)
	equal(MatchRules.isSettled({ cuts = 4, finishedAt = 5 }, { cuts = 3 }), true)
	equal(MatchRules.isSettled({ cuts = 3 }, { cuts = 4, finishedAt = 5 }), true)
	equal(MatchRules.isSettled({ cuts = 9 }, { cuts = 9 }), false)
end)

test("malformed remote payloads are refused", function()
	local good = { matchId = "m", cut = { pieceId = 1, axis = "X", offset = 2 } }
	assert(Net.parseCut(good))
	local nan, inf = 0 / 0, math.huge
	for _, offset in { nan, inf, -inf, 1.5, "2", {}, false } :: { any } do
		equal(
			Net.parseCut({ matchId = "m", cut = { pieceId = 1, axis = "X", offset = offset } }),
			nil
		)
	end
	equal(Net.parseCut(nil), nil)
	equal(Net.parseCut("cut"), nil)
	equal(Net.parseCut({ matchId = "m" }), nil)
	equal(Net.parseCut({ matchId = "m", cut = { pieceId = 1, axis = "Z", offset = 1 } }), nil)
	equal(Net.parseCut({ matchId = 5, cut = good.cut }), nil)
	equal(Net.parseMatchId(string.rep("x", 65)), nil)
	equal(Net.parseQueue("true"), nil)
	equal(Net.parseQueue(false), false)
end)

test("rate limiter allows a burst, then refills", function()
	local limiter = RateLimiter.new(2, 1)
	local player = "someone" :: any
	equal(limiter.allow(player, 0), true)
	equal(limiter.allow(player, 0), true)
	equal(limiter.allow(player, 0), false)
	equal(limiter.allow(player, 1), true)
	equal(limiter.allow(player, 1), false)
end)

test("only perfect solves at inhuman speed are suspicious", function()
	equal(SolveMonitor.isSuspicious(3, 3, 0.4), true)
	equal(SolveMonitor.isSuspicious(3, 3, 2.5), false)
	equal(SolveMonitor.isSuspicious(4, 3, 0.4), false)
	equal(SolveMonitor.isSuspicious(5, 5, 3.4), true)
end)

test("no puzzle can be solved in a single burst of cuts", function()
	local limit = GameConfig.RateLimits.Cut
	for _, frame in Frames do
		local limiter = RateLimiter.new(limit.burst, limit.perSecond)
		local accepted = 0
		for _ in frame.solution do
			if limiter.allow("bot" :: any, 0) then
				accepted += 1
			end
		end
		assert(accepted < #frame.solution, `{frame.id} can be solved instantly`)
	end
end)

for _, frame in Frames do
	test(`puzzle {frame.id}: solution works and is the shortest`, function()
		local pieces = CutLogic.newBoard(frame.board, 1)
		for index, cut in frame.solution do
			local after = CutLogic.applyCut(pieces, cut, index * 2)
			assert(after, `cut {index} is illegal`)
			pieces = after
		end
		equal(CutLogic.isComplete(pieces, frame.slots), true)
		local best = Solver.solve(frame.board, frame.slots, #frame.solution)
		assert(best, "the solver found no solution")
		equal(#best, #frame.solution)
	end)
end

print(`\n{passed} passed, {failed} failed`)
if failed > 0 then
	process.exit(1)
end
