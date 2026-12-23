--!strict
-- The upgrade shop at the garden stall, and the coin counter. Opens when the player uses
-- the stall. Everything shown comes from the server's last WalletUpdate.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Types = require(Shared:WaitForChild("Types"))
local Upgrades = require(Shared:WaitForChild("Config"):WaitForChild("Upgrades"))
local Prices = require(script.Parent:WaitForChild("Prices"))
local Widgets = require(script.Parent:WaitForChild("Widgets"))

export type Callbacks = {
	onUpgrade: (key: string) -> (),
	onBuyCoins: (productId: number) -> (),
}

export type UpgradeShopView = {
	render: (wallet: Types.WalletView) -> (),
	open: () -> (),
	setAvailable: (available: boolean) -> (),
}

local GOLD = Color3.fromRGB(255, 208, 96)
local ROW_HEIGHT = 104
local BUY_WIDTH = 124

local UpgradeShopView = {}

local function makeRow(name: string, order: number, height: number, parent: Instance): Frame
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.LayoutOrder = order
	frame.Size = UDim2.new(1, 0, 0, height)
	frame.BackgroundColor3 = Widgets.Colors.Row
	frame.Parent = parent
	Widgets.round(frame)
	return frame
end

local function leftLabel(name: string, y: number, height: number, parent: Instance, size: number)
	local label = Widgets.label(
		name,
		UDim2.fromOffset(12, y),
		UDim2.new(1, -BUY_WIDTH - 36, 0, height),
		parent,
		size
	)
	label.TextXAlignment = Enum.TextXAlignment.Left
	return label
end

local function makeUpgradeRow(
	upgrade: Upgrades.Upgrade,
	order: number,
	parent: Instance,
	onUpgrade: (key: string) -> ()
): (wallet: Types.WalletView?) -> ()
	local frame = makeRow(upgrade.key, order, ROW_HEIGHT, parent)
	local title = leftLabel("Title", 8, 24, frame, 20)
	local about = leftLabel("About", 34, 32, frame, 14)
	about.Text = upgrade.description
	about.TextWrapped = true
	local effect = leftLabel("Effect", 72, 22, frame, 15)
	effect.TextColor3 = GOLD

	local button = Widgets.button(
		"Upgrade",
		UDim2.new(1, -BUY_WIDTH - 12, 0.5, -24),
		UDim2.fromOffset(BUY_WIDTH, 48),
		frame,
		15
	)
	local affordable = false
	button.Activated:Connect(function()
		if affordable then
			affordable = false -- until the server answers, so a double tap buys one level
			button.Text = "Buying..."
			Widgets.setEnabled(button, false)
			onUpgrade(upgrade.key)
		end
	end)

	return function(wallet: Types.WalletView?)
		local level = if wallet then wallet.levels[upgrade.key] or 0 else 0
		local now, nextValue = upgrade.values[level], upgrade.values[level + 1]
		local price = upgrade.prices[level + 1]
		title.Text = `{upgrade.displayName}  {level}/{#upgrade.values}`
		effect.Text = if now and nextValue
			then `+{now} → +{nextValue} {upgrade.unit}`
			else `+{now or nextValue} {upgrade.unit}`

		affordable = wallet ~= nil and price ~= nil and wallet.coins >= price
		if not wallet then
			button.Text = "Loading..."
		elseif not price then
			button.Text = "Max level"
		elseif affordable then
			button.Text = `{price} coins`
		else
			button.Text = `Need {price - wallet.coins} more`
		end
		Widgets.setEnabled(button, affordable, Widgets.Colors.Buy)
	end
end

