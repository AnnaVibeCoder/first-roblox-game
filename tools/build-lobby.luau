--!strict
-- Builds the Japanese garden lobby and saves it as assets/Lobby.rbxm, which Rojo syncs into
-- Workspace. Run from the project folder: lune run tools/build-lobby
-- Edit this file, not the model in Studio: rebuilding replaces the whole model.

local fs = require("@lune/fs")
local roblox = require("@lune/roblox")

local Layout = require("../src/shared/Config/LobbyLayout")

local CFrame, Color3, Vector3 = roblox.CFrame, roblox.Color3, roblox.Vector3
local Enum, Instance, UDim2 = roblox.Enum, roblox.Instance, roblox.UDim2
local Material = Enum.Material

local OUTPUT = "assets/Lobby.rbxm"
local HALF = Layout.HalfSize
local POND = Layout.Pond

local function rgb(r: number, g: number, b: number): any
	return Color3.fromRGB(r, g, b)
end

local C = {
	Vermilion = rgb(196, 50, 34),
	Black = rgb(32, 28, 30),
	DarkWood = rgb(74, 46, 32),
	Wood = rgb(139, 94, 60),
	PaleWood = rgb(190, 146, 98),
	Tatami = rgb(176, 178, 116),
	Tile = rgb(66, 76, 96),
	Gold = rgb(222, 176, 78),
	Plaster = rgb(232, 224, 208),
	Paper = rgb(255, 232, 190),
	Glow = rgb(255, 176, 92),
	Stone = rgb(136, 136, 138),
	DarkStone = rgb(92, 94, 100),
	Path = rgb(164, 160, 152),
	Sand = rgb(226, 216, 192),
	Moss = rgb(86, 122, 62),
	Hill = rgb(58, 92, 62),
	Pine = rgb(60, 112, 70),
	Bamboo = rgb(122, 160, 74),
	Bark = rgb(82, 58, 50),
	Blossoms = { rgb(255, 183, 206), rgb(250, 160, 192), rgb(255, 208, 222) },
	Water = rgb(40, 104, 118),
	PondFloor = rgb(34, 62, 66),
	Cushion = rgb(150, 38, 48),
	Indigo = rgb(44, 58, 110),
}

-- Always the same "random" garden, so a rebuild without edits changes nothing.
local seed = 7
local function rand(low: number, high: number): number
	seed = (seed * 16807) % 2147483647
	return low + (high - low) * seed / 2147483647
end

type Props = { [string]: any }

local partCount = 0

local function folder(name: string, parent: any): any
	local model = Instance.new("Model")
	model.Name = name
	model.Parent = parent
	return model
end

local function make(
	class: string,
	parent: any,
	name: string,
	size: any,
	cf: any,
	color: any,
	material: any,
	props: Props?
): any
	local part = Instance.new(class)
	part.Name = name
	part.Anchored = true
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Size = size
	part.CFrame = cf
	part.Color = color
	part.Material = material
	for key, value in props or {} do
		part[key] = value
	end
	part.Parent = parent
	partCount += 1
	return part
end

local function block(
	parent: any,
	name: string,
	size: any,
	cf: any,
	color: any,
	material: any,
	props: Props?
): any
	return make("Part", parent, name, size, cf, color, material, props)
end

-- An upright cylinder. cf is its centre. (Roblox cylinders lie along X, hence the turn.)
local function pillar(
	parent: any,
	name: string,
	height: number,
	width: number,
	cf: any,
	color: any,
	material: any,
	props: Props?
): any
	local part = make(
		"Part",
		parent,
		name,
		Vector3.new(height, width, width),
		cf * CFrame.Angles(0, 0, math.pi / 2),
		color,
		material,
		props
	)
	part.Shape = Enum.PartType.Cylinder
	return part
end

local function ball(
	parent: any,
	name: string,
	width: number,
	position: any,
	color: any,
	material: any,
	props: Props?
): any
	local part = make(
		"Part",
		parent,
		name,
		Vector3.new(width, width, width),
		CFrame.new(position),
		color,
		material,
		props
	)
	part.Shape = Enum.PartType.Ball
	return part
end

-- A round bar between two points.
local function bar(
	parent: any,
	name: string,
	from: any,
	to: any,
	width: number,
	color: any,
	material: any,
	props: Props?
): any
	local length = (to - from).Magnitude
	local cf = CFrame.lookAt((from + to) / 2, to) * CFrame.Angles(0, math.pi / 2, 0)
	local part =
		make("Part", parent, name, Vector3.new(length, width, width), cf, color, material, props)
	part.Shape = Enum.PartType.Cylinder
	return part
end

local function light(parent: any, range: number, brightness: number)
	local point = Instance.new("PointLight")
	point.Color = C.Glow
	point.Range = range
	point.Brightness = brightness
	point.Parent = parent
end

local function sign(part: any, face: any, text: string, color: any, height: number)
	local gui = Instance.new("SurfaceGui")
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.Parent = part
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, height)
	label.Position = UDim2.fromScale(0, (1 - height) / 2)
	label.BackgroundTransparency = 1
	label.FontFace = roblox.Font.fromEnum(Enum.Font.GothamBold)
	label.TextScaled = true
	label.TextColor3 = color
	label.Text = text
	label.Parent = gui
end

local SOFT: Props = { CanCollide = false, CastShadow = false }

-- Building blocks ------------------------------------------------------------------------

-- A tiled roof in thin layers. It rises slowly at the eaves and steeply near the top, which
-- gives the curved Japanese outline. cf is the middle of its underside.
local function roof(
	parent: any,
	cf: any,
	bottom: { number },
	top: { number },
	height: number,
	layers: number
)
	local function rise(index: number): number
		return height * (index / layers) ^ 1.6 + index * 0.12
	end
	block(
		parent,
		"Eaves",
		Vector3.new(bottom[1] - 1.5, 0.5, bottom[2] - 1.5),
		cf * CFrame.new(0, -0.25, 0),
		C.Vermilion,
		Material.Wood
	)
	for index = 0, layers - 1 do
		local t = index / (layers - 1)
		local low, high = rise(index), rise(index + 1)
		block(
			parent,
			"Tiles",
			Vector3.new(
				bottom[1] + (top[1] - bottom[1]) * t,
				high - low + 0.1,
				bottom[2] + (top[2] - bottom[2]) * t
			),
			cf * CFrame.new(0, (low + high) / 2, 0),
			if index == 0 then C.DarkStone else C.Tile,
			Material.Slate
		)
	end
	-- Upturned corners.
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			local corner = cf
				* CFrame.new(sx * (bottom[1] / 2 - 0.6), 0.5, sz * (bottom[2] / 2 - 0.6))
			local outward = CFrame.Angles(0, math.atan2(-sx, -sz), 0) * CFrame.Angles(0.45, 0, 0)
			block(
				parent,
				"Corner",
				Vector3.new(0.9, 0.7, 4),
				corner * outward,
				C.Tile,
				Material.Slate
			)
			block(
				parent,
				"CornerTip",
				Vector3.new(0.7, 0.7, 0.7),
				corner * outward * CFrame.new(0, 0.2, -2.1),
				C.Gold,
				Material.Metal,
				SOFT
			)
		end
	end
end

