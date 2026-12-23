--!strict
-- Pure win rules: finishing beats not finishing, then fewest cuts, then earliest finish.

local Types = require("./Types")

export type Standing = { cuts: number, finishedAt: number? }

-- winner is 1 or 2, or nil for a draw.
export type Verdict = { winner: number?, reason: Types.Reason }

local MatchRules = {}

function MatchRules.decide(first: Standing, second: Standing): Verdict
	local firstAt, secondAt = first.finishedAt, second.finishedAt
	if not firstAt and not secondAt then
		return { winner = nil, reason = "NobodyFinished" }
	elseif not secondAt then
		return { winner = 1, reason = "OnlyFinisher" }
	elseif not firstAt then
		return { winner = 2, reason = "OnlyFinisher" }
	elseif first.cuts ~= second.cuts then
		return { winner = if first.cuts < second.cuts then 1 else 2, reason = "FewerCuts" }
	elseif firstAt ~= secondAt then
		return { winner = if firstAt < secondAt then 1 else 2, reason = "Faster" }
	end
	return { winner = nil, reason = "Tie" }
end

-- An unfinished player needs at least one more cut, and loses ties on time.
local function cannotCatch(chaser: Standing, finisher: Standing): boolean
	return chaser.cuts + 1 >= finisher.cuts
end

-- True once no further cut can change the winner.
function MatchRules.isSettled(first: Standing, second: Standing): boolean
	if first.finishedAt and second.finishedAt then
		return true
	elseif first.finishedAt then
		return cannotCatch(second, first)
	elseif second.finishedAt then
		return cannotCatch(first, second)
	end
	return false
end

return MatchRules
