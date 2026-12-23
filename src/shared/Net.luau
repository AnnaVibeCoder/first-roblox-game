--!strict
-- The only place remotes are named, created, looked up and type-checked.

local Types = require("./Types")

export type RemoteName = "QueueRequest" | "CutRequest" | "ResetRequest" | "StateUpdate"

local REMOTE_NAMES: { RemoteName } = { "QueueRequest", "CutRequest", "ResetRequest", "StateUpdate" }
local FOLDER_NAME = "Remotes"
local MAX_ID_LENGTH = 64
local MAX_INTEGER = 1_000_000

local Net = {}

-- Server only. Call once, before anything else uses remotes.
function Net.createRemotes()
	local folder = Instance.new("Folder")
	folder.Name = FOLDER_NAME
	for _, name in REMOTE_NAMES do
		local remote = Instance.new("RemoteEvent")
		remote.Name = name
		remote.Parent = folder
	end
	folder.Parent = game:GetService("ReplicatedStorage")
end

function Net.getRemote(name: RemoteName): RemoteEvent
	local folder = game:GetService("ReplicatedStorage"):WaitForChild(FOLDER_NAME)
	return folder:WaitForChild(name) :: RemoteEvent
end

local function asInteger(value: unknown): number?
	-- NaN fails the % test, and infinity fails the range test.
	if type(value) == "number" and value % 1 == 0 and math.abs(value) <= MAX_INTEGER then
		return value
	end
	return nil
end

-- true = join, false = leave.
function Net.parseQueue(payload: unknown): boolean?
	if type(payload) == "boolean" then
		return payload
	end
	return nil
end

function Net.parseMatchId(payload: unknown): string?
	if type(payload) == "string" and #payload > 0 and #payload <= MAX_ID_LENGTH then
		return payload
	end
	return nil
end

function Net.parseCut(payload: unknown): Types.CutRequest?
	if type(payload) ~= "table" then
		return nil
	end
	local request = payload :: { [string]: unknown }
	local rawCut = request.cut
	if type(rawCut) ~= "table" then
		return nil
	end
	local cut = rawCut :: { [string]: unknown }

	local matchId = Net.parseMatchId(request.matchId)
	local pieceId = asInteger(cut.pieceId)
	local offset = asInteger(cut.offset)
	local axis: Types.Axis? = if cut.axis == "X" then "X" elseif cut.axis == "Y" then "Y" else nil
	if not matchId or not pieceId or not offset or not axis then
		return nil
	end
	return { matchId = matchId, cut = { pieceId = pieceId, axis = axis, offset = offset } }
end

return Net