-- A shrine gate, crossed along Z. cf is the ground between its legs.
local function torii(parent: any, cf: any, width: number, height: number, thick: number)
	local gate = folder("Torii", parent)
	for _, side in { -1, 1 } do
		local x = side * width / 2
		local lean = CFrame.Angles(0, 0, side * 0.035)
		pillar(
			gate,
			"Leg",
			height,
			thick,
			cf * CFrame.new(x, height / 2, 0) * lean,
			C.Vermilion,
			Material.Wood
		)
		pillar(
			gate,
			"Foot",
			height * 0.09,
			thick * 1.35,
			cf * CFrame.new(x * 1.03, height * 0.045, 0),
			C.Black,
			Material.Slate
		)
	end
	local beam = height * 0.74
	block(
		gate,
		"LowerBeam",
		Vector3.new(width * 1.25, thick * 0.8, thick * 0.6),
		cf * CFrame.new(0, beam, 0),
		C.Vermilion,
		Material.Wood
	)
	block(
		gate,
		"Post",
		Vector3.new(thick, height * 0.2, thick * 0.6),
		cf * CFrame.new(0, height * 0.86, 0),
		C.Vermilion,
		Material.Wood
	)
	-- The top beam is flat in the middle and lifts at both ends.
	local middle = width * 0.9
	local wing = width * 0.34
	for _, layer in
		{
			{
				y = height,
				h = thick * 0.7,
				d = thick * 1.05,
				color = C.Vermilion,
				material = Material.Wood,
			},
			{
				y = height + thick * 0.6,
				h = thick * 0.5,
				d = thick * 1.5,
				color = C.Black,
				material = Material.Slate,
			},
		}
	do
		block(
			gate,
			"TopBeam",
			Vector3.new(middle, layer.h, layer.d),
			cf * CFrame.new(0, layer.y, 0),
			layer.color,
			layer.material
		)
		for _, side in { -1, 1 } do
			local tilt = CFrame.Angles(0, 0, side * 0.17)
			local hinge = cf * CFrame.new(side * middle / 2, layer.y, 0) * tilt
			block(
				gate,
				"TopBeamEnd",
				Vector3.new(wing, layer.h, layer.d),
				hinge * CFrame.new(side * wing * 0.47, 0, 0),
				layer.color,
				layer.material
			)
		end
	end
	return gate
end

local function stoneLantern(parent: any, x: number, z: number)
	local lantern = folder("StoneLantern", parent)
	local at = CFrame.new(x, 0, z)
	block(
		lantern,
		"Base",
		Vector3.new(2.6, 0.7, 2.6),
		at * CFrame.new(0, 0.35, 0),
		C.Stone,
		Material.Slate
	)
	pillar(lantern, "Stem", 2.8, 1.1, at * CFrame.new(0, 2.1, 0), C.Stone, Material.Slate)
	block(
		lantern,
		"Shelf",
		Vector3.new(2.3, 0.5, 2.3),
		at * CFrame.new(0, 3.7, 0),
		C.Stone,
		Material.Slate
	)
	local lamp = block(
		lantern,
		"Lamp",
		Vector3.new(1.3, 1.3, 1.3),
		at * CFrame.new(0, 4.6, 0),
		C.Glow,
		Material.Neon,
		SOFT
	)
	light(lamp, 14, 0.9)
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			block(
				lantern,
				"Corner",
				Vector3.new(0.35, 1.3, 0.35),
				at * CFrame.new(sx * 0.75, 4.6, sz * 0.75),
				C.Stone,
				Material.Slate
			)
		end
	end
	block(
		lantern,
		"Cap",
		Vector3.new(3.1, 0.45, 3.1),
		at * CFrame.new(0, 5.45, 0),
		C.DarkStone,
		Material.Slate
	)
	block(
		lantern,
		"Cap",
		Vector3.new(2, 0.5, 2),
		at * CFrame.new(0, 5.9, 0),
		C.DarkStone,
		Material.Slate
	)
	ball(lantern, "Knob", 0.8, Vector3.new(x, 6.45, z), C.Stone, Material.Slate)
end

-- top is where the lantern hangs from.
local function paperLantern(parent: any, top: any, width: number, color: any, lit: boolean)
	local lantern = folder("PaperLantern", parent)
	local height = width * 1.35
	local drop = CFrame.new(top)
	block(
		lantern,
		"Cord",
		Vector3.new(0.1, 0.8, 0.1),
		drop * CFrame.new(0, -0.4, 0),
		C.Black,
		Material.Fabric,
		SOFT
	)
	pillar(
		lantern,
		"Cap",
		0.2,
		width * 0.6,
		drop * CFrame.new(0, -0.85, 0),
		C.Black,
		Material.Wood,
		SOFT
	)
	local paper = pillar(
		lantern,
		"Paper",
		height * 0.6,
		width,
		drop * CFrame.new(0, -0.9 - height / 2, 0),
		color,
		Material.Neon,
		SOFT
	)
	pillar(
		lantern,
		"PaperEnds",
		height,
		width * 0.78,
		drop * CFrame.new(0, -0.9 - height / 2, 0),
		color,
		Material.Neon,
		SOFT
	)
	pillar(
		lantern,
		"Cap",
		0.2,
		width * 0.6,
		drop * CFrame.new(0, -0.95 - height, 0),
		C.Black,
		Material.Wood,
		SOFT
	)
	if lit then
		light(paper, width * 10, 1)
	end
end

local function cherryTree(parent: any, x: number, z: number, scale: number)
	local tree = folder("CherryTree", parent)
	local turn = rand(0, math.pi * 2)
	local base = Vector3.new(x, -0.5, z)
	local bend = base + Vector3.new(math.cos(turn) * 1.4, 7, math.sin(turn) * 1.4) * scale
	local crown = bend + Vector3.new(-math.cos(turn) * 1.2, 5, -math.sin(turn) * 1.2) * scale
	bar(tree, "Trunk", base, bend, 2.1 * scale, C.Bark, Material.Wood)
	bar(tree, "Trunk", bend - Vector3.new(0, 0.5, 0), crown, 1.6 * scale, C.Bark, Material.Wood)
	for index = 1, 5 do
		local angle = turn + index * math.pi * 2 / 5
		local reach = rand(5, 7.5) * scale
		local tip = bend
			+ Vector3.new(math.cos(angle) * reach, rand(3.5, 6.5) * scale, math.sin(angle) * reach)
		bar(tree, "Branch", bend, tip, 0.8 * scale, C.Bark, Material.Wood, { CanCollide = false })
		for _ = 1, 3 do
			local spot = tip
				+ Vector3.new(rand(-2.4, 2.4), rand(-0.6, 2.4), rand(-2.4, 2.4)) * scale
			local color = C.Blossoms[math.floor(rand(1, 3.999))]
			ball(
				tree,
				"Blossom",
				rand(4.4, 6.8) * scale,
				spot,
				color,
				Material.LeafyGrass,
				{ CanCollide = false }
			)
		end
	end
	for _ = 1, 3 do
		local spot = crown + Vector3.new(rand(-2, 2), rand(0, 2.5), rand(-2, 2)) * scale
		ball(
			tree,
			"Blossom",
			rand(6, 8) * scale,
			spot,
			C.Blossoms[1],
			Material.LeafyGrass,
			{ CanCollide = false }
		)
	end
	-- Fallen petals.
	for _ = 1, 7 do
		local width = rand(1.2, 3.4)
		local spot = CFrame.new(x + rand(-8, 8) * scale, 0.03, z + rand(-8, 8) * scale)
		pillar(tree, "FallenPetals", 0.06, width, spot, C.Blossoms[1], Material.Fabric, SOFT)
	end
