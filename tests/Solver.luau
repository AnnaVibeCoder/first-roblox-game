--!strict
-- Finds the true minimum number of cuts for a frame by iterative deepening.

local CutLogic = require("../src/shared/CutLogic")
local Types = require("../src/shared/Types")

local Solver = {}

local function key(pieces: { Types.Piece }): string
	local parts = {}
	for _, piece in pieces do
		table.insert(parts, `{math.min(piece.w, piece.h)}x{math.max(piece.w, piece.h)}`)
	end
	table.sort(parts)
	return table.concat(parts, ",")
end

function Solver.solve(board: Types.Size, slots: { Types.Size }, maxCuts: number): { Types.Cut }?
	local cuts: { Types.Cut } = {}

	local function search(
		pieces: { Types.Piece },
		left: number,
		seen: { [string]: number }
	): boolean
		if CutLogic.isComplete(pieces, slots) then
			return true
		end
		local stateKey = key(pieces)
		if left == 0 or (seen[stateKey] or -1) >= left then
			return false
		end
		seen[stateKey] = left
		local nextId = 2 * #cuts + 2
		for _, piece in pieces do
			for _, axis in { "X", "Y" } :: { Types.Axis } do
				for offset = 1, (if axis == "X" then piece.w else piece.h) - 1 do
					local cut: Types.Cut = { pieceId = piece.id, axis = axis, offset = offset }
					local after = CutLogic.applyCut(pieces, cut, nextId)
					assert(after, "solver made an illegal cut")
					table.insert(cuts, cut)
					if search(after, left - 1, seen) then
						return true
					end
					table.remove(cuts)
				end
			end
		end
		return false
	end

	for limit = 0, maxCuts do
		if search(CutLogic.newBoard(board, 1), limit, {}) then
			return cuts
		end
	end
	return nil
end

return Solver
