--!strict
-- Looks up real Robux prices. Asked on the client because Roblox can show different
-- players different prices.

local MarketplaceService = game:GetService("MarketplaceService")

export type Price = { text: string?, forSale: boolean }

local ROBUX = utf8.char(0xE002) -- the Robux icon in Roblox's fonts

local Prices = {}

-- Yields. Returns nil if Roblox did not answer; its own purchase prompt still shows the price.
function Prices.fetch(id: number, infoType: Enum.InfoType): Price?
	local ok, info = pcall(function()
		return MarketplaceService:GetProductInfoAsync(id, infoType)
	end)
	if not ok or not info then
		return nil
	end
	return {
		text = if info.PriceInRobux then `{ROBUX}{info.PriceInRobux}` else nil,
		forSale = info.IsForSale ~= false,
	}
end

return Prices