end

local function rock(parent: any, position: any, size: any)
	local cf = CFrame.new(position)
		* CFrame.Angles(rand(-0.25, 0.25), rand(0, math.pi), rand(-0.25, 0.25))
	block(
		parent,
		"Rock",
		size,
		cf,
		if rand(0, 1) > 0.5 then C.Stone else C.DarkStone,
		Material.Slate
	)
end

local function bamboo(parent: any, x: number, z: number)
	local height = rand(16, 25)
	local top = Vector3.new(x + rand(-1.6, 1.6), height, z + rand(-1.6, 1.6))
	bar(parent, "Bamboo", Vector3.new(x, -0.5, z), top, 0.7, C.Bamboo, Material.SmoothPlastic)
	for index = 1, 8 do
		local at = CFrame.new(top - Vector3.new(0, index * 1.3 - 1.5, 0))
		local tilt = CFrame.Angles(0, index * 2.4, 0)
			* CFrame.new(0.9, 0, 0)
			* CFrame.Angles(0, 0, rand(-0.7, 0.2))
		block(
			parent,
			"Leaves",
			Vector3.new(2.8, 0.12, 0.8),
			at * tilt,
			C.Bamboo,
			Material.LeafyGrass,
			SOFT
		)
	end
end

-- Areas ----------------------------------------------------------------------------------

local function buildGround(lobby: any)
	local ground = folder("Ground", lobby)
	local north, south = POND.z - POND.halfDepth, POND.z + POND.halfDepth
	local edge = HALF + 6
	local depth = -POND.floorY
	-- Four slabs, leaving a hole for the pond.
	local function slab(x0: number, x1: number, z0: number, z1: number)
		block(
			ground,
			"Grass",
			Vector3.new(x1 - x0, depth, z1 - z0),
			CFrame.new((x0 + x1) / 2, -depth / 2, (z0 + z1) / 2),
			C.Moss,
			Material.Grass
		)
	end
	slab(-edge, edge, south, edge)
	slab(-edge, edge, -edge, north)
	slab(-edge, -POND.halfWidth, north, south)
	slab(POND.halfWidth, edge, north, south)

	-- Main path: a gravel strip with uneven flagstones.
	local function path(z0: number, z1: number)
		block(
			ground,
			"Gravel",
			Vector3.new(12, 0.12, z1 - z0),
			CFrame.new(0, 0.06, (z0 + z1) / 2),
			C.Path,
			Material.Pebble
		)
		local z = z0 + 1.6
		while z < z1 - 1 do
			for _, x in { -3.1, 0, 3.1 } do
				local size = Vector3.new(rand(2.4, 2.9), 0.16, rand(2.2, 2.7))
				block(
					ground,
					"Flagstone",
					size,
					CFrame.new(x + rand(-0.2, 0.2), 0.14, z)
						* CFrame.Angles(0, rand(-0.09, 0.09), 0),
					C.Stone,
					Material.Slate,
					SOFT
				)
			end
			z += 3.1
		end
	end
	path(south, HALF - 2)
	path(-28, north)

	-- Side paths: stepping stones to the tea corner and the row of gates.
	for index = 0, 6 do
		pillar(
			ground,
			"SteppingStone",
			0.25,
			rand(2.4, 3.2),
			CFrame.new(-9 - index * 3.6, 0.1, 58 + rand(-0.6, 0.6)),
			C.Stone,
			Material.Slate,
			SOFT
		)
		pillar(
			ground,
			"SteppingStone",
			0.25,
			rand(2.4, 3.2),
			CFrame.new(9 + index * 3.6, 0.1, 58 + rand(-0.6, 0.6)),
			C.Stone,
			Material.Slate,
			SOFT
		)
	end
	for index = 0, 13 do
		pillar(
			ground,
			"SteppingStone",
			0.25,
			rand(2.4, 3.2),
			CFrame.new(9 + index * 3.8, 0.1, -16 + rand(-0.6, 0.6)),
			C.Stone,
			Material.Slate,
			SOFT
		)
	end
end

local function buildPond(lobby: any)
	local pond = folder("KoiPond", lobby)
	local centre = CFrame.new(0, 0, POND.z)
	local width, depth = POND.halfWidth * 2, POND.halfDepth * 2
	block(
		pond,
		"Floor",
		Vector3.new(width, 0.4, depth),
		centre * CFrame.new(0, POND.floorY + 0.2, 0),
		C.PondFloor,
		Material.Pebble
	)
	block(
		pond,
		"Water",
		Vector3.new(width, 0.2, depth),
		centre * CFrame.new(0, POND.waterY - 0.1, 0),
		C.Water,
		Material.Glass,
		{ CanCollide = false, CastShadow = false, Transparency = 0.45, Reflectance = 0.12 }
	)

	-- Rocks hide the straight edge. The bridge ends stay clear.
	local function shore(x: number, z: number)
		if math.abs(x) > 8 then
			rock(
				pond,
				Vector3.new(x, rand(-0.6, 0), z),
				Vector3.new(rand(3, 5.4), rand(1.6, 3), rand(2.4, 4.2))
			)
		end
	end
	local x = -POND.halfWidth
	while x <= POND.halfWidth do
		shore(x, POND.z - POND.halfDepth + rand(-0.4, 0.8))
		shore(x, POND.z + POND.halfDepth + rand(-0.8, 0.4))
		x += rand(3, 4.2)
	end
	local z = -POND.halfDepth
	while z <= POND.halfDepth do
		shore(-POND.halfWidth + rand(-0.4, 0.8), POND.z + z)
		shore(POND.halfWidth + rand(-0.8, 0.4), POND.z + z)
		z += rand(3, 4.2)
	end

	for _, spot in
		{
			{ -30, 2 },
			{ -26, 5 },
			{ -33, 18 },
			{ 18, 21 },
			{ 22, 19 },
			{ 33, 4 },
			{ 29, 1 },
			{ -15, 21 },
		}
	do
		local at = CFrame.new(spot[1], POND.waterY + 0.08, spot[2])
		pillar(pond, "LilyPad", 0.14, rand(2, 3.2), at, C.Bamboo, Material.LeafyGrass, SOFT)
		if rand(0, 1) > 0.4 then
			ball(
				pond,
				"Lotus",
				0.9,
				at.Position + Vector3.new(0, 0.35, 0),
				C.Blossoms[2],
				Material.SmoothPlastic,
				SOFT
			)
		end
	end

	-- A small island with a pine.
	local island = Vector3.new(27, -1, 11)
	pillar(
		pond,
		"Island",
		3,
		11,
		CFrame.new(island) * CFrame.new(0, -0.4, 0),
		C.Moss,
		Material.Grass
	)
	for index = 1, 9 do
		local angle = index * math.pi * 2 / 9
		rock(
			pond,
			island + Vector3.new(math.cos(angle) * 5.4, 0, math.sin(angle) * 5.4),
			Vector3.new(3, 2.2, 2.6)
		)
	end
	bar(pond, "PineTrunk", island, island + Vector3.new(1.6, 6, 0), 1, C.Bark, Material.Wood)
	bar(
		pond,
		"PineTrunk",
		island + Vector3.new(1.6, 5.8, 0),
		island + Vector3.new(-1.4, 10.5, 0.6),
		0.8,
		C.Bark,
		Material.Wood
	)
	for _, tuft in
		{
			{ 3.6, 6.4, 0.6, 6 },
			{ -2.8, 8.4, -0.6, 5.6 },
			{ 0.6, 9.6, 1.4, 5 },
			{ -1.4, 11.2, 0.6, 4.4 },
		}
	do
		pillar(
			pond,
			"PineTuft",
			1.3,
			tuft[4],
			CFrame.new(island + Vector3.new(tuft[1], tuft[2], tuft[3])),
			C.Pine,
			Material.LeafyGrass,
			{ CanCollide = false }
		)
	end
