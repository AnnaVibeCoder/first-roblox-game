--!strict
-- What each pass unlocks, and the pure rules for who may equip what.
-- Colors are hex strings, not Color3, so that this file also loads in Lune.

export type Motion = "Fall" | "Burst" | "Rise"

-- colors means: SawSkins = the two ends of the line, BoardThemes = wood then edge,
-- VictoryEffects = the particles.
export type Option = { id: string, name: string, colors: { string }, motion: Motion? }

-- Pass key -> id of the equipped option.
export type Loadout = { [string]: string }

-- Pass key -> true if owned.
export type Owned = { [string]: boolean }

export type ShopState = { owned: Owned, loadout: Loadout }

local DEFAULT_ID = "Default"

-- The first option of each list is the free one that everybody has.
local OPTIONS: { [string]: { Option } } = {
	SawSkins = {
		{ id = DEFAULT_ID, name = "Classic", colors = { "#E6463C", "#E6463C" } },
		{ id = "Gold", name = "Gold", colors = { "#FFE27A", "#FF9F1C" } },
		{ id = "Neon", name = "Neon", colors = { "#FF4FD8", "#9B5CFF" } },
		{ id = "Ice", name = "Ice", colors = { "#F2FDFF", "#5CCBFF" } },
	},
	-- Stay away from green wood: green means "this piece fits a slot".
	BoardThemes = {
		{ id = DEFAULT_ID, name = "Oak", colors = { "#CDA069", "#46301A" } },
		{ id = "Walnut", name = "Walnut", colors = { "#8A5A38", "#2E1C0E" } },
		{ id = "Birch", name = "Birch", colors = { "#EAD9B5", "#8A7350" } },
		{ id = "Blueprint", name = "Blueprint", colors = { "#3F7FD0", "#DCEBFF" } },
	},
	VictoryEffects = {
		{ id = DEFAULT_ID, name = "None", colors = {} },
		{
			id = "Confetti",
			name = "Confetti",
			colors = { "#FF5A5F", "#FFD24A", "#4FC3F7", "#8BE38B" },
			motion = "Fall",
		},
		{
			id = "Sawdust",
			name = "Sawdust",
			colors = { "#E8C48A", "#CDA069", "#A87B45" },
			motion = "Burst",
		},
		{
			id = "Sparks",
			name = "Sparks",
			colors = { "#FFF3B0", "#FFB627", "#FF6B1A" },
			motion = "Rise",
		},
	},
}

local Cosmetics = {}

function Cosmetics.optionsFor(key: string): { Option }
	return OPTIONS[key] or {}
end

function Cosmetics.find(key: string, optionId: string): Option?
	for _, option in Cosmetics.optionsFor(key) do
		if option.id == optionId then
			return option
		end
	end
	return nil
end

-- The equipped option, falling back to the free one. Errors only for an unknown key.
function Cosmetics.equipped(loadout: Loadout, key: string): Option
	return Cosmetics.find(key, loadout[key] or DEFAULT_ID) or OPTIONS[key][1]
end

function Cosmetics.canEquip(owned: Owned, key: string, optionId: string): boolean
	if not Cosmetics.find(key, optionId) then
		return false
	end
	return optionId == DEFAULT_ID or owned[key] == true
end

-- Marks a pass as owned and puts on its first paid option, so buyers see it work at once.
function Cosmetics.unlock(state: ShopState, key: string)
	state.owned[key] = true
	local firstPaid = Cosmetics.optionsFor(key)[2]
	if firstPaid and state.loadout[key] == nil then
		state.loadout[key] = firstPaid.id
	end
end

return Cosmetics
