--!strict
-- Pure cutting rules, shared so the client can highlight fits. The server decides.

local Types = require("./Types")

type Size = Types.Size
type Piece = Types.Piece
type Cut = Types.Cut

local CutLogic = {}

function CutLogic.newBoard(board: Size, id: number): { Piece }
	return { { id = id, x = 0, y = 0, w = board.w, h = board.h } }
end

local function findPiece(pieces: { Piece }, id: number): number?
	for index, piece in pieces do
		if piece.id == id then
			return index
		end
	end
	return nil
end

-- Returns a new piece list, or nil if the cut is illegal.
-- The two halves take ids nextId (left/top) and nextId + 1 (right/bottom).
function CutLogic.applyCut(pieces: { Piece }, cut: Cut, nextId: number): { Piece }?
	local index = findPiece(pieces, cut.pieceId)
	if not index then
		return nil
	end

	local piece = pieces[index]
	local length = if cut.axis == "X" then piece.w else piece.h
	if cut.offset % 1 ~= 0 or cut.offset < 1 or cut.offset >= length then
		return nil
	end

	local first = table.clone(piece)
	local second = table.clone(piece)
	first.id = nextId
	second.id = nextId + 1
	if cut.axis == "X" then
		first.w = cut.offset
		second.x += cut.offset
		second.w -= cut.offset
	else
		first.h = cut.offset
		second.y += cut.offset
		second.h -= cut.offset
	end

	local result = table.clone(pieces)
	table.remove(result, index)
	table.insert(result, first)
	table.insert(result, second)
	return result
end

local function fits(piece: Piece, slot: Size): boolean
	return (piece.w == slot.w and piece.h == slot.h) or (piece.w == slot.h and piece.h == slot.w)
end

-- Maps slot index -> id of the piece filling it. Fits are exact, so taking the
-- first free match for each slot is always optimal.
function CutLogic.matchSlots(pieces: { Piece }, slots: { Size }): { [number]: number }
	local filled: { [number]: number } = {}
	local used: { [number]: boolean } = {}
	for slotIndex, slot in slots do
		for _, piece in pieces do
			if not used[piece.id] and fits(piece, slot) then
				used[piece.id] = true
				filled[slotIndex] = piece.id
				break
			end
		end
	end
	return filled
end

function CutLogic.isComplete(pieces: { Piece }, slots: { Size }): boolean
	local filled = CutLogic.matchSlots(pieces, slots)
	for slotIndex in slots do
		if not filled[slotIndex] then
			return false
		end
	end
	return true
end

return CutLogic