end

local function buildBridge(lobby: any)
	local bridge = folder("Bridge", lobby)
	local half = POND.halfDepth + 3
	local peak, planks, width = 5, 28, 11
	local function point(t: number): any -- t runs from 0 to 1 across the bridge
		return Vector3.new(0, 0.1 + peak * math.sin(math.pi * t), POND.z + half - 2 * half * t)
	end
	for index = 0, planks - 1 do
		local a, b = point(index / planks), point((index + 1) / planks)
		local cf = CFrame.lookAt((a + b) / 2, b)
		block(
			bridge,
			"Plank",
			Vector3.new(width, 0.5, (b - a).Magnitude + 0.05),
			cf * CFrame.new(0, -0.2, 0),
			if index % 2 == 0 then C.Wood else C.PaleWood,
			Material.WoodPlanks
		)
		for _, side in { -1, 1 } do
			local along = Vector3.new(0.7, 0.5, (b - a).Magnitude + 0.1)
			block(
				bridge,
				"Beam",
				Vector3.new(0.8, 1, along.Z),
				cf * CFrame.new(side * width / 2, -0.3, 0),
				C.Vermilion,
				Material.Wood
			)
			block(
				bridge,
				"Rail",
				along,
				cf * CFrame.new(side * width / 2, 3.2, 0),
				C.Vermilion,
				Material.Wood
			)
			block(
				bridge,
				"MidRail",
				Vector3.new(0.35, 0.35, along.Z),
				cf * CFrame.new(side * width / 2, 1.9, 0),
				C.Vermilion,
				Material.Wood
			)
		end
	end
	for index = 0, 7 do
		local at = CFrame.new(point(index / 7))
		for _, side in { -1, 1 } do
			local post = at * CFrame.new(side * width / 2, 0, 0)
			pillar(
				bridge,
				"Post",
				4.2,
				0.95,
				post * CFrame.new(0, 1.7, 0),
				C.Vermilion,
				Material.Wood
			)
			ball(
				bridge,
				"PostCap",
				1.15,
				(post * CFrame.new(0, 4.1, 0)).Position,
				C.Gold,
				Material.Metal
			)
		end
	end
end

local function cushion(parent: any, cf: any)
	make("Seat", parent, "Cushion", Vector3.new(2.6, 0.5, 2.6), cf, C.Cushion, Material.Fabric)
end

