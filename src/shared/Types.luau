--!strict
-- Shared types. All board measurements are whole grid cells.

-- "X" splits a piece with a vertical line, offset cells from its left edge.
-- "Y" splits a piece with a horizontal line, offset cells from its top edge.
export type Axis = "X" | "Y"

export type Size = { w: number, h: number }

-- x/y are the piece's position on the original board; pieces never move.
export type Piece = { id: number, x: number, y: number, w: number, h: number }

export type Cut = { pieceId: number, axis: Axis, offset: number }

-- solution is a shortest list of cuts from a fresh board, so #solution is par.
export type Frame = { id: string, board: Size, slots: { Size }, solution: { Cut } }

export type Phase = "Lobby" | "Queued" | "Countdown" | "Active" | "Results"

export type Outcome = "Win" | "Lose" | "Draw"

export type Reason = "OnlyFinisher" | "FewerCuts" | "Faster" | "Tie" | "NobodyFinished" | "Forfeit"

export type OpponentView = { name: string, cuts: number, finished: boolean }

export type ResultView = { outcome: Outcome, reason: Reason, par: number }

-- Everything after the board size is only sent once the round is Active, so that
-- nobody can study the puzzle during the countdown.
export type MatchView = {
	matchId: string,
	phaseEndsAt: number, -- on the workspace:GetServerTimeNow() clock
	board: Size?,
	slots: { Size },
	pieces: { Piece },
	cuts: number,
	finished: boolean,
	opponent: OpponentView,
	result: ResultView?,
}

export type Snapshot = { phase: Phase, match: MatchView? }

export type CutRequest = { matchId: string, cut: Cut }

return nil
