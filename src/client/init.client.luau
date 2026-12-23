--!strict
-- Client entry point: sends requests and draws whatever the server last reported.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local Types = require(Shared:WaitForChild("Types"))

local DuelView = require(script:WaitForChild("DuelView"))

local queueRequest = Net.getRemote("QueueRequest")
local cutRequest = Net.getRemote("CutRequest")
local resetRequest = Net.getRemote("ResetRequest")
local stateUpdate = Net.getRemote("StateUpdate")

local view = DuelView.new(Players.LocalPlayer:WaitForChild("PlayerGui"), {
	onQueue = function(join: boolean)
		queueRequest:FireServer(join)
	end,
	onCut = function(matchId: string, cut: Types.Cut)
		local request: Types.CutRequest = { matchId = matchId, cut = cut }
		cutRequest:FireServer(request)
	end,
	onReset = function(matchId: string)
		resetRequest:FireServer(matchId)
	end,
})

stateUpdate.OnClientEvent:Connect(function(snapshot: Types.Snapshot)
	view.render(snapshot)
end)

-- The view lives for the whole session, so this loop does too.
while true do
	view.updateTimer(workspace:GetServerTimeNow())
	task.wait(0.1)
end
