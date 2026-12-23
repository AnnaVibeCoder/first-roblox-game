--!strict
-- Plain Milestone 1 interface, built in code. It draws server snapshots in the player's
-- equipped look. Its only other state is the cut line picked but not yet made.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CutLogic = require(Shared:WaitForChild("CutLogic"))
local Cosmetics = require(Shared:WaitForChild("Config"):WaitForChild("Cosmetics"))
local Types = require(Shared:WaitForChild("Types"))
local VictoryEffect = require(script.Parent:WaitForChild("VictoryEffect"))
local Widgets = require(script.Parent:WaitForChild("Widgets"))

export type Callbacks = {
	onQueue: (join: boolean) -> (),
	onCut: (matchId: string, cut: Types.Cut) -> (),
	onReset: (matchId: string) -> (),
	onHint: (matchId: string) -> (),
}

export type DuelView = {
	render: (snapshot: Types.Snapshot) -> (),
	setLoadout: (loadout: Cosmetics.Loadout) -> (),
	updateTimer: (serverNow: number) -> (),
}

type Rect = { x: number, y: number, w: number, h: number }

local COLORS = {
	Fitted = Color3.fromRGB(110, 190, 120),
	Slot = Color3.fromRGB(60, 68, 82),
	LineOutline = Color3.fromRGB(20, 20, 20),
}
local SLOT_GAP = 0.5 -- in grid cells
local LINE_THICKNESS = 4 -- in pixels

local REASON_TEXT: { [Types.Reason]: string } = {
	OnlyFinisher = "Only one player finished",
	FewerCuts = "Fewest cuts wins",
	Faster = "Same cuts, faster finish wins",
	Tie = "Same cuts, same time",
	NobodyFinished = "Nobody finished in time",
	Forfeit = "Opponent left",
}
local OUTCOME_TEXT: { [Types.Outcome]: string } = {
	Win = "You win!",
	Lose = "You lose",
	Draw = "Draw",
}

local DuelView = {}

-- Places slots left to right, starting a new row when one would pass maxWidth.
local function layoutSlots(slots: { Types.Size }, maxWidth: number): ({ Rect }, number, number)
	local rects: { Rect } = {}
	local x, y, rowHeight, width = 0, 0, 0, 0
	for _, slot in slots do
		if x > 0 and x + slot.w > maxWidth then
			x = 0
			y += rowHeight + SLOT_GAP
			rowHeight = 0
		end
		table.insert(rects, { x = x, y = y, w = slot.w, h = slot.h })
		width = math.max(width, x + slot.w)
		rowHeight = math.max(rowHeight, slot.h)
		x += slot.w + SLOT_GAP
	end
	return rects, width, y + rowHeight
end

-- The grid line nearest to a point inside a piece, or nil for a 1x1 piece.
-- px and py are in cells from the piece's top-left corner.
local function nearestCut(piece: Types.Piece, px: number, py: number): Types.Cut?
	local best: Types.Cut? = nil
	local bestDistance = math.huge
	local function consider(axis: Types.Axis, position: number, length: number)
		if length < 2 then
			return
		end
		local offset = math.clamp(math.round(position), 1, length - 1)
		local distance = math.abs(position - offset)
		if distance < bestDistance then
			bestDistance = distance
			best = { pieceId = piece.id, axis = axis, offset = offset }
		end
	end
	consider("X", px, piece.w)
	consider("Y", py, piece.h)
	return best
end