local function buildDojo(lobby: any)
	local dojo = folder("Dojo", lobby)
	local at = CFrame.new(0, 0, -54)
	local w, d, floor = 64, 38, 3

	block(
		dojo,
		"Foundation",
		Vector3.new(w + 4, 1.2, d + 4),
		at * CFrame.new(0, 0.6, 0),
		C.DarkStone,
		Material.Slate
	)
	block(
		dojo,
		"Deck",
		Vector3.new(w + 2, floor - 1.2, d + 2),
		at * CFrame.new(0, (floor + 1.2) / 2, 0),
		C.DarkWood,
		Material.WoodPlanks
	)
	block(
		dojo,
		"Floor",
		Vector3.new(w - 6, 0.1, d - 6),
		at * CFrame.new(0, floor + 0.05, 0),
		C.Tatami,
		Material.Fabric
	)
	for x = -24, 24, 8 do
		block(
			dojo,
			"MatEdge",
			Vector3.new(0.25, 0.04, d - 6),
			at * CFrame.new(x, floor + 0.12, 0),
			C.DarkWood,
			Material.Fabric,
			SOFT
		)
	end
	for _, z in { -8, 8 } do
		block(
			dojo,
			"MatEdge",
			Vector3.new(w - 6, 0.04, 0.25),
			at * CFrame.new(0, floor + 0.12, z),
			C.DarkWood,
			Material.Fabric,
			SOFT
		)
	end
	for step = 1, 3 do
		block(
			dojo,
			"Step",
			Vector3.new(18, step - 0.25, 1.7),
			at * CFrame.new(0, (step - 0.25) / 2, d / 2 + 1 + (3.5 - step) * 1.7),
			C.Stone,
			Material.Slate
		)
	end

	-- Posts and beams.
	local eaves = 17
	for _, x in { -30, -18, -9, 9, 18, 30 } do
		for _, z in { -17, 17 } do
			pillar(
				dojo,
				"Column",
				eaves - floor,
				1.6,
				at * CFrame.new(x, (eaves + floor) / 2, z),
				C.Vermilion,
				Material.Wood
			)
			pillar(
				dojo,
				"ColumnFoot",
				0.8,
				2.2,
				at * CFrame.new(x, floor + 0.4, z),
				C.Black,
				Material.Slate
			)
		end
	end
	for _, z in { -17, 17 } do
		block(
			dojo,
			"Beam",
			Vector3.new(w, 1.3, 1.1),
			at * CFrame.new(0, eaves - 1.6, z),
			C.DarkWood,
			Material.Wood
		)
	end
	for _, x in { -30, 30 } do
		block(
			dojo,
			"Beam",
			Vector3.new(1.1, 1.3, 34),
			at * CFrame.new(x, eaves - 1.6, 0),
			C.DarkWood,
			Material.Wood
		)
	end
	block(
		dojo,
		"Ceiling",
		Vector3.new(w - 2, 0.4, d - 2),
		at * CFrame.new(0, eaves - 0.6, 0),
		C.Wood,
		Material.WoodPlanks
	)

	-- Paper screens: the whole back wall, and most of each side.
	local function screen(cf: any, width: number)
		local height = eaves - floor - 2.4
		block(
			dojo,
			"Paper",
			Vector3.new(width, height, 0.25),
			cf * CFrame.new(0, height / 2, 0),
			C.Paper,
			Material.SmoothPlastic,
			{ Transparency = 0.05 }
		)
		for index = 0, 4 do
			local x = -width / 2 + width * index / 4
			block(
				dojo,
				"Lattice",
				Vector3.new(0.3, height, 0.5),
				cf * CFrame.new(x, height / 2, 0),
				C.DarkWood,
				Material.Wood,
				SOFT
			)
		end
		for index = 0, 4 do
			block(
				dojo,
				"Lattice",
				Vector3.new(width, 0.3, 0.5),
				cf * CFrame.new(0, height * index / 4, 0),
				C.DarkWood,
				Material.Wood,
				SOFT
			)
		end
	end
	for index = -2, 2 do
		screen(at * CFrame.new(index * 12, floor, -17), 11.6)
	end
	for _, x in { -30, 30 } do
		for _, z in { -11, 0 } do
			screen(at * CFrame.new(x, floor, z) * CFrame.Angles(0, math.pi / 2, 0), 10.6)
		end
	end

	-- Two roofs with a lit storey between them.
	roof(dojo, at * CFrame.new(0, eaves, 0), { 80, 54 }, { 46, 22 }, 7, 9)
	local upper = eaves + 7.8
	block(
		dojo,
		"UpperStorey",
		Vector3.new(42, 4.4, 18),
		at * CFrame.new(0, upper + 1.6, 0),
		C.Plaster,
		Material.SmoothPlastic
	)
	for index = -4, 4 do
		block(
			dojo,
			"UpperPost",
			Vector3.new(0.7, 4.4, 18.6),
			at * CFrame.new(index * 5.2, upper + 1.6, 0),
			C.Vermilion,
			Material.Wood
		)
	end
	for index = -3, 4 do
		block(
			dojo,
			"UpperWindow",
			Vector3.new(2.8, 2, 18.3),
			at * CFrame.new((index - 0.5) * 5.2, upper + 1.9, 0),
			C.Glow,
			Material.Neon,
			SOFT
		)
	end
	local top = upper + 3.9
	roof(dojo, at * CFrame.new(0, top, 0), { 56, 32 }, { 30, 2.4 }, 10, 12)
	local ridge = top + 11.6
	block(
		dojo,
		"Ridge",
		Vector3.new(33, 1.5, 2),
		at * CFrame.new(0, ridge, 0),
		C.Black,
		Material.Slate
	)
	for _, side in { -1, 1 } do
		local horn = at
			* CFrame.new(side * 16.6, ridge + 1.4, 0)
			* CFrame.Angles(0, 0, -side * 0.35)
		block(dojo, "RidgeHorn", Vector3.new(1, 3.4, 1.2), horn, C.Gold, Material.Metal)
	end

	-- Name board over the entrance: "machiai", the waiting room of a tea garden.
	local board = block(
		dojo,
		"NameBoard",
		Vector3.new(15, 4.6, 0.6),
		at * CFrame.new(0, eaves - 3.5, 18.6),
		C.Black,
		Material.Wood
	)
	block(
		dojo,
		"NameBoardFrame",
		Vector3.new(16, 5.6, 0.4),
		at * CFrame.new(0, eaves - 3.5, 18.4),
		C.Gold,
		Material.Wood
	)
	sign(board, Enum.NormalId.Back, "待合", C.Gold, 0.92)

	for _, x in { -30, -22, -13.5, 13.5, 22, 30 } do
		paperLantern(
			dojo,
			(at * CFrame.new(x, eaves - 0.5, 23)).Position,
			2.4,
			C.Vermilion,
			math.abs(x) ~= 22
		)
	end
	for _, x in { -16, 16 } do
		paperLantern(dojo, (at * CFrame.new(x, eaves - 0.8, 0)).Position, 3, C.Paper, true)
	end

	-- Inside: low tables with cushions, and an alcove with a scroll ("takumi", master craftsman).
	for _, x in { -18, 18 } do
		for _, z in { -6, 7 } do
			local table_ = at * CFrame.new(x, floor + 0.1, z)
			block(
				dojo,
				"Table",
				Vector3.new(6, 0.35, 3.6),
				table_ * CFrame.new(0, 1.5, 0),
				C.DarkWood,
				Material.Wood
			)
			for _, sx in { -1, 1 } do
				block(
					dojo,
					"TableLeg",
					Vector3.new(0.5, 1.4, 3),
					table_ * CFrame.new(sx * 2.4, 0.7, 0),
					C.DarkWood,
					Material.Wood
				)
				pillar(
					dojo,
					"TeaCup",
					0.5,
					0.5,
					table_ * CFrame.new(sx * 1.6, 1.9, 0.7),
					C.Plaster,
					Material.Marble,
					SOFT
				)
				cushion(
					dojo,
					table_ * CFrame.new(sx * 5.2, 0.25, 0) * CFrame.Angles(0, sx * math.pi / 2, 0)
				)
			end
			ball(
				dojo,
				"TeaPot",
				1,
				(table_ * CFrame.new(0, 2.1, 0)).Position,
				C.Black,
				Material.Metal,
				SOFT
			)
		end
	end
	block(
		dojo,
		"Alcove",
		Vector3.new(11, 0.9, 4),
		at * CFrame.new(0, floor + 0.45, -14.4),
		C.DarkWood,
		Material.Wood
	)
	local scroll = block(
		dojo,
		"Scroll",
		Vector3.new(4.4, 7, 0.15),
		at * CFrame.new(0, floor + 6.2, -16.4),
		C.Plaster,
		Material.Fabric
	)
	sign(scroll, Enum.NormalId.Back, "匠", C.Black, 0.7)
	for _, y in { 2.6, 9.8 } do
		block(
			dojo,
			"ScrollRod",
			Vector3.new(5, 0.4, 0.4),
			at * CFrame.new(0, floor + y, -16.3),
			C.DarkWood,
			Material.Wood
		)
	end
	-- Crossed saws under the scroll, for the cutting duels.
	for _, side in { -1, 1 } do
		local saw = at * CFrame.new(side * 3.6, floor + 2.7, -13.8)
		block(dojo, "SawBlade", Vector3.new(0.12, 3, 1), saw, C.Stone, Material.Metal)
		block(
			dojo,
			"SawHandle",
			Vector3.new(0.4, 2.2, 0.45),
			saw * CFrame.new(0, 2.5, 0),
			C.PaleWood,
			Material.Wood
		)
	end
end

