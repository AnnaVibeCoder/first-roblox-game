--!strict
-- Hand-made puzzles. Kept on the server so the solution never reaches clients.
-- tests/run.luau proves each solution works and is as short as possible.
-- Piece ids: the board is 1, then each cut makes the next two ids (2 and 3, 4 and 5, ...).
-- This file has no requires so that it loads both in Roblox and in Lune.

local function size(w: number, h: number): { w: number, h: number }
	return { w = w, h = h }
end

local function cut(
	pieceId: number,
	axis: "X" | "Y",
	offset: number
): { pieceId: number, axis: "X" | "Y", offset: number }
	return { pieceId = pieceId, axis = axis, offset = offset }
end

return {
	{
		id = "TwoRails",
		board = size(6, 4),
		slots = { size(3, 2), size(4, 2) },
		solution = { cut(1, "X", 1), cut(3, "X", 2), cut(5, "Y", 2) },
	},
	{
		id = "SquareAndPost",
		board = size(6, 5),
		slots = { size(3, 3), size(2, 5) },
		solution = { cut(1, "X", 1), cut(3, "X", 2), cut(5, "Y", 2) },
	},
	{
		id = "ShelfTrio",
		board = size(7, 5),
		slots = { size(5, 2), size(3, 3), size(2, 2) },
		solution = { cut(1, "Y", 2), cut(2, "X", 2), cut(3, "X", 3) },
	},
	{
		id = "TightTrio",
		board = size(8, 5),
		slots = { size(5, 3), size(3, 2), size(2, 4) },
		solution = { cut(1, "X", 1), cut(3, "X", 3), cut(5, "Y", 2), cut(7, "X", 2) },
	},
	{
		id = "BigPanel",
		board = size(8, 6),
		slots = { size(5, 4), size(3, 3), size(2, 6) },
		solution = { cut(1, "Y", 2), cut(2, "X", 2), cut(3, "X", 3), cut(6, "Y", 1) },
	},
	{
		id = "Window",
		board = size(8, 6),
		slots = { size(4, 4), size(4, 2), size(3, 3) },
		solution = { cut(1, "X", 1), cut(3, "X", 3), cut(4, "Y", 3), cut(5, "Y", 2) },
	},
	{
		id = "FourPane",
		board = size(8, 6),
		slots = { size(6, 2), size(4, 3), size(3, 2), size(2, 2) },
		solution = {
			cut(1, "X", 1),
			cut(3, "X", 2),
			cut(4, "Y", 2),
			cut(5, "X", 2),
			cut(9, "Y", 2),
		},
	},
}
