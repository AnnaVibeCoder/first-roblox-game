--!strict
-- Plays the winner's victory effect over the results. Purely decorative.

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Cosmetics = require(Shared:WaitForChild("Config"):WaitForChild("Cosmetics"))

local PARTICLES = 45
local MIN_SECONDS, MAX_SECONDS = 1.2, 2.6

local VictoryEffect = {}

local random = Random.new()

-- Where a particle starts and ends, as fractions of the screen.
local function path(motion: Cosmetics.Motion): (UDim2, UDim2)
	local x = random:NextNumber()
	if motion == "Fall" then
		local drift = random:NextNumber(-0.1, 0.1)
		return UDim2.fromScale(x, -0.05), UDim2.fromScale(x + drift, 1.05)
	elseif motion == "Rise" then
		return UDim2.fromScale(x, 1.05), UDim2.fromScale(x, random:NextNumber(0.1, 0.6))
	end
	local angle = random:NextNumber(0, 2 * math.pi)
	local reach = random:NextNumber(0.2, 0.6)
	local target = UDim2.fromScale(0.5 + math.cos(angle) * reach, 0.5 + math.sin(angle) * reach)
	return UDim2.fromScale(0.5, 0.5), target
end

function VictoryEffect.play(optionId: string, parent: Instance)
	local option = Cosmetics.find("VictoryEffects", optionId)
	if not option or not option.motion or GuiService.ReducedMotionEnabled then
		return
	end

	local layer = Instance.new("Frame")
	layer.Name = "VictoryEffect"
	layer.Size = UDim2.fromScale(1, 1)
	layer.BackgroundTransparency = 1
	layer.ZIndex = 10
	layer.Parent = parent

	for index = 1, PARTICLES do
		local from, to = path(option.motion)
		local particle = Instance.new("Frame")
		particle.AnchorPoint = Vector2.new(0.5, 0.5)
		particle.Size = UDim2.fromOffset(random:NextInteger(6, 12), random:NextInteger(6, 12))
		particle.Position = from
		particle.Rotation = random:NextInteger(0, 359)
		particle.BorderSizePixel = 0
		particle.BackgroundColor3 = Color3.fromHex(option.colors[index % #option.colors + 1])
		particle.ZIndex = 10
		particle.Parent = layer

		local info = TweenInfo.new(
			random:NextNumber(MIN_SECONDS, MAX_SECONDS),
			Enum.EasingStyle.Quad,
			Enum.EasingDirection.Out
		)
		TweenService:Create(particle, info, {
			Position = to,
			Rotation = particle.Rotation + random:NextInteger(-360, 360),
			BackgroundTransparency = 1,
		}):Play()
	end
	-- Destroying the layer also ends its tweens.
	task.delay(MAX_SECONDS, function()
		layer:Destroy()
	end)
end

return VictoryEffect