local function buildPagoda(lobby: any)
	local pagoda = folder("Pagoda", lobby)
	local at = CFrame.new(-66, 0, -62)
	block(
		pagoda,
		"Base",
		Vector3.new(24, 2, 24),
		at * CFrame.new(0, 1, 0),
		C.DarkStone,
		Material.Slate
	)
	local y = 2
	for tier = 1, 5 do
		local size = 15 - tier * 1.5
		local height = 7.6 - tier * 0.5
		block(
			pagoda,
			"Wall",
			Vector3.new(size, height, size),
			at * CFrame.new(0, y + height / 2, 0),
			C.Plaster,
			Material.SmoothPlastic
		)
		for _, turn in { 0, math.pi / 2 } do
			block(
				pagoda,
				"Window",
				Vector3.new(size * 0.36, height * 0.45, size + 0.2),
				at * CFrame.new(0, y + height * 0.52, 0) * CFrame.Angles(0, turn, 0),
				C.Glow,
				Material.Neon,
				SOFT
			)
			block(
				pagoda,
				"WindowBar",
				Vector3.new(0.3, height * 0.45, size + 0.4),
				at * CFrame.new(0, y + height * 0.52, 0) * CFrame.Angles(0, turn, 0),
				C.DarkWood,
				Material.Wood,
				SOFT
			)
		end
		for _, sx in { -1, 1 } do
			for _, sz in { -1, 1 } do
				block(
					pagoda,
					"Post",
					Vector3.new(1, height, 1),
					at * CFrame.new(sx * size / 2, y + height / 2, sz * size / 2),
					C.Vermilion,
					Material.Wood
				)
			end
		end
		block(
			pagoda,
			"Balcony",
			Vector3.new(size + 2.4, 0.5, size + 2.4),
			at * CFrame.new(0, y + 0.3, 0),
			C.Vermilion,
			Material.Wood
		)
		y += height
		local inner = if tier == 5 then 1.5 else size - 1
		local rise = if tier == 5 then 5 else 2.4
		local layers = if tier == 5 then 8 else 5
		roof(
			pagoda,
			at * CFrame.new(0, y, 0),
			{ size + 9, size + 9 },
			{ inner, inner },
			rise,
			layers
		)
		y += rise + layers * 0.12
	end
	pillar(pagoda, "Spire", 11, 0.6, at * CFrame.new(0, y + 5, 0), C.Gold, Material.Metal)
	for ring = 0, 5 do
		pillar(
			pagoda,
			"SpireRing",
			0.35,
			2.4 - ring * 0.25,
			at * CFrame.new(0, y + 2 + ring * 1.2, 0),
			C.Gold,
			Material.Metal
		)
	end
	ball(
		pagoda,
		"SpireTop",
		1.2,
		(at * CFrame.new(0, y + 10.6, 0)).Position,
		C.Gold,
		Material.Metal
	)
	light(
		block(
			pagoda,
			"Glow",
			Vector3.new(1, 1, 1),
			at * CFrame.new(0, 7, 10),
			C.Glow,
			Material.Neon,
			{ CanCollide = false, Transparency = 1 }
		),
		26,
		1
	)
end

-- A tunnel of gates leading to a little shrine.
local function buildGateRow(lobby: any)
	local row = folder("GateRow", lobby)
	for index = 0, 8 do
		torii(row, CFrame.new(62, 0, -19 - index * 4.6), 8, 11, 1)
	end
	block(
		row,
		"Path",
		Vector3.new(6.4, 0.2, 42),
		CFrame.new(62, 0.1, -38),
		C.Path,
		Material.Cobblestone
	)
	local shrine = folder("Shrine", row)
	local at = CFrame.new(62, 0, -70)
	block(
		shrine,
		"Base",
		Vector3.new(11, 1.6, 9),
		at * CFrame.new(0, 0.8, 0),
		C.DarkStone,
		Material.Slate
	)
	block(
		shrine,
		"Step",
		Vector3.new(5, 0.8, 1.6),
		at * CFrame.new(0, 0.4, 5.3),
		C.Stone,
		Material.Slate
	)
	block(
		shrine,
		"Body",
		Vector3.new(6.6, 6, 5),
		at * CFrame.new(0, 4.6, -0.6),
		C.Vermilion,
		Material.Wood
	)
	block(
		shrine,
		"Door",
		Vector3.new(3.6, 4, 0.3),
		at * CFrame.new(0, 4.2, 2),
		C.Paper,
		Material.SmoothPlastic
	)
	block(
		shrine,
		"DoorBar",
		Vector3.new(0.3, 4, 0.5),
		at * CFrame.new(0, 4.2, 2),
		C.DarkWood,
		Material.Wood
	)
	roof(shrine, at * CFrame.new(0, 7.8, 0), { 13, 12 }, { 7, 1.2 }, 4.4, 8)
	-- The straw rope over the door.
	pillar(
		shrine,
		"Rope",
		5.6,
		0.7,
		at * CFrame.new(0, 7, 2.5) * CFrame.Angles(0, 0, math.pi / 2),
		C.Sand,
		Material.Fabric,
		SOFT
	)
	for _, x in { -1.6, 0, 1.6 } do
		block(
			shrine,
			"Streamer",
			Vector3.new(0.6, 1.5, 0.08),
			at * CFrame.new(x, 6, 2.6),
			C.Plaster,
			Material.Fabric,
			SOFT
		)
	end
	paperLantern(shrine, Vector3.new(57.5, 7.7, -65), 1.8, C.Paper, true)
	paperLantern(shrine, Vector3.new(66.5, 7.7, -65), 1.8, C.Paper, false)

	for index = 0, 19 do
		local side = if index % 2 == 0 then 1 else -1
		local x = if side == 1 then rand(74, 86) else rand(44, 53)
		bamboo(row, x, -26 - index * 2.7)
	end
end

local function buildZenGarden(lobby: any)
	local zen = folder("ZenGarden", lobby)
	local at = CFrame.new(54, 0, 58)
	local w, d = 40, 30
	block(zen, "Sand", Vector3.new(w, 0.3, d), at * CFrame.new(0, 0.15, 0), C.Sand, Material.Sand)
	local line = -d / 2 + 1.5
	while line < d / 2 - 1 do
		block(
			zen,
			"RakeLine",
			Vector3.new(w - 1.4, 0.12, 0.35),
			at * CFrame.new(0, 0.33, line),
			C.Plaster,
			Material.Sand,
			SOFT
		)
		line += 1.5
	end
	for _, edge in
		{
			{ 0, d / 2, w + 1.4, 1 },
			{ 0, -d / 2, w + 1.4, 1 },
			{ w / 2, 0, 1, d },
			{ -w / 2, 0, 1, d },
		}
	do
		block(
			zen,
			"Border",
			Vector3.new(edge[3], 0.8, edge[4]),
			at * CFrame.new(edge[1], 0.4, edge[2]),
			C.DarkWood,
			Material.Wood
		)
	end
	for _, group in { { -10, 4, 1.25 }, { 8, -5, 1 }, { 13, 7, 0.75 } } do
		local centre = at * CFrame.new(group[1], 0, group[2])
		local scale = group[3]
		-- Ripples, largest first, each a hair higher than the last.
		for ring = 0, 4 do
			local color = if ring % 2 == 0 then C.Plaster else C.Sand
			pillar(
				zen,
				"Ripple",
				0.1,
				(13 - ring * 1.7) * scale,
				centre * CFrame.new(0, 0.38 + ring * 0.03, 0),
				color,
				Material.Sand,
				SOFT
			)
		end
		rock(
			zen,
			centre.Position + Vector3.new(0, 1.4, 0) * scale,
			Vector3.new(3, 4.6, 2.6) * scale
		)
		rock(
			zen,
			centre.Position + Vector3.new(1.9, 0.7, 0.8) * scale,
			Vector3.new(2.6, 2.2, 2.2) * scale
		)
	end
end

