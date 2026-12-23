--!strict
-- Rule and puzzle tests. Run from the project folder: lune run tests/run

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local Cosmetics = require("../src/shared/Config/Cosmetics")
local CutLogic = require("../src/shared/CutLogic")
local Frames = require("../src/server/Data/Frames")
local GameConfig = require("../src/shared/Config/GameConfig")
local HintLogic = require("../src/shared/HintLogic")
local LobbyLayout = require("../src/shared/Config/LobbyLayout")
local MatchRules = require("../src/shared/MatchRules")
local Net = require("../src/shared/Net")
local Passes = require("../src/shared/Config/Passes")
local RateLimiter = require("../src/server/RateLimiter")
local SolveMonitor = require("../src/server/SolveMonitor")
local Upgrades = require("../src/shared/Config/Upgrades")
local Wallet = require("../src/server/Wallet")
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

test("every pass unlocks something, and enabled passes can really be bought", function()
	local keys: { [string]: boolean } = {}
	local ids: { [number]: boolean } = {}
	for _, pass in Passes do
		assert(not keys[pass.key], `{pass.key} is listed twice`)
		keys[pass.key] = true
		assert(#Cosmetics.optionsFor(pass.key) >= 2, `{pass.key} unlocks nothing`)
		assert(pass.gamePassId or not pass.enabled, `{pass.key} is enabled without an id`)
		if pass.gamePassId then
			assert(not ids[pass.gamePassId], `{pass.key} reuses another pass's id`)
			ids[pass.gamePassId] = true
		end
	end
end)

test("only owned or free cosmetics can be equipped", function()
	local owned = { SawSkins = true }
	equal(Cosmetics.canEquip(owned, "SawSkins", "Gold"), true)
	equal(Cosmetics.canEquip(owned, "BoardThemes", "Walnut"), false)
	equal(Cosmetics.canEquip(owned, "BoardThemes", "Default"), true)
	equal(Cosmetics.canEquip(owned, "SawSkins", "Walnut"), false)
	equal(Cosmetics.canEquip(owned, "Nonsense", "Default"), false)
end)

test("unlocking equips the first paid option but respects an earlier choice", function()
	local state: Cosmetics.ShopState = { owned = {}, loadout = { BoardThemes = "Default" } }
	Cosmetics.unlock(state, "SawSkins")
	Cosmetics.unlock(state, "BoardThemes")
	equal(Cosmetics.equipped(state.loadout, "SawSkins").id, "Gold")
	equal(Cosmetics.equipped(state.loadout, "BoardThemes").id, "Default")
	equal(state.owned.BoardThemes, true)
end)

test("malformed equip requests are refused", function()
	assert(Net.parseEquip({ key = "SawSkins", optionId = "Gold" }))
	equal(Net.parseEquip(nil), nil)
	equal(Net.parseEquip("SawSkins"), nil)
	equal(Net.parseEquip({ key = "SawSkins" }), nil)
	equal(Net.parseEquip({ key = 1, optionId = "Gold" }), nil)
	equal(Net.parseEquip({ key = "SawSkins", optionId = string.rep("x", 65) }), nil)
end)

test("the lobby model is anchored and leaves the spawn clear", function()
	local lobby = roblox.deserializeModel(fs.readFile("assets/Lobby.rbxm"))[1]
	local parts = 0
	for _, part in lobby:GetDescendants() do
		if part:IsA("BasePart") then
			parts += 1
			assert(part.Anchored, `{part.Name} would fall`)
			-- Half the part's real width, height and depth, with its rotation counted in.
			local cf, half = part.CFrame, part.Size / 2
			local right, up, look =
				cf.RightVector * half.X, cf.UpVector * half.Y, cf.LookVector * half.Z
			local x = math.abs(right.X) + math.abs(up.X) + math.abs(look.X)
			local y = math.abs(right.Y) + math.abs(up.Y) + math.abs(look.Y)
			local z = math.abs(right.Z) + math.abs(up.Z) + math.abs(look.Z)
			-- Players appear in x -5..5, z 72..80. Anything under y = 0.5 is just paving.
			local overlaps = math.abs(cf.X) < 5 + x
				and math.abs(cf.Z - 76) < 4 + z
				and cf.Y + y > 0.5
				and cf.Y - y < 8
			assert(not (overlaps and part.CanCollide), `{part.Name} blocks the spawn`)
		end
	end
	assert(parts > 0 and parts < 2500, `{parts} parts is too many for phones`)
end)

test("a Robux purchase is paid out exactly once", function()
	local wallet = Wallet.read(nil)
	equal(Wallet.addPurchase(wallet, "a", 100), true)
	equal(Wallet.addPurchase(wallet, "a", 100), false)
	equal(wallet.coins, 100)
	for index = 1, 150 do
		Wallet.addPurchase(wallet, `p{index}`, 1)
	end
	equal(#wallet.receipts, 100)
	equal(Wallet.addPurchase(wallet, "p150", 1), false)
end)

test("a match reward is paid out exactly once", function()
	local wallet = Wallet.read(nil)
	equal(Wallet.addReward(wallet, "m1", 25), true)
	equal(Wallet.addReward(wallet, "m1", 25), false)
	equal(Wallet.addReward(wallet, "m2", 10), true)
	equal(wallet.coins, 35)
end)

test("upgrades need enough coins and cannot be bought twice at once", function()
	local wallet = Wallet.read({ coins = 250 })
	equal(Wallet.buyLevel(wallet, "ExtraTime", 0, 100), true)
	equal(Wallet.buyLevel(wallet, "ExtraTime", 0, 100), false)
	equal(Wallet.buyLevel(wallet, "ExtraTime", 1, 200), false)
	equal(wallet.coins, 150)
	equal(wallet.levels.ExtraTime, 1)
end)

test("reading a save never shares tables with it", function()
	local saved = { coins = 5, levels = { Hints = 1 }, receipts = { "a" } }
	local wallet = Wallet.read(saved)
	wallet.levels.Hints = 2
	Wallet.addPurchase(wallet, "b", 1)
	equal(saved.levels.Hints, 1)
	equal(#saved.receipts, 1)
end)

test("the upgrade list is sound", function()
	local ids: { [number]: boolean } = {}
	local shortest = math.huge
	for _, frame in Frames do
		shortest = math.min(shortest, #frame.solution)
	end
	for _, upgrade in Upgrades.List do
		equal(#upgrade.prices, #upgrade.values)
		equal(Upgrades.value(upgrade.key, 0), 0)
		equal(Upgrades.value(upgrade.key, 99), upgrade.values[#upgrade.values])
	end
	assert(Upgrades.value("Hints", 99) < shortest, "hints alone would solve a puzzle")
	for _, pack in Upgrades.CoinPacks do
		assert(pack.productId or not pack.enabled, `{pack.coins} coins is enabled without an id`)
		if pack.productId then
			assert(not ids[pack.productId], "two packs share a product id")
			ids[pack.productId] = true
		end
	end
end)

test("following hints from a new board solves every puzzle in the fewest cuts", function()
	for _, frame in Frames do
		-- Reset boards start at a higher id, so do not start at 1.
		local pieces, nextId, cuts = CutLogic.newBoard(frame.board, 40), 41, 0
		while not CutLogic.isComplete(pieces, frame.slots) do
			local hint = HintLogic.nextCut(frame, pieces)
			assert(hint, `{frame.id} ran out of hints`)
			local after = CutLogic.applyCut(pieces, hint, nextId)
			assert(after, `{frame.id} got an illegal hint`)
			pieces = after
			nextId += 2
			cuts += 1
		end
		equal(cuts, #frame.solution)
	end
end)

test("there is no hint for a board that has left the solution", function()
	local frame = Frames[2] -- 6x5, first cut is X 1
	local pieces = CutLogic.applyCut(
		CutLogic.newBoard(frame.board, 1),
		{ pieceId = 1, axis = "Y", offset = 4 },
		2
	)
	assert(pieces)
	equal(HintLogic.nextCut(frame, pieces), nil)
end)

-- Checks a real build, because Rojo silently ignores properties it cannot save, such as
-- a part's Position (use CFrame).
test("in the built game, the floor is under the garden and players spawn on the path", function()
	local build = process.exec("rojo", { "build", "-o", "verify.rbxlx" })
	assert(build.ok, build.stderr)
	local place = roblox.deserializePlace(fs.readFile("verify.rbxlx"))
	local world = place:GetService("Workspace")
	local floor, spawn = world:FindFirstChild("Baseplate"), world:FindFirstChild("LobbySpawn")
	local floorTop = floor.CFrame.Y + floor.Size.Y / 2
	assert(floorTop <= LobbyLayout.Pond.floorY, `the floor's top is at {floorTop}`)
	equal(spawn.CFrame.X, 0)
	equal(spawn.CFrame.Z, 76)
	assert(math.abs(spawn.CFrame.Y) < 0.5, `the spawn is at height {spawn.CFrame.Y}`)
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
