--[[
	Reindeer Run - background music (client side, cosmetic).

	No uploaded or third-party audio. The tunes are old Christmas melodies that
	belong to everybody (all published before 1870), written out here note by
	note and played like a music box on one of the sounds that ship inside
	Roblox itself:

	  Jingle Bells                       James Lord Pierpont, 1857
	  Deck the Halls                     Welsh melody "Nos Galan", 18th century
	  We Wish You a Merry Christmas      English traditional
	  Jolly Old Saint Nicholas           1865
	  Up on the Housetop                 Benjamin Hanby, 1864

	To use a finished music track instead (for example one of the free,
	licensed tracks in Roblox's Creator Store), put its id in
	Config.MUSIC_SOUND_ID, e.g. "rbxassetid://1234567890". It then loops in
	place of the music box.

	Music can be switched off in the game's Settings.
]]

local SoundService = game:GetService("SoundService")
local Players = game:GetService("Players")

local Settings = require(script.Parent:WaitForChild("Settings"))

local Music = {}

local NOTE_SOUND = "rbxasset://sounds/volume_slider.ogg"
local VOLUME = 0.16
local BEAT = 0.3 -- seconds

-- Notes are semitones above middle C (C = 0, D = 2, E = 4, F = 5, G = 7, A = 9,
-- B = 11, high C = 12 ...); "r" is a rest. Each entry is { note, beats }.
local r = "r"
local TUNES = {
	{
		name = "Jingle Bells",
		notes = {
			{ 4, 1 }, { 4, 1 }, { 4, 2 }, { 4, 1 }, { 4, 1 }, { 4, 2 }, { 4, 1 }, { 7, 1 }, { 0, 1.5 }, { 2, 0.5 }, { 4, 4 },
			{ 5, 1 }, { 5, 1 }, { 5, 1.5 }, { 5, 0.5 }, { 5, 1 }, { 4, 1 }, { 4, 1 }, { 4, 0.5 }, { 4, 0.5 }, { 4, 1 }, { 2, 1 }, { 2, 1 }, { 4, 1 }, { 2, 2 }, { 7, 2 },
			{ 4, 1 }, { 4, 1 }, { 4, 2 }, { 4, 1 }, { 4, 1 }, { 4, 2 }, { 4, 1 }, { 7, 1 }, { 0, 1.5 }, { 2, 0.5 }, { 4, 4 },
			{ 5, 1 }, { 5, 1 }, { 5, 1.5 }, { 5, 0.5 }, { 5, 1 }, { 4, 1 }, { 4, 1 }, { 4, 0.5 }, { 4, 0.5 }, { 7, 1 }, { 7, 1 }, { 5, 1 }, { 2, 1 }, { 0, 4 },
		},
	},
	{
		name = "Deck the Halls",
		notes = {
			{ 7, 1.5 }, { 5, 0.5 }, { 4, 1 }, { 2, 1 }, { 0, 1 }, { 2, 1 }, { 4, 1 }, { 0, 1 }, { 2, 0.5 }, { 4, 0.5 }, { 5, 0.5 }, { 2, 0.5 }, { 4, 1.5 }, { 2, 0.5 }, { 0, 1 }, { -1, 1 }, { 0, 2 },
			{ 7, 1.5 }, { 5, 0.5 }, { 4, 1 }, { 2, 1 }, { 0, 1 }, { 2, 1 }, { 4, 1 }, { 0, 1 }, { 2, 0.5 }, { 4, 0.5 }, { 5, 0.5 }, { 2, 0.5 }, { 4, 1.5 }, { 2, 0.5 }, { 0, 1 }, { -1, 1 }, { 0, 2 },
			{ 2, 1.5 }, { 4, 0.5 }, { 5, 1 }, { 2, 1 }, { 4, 1.5 }, { 5, 0.5 }, { 7, 1 }, { 2, 1 }, { 4, 0.5 }, { 6, 0.5 }, { 7, 1 }, { 9, 0.5 }, { 11, 0.5 }, { 12, 1 }, { 11, 1 }, { 9, 1 }, { 7, 2 },
			{ 7, 1.5 }, { 5, 0.5 }, { 4, 1 }, { 2, 1 }, { 0, 1 }, { 2, 1 }, { 4, 1 }, { 0, 1 }, { 9, 0.5 }, { 9, 0.5 }, { 9, 0.5 }, { 9, 0.5 }, { 7, 1.5 }, { 5, 0.5 }, { 4, 1 }, { 2, 1 }, { 0, 2 },
		},
	},
	{
		name = "We Wish You a Merry Christmas",
		notes = {
			{ -5, 1 }, { 0, 1 }, { 0, 0.5 }, { 2, 0.5 }, { 0, 0.5 }, { -1, 0.5 }, { -3, 1 }, { -3, 1 }, { -3, 1 },
			{ 2, 1 }, { 2, 0.5 }, { 4, 0.5 }, { 2, 0.5 }, { 0, 0.5 }, { -1, 1 }, { -5, 1 }, { -5, 1 },
			{ 4, 1 }, { 4, 0.5 }, { 5, 0.5 }, { 4, 0.5 }, { 2, 0.5 }, { 0, 1 }, { -3, 1 }, { -5, 0.5 }, { -5, 0.5 },
			{ -3, 1 }, { 2, 1 }, { -1, 1 }, { 0, 2 }, { r, 1 },
		},
	},
	{
		name = "Jolly Old Saint Nicholas",
		notes = {
			{ 4, 1 }, { 4, 1 }, { 4, 1 }, { 4, 1 }, { 2, 1 }, { 2, 1 }, { 2, 2 }, { 0, 1 }, { 0, 1 }, { 0, 1 }, { 0, 1 }, { 4, 4 },
			{ -3, 1 }, { -3, 1 }, { -3, 1 }, { -3, 1 }, { -5, 1 }, { -5, 1 }, { 0, 2 }, { 2, 1 }, { 0, 1 }, { 2, 1 }, { 4, 1 }, { 2, 4 },
			{ 4, 1 }, { 4, 1 }, { 4, 1 }, { 4, 1 }, { 2, 1 }, { 2, 1 }, { 2, 2 }, { 0, 1 }, { 0, 1 }, { 0, 1 }, { 0, 1 }, { 4, 4 },
			{ -3, 1 }, { -3, 1 }, { -3, 1 }, { -3, 1 }, { -5, 1 }, { -5, 1 }, { 0, 2 }, { 2, 1 }, { 0, 1 }, { 2, 1 }, { -1, 1 }, { 0, 4 },
		},
	},
	{
		name = "Up on the Housetop",
		notes = {
			{ 7, 1 }, { 7, 0.5 }, { 9, 0.5 }, { 7, 1 }, { 4, 1 }, { 0, 1 }, { 4, 1 }, { 7, 2 },
			{ 9, 1 }, { 9, 1 }, { 7, 1 }, { 4, 1 }, { 2, 1 }, { 7, 1 }, { 4, 2 },
			{ 7, 1 }, { 7, 0.5 }, { 9, 0.5 }, { 7, 1 }, { 4, 1 }, { 0, 1 }, { 4, 1 }, { 7, 2 },
			{ 9, 1 }, { 9, 1 }, { 7, 1 }, { 4, 1 }, { 2, 1 }, { 7, 1 }, { 0, 2 },
			{ 5, 1 }, { 5, 1 }, { 9, 2 }, { 7, 1 }, { 7, 1 }, { 4, 2 }, { 2, 1 }, { 2, 1 }, { 5, 2 }, { 4, 1 }, { 0, 1 }, { 4, 1 }, { 7, 1 },
			{ 9, 1 }, { 7, 0.5 }, { 9, 0.5 }, { 7, 1 }, { 5, 1 }, { 4, 1 }, { 2, 1 }, { 0, 2 },
		},
	},
}
Music.TUNES = TUNES

local folder = Instance.new("Folder")
folder.Name = "ReindeerRunMusic"
folder.Parent = SoundService

-- A few sounds that take turns, so a note can ring on while the next one starts.
local voices = {}
for i = 1, 4 do
	local sound = Instance.new("Sound")
	sound.Name = "Voice" .. i
	sound.SoundId = NOTE_SOUND
	sound.Volume = 0
	sound.Parent = folder
	voices[i] = sound
end
local nextVoice = 1

local function playNote(semitones, volume)
	local sound = voices[nextVoice]
	nextVoice = nextVoice % #voices + 1
	sound.PlaybackSpeed = 1.5 * 2 ^ (semitones / 12)
	sound.Volume = volume
	sound.TimePosition = 0
	sound:Play()
end

Music.playing = nil -- name of the tune being played (read by the automated tests)
Music.notesPlayed = 0

local started = false

-- config: the game's Config module (for MUSIC_SOUND_ID).
function Music.start(config)
	if started then
		return
	end
	started = true
	local player = Players.LocalPlayer
	local trackId = config and config.MUSIC_SOUND_ID
	if type(trackId) == "string" and trackId ~= "" then
		-- a finished track chosen by the owner: loop it quietly
		local track = Instance.new("Sound")
		track.Name = "Track"
		track.SoundId = trackId
		track.Looped = true
		track.Volume = Settings.get("Music") and 0.25 or 0
		track.Parent = folder
		track:Play()
		Music.playing = "track"
		Settings.Changed:Connect(function(name, value)
			if name == "Music" then
				track.Volume = value and 0.25 or 0
			end
		end)
		return
	end
	task.spawn(function()
		local index = 0
		task.wait(3)
		while true do
			if not Settings.get("Music") then
				Music.playing = nil
				task.wait(1)
				continue
			end
			index = index % #TUNES + 1
			local tune = TUNES[index]
			Music.playing = tune.name
			for _, entry in ipairs(tune.notes) do
				if not Settings.get("Music") then
					break
				end
				if entry[1] ~= r then
					-- quieter while a reindeer is after you: its warnings matter more
					local chased = (player:GetAttribute("RRDanger") or "") ~= ""
					playNote(entry[1], chased and VOLUME * 0.4 or VOLUME)
					Music.notesPlayed = Music.notesPlayed + 1
				end
				task.wait(entry[2] * BEAT)
			end
			Music.playing = nil
			task.wait(5)
		end
	end)
end

return Music
