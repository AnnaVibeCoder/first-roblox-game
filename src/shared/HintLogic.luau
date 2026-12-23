--!strict
-- Pure: finds a cut that keeps the player on the known shortest solution.
-- Only the server has solutions, so only the server can use this.

local CutLogic = require("./CutLogic")
local Types = require("./Types")

local HintLogic = {}

-- Pieces never move, so a rectangle identifies a piece whatever its id is.
local function key(piece: Types.Piece): string
	return `{piece.x},{piece.y},{piece.w},{piece.h}`
end

-- Returns nil if the board has a piece the solution never makes: it needs a fresh board.
function HintLogic.nextCut(frame: Types.Frame, pieces: { Types.Piece }): Types.Cut?
	-- Replay the solution, noting how each rectangle along the way is split.
	local known: { [string]: boolean } = {}
	local splits: { [string]: Types.Cut } = {}
	local board = CutLogic.newBoard(frame.board, 1)
	known[key(board[1])] = true
	for index, cut in frame.solution do
		for _, piece in board do
			if piece.id == cut.pieceId then
				splits[key(piece)] = cut
			end
		end
		board = CutLogic.applyCut(board, cut, index * 2) or board
		for _, piece in board do
			known[key(piece)] = true
		end
	end

	local hint: Types.Cut? = nil
	for _, piece in pieces do
		if not known[key(piece)] then
			return nil
		end
		local split = splits[key(piece)]
		if split and not hint then
			hint = { pieceId = piece.id, axis = split.axis, offset = split.offset }
		end
	end
	return hint
end

return HintLogic
