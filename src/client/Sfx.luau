--[[
	Reindeer Run - sound effects.

	Uses only the handful of sounds that ship inside Roblox itself
	(rbxasset://sounds/...), re-pitched into little jingles. No uploaded or
	third-party audio. Swapping in richer Creator Store sounds later only
	means changing the ids in SOUNDS.
]]

local SoundService = game:GetService("SoundService")

local Settings = require(script.Parent:WaitForChild("Settings"))

local Sfx = {}

local SOUNDS = {
	blip = "rbxasset://sounds/volume_slider.ogg",
	land = "rbxasset://sounds/action_jump_land.mp3",
	jump = "rbxasset://sounds/action_jump.mp3",
	splash = "rbxasset://sounds/impact_water.mp3",
	getup = "rbxasset://sounds/action_get_up.mp3",
	fall = "rbxasset://sounds/action_falling.ogg",
}

Sfx.SOUNDS = SOUNDS

-- major scale as playback-speed ratios: do re mi fa so la ti do
local NOTE = { 1, 1.122, 1.26, 1.335, 1.498, 1.682, 1.888, 2, 2.245, 2.52 }

Sfx.enabled = true
Sfx.volume = 0.6

local folder = Instance.new("Folder")
folder.Name = "ReindeerRunSfx"
folder.Parent = SoundService

function Sfx.play(name, speed, volume)
	if not Sfx.enabled or not Settings.get("Sound") then
		return
	end
	local id = SOUNDS[name]
	if not id then
		return
	end
	local sound = Instance.new("Sound")
	sound.SoundId = id
	sound.PlaybackSpeed = speed or 1
	sound.Volume = (volume or 1) * Sfx.volume
	sound.Parent = folder
	sound.Ended:Connect(function()
		sound:Destroy()
	end)
	task.delay(6, function()
		if sound.Parent then
			sound:Destroy()
		end
	end)
	sound:Play()
end

-- notes: list of scale steps (1..10); gap: seconds between notes
function Sfx.jingle(notes, gap, volume, base)
	task.spawn(function()
		for _, step in ipairs(notes) do
			if step > 0 then
				Sfx.play("blip", (NOTE[step] or 1) * (base or 1.6), volume or 1)
			end
			task.wait(gap or 0.09)
		end
	end)
end

function Sfx.tick()
	Sfx.play("blip", 1.6, 0.7)
end

function Sfx.go()
	Sfx.jingle({ 1, 5, 8 }, 0.08, 1)
end

function Sfx.grab()
	Sfx.play("splash", 1.7, 0.5)
	Sfx.jingle({ 5, 8 }, 0.07, 0.9)
end

function Sfx.escaped()
	Sfx.jingle({ 1, 3, 5, 8 }, 0.07, 1)
end

function Sfx.caught()
	Sfx.play("fall", 1.5, 0.5)
	Sfx.jingle({ 5, 3, 1 }, 0.12, 0.9, 0.9)
end

function Sfx.stomp()
	Sfx.play("land", 0.6, 1)
end

function Sfx.charge()
	Sfx.play("jump", 0.7, 0.8)
end

function Sfx.denied()
	Sfx.jingle({ 2, 1 }, 0.1, 0.7, 0.8)
end

-- a rising "uh-oh" before a pounce, and the boing of the jump itself
function Sfx.leapWarn()
	Sfx.jingle({ 1, 3, 5, 8 }, 0.06, 0.9, 0.7)
end

function Sfx.leap()
	Sfx.play("jump", 1.3, 0.9)
end

function Sfx.power(name)
	if name == "Zoom" then
		Sfx.jingle({ 1, 5, 8, 10 }, 0.04, 1, 1.9)
	elseif name == "Dash" then
		Sfx.play("jump", 1.6, 0.8)
	elseif name == "Lullaby" then
		-- a slow falling lullaby
		Sfx.jingle({ 8, 5, 6, 3, 5, 1 }, 0.16, 0.9, 1.1)
	elseif name == "Decoy" then
		Sfx.play("getup", 1.4, 0.7)
		Sfx.jingle({ 8, 5 }, 0.08, 0.8)
	else
		Sfx.jingle({ 10, 8, 6, 5, 3 }, 0.05, 0.9, 2)
	end
end

function Sfx.shield()
	Sfx.play("land", 1.6, 0.9)
	Sfx.jingle({ 8, 10 }, 0.07, 1)
end

function Sfx.toy(rarity)
	if rarity == "Mythic" then
		Sfx.jingle({ 1, 3, 5, 8, 5, 8, 10, 8, 10, 0, 10, 10 }, 0.09, 1)
	elseif rarity == "Legendary" then
		Sfx.jingle({ 1, 5, 8, 10, 8, 10, 0, 10 }, 0.09, 1)
	elseif rarity == "Epic" then
		Sfx.jingle({ 1, 3, 5, 8, 5, 8, 10, 8, 10 }, 0.09, 1)
	elseif rarity == "Rare" then
		Sfx.jingle({ 1, 3, 5, 8, 10 }, 0.09, 1)
	else
		Sfx.jingle({ 1, 3, 5 }, 0.09, 1)
	end
end

function Sfx.win()
	Sfx.jingle({ 1, 1, 1, 5, 0, 3, 5, 8, 0, 8, 10 }, 0.11, 1)
end

function Sfx.results()
	Sfx.jingle({ 5, 3, 5, 8 }, 0.12, 0.9, 1.2)
end

function Sfx.pet()
	Sfx.jingle({ 8, 10 }, 0.1, 0.8)
end

return Sfx