local function buildTeaCorner(lobby: any)
	local tea = folder("TeaCorner", lobby)
	local at = CFrame.new(-54, 0, 58)
	pillar(tea, "Terrace", 0.4, 34, at * CFrame.new(0, 0.2, 0), C.Path, Material.Cobblestone)
	-- The big red parasol of an outdoor tea ceremony.
	pillar(tea, "ParasolPole", 13, 0.5, at * CFrame.new(0, 6.5, 0), C.Black, Material.Wood)
	for layer = 0, 9 do
		pillar(
			tea,
			"Parasol",
			0.3,
			19 - layer * 1.9,
			at * CFrame.new(0, 10.6 + layer * 0.26, 0),
			if layer == 1 then C.Plaster else C.Vermilion,
			Material.Fabric,
			SOFT
		)
	end
	for rib = 0, 7 do
		local angle = rib * math.pi / 4
		bar(
			tea,
			"ParasolRib",
			(at * CFrame.new(0, 9, 0)).Position,
			(at * CFrame.new(math.cos(angle) * 8, 10.4, math.sin(angle) * 8)).Position,
			0.15,
			C.DarkWood,
			Material.Wood,
			SOFT
		)
	end
	for index = 0, 3 do
		local bench = at
			* CFrame.Angles(0, index * math.pi / 2 + math.pi / 4, 0)
			* CFrame.new(0, 0.4, 9)
		block(
			tea,
			"BenchLeg",
			Vector3.new(0.6, 1.4, 2.4),
			bench * CFrame.new(-3.4, 0.7, 0),
			C.DarkWood,
			Material.Wood
		)
		block(
			tea,
			"BenchLeg",
			Vector3.new(0.6, 1.4, 2.4),
			bench * CFrame.new(3.4, 0.7, 0),
			C.DarkWood,
			Material.Wood
		)
		block(
			tea,
			"Bench",
			Vector3.new(9, 0.4, 3),
			bench * CFrame.new(0, 1.5, 0),
			C.Cushion,
			Material.Fabric
		)
		-- Seats face the middle, which is -Z from the bench.
		for _, x in { -2.4, 2.4 } do
			cushion(tea, bench * CFrame.new(x, 1.85, 0))
		end
	end
	pillar(tea, "KettleTable", 1.6, 3.4, at * CFrame.new(0, 1.2, 0), C.DarkWood, Material.Wood)
end

-- The upgrade shop, to the right of the spawn. +Z in its own space is the front, which is
-- turned to face the path.
local function buildUpgradeStall(lobby: any)
	local stall = folder("UpgradeStall", lobby)
	local at = CFrame.new(24, 0, 67) * CFrame.Angles(0, -math.pi / 2, 0)
	local function box(
		name: string,
		size: any,
		x: number,
		y: number,
		z: number,
		color: any,
		material: any,
		props: Props?
	): any
		return block(stall, name, size, at * CFrame.new(x, y, z), color, material, props)
	end

	box("Floor", Vector3.new(15, 0.4, 9), 0, 0.2, 0, C.DarkWood, Material.WoodPlanks)
	for _, x in { -6.6, 6.6 } do
		box("Post", Vector3.new(0.8, 10, 0.8), x, 5, 3.6, C.Vermilion, Material.Wood)
		box("Post", Vector3.new(0.8, 10, 0.8), x, 5, -3.6, C.Vermilion, Material.Wood)
		box("SideWall", Vector3.new(0.3, 9.4, 7), x, 5, 0, C.Wood, Material.WoodPlanks)
	end
	box("BackWall", Vector3.new(13.4, 9.4, 0.4), 0, 5, -3.7, C.Wood, Material.WoodPlanks)
	roof(stall, at * CFrame.new(0, 10.3, 0), { 19, 13 }, { 12, 1.4 }, 4, 8)

	-- The counter, with the prompt that opens the shop.
	local counter =
		box("Counter", Vector3.new(12.4, 2.8, 1.8), 0, 1.8, 2.8, C.DarkWood, Material.WoodPlanks)
	box("CounterTop", Vector3.new(13, 0.3, 2.4), 0, 3.35, 2.8, C.PaleWood, Material.Wood)
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = Layout.UpgradePromptName
	prompt.ObjectText = "Duel upgrades"
	prompt.ActionText = "Open shop"
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	prompt.Parent = counter

	-- Signs: English on the front, "doguya" (tool shop) on the hanging board.
	box("SignFrame", Vector3.new(11.4, 2.7, 0.3), 0, 11.1, 6.7, C.Gold, Material.Wood)
	sign(
		box("Sign", Vector3.new(10.8, 2.1, 0.4), 0, 11.1, 6.8, C.Black, Material.Wood),
		Enum.NormalId.Back,
		"UPGRADES",
		C.Gold,
		0.8
	)
	sign(
		box("ToolShopSign", Vector3.new(5.4, 1.8, 0.2), 0, 8.2, -3.4, C.Plaster, Material.Fabric),
		Enum.NormalId.Back,
		"道具屋",
		C.Black,
		0.85
	)

	-- Split curtain along the front.
	for index = -2, 2 do
		box(
			"Curtain",
			Vector3.new(2.4, 1.7, 0.12),
			index * 2.5,
			9.1,
			3.7,
			if index % 2 == 0 then C.Indigo else C.Plaster,
			Material.Fabric,
			SOFT
		)
	end

	-- For Extra Time: an hourglass.
	for _, y in { 3.65, 6.05 } do
		pillar(
			stall,
			"HourglassCap",
			0.25,
			1.7,
			at * CFrame.new(-4, y, 2.8),
			C.Gold,
			Material.Metal,
			SOFT
		)
	end
	ball(
		stall,
		"HourglassTop",
		1.25,
		(at * CFrame.new(-4, 5.4, 2.8)).Position,
		C.Paper,
		Material.Glass,
		{ CanCollide = false, CastShadow = false, Transparency = 0.35 }
	)
	ball(
		stall,
		"HourglassSand",
		1.25,
		(at * CFrame.new(-4, 4.35, 2.8)).Position,
		C.Gold,
		Material.Sand,
		SOFT
	)
	for _, x in { -0.65, 0.65 } do
		pillar(
			stall,
			"HourglassRod",
			2.3,
			0.16,
			at * CFrame.new(-4 + x, 4.85, 2.8),
			C.Gold,
			Material.Metal,
			SOFT
		)
	end

	-- For Hints: a stack of scrolls, one open with a marked cut.
	for _, roll in { { 3.4, 3.8 }, { 4.2, 3.8 }, { 3.8, 4.45 } } do
		pillar(
			stall,
			"Scroll",
			1.8,
			0.7,
			at * CFrame.new(roll[1], roll[2], 2.8) * CFrame.Angles(math.pi / 2, 0, 0),
			C.Paper,
			Material.Fabric,
			SOFT
		)
	end
	box("OpenScroll", Vector3.new(2.2, 0.06, 1.5), 1, 3.54, 2.8, C.Paper, Material.Fabric, SOFT)
	box(
		"MarkedCut",
		Vector3.new(0.12, 0.08, 1.5),
		1.3,
		3.55,
		2.8,
		C.Vermilion,
		Material.SmoothPlastic,
		SOFT
	)

	-- Saws on the back wall.
	for index = -2, 2 do
		if index ~= 0 then
			local x = index * 2.3
			box("SawBlade", Vector3.new(1, 2.6, 0.12), x, 5.2, -3.4, C.Stone, Material.Metal, SOFT)
			box(
				"SawHandle",
				Vector3.new(0.4, 1.6, 0.3),
				x,
				7.2,
				-3.4,
				C.PaleWood,
				Material.Wood,
				SOFT
			)
		end
	end
	for _, x in { -8.2, 8.2 } do
		paperLantern(stall, (at * CFrame.new(x, 10, 5.2)).Position, 1.8, C.Vermilion, false)
	end
	paperLantern(stall, (at * CFrame.new(-5, 10, 0)).Position, 1.8, C.Paper, true)

	-- A stepping path from the main walk to the counter.
	for index = 0, 2 do
		pillar(
			stall,
			"SteppingStone",
			0.25,
			2.8,
			CFrame.new(8 + index * 3.4, 0.1, 68),
			C.Stone,
			Material.Slate,
			SOFT
		)
	end