function DuelView.new(playerGui: Instance, callbacks: Callbacks): DuelView
	local current: Types.Snapshot = { phase = "Lobby" }
	local selected: Types.Cut? = nil
	local loadout: Cosmetics.Loadout = {}
	local celebratedMatchId: string? = nil
	local shownHint: Types.Cut? = nil

	local gui = Instance.new("ScreenGui")
	gui.Name = "FairCut"
	gui.ResetOnSpawn = false

	local queueButton =
		Widgets.button("Queue", UDim2.new(0.5, -110, 1, -76), UDim2.fromOffset(220, 56), gui)

	local panel = Instance.new("Frame")
	panel.Name = "Duel"
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.fromScale(0.94, 0.94)
	panel.BackgroundColor3 = Widgets.Colors.Panel
	panel.Visible = false
	panel.Parent = gui

	local mine =
		Widgets.label("Mine", UDim2.fromScale(0.02, 0.02), UDim2.fromScale(0.3, 0.08), panel)
	local timer =
		Widgets.label("Timer", UDim2.fromScale(0.4, 0.02), UDim2.fromScale(0.2, 0.08), panel)
	local rival =
		Widgets.label("Rival", UDim2.fromScale(0.68, 0.02), UDim2.fromScale(0.3, 0.08), panel)
	local status =
		Widgets.label("Status", UDim2.fromScale(0.05, 0.1), UDim2.fromScale(0.9, 0.08), panel)

	local stageArea = Instance.new("Frame")
	stageArea.Name = "StageArea"
	stageArea.Position = UDim2.fromScale(0.03, 0.2)
	stageArea.Size = UDim2.new(0.94, 0, 0.8, -72)
	stageArea.BackgroundTransparency = 1
	stageArea.Parent = panel

	local cutButton =
		Widgets.button("Cut", UDim2.new(0.5, 8, 1, -60), UDim2.new(0.4, 0, 0, 50), panel)
	local resetButton =
		Widgets.button("New board", UDim2.new(0.1, -8, 1, -60), UDim2.new(0.4, 0, 0, 50), panel)

	local hintButton =
		Widgets.button("Hint", UDim2.new(0.35, 4, 1, -60), UDim2.new(0.3, -8, 0, 50), panel)

	-- Three buttons for players with the Hints upgrade, two for everyone else.
	local function layoutButtons(withHint: boolean)
		hintButton.Visible = withHint
		local width = if withHint then UDim2.new(0.3, -8, 0, 50) else UDim2.new(0.4, 0, 0, 50)
		resetButton.Size = width
		cutButton.Size = width
		resetButton.Position = if withHint
			then UDim2.new(0.05, 4, 1, -60)
			else UDim2.new(0.1, -8, 1, -60)
		cutButton.Position = if withHint
			then UDim2.new(0.65, 4, 1, -60)
			else UDim2.new(0.5, 8, 1, -60)
	end

	local function canCut(): boolean
		local match = current.match
		return current.phase == "Active"
			and match ~= nil
			and not match.finished
			and not match.timeUp
	end

	local drawStage: () -> ()

	local function themeColor(index: number): Color3
		return Color3.fromHex(Cosmetics.equipped(loadout, "BoardThemes").colors[index])
	end

	local function makeBlock(rect: Rect, units: Vector2, color: Color3, stage: Frame): TextButton
		local block = Instance.new("TextButton")
		block.Text = ""
		block.AutoButtonColor = false
		block.BorderSizePixel = 0
		block.BackgroundColor3 = color
		block.Position = UDim2.fromScale(rect.x / units.X, rect.y / units.Y)
		block.Size = UDim2.fromScale(rect.w / units.X, rect.h / units.Y)
		block.Parent = stage
		local edge = Instance.new("UIStroke")
		edge.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		edge.Color = themeColor(2)
		edge.Thickness = 2
		edge.Parent = block
		return block
	end

	local function drawLine(
		block: GuiObject,
		axis: Types.Axis,
		at: number,
		color: Color3,
		px: number
	): Frame
		local line = Instance.new("Frame")
		line.BorderSizePixel = 0
		line.BackgroundColor3 = color
		line.AnchorPoint = if axis == "X" then Vector2.new(0.5, 0) else Vector2.new(0, 0.5)
		line.Position = if axis == "X" then UDim2.fromScale(at, 0) else UDim2.fromScale(0, at)
		line.Size = if axis == "X" then UDim2.new(0, px, 1, 0) else UDim2.new(1, 0, 0, px)
		line.Parent = block
		return line
	end

	-- The chosen cut, in the player's saw skin. The outline keeps it visible on any board.
	local function drawSelectedCut(block: GuiObject, axis: Types.Axis, at: number)
		local colors = Cosmetics.equipped(loadout, "SawSkins").colors
		local line = drawLine(block, axis, at, Color3.new(1, 1, 1), LINE_THICKNESS)
		local gradient = Instance.new("UIGradient")
		gradient.Color = ColorSequence.new(Color3.fromHex(colors[1]), Color3.fromHex(colors[2]))
		gradient.Rotation = if axis == "X" then 90 else 0
		gradient.Parent = line
		local outline = Instance.new("UIStroke")
		outline.Color = COLORS.LineOutline
		outline.Thickness = 1
		outline.Parent = line
	end

	local function drawGrid(block: GuiObject, size: Types.Size)
		for offset = 1, size.w - 1 do
			drawLine(block, "X", offset / size.w, themeColor(2), 1)
		end
		for offset = 1, size.h - 1 do
			drawLine(block, "Y", offset / size.h, themeColor(2), 1)
		end
	end

	local function drawPiece(piece: Types.Piece, units: Vector2, fitted: boolean, stage: Frame)
		local block =
			makeBlock(piece, units, if fitted then COLORS.Fitted else themeColor(1), stage)
		drawGrid(block, piece)

		local cut = selected
		if cut and cut.pieceId == piece.id then
			local length = if cut.axis == "X" then piece.w else piece.h
			drawSelectedCut(block, cut.axis, cut.offset / length)
		end

		block.InputBegan:Connect(function(input: InputObject)
			local pressed = input.UserInputType == Enum.UserInputType.MouseButton1
				or input.UserInputType == Enum.UserInputType.Touch
			if not pressed or not canCut() then
				return
			end
			local fromCorner = Vector2.new(input.Position.X, input.Position.Y)
				- block.AbsolutePosition
			local px = fromCorner.X / block.AbsoluteSize.X * piece.w
			local py = fromCorner.Y / block.AbsoluteSize.Y * piece.h
			selected = nearestCut(piece, px, py)
			drawStage()
		end)
	end

	-- Draws the board and the slots at the same scale, so sizes compare by eye.
	function drawStage()
		stageArea:ClearAllChildren()
		local match = current.match
		local board = if match then match.board else nil
		Widgets.setEnabled(cutButton, canCut() and selected ~= nil)
		Widgets.setEnabled(resetButton, canCut() and match ~= nil and #match.pieces > 1)
		Widgets.setEnabled(
			hintButton,
			canCut() and match ~= nil and match.hintsLeft > 0 and match.hint == nil
		)
		if not match or not board then
			return
		end

		local wide = stageArea.AbsoluteSize.X >= stageArea.AbsoluteSize.Y
		local rects, slotsWidth, slotsHeight = layoutSlots(match.slots, board.w)
		local units = if wide
			then Vector2.new(board.w + 1 + slotsWidth, math.max(board.h, slotsHeight))
			else Vector2.new(math.max(board.w, slotsWidth), board.h + 1 + slotsHeight)

		local stage = Instance.new("Frame")
		stage.Name = "Stage"
		stage.AnchorPoint = Vector2.new(0.5, 0.5)
		stage.Position = UDim2.fromScale(0.5, 0.5)
		stage.Size = UDim2.fromScale(1, 1)
		stage.BackgroundTransparency = 1
		stage.Parent = stageArea
		local aspect = Instance.new("UIAspectRatioConstraint")
		aspect.AspectRatio = units.X / units.Y
		aspect.Parent = stage

		local filled = CutLogic.matchSlots(match.pieces, match.slots)
		local fitted: { [number]: boolean } = {}
		for slotIndex, rect in rects do
			local pieceId = filled[slotIndex]
			if pieceId then
				fitted[pieceId] = true
			end
			local shifted: Rect = {
				x = rect.x + (if wide then board.w + 1 else 0),
				y = rect.y + (if wide then 0 else board.h + 1),
				w = rect.w,
				h = rect.h,
			}
			local color = if pieceId then COLORS.Fitted else COLORS.Slot
			drawGrid(makeBlock(shifted, units, color, stage), rect)
		end
		for _, piece in match.pieces do
			drawPiece(piece, units, fitted[piece.id] == true, stage)
		end
	end

	local function statusText(match: Types.MatchView): string
		local result = match.result
		if result then
			local best = `Fewest possible: {result.par}`
			local coins = if result.coins > 0 then `. +{result.coins} coins` else ""
			return `{OUTCOME_TEXT[result.outcome]} {REASON_TEXT[result.reason]}. {best}{coins}`
		elseif current.phase == "Countdown" then
			return "Get ready..."
		elseif match.finished then
			return "Finished! Waiting for your opponent..."
		elseif match.timeUp then
			return "Time's up! Your opponent has Extra Time left..."
		elseif match.hintOffTrack then
			return "No hint fits this board. Press New board, then Hint again."
		elseif match.hint then
			return "Hint: the marked cut is a perfect one. Press Cut to use it."
		end
		return "Cut pieces to match every slot. Tap a grid line, then press Cut."
	end

	local function keepSelectionIfValid(match: Types.MatchView?)
		local cut = selected
		if not cut or not match or not canCut() then
			selected = nil
			return
		end
		for _, piece in match.pieces do
			if piece.id == cut.pieceId then
				return
			end
		end
		selected = nil
	end

	-- Picks a newly arrived hint, once, so the player can still choose something else.
	local function selectNewHint(match: Types.MatchView)
		local hint = match.hint
		local known = shownHint
		local isNew = hint
			and not (
				known
				and known.pieceId == hint.pieceId
				and known.axis == hint.axis
				and known.offset == hint.offset
			)
		if hint and isNew then
			selected = hint
		end
		shownHint = hint
	end

	-- Once per match, however many snapshots arrive during the results.
	local function celebrate(match: Types.MatchView)
		local effect = if match.result then match.result.winnerEffect else nil
		if effect and celebratedMatchId ~= match.matchId then
			celebratedMatchId = match.matchId
			VictoryEffect.play(effect, gui)
		end
	end

	local function render(snapshot: Types.Snapshot)
		current = snapshot
		local match = snapshot.match
		keepSelectionIfValid(match)

		panel.Visible = match ~= nil
		queueButton.Visible = match == nil
		queueButton.Text = if snapshot.phase == "Queued" then "Leave queue" else "Queue for duel"
		if match then
			mine.Text = `You: {match.cuts} cuts`
			local done = if match.opponent.finished then " (done)" else ""
			rival.Text = `{match.opponent.name}: {match.opponent.cuts} cuts{done}`
			status.Text = statusText(match)
			celebrate(match)
			selectNewHint(match)
			hintButton.Text = `Hint ({match.hintsLeft})`
			layoutButtons(match.hintsLeft > 0 or hintButton.Visible)
		else
			shownHint = nil
			layoutButtons(false)
		end
		drawStage()
	end

	local function setLoadout(newLoadout: Cosmetics.Loadout)
		loadout = newLoadout
		drawStage()
	end

	local function updateTimer(serverNow: number)
		local match = current.match
		if match then
			timer.Text = tostring(math.max(0, math.ceil(match.phaseEndsAt - serverNow)))
		end
	end

	queueButton.Activated:Connect(function()
		callbacks.onQueue(current.phase ~= "Queued")
	end)
	cutButton.Activated:Connect(function()
		local match = current.match
		if match and selected and canCut() then
			callbacks.onCut(match.matchId, selected)
		end
	end)
	resetButton.Activated:Connect(function()
		local match = current.match
		if match and canCut() then
			callbacks.onReset(match.matchId)
		end
	end)

	hintButton.Activated:Connect(function()
		local match = current.match
		if match and canCut() and match.hintsLeft > 0 and not match.hint then
			callbacks.onHint(match.matchId)
		end
	end)

	gui.Parent = playerGui
	render(current)
	return { render = render, setLoadout = setLoadout, updateTimer = updateTimer }
end

return DuelView
