--[[
	Reindeer Run - the player's own settings (client side).

	Three switches, kept for the visit on this device only. Nothing here is sent
	to the server and nothing here changes the rules of the race.

	  Music : Christmas tunes in the background
	  Sound : jingles, stomps and whooshes
	  Calm  : "Fewer effects" - less snow and sparkle, no confetti, no spinning
	          or pulsing. Easier on slow phones and on sensitive eyes.
]]

local Players = game:GetService("Players")

local player = Players.LocalPlayer

local Settings = {}

Settings.DEFAULTS = { Music = true, Sound = true, Calm = false }

local changed = Instance.new("BindableEvent")
Settings.Changed = changed.Event -- (name, value, byItself)

function Settings.get(name)
	local value = player:GetAttribute("RRSet" .. name)
	if value == nil then
		return Settings.DEFAULTS[name] == true
	end
	return value == true
end

-- byItself = true when the game switched it (slow device), not the player
function Settings.set(name, value, byItself)
	if Settings.DEFAULTS[name] == nil then
		return
	end
	value = value == true
	if Settings.get(name) ~= value then
		player:SetAttribute("RRSet" .. name, value)
		changed:Fire(name, value, byItself == true)
	end
end

return Settings
