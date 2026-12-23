--!strict
-- Small building blocks shared by every screen.

local Widgets = {}

Widgets.Colors = {
	Panel = Color3.fromRGB(32, 36, 44),
	Row = Color3.fromRGB(44, 50, 61),
	Text = Color3.fromRGB(240, 240, 240),
	Button = Color3.fromRGB(65, 120, 210),
	Buy = Color3.fromRGB(35, 135, 75),
	Disabled = Color3.fromRGB(80, 84, 92),
}

function Widgets.label(
	name: string,
	position: UDim2,
	size: UDim2,
	parent: Instance,
	maxTextSize: number?
): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.Position = position
	label.Size = size
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamMedium
	label.TextColor3 = Widgets.Colors.Text
	label.TextScaled = true
	label.Text = ""
	label.Parent = parent
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = maxTextSize or 24
	limit.Parent = label
	return label
end

function Widgets.round(target: GuiObject)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = target
end

function Widgets.button(
	name: string,
	position: UDim2,
	size: UDim2,
	parent: Instance,
	textSize: number?
): TextButton
	local button = Instance.new("TextButton")
	button.Name = name
	button.Position = position
	button.Size = size
	button.BackgroundColor3 = Widgets.Colors.Button
	button.Font = Enum.Font.GothamBold
	button.TextColor3 = Widgets.Colors.Text
	button.TextSize = textSize or 20
	button.Text = name
	button.Parent = parent
	Widgets.round(button)
	return button
end

function Widgets.setEnabled(button: TextButton, enabled: boolean, color: Color3?)
	button.Active = enabled
	button.AutoButtonColor = enabled
	button.BackgroundColor3 = if enabled
		then color or Widgets.Colors.Button
		else Widgets.Colors.Disabled
end

return Widgets
