--!strict
-- First-come, first-served waiting list for this server.

local QueueService = {}

local waiting: { Player } = {}

function QueueService.contains(player: Player): boolean
	return table.find(waiting, player) ~= nil
end

function QueueService.join(player: Player)
	if not QueueService.contains(player) then
		table.insert(waiting, player)
	end
end

function QueueService.leave(player: Player)
	local index = table.find(waiting, player)
	if index then
		table.remove(waiting, index)
	end
end

-- Removes and returns the two longest-waiting players, if there are two.
function QueueService.takePair(): (Player?, Player?)
	if #waiting < 2 then
		return nil, nil
	end
	local first = table.remove(waiting, 1)
	local second = table.remove(waiting, 1)
	return first, second
end

return QueueService
