--!strict
-- Measurements shared by tools/build-lobby.luau (the model) and LobbyAmbience (koi, petals).
-- Plain numbers in studs, so that this file also loads in Lune. The garden floor is y = 0,
-- players spawn at the south end (+Z) and look north (-Z). After a change, rebuild the model.

return {
	HalfSize = 90, -- the garden is a square, walled on every side

	-- The stall's ProximityPrompt. The client opens the upgrade shop when it is used.
	UpgradePromptName = "UpgradeShopPrompt",

	Pond = {
		z = 10, -- centre; x is 0
		halfWidth = 44,
		halfDepth = 18,
		floorY = -4,
		waterY = -0.8,
	},
}
