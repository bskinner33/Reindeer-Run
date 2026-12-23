--[[
	Reindeer Run - trophies.

	COSMETIC ONLY. A trophy is a little picture in the Toy Book. It gives no
	speed, no lives, no powers and no toys, and the race rules never read it.

	Every trophy is "a lifetime number reached a value" (Config.TROPHIES). The
	numbers are counted by the server's rule engine, so a client cannot claim one.
	This module has no Roblox calls: it is given a function that reads a number.
]]

local Achievements = {}

-- The number a trophy looks at. `get(key)` returns a lifetime number or nil.
function Achievements.value(config, get, stat)
	if stat == "ToysFound" or stat == "MythicsFound" then
		local n = 0
		for _, toy in ipairs(config.TOYS) do
			if (get("Toy:" .. toy.key) or 0) > 0 and (stat == "ToysFound" or toy.rarity == "Mythic") then
				n = n + 1
			end
		end
		return n
	elseif stat == "AllToys" then
		return Achievements.value(config, get, "ToysFound") >= #config.TOYS and 1 or 0
	end
	return get(stat) or 0
end

-- Trophies that are deserved now and not yet held, in the order of the list.
function Achievements.newlyEarned(config, get)
	local earned = {}
	for _, trophy in ipairs(config.TROPHIES) do
		if (get("Ach:" .. trophy.key) or 0) < 1 and Achievements.value(config, get, trophy.stat) >= trophy.at then
			table.insert(earned, trophy)
		end
	end
	return earned
end

return Achievements
