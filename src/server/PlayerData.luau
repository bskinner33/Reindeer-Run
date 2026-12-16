--[[
	Reindeer Run - lifetime statistics and the toy collection book.

	COSMETIC ONLY. Nothing in here is ever read by the race rules, so a
	returning player has exactly the same speed, lives and chances as a new one.

	Values are published as player attributes ("RRLife_<Key>") for the HUD.
	Saving uses a DataStore when one is available (a published place with
	"Enable Studio Access to API Services", or a live server). In a local,
	unpublished place nothing is saved: stats simply last for the session.
]]

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")

local PlayerData = {}

local store = nil
local records = {} -- [player] = { stored = {}, delta = {}, modes = {}, loaded = bool, canSave = bool }

local function attributeName(key)
	return "RRLife_" .. string.gsub(key, "[^%w]", "_")
end

function PlayerData.init(config)
	store = nil
	if not config.SAVE_LIFETIME_STATS or game.PlaceId == 0 then
		return false
	end
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(config.DATASTORE_NAME)
	end)
	if ok then
		store = result
	end
	return store ~= nil
end

function PlayerData.isSaving()
	return store ~= nil
end

local function total(record, key)
	local stored, delta = record.stored[key], record.delta[key]
	if record.modes[key] == "min" then
		if stored and delta then
			return math.min(stored, delta)
		end
		return stored or delta
	end
	return (stored or 0) + (delta or 0)
end

local function publish(player, record, key)
	local value = total(record, key)
	if value ~= nil and player.Parent then
		player:SetAttribute(attributeName(key), value)
	end
end

function PlayerData.start(player)
	local record = { stored = {}, delta = {}, modes = { BestTime = "min" }, loaded = false, canSave = false }
	records[player] = record
	if not store or player.UserId <= 0 then
		record.loaded = true
		return
	end
	task.spawn(function()
		local ok, result = pcall(function()
			return store:GetAsync("u" .. player.UserId)
		end)
		if records[player] ~= record then
			return
		end
		if ok then
			record.canSave = true -- only overwrite data we managed to read
			if type(result) == "table" then
				for key, value in pairs(result) do
					if type(key) == "string" and type(value) == "number" then
						record.stored[key] = value
					end
				end
			end
		else
			warn("[ReindeerRun] Lifetime stats could not be loaded for " .. player.Name .. ": " .. tostring(result))
		end
		record.loaded = true
		for key in pairs(record.stored) do
			publish(player, record, key)
		end
		for key in pairs(record.delta) do
			publish(player, record, key)
		end
	end)
end

-- mode "add" (default) accumulates; mode "min" keeps the smallest value (best time).
function PlayerData.apply(player, key, amount, mode)
	local record = records[player]
	if not record or type(amount) ~= "number" then
		return
	end
	if mode == "min" then
		record.modes[key] = "min"
		record.delta[key] = record.delta[key] and math.min(record.delta[key], amount) or amount
	else
		record.delta[key] = (record.delta[key] or 0) + amount
	end
	record.dirty = true
	publish(player, record, key)
end

function PlayerData.get(player, key)
	local record = records[player]
	return record and total(record, key) or nil
end

function PlayerData.save(player)
	local record = records[player]
	if not record or not store or not record.canSave or not record.dirty then
		return false
	end
	-- take a snapshot so anything earned while the save is in flight is kept for the next save
	local delta, modes = record.delta, record.modes
	record.delta = {}
	record.dirty = false
	local function merge(into)
		for key, value in pairs(delta) do
			if modes[key] == "min" then
				into[key] = type(into[key]) == "number" and math.min(into[key], value) or value
			else
				into[key] = (type(into[key]) == "number" and into[key] or 0) + value
			end
		end
	end
	local ok, err = pcall(function()
		store:UpdateAsync("u" .. player.UserId, function(old)
			local data = type(old) == "table" and old or {}
			merge(data)
			return data
		end)
	end)
	if ok then
		merge(record.stored)
	else
		merge(record.delta)
		record.dirty = true
		warn("[ReindeerRun] Lifetime stats could not be saved for " .. player.Name .. ": " .. tostring(err))
	end
	return ok
end

function PlayerData.release(player)
	PlayerData.save(player)
	records[player] = nil
end

function PlayerData.saveAll()
	for _, player in ipairs(Players:GetPlayers()) do
		PlayerData.save(player)
	end
end

return PlayerData
