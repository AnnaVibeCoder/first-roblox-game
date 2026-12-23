--!strict
-- Logs perfect solves that are faster than a person could plausibly manage.
-- It never punishes anyone: one fast solve can be a remembered puzzle, so look for repeats.
-- The thresholds live here, not in GameConfig, because clients can read GameConfig.
-- This file has no requires so that it loads both in Roblox and in Lune.

local BASE_SECONDS = 1 -- time to look at the puzzle
local SECONDS_PER_CUT = 0.5 -- time to pick a line and press Cut

local SolveMonitor = {}

local flagsByPlayer: { [Player]: number } = {}

function SolveMonitor.isSuspicious(cuts: number, par: number, seconds: number): boolean
	return cuts <= par and seconds < BASE_SECONDS + SECONDS_PER_CUT * par
end

-- Call once for each finished board. seconds is measured from the start of the round.
function SolveMonitor.record(
	player: Player,
	frameId: string,
	cuts: number,
	par: number,
	seconds: number
)
	if not SolveMonitor.isSuspicious(cuts, par, seconds) then
		return
	end
	local flags = (flagsByPlayer[player] or 0) + 1
	flagsByPlayer[player] = flags
	local time = string.format("%.2f", seconds)
	warn(
		`[FairCut] suspicious solve: userId={player.UserId} frame={frameId} cuts={cuts} seconds={time} flagsThisSession={flags}`
	)
end

function SolveMonitor.clear(player: Player)
	flagsByPlayer[player] = nil
end

return SolveMonitor
