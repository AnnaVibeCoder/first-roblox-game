--!strict
-- Studio-only helpers. Nothing here has a remote, and it all switches off in live servers.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local GameConfig = require(Shared.Config.GameConfig)
local Types = require(Shared.Types)

local DebugService = {}

local IS_STUDIO = RunService:IsStudio()
local pendingOffers: { [Player]: thread } = {}

function DebugService.log(message: string)
	if IS_STUDIO and GameConfig.Debug.LogMatches then
		print(`[FairCut] {message}`)
	end
end

function DebugService.cancelOffer(player: Player)
	local pending = pendingOffers[player]
	if pending then
		task.cancel(pending)
		pendingOffers[player] = nil
	end
end

-- Calls accept if the player has waited alone for long enough. Studio only.
function DebugService.offerOpponent(player: Player, accept: () -> ())
	if not IS_STUDIO or not GameConfig.Debug.PracticeOpponent then
		return
	end
	DebugService.cancelOffer(player)
	pendingOffers[player] = task.delay(GameConfig.Debug.PracticeOpponentWait, function()
		pendingOffers[player] = nil
		accept()
	end)
end

-- Plays the known solution at a steady pace. tryCut returns false once the round is over.
function DebugService.playSolution(solution: { Types.Cut }, tryCut: (Types.Cut) -> boolean)
	task.spawn(function()
		task.wait(GameConfig.Countdown)
		for _, cut in solution do
			task.wait(GameConfig.Debug.PracticeOpponentCutInterval)
			if not tryCut(cut) then
				return
			end
		end
	end)
end

return DebugService