end

local function buildWalls(lobby: any)
	local walls = folder("Walls", lobby)
	for side = 0, 3 do
		local face = CFrame.Angles(0, side * math.pi / 2, 0) * CFrame.new(0, 0, HALF)
		local length = HALF * 2
		block(
			walls,
			"Footing",
			Vector3.new(length + 3, 2, 3),
			face * CFrame.new(0, 1, 0),
			C.DarkStone,
			Material.Cobblestone
		)
		block(
			walls,
			"Plaster",
			Vector3.new(length, 6, 1.8),
			face * CFrame.new(0, 5, 0),
			C.Plaster,
			Material.SmoothPlastic
		)
		for index = 0, 12 do
			block(
				walls,
				"Post",
				Vector3.new(0.8, 6, 2.2),
				face * CFrame.new(-length / 2 + length * index / 12, 5, 0),
				C.DarkWood,
				Material.Wood
			)
		end
		block(
			walls,
			"Tiles",
			Vector3.new(length + 4, 0.5, 5),
			face * CFrame.new(0, 8.2, 0),
			C.Tile,
			Material.Slate
		)
		block(
			walls,
			"Tiles",
			Vector3.new(length + 3, 0.6, 3.2),
			face * CFrame.new(0, 8.7, 0),
			C.Tile,
			Material.Slate
		)
		block(
			walls,
			"Ridge",
			Vector3.new(length + 2, 0.7, 1.4),
			face * CFrame.new(0, 9.3, 0),
			C.Black,
			Material.Slate
		)
		-- Invisible, so nobody can jump out of the garden.
		block(
			walls,
			"Barrier",
			Vector3.new(length + 4, 80, 2),
			face * CFrame.new(0, 40, 0),
			C.Plaster,
			Material.SmoothPlastic,
			{ Transparency = 1, CastShadow = false, CanQuery = false }
		)
	end
	-- The gatehouse behind the spawn.
	local gate = CFrame.new(0, 0, HALF - 1)
	block(
		walls,
		"GateDoor",
		Vector3.new(14, 11, 2.4),
		gate * CFrame.new(0, 5.5, 0),
		C.DarkWood,
		Material.WoodPlanks
	)
	block(
		walls,
		"GateSplit",
		Vector3.new(0.3, 11, 2.7),
		gate * CFrame.new(0, 5.5, 0),
		C.Black,
		Material.Wood
	)
	for _, x in { -8, 8 } do
		block(
			walls,
			"GatePost",
			Vector3.new(2, 13, 3),
			gate * CFrame.new(x, 6.5, 0),
			C.DarkWood,
			Material.Wood
		)
	end
	roof(walls, gate * CFrame.new(0, 13, 0), { 26, 11 }, { 17, 1.4 }, 4.5, 8)
end

local function buildLights(lobby: any)
	local lights = folder("Lanterns", lobby)
	for _, x in { -9, 9 } do
		for _, z in { 72, 38, -14, -26 } do
			stoneLantern(lights, x, z)
		end
	end
	for _, spot in { { -50, 10 }, { 50, 10 }, { -37, 36 }, { 37, 36 } } do
		stoneLantern(lights, spot[1], spot[2])
	end
	-- Festival lanterns strung over the path.
	for index, z in { 56 } do
		for _, x in { -12, 12 } do
			pillar(lights, "StringPole", 17, 0.6, CFrame.new(x, 8.5, z), C.DarkWood, Material.Wood)
		end
		local previous: any = nil
		for step = 0, 6 do
			local t = step / 6
			local at = Vector3.new(-12 + 24 * t, 16.6 - 2.2 * math.sin(math.pi * t), z)
			if previous then
				bar(lights, "String", previous, at, 0.12, C.Black, Material.Fabric, SOFT)
			end
			if step > 0 and step < 6 then
				paperLantern(
					lights,
					at,
					1.6,
					if (step + index) % 2 == 0 then C.Vermilion else C.Paper,
					step == 3
				)
			end
			previous = at
		end
	end
end

local function buildBackdrop(lobby: any)
	local backdrop = folder("Backdrop", lobby)
	-- A pyramid from four corner wedges; each one peaks over the shared middle corner.
	local function pyramid(
		x: number,
		y: number,
		z: number,
		width: number,
		height: number,
		turn: number,
		color: any,
		material: any
	)
		local at = CFrame.new(x, y + height / 2, z) * CFrame.Angles(0, turn, 0)
		for quarter = 0, 3 do
			local cf = at
				* CFrame.Angles(0, quarter * math.pi / 2, 0)
				* CFrame.new(-width / 4, 0, width / 4)
			make(
				"CornerWedgePart",
				backdrop,
				"Mountain",
				Vector3.new(width / 2, height, width / 2),
				cf,
				color,
				material,
				SOFT
			)
		end
	end
	-- Mount Fuji: two crossed pyramids per layer round it off.
	for _, turn in { 0, math.pi / 4 } do
		pyramid(330, -10, -850, 880, 200, turn, rgb(74, 88, 122), Material.SmoothPlastic)
		pyramid(330, 40, -850, 540, 290, turn, rgb(82, 98, 134), Material.SmoothPlastic)
		pyramid(330, 224, -850, 206, 112, turn, rgb(240, 240, 248), Material.SmoothPlastic)
	end
	for index = 0, 21 do
		local angle = index * math.pi * 2 / 22
		local reach = rand(170, 215)
		local width = rand(70, 110)
		ball(
			backdrop,
			"Hill",
			width,
			Vector3.new(math.cos(angle) * reach, -width * 0.24, math.sin(angle) * reach),
			C.Hill,
			Material.Grass,
			SOFT
		)
	end
end

local function build(): any
	local lobby = Instance.new("Model")
	lobby.Name = "Lobby"
	buildGround(lobby)
	buildPond(lobby)
	buildBridge(lobby)
	torii(lobby, CFrame.new(0, 0, 50), 19, 21, 2.2)
	buildDojo(lobby)
	buildPagoda(lobby)
	buildGateRow(lobby)
	buildZenGarden(lobby)
	buildTeaCorner(lobby)
	buildUpgradeStall(lobby)
	buildWalls(lobby)
	buildLights(lobby)
	local trees = folder("CherryTrees", lobby)
	for _, tree in
		{
			{ -24, 40, 1.15 },
			{ 25, 38, 1 },
			{ -78, 80, 1.2 },
			{ 80, 80, 1.1 },
			{ -58, 22, 1.2 },
			{ 60, 26, 1.1 },
			{ -36, 82, 1 },
			{ 48, 82, 1.05 },
			{ -56, -20, 1.3 },
			{ 40, -18, 1 },
			{ -80, -20, 1.1 },
			{ -78, 46, 1 },
		}
	do
		cherryTree(trees, tree[1], tree[2], tree[3])
	end
	buildBackdrop(lobby)
	return lobby
end

local lobby = build()
fs.writeFile(OUTPUT, roblox.serializeModel({ lobby }))
print(`Saved {OUTPUT}: {partCount} parts`)
