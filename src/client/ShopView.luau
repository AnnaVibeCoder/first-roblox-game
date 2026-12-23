--!strict
-- The shop: buy a pass, or equip what it unlocked. It only opens when the player asks,
-- and it shows the look of every option before anyone pays.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = Shared:WaitForChild("Config")
local Cosmetics = require(Config:WaitForChild("Cosmetics"))
local Passes = require(Config:WaitForChild("Passes"))
local Prices = require(script.Parent:WaitForChild("Prices"))
local Widgets = require(script.Parent:WaitForChild("Widgets"))

export type Callbacks = {
	onBuy: (gamePassId: number) -> (),
	onEquip: (key: string, optionId: string) -> (),
}

export type ShopView = {
	render: (state: Cosmetics.ShopState) -> (),
	setAvailable: (available: boolean) -> (),
}

type Row = { frame: Frame, refresh: (state: Cosmetics.ShopState) -> (), loadPrice: () -> () }

local ROW_HEIGHT = 128
local BUY_WIDTH = 104

local ShopView = {}

-- A strip of the option's colors. It is its own frame because a gradient put on the
-- button would tint the button's text as well.
local function styleOption(button: TextButton, option: Cosmetics.Option)
	button.BackgroundColor3 = Widgets.Colors.Panel
	button.TextScaled = true
	button.TextYAlignment = Enum.TextYAlignment.Top
	local textLimit = Instance.new("UITextSizeConstraint")
	textLimit.MaxTextSize = 14
	textLimit.Parent = button
	local padding = Instance.new("UIPadding")
	padding.PaddingTop = UDim.new(0, 6)
	padding.PaddingBottom = UDim.new(0, 6)
	padding.PaddingLeft = UDim.new(0, 4)
	padding.PaddingRight = UDim.new(0, 4)
	padding.Parent = button

	local first, last = option.colors[1], option.colors[#option.colors]
	if not first then
		return
	end
	local strip = Instance.new("Frame")
	strip.Name = "Colors"
	strip.AnchorPoint = Vector2.new(0, 1)
	strip.Position = UDim2.fromScale(0, 1)
	strip.Size = UDim2.new(1, 0, 0, 10)
	strip.BorderSizePixel = 0
	strip.BackgroundColor3 = Color3.new(1, 1, 1)
	strip.Parent = button
	local gradient = Instance.new("UIGradient")
	gradient.Color = ColorSequence.new(Color3.fromHex(first), Color3.fromHex(last))
	gradient.Parent = strip
end

local function makeRow(
	pass: Passes.Pass,
	order: number,
	parent: Instance,
	callbacks: Callbacks
): Row
	local gamePassId = pass.gamePassId
	local onSale = pass.enabled and gamePassId ~= nil
	local priceText: string? = nil -- the real price, once Roblox has told us
	local notForSale = false
	local loading = false
	local current: Cosmetics.ShopState = { owned = {}, loadout = {} }

	local frame = Instance.new("Frame")
	frame.Name = pass.key
	frame.LayoutOrder = order
	frame.Size = UDim2.new(1, 0, 0, ROW_HEIGHT)
	frame.BackgroundColor3 = Widgets.Colors.Row
	frame.Visible = false
	frame.Parent = parent
	Widgets.round(frame)

	local textSize = UDim2.new(1, -BUY_WIDTH - 32, 0, 24)
	local title = Widgets.label("Title", UDim2.fromOffset(12, 8), textSize, frame, 20)
	title.Text = pass.displayName
	title.TextXAlignment = Enum.TextXAlignment.Left
	local about = Widgets.label(
		"About",
		UDim2.fromOffset(12, 34),
		UDim2.new(1, -BUY_WIDTH - 32, 0, 32),
		frame,
		14
	)
	about.Text = pass.description
	about.TextWrapped = true
	about.TextXAlignment = Enum.TextXAlignment.Left

	local buyButton = Widgets.button(
		"Buy",
		UDim2.new(1, -BUY_WIDTH - 12, 0, 14),
		UDim2.fromOffset(BUY_WIDTH, 44),
		frame,
		16
	)

	local options = Cosmetics.optionsFor(pass.key)
	local optionButtons: { [string]: TextButton } = {}
	for index, option in options do
		local button = Widgets.button(
			option.id,
			UDim2.new((index - 1) / #options, 4, 0, 74),
			UDim2.new(1 / #options, -8, 0, 44),
			frame,
			13
		)
		styleOption(button, option)
		button.Activated:Connect(function()
			if Cosmetics.canEquip(current.owned, pass.key, option.id) then
				callbacks.onEquip(pass.key, option.id)
			end
		end)
		optionButtons[option.id] = button
	end

	local function refresh(state: Cosmetics.ShopState)
		current = state
		local owned = state.owned[pass.key] == true
		frame.Visible = owned or onSale
		if owned then
			buyButton.Text = "Owned"
		elseif notForSale then
			buyButton.Text = "Not on sale"
		else
			buyButton.Text = if priceText then `Buy {priceText}` else "Buy"
		end
		Widgets.setEnabled(buyButton, not owned and not notForSale, Widgets.Colors.Buy)

		local equippedId = Cosmetics.equipped(state.loadout, pass.key).id
		for _, option in options do
			local button = optionButtons[option.id]
			local usable = Cosmetics.canEquip(state.owned, pass.key, option.id)
			button.Text = if option.id == equippedId then `✓ {option.name}` else option.name
			button.AutoButtonColor = usable
		end
	end

	buyButton.Activated:Connect(function()
		if onSale and gamePassId and not notForSale and not current.owned[pass.key] then
			callbacks.onBuy(gamePassId)
		end
	end)

	local function loadPrice()
		if not onSale or not gamePassId or priceText or loading then
			return
		end
		loading = true
		local price = Prices.fetch(gamePassId, Enum.InfoType.GamePass)
		loading = false
		if price then
			notForSale = not price.forSale
			priceText = price.text
			refresh(current)
		end
	end

	return { frame = frame, refresh = refresh, loadPrice = loadPrice }
end

function ShopView.new(playerGui: Instance, callbacks: Callbacks): ShopView
	local rows: { Row } = {}
	local available = true
	local open = false

	local gui = Instance.new("ScreenGui")
	gui.Name = "Shop"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 1

	-- Sits just above the queue button.
	local openButton =
		Widgets.button("Shop", UDim2.new(0.5, -110, 1, -132), UDim2.fromOffset(220, 48), gui)

	local panel = Instance.new("Frame")
	panel.Name = "Panel"
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.fromScale(0.94, 0.94)
	panel.BackgroundColor3 = Widgets.Colors.Panel
	panel.Active = true -- stops taps reaching the game behind it
	panel.Parent = gui
	Widgets.round(panel)
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(560, 500)
	limit.Parent = panel

	local heading =
		Widgets.label("Heading", UDim2.fromOffset(16, 10), UDim2.new(1, -90, 0, 32), panel)
	heading.Text = "Shop"
	heading.TextXAlignment = Enum.TextXAlignment.Left
	local note =
		Widgets.label("Note", UDim2.fromOffset(16, 42), UDim2.new(1, -90, 0, 18), panel, 14)
	note.Text = "Looks only. Nothing here helps you win."
	note.TextXAlignment = Enum.TextXAlignment.Left
	local closeButton =
		Widgets.button("X", UDim2.new(1, -56, 0, 12), UDim2.fromOffset(44, 44), panel)

	local list = Instance.new("ScrollingFrame")
	list.Name = "Passes"
	list.Position = UDim2.fromOffset(12, 68)
	list.Size = UDim2.new(1, -24, 1, -80)
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.ScrollBarThickness = 6
	list.CanvasSize = UDim2.new()
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.ScrollingDirection = Enum.ScrollingDirection.Y
	list.Parent = panel
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 10)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = list

	for order, pass in Passes do
		table.insert(rows, makeRow(pass, order, list, callbacks))
	end

	local function updateVisibility()
		local anythingToShow = false
		for _, row in rows do
			anythingToShow = anythingToShow or row.frame.Visible
		end
		open = open and available
		panel.Visible = open
		openButton.Visible = available and anythingToShow and not open
	end

	local function render(state: Cosmetics.ShopState)
		for _, row in rows do
			row.refresh(state)
		end
		updateVisibility()
	end

	local function setAvailable(nowAvailable: boolean)
		available = nowAvailable
		updateVisibility()
	end

	openButton.Activated:Connect(function()
		open = true
		updateVisibility()
		for _, row in rows do
			task.spawn(row.loadPrice)
		end
	end)
	closeButton.Activated:Connect(function()
		open = false
		updateVisibility()
	end)

	render({ owned = {}, loadout = {} })
	gui.Parent = playerGui
	return { render = render, setAvailable = setAvailable }
end

return ShopView