-- Returns nil if no pack is on sale. The returned function looks up the prices.
local function makePackRow(
	order: number,
	parent: Instance,
	onBuyCoins: (productId: number) -> ()
): (() -> ())?
	local packs: { Upgrades.CoinPack } = {}
	for _, pack in Upgrades.CoinPacks do
		if pack.enabled and pack.productId then
			table.insert(packs, pack)
		end
	end
	if #packs == 0 then
		return nil
	end

	local frame = makeRow("CoinPacks", order, ROW_HEIGHT, parent)
	leftLabel("Title", 8, 24, frame, 20).Text = "Get coins"
	local buttons: { TextButton } = {}
	local priced: { [number]: boolean } = {}
	for index, pack in packs do
		local button = Widgets.button(
			`Coins{pack.coins}`,
			UDim2.new((index - 1) / #packs, 6, 0, 42),
			UDim2.new(1 / #packs, -12, 0, 50),
			frame,
			15
		)
		button.Text = `{pack.coins} coins`
		button.BackgroundColor3 = Widgets.Colors.Buy
		button.Activated:Connect(function()
			if button.Active and pack.productId then
				onBuyCoins(pack.productId)
			end
		end)
		buttons[index] = button
	end

	return function()
		for index, pack in packs do
			local productId = pack.productId
			if productId and not priced[index] then
				priced[index] = true
				task.spawn(function()
					local price = Prices.fetch(productId, Enum.InfoType.Product)
					if not price then
						priced[index] = false -- try again next time the shop opens
						return
					end
					local detail = if price.forSale then price.text or "" else "Not on sale"
					buttons[index].Text = `{pack.coins} coins\n{detail}`
					Widgets.setEnabled(buttons[index], price.forSale, Widgets.Colors.Buy)
				end)
			end
		end
	end
end

function UpgradeShopView.new(playerGui: Instance, callbacks: Callbacks): UpgradeShopView
	local wallet: Types.WalletView? = nil
	local available = true
	local isOpen = false

	local gui = Instance.new("ScreenGui")
	gui.Name = "UpgradeShop"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 2 -- above the cosmetics shop

	local counter =
		Widgets.label("Coins", UDim2.new(1, -172, 0, 8), UDim2.fromOffset(160, 36), gui, 20)
	counter.BackgroundTransparency = 0.25
	counter.BackgroundColor3 = Widgets.Colors.Panel
	counter.TextColor3 = GOLD
	Widgets.round(counter)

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
	limit.MaxSize = Vector2.new(560, 430)
	limit.Parent = panel

	local heading =
		Widgets.label("Heading", UDim2.fromOffset(16, 10), UDim2.new(1, -90, 0, 32), panel)
	heading.Text = "Upgrades"
	heading.TextXAlignment = Enum.TextXAlignment.Left
	local note =
		Widgets.label("Note", UDim2.fromOffset(16, 42), UDim2.new(1, -90, 0, 18), panel, 14)
	note.Text = "These help you in duels. Earn coins by playing, more by winning."
	note.TextXAlignment = Enum.TextXAlignment.Left
	local closeButton =
		Widgets.button("X", UDim2.new(1, -56, 0, 12), UDim2.fromOffset(44, 44), panel)

	local list = Instance.new("ScrollingFrame")
	list.Name = "Rows"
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

	local refreshers: { (wallet: Types.WalletView?) -> () } = {}
	for order, upgrade in Upgrades.List do
		table.insert(refreshers, makeUpgradeRow(upgrade, order, list, callbacks.onUpgrade))
	end
	local loadPrices = makePackRow(#Upgrades.List + 1, list, callbacks.onBuyCoins)

	local function refresh()
		counter.Text = if wallet then `{wallet.coins} coins` else "Loading coins"
		for _, refreshRow in refreshers do
			refreshRow(wallet)
		end
	end

	local function updateVisibility()
		isOpen = isOpen and available
		panel.Visible = isOpen
		counter.Visible = available
	end

	local function render(newWallet: Types.WalletView)
		wallet = newWallet
		refresh()
	end

	local function open()
		isOpen = true
		updateVisibility()
		refresh()
		if loadPrices then
			loadPrices()
		end
	end

	local function setAvailable(nowAvailable: boolean)
		available = nowAvailable
		updateVisibility()
	end

	closeButton.Activated:Connect(function()
		isOpen = false
		updateVisibility()
	end)

	refresh()
	updateVisibility()
	gui.Parent = playerGui
	return { render = render, open = open, setAvailable = setAvailable }
end

return UpgradeShopView
