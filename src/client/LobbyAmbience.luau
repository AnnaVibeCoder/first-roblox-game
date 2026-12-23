--!strict
-- Koi in the pond and petals on the breeze. Made on each client, so they cost the server
-- nothing, and stopped during duels, when the lobby is out of sight.

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Layout = require(Shared:WaitForChild("Config"):WaitForChild("LobbyLayout"))

export type LobbyAmbience = { setActive: (active: boolean) -> () }

type Petal = { part: BasePart, x: number, y: number, z: number, fall: number, phase: number }
type Koi = { body: BasePart, tail: BasePart, radius: number, speed: number, phase: number }

local PETALS = 45
local PETAL_AREA = 80 -- petals fill a square this wide around the camera
local PETAL_HEIGHT = 26
local WIND = Vector3.new(1.6, 0, 0.9)
local PETAL_COLOR = Color3.fromRGB(255, 190, 210)

local KOI = 8
local KOI_DEPTH = 1 -- below the water's surface
local KOI_COLORS = {
	Color3.fromRGB(240, 110, 40),
	Color3.fromRGB(245, 240, 230),
	Color3.fromRGB(235, 180, 60),
	Color3.fromRGB(205, 50, 40),
}

local LobbyAmbience = {}

local random = Random.new()

local function makePart(name: string, size: Vector3, color: Color3, parent: Instance): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
	part.Size = size
	part.Color = color
	part.Material = Enum.Material.SmoothPlastic
	part.Parent = parent
	return part
end

local function makePetal(parent: Instance): Petal
	return {
		part = makePart("Petal", Vector3.new(0.38, 0.05, 0.28), PETAL_COLOR, parent),
		x = random:NextNumber(0, PETAL_AREA),
		y = random:NextNumber(0, PETAL_HEIGHT),
		z = random:NextNumber(0, PETAL_AREA),
		fall = random:NextNumber(1.2, 2.2),
		phase = random:NextNumber(0, 2 * math.pi),
	}
end

local function makeKoi(index: number, parent: Instance): Koi
	local color = KOI_COLORS[index % #KOI_COLORS + 1]
	local body = makePart("Koi", Vector3.new(0.7, 0.6, 2.2), color, parent)
	local shape = Instance.new("SpecialMesh")
	shape.MeshType = Enum.MeshType.Sphere
	shape.Parent = body
	return {
		body = body,
		tail = makePart("KoiTail", Vector3.new(0.1, 0.6, 0.8), color, parent),
		radius = random:NextNumber(0.2, 0.42), -- wider ovals would hit the island
		speed = random:NextNumber(0.1, 0.18) * (if index % 2 == 0 then 1 else -1),
		phase = index / KOI * 2 * math.pi,
	}
end

-- Petals wrap around the camera, so a few of them look like a whole garden's worth.
local function petalCFrame(petal: Petal, time: number, camera: Vector3): CFrame
	local function wrap(offset: number, centre: number): number
		return centre - PETAL_AREA / 2 + (offset - centre) % PETAL_AREA
	end
	local sway = math.sin(time * 1.3 + petal.phase)
	local x = wrap(petal.x + WIND.X * time + sway, camera.X)
	local z = wrap(petal.z + WIND.Z * time, camera.Z)
	local y = (petal.y - petal.fall * time) % PETAL_HEIGHT
	return CFrame.new(x, y, z) * CFrame.Angles(time + petal.phase, petal.phase, sway)
end

-- Each koi swims its own oval around the middle of the pond.
local function koiCFrame(koi: Koi, time: number): CFrame
	local pond = Layout.Pond
	local angle = koi.phase + koi.speed * time
	local function at(a: number): Vector3
		return Vector3.new(
			math.cos(a) * pond.halfWidth * koi.radius,
			pond.waterY - KOI_DEPTH,
			pond.z + math.sin(a) * pond.halfDepth * koi.radius
		)
	end
	return CFrame.lookAt(at(angle), at(angle + math.sign(koi.speed) * 0.05))
end

function LobbyAmbience.new(): LobbyAmbience
	local folder = Instance.new("Folder")
	folder.Name = "LobbyAmbience"

	local petals: { Petal } = {}
	if not GuiService.ReducedMotionEnabled then
		for _ = 1, PETALS do
			table.insert(petals, makePetal(folder))
		end
	end
	local fish: { Koi } = {}
	for index = 1, KOI do
		table.insert(fish, makeKoi(index, folder))
	end

	-- BulkMoveTo wants two matching lists; the parts never change, only the CFrames do.
	local parts: { BasePart } = {}
	for _, petal in petals do
		table.insert(parts, petal.part)
	end
	for _, koi in fish do
		table.insert(parts, koi.body)
		table.insert(parts, koi.tail)
	end
	local cframes: { CFrame } = table.create(#parts, CFrame.identity)

	local function update()
		local camera = workspace.CurrentCamera
		if not camera then
			return
		end
		local time = os.clock()
		for index, petal in petals do
			cframes[index] = petalCFrame(petal, time, camera.CFrame.Position)
		end
		for index, koi in fish do
			local body = koiCFrame(koi, time)
			local wag = CFrame.Angles(0, math.sin(time * 6 + koi.phase) * 0.5, 0)
			local slot = #petals + index * 2 - 1
			cframes[slot] = body
			cframes[slot + 1] = body * CFrame.new(0, 0, 1) * wag * CFrame.new(0, 0, 0.35)
		end
		workspace:BulkMoveTo(parts, cframes, Enum.BulkMoveMode.FireCFrameChanged)
	end

	local connection: RBXScriptConnection? = nil

	local function setActive(active: boolean)
		if active and not connection then
			folder.Parent = workspace
			connection = RunService.Heartbeat:Connect(update)
		elseif not active and connection then
			connection:Disconnect()
			connection = nil
			folder.Parent = nil
		end
	end

	return { setActive = setActive }
end

return LobbyAmbience
