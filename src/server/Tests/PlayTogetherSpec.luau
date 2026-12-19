--[[
	Reindeer Run - tests for "Play Together" (bringing everyone into one server).

	These run against a PRETEND shared list and pretend teleports, so that two
	or three servers can be staged side by side. They prove the decisions. They
	do NOT prove that Roblox's real shared memory and teleports behave the same
	way: that needs the published private game (see TESTING.md).
]]

local PlayTogether = require(script.Parent.Parent:WaitForChild("PlayTogether"))
local TestKit = require(script.Parent:WaitForChild("TestKit"))

local expect, eq = TestKit.expect, TestKit.eq

-- One shared list for every pretend server.
local function fakeList()
	local list = { data = {}, failing = false }
	list.store = {
		set = function(key, value)
			if list.failing then
				error("pretend list: not available")
			end
			list.data[key] = TestKit.deepCopy(value)
		end,
		remove = function(key)
			if list.failing then
				error("pretend list: not available")
			end
			list.data[key] = nil
		end,
		list = function()
			if list.failing then
				error("pretend list: not available")
			end
			local out = {}
			for key, value in pairs(list.data) do
				table.insert(out, { key = key, value = TestKit.deepCopy(value) })
			end
			return out
		end,
	}
	return list
end

-- A pretend server. Teleports move the player to the other pretend server.
local function fakeServer(world, id, started, capacity)
	local server = { id = id, players = {}, notes = {}, moved = 0, failTeleports = false }
	world.servers[id] = server
	server.pt = PlayTogether.new({
		enabled = true,
		id = id,
		started = started,
		capacity = capacity or 6,
		store = world.list.store,
		getPlayers = function()
			return table.clone(server.players)
		end,
		hopsOf = function(player)
			return player.hops
		end,
		teleport = function(player, target, hops)
			if server.failTeleports then
				error("pretend teleport: refused")
			end
			server.moved = server.moved + 1
			table.remove(server.players, table.find(server.players, player))
			server.pt:playerLeft(player)
			player.hops = hops
			table.insert(world.servers[target].players, player)
		end,
		notify = function(player, kind)
			table.insert(server.notes, player.name .. ":" .. kind)
		end,
	})
	return server
end

local function newWorld()
	return { list = fakeList(), servers = {} }
end

local function person(name)
	return { name = name, hops = 0 }
end

local cases = {}
local function test(name, fn)
	table.insert(cases, { name, fn })
end

test("play together: the oldest server with players is home; ties go to the lower id", function()
	local home = PlayTogether.chooseHome({
		{ id = "b", started = 50, players = 1, capacity = 6 },
		{ id = "a", started = 40, players = 2, capacity = 6 },
		{ id = "c", started = 40, players = 1, capacity = 6 },
		{ id = "0", started = 10, players = 0, capacity = 6 }, -- empty: not a home
	})
	eq(home.id, "a", "oldest, lowest id")
	eq(PlayTogether.chooseHome({}), nil, "no servers, no home")
end)

test("play together: two people who landed in two servers end up in the older one", function()
	local world = newWorld()
	local one = fakeServer(world, "one", 100)
	local two = fakeServer(world, "two", 130)
	local ann, ben = person("Ann"), person("Ben")
	table.insert(one.players, ann)
	table.insert(two.players, ben)
	eq(one.pt:beat(), "home", "alone in the list: home")
	eq(two.pt:beat(), "moving", "the newer server moves its player")
	eq(#one.players, 2, "both are in the older server")
	eq(#two.players, 0, "the newer server is empty")
	eq(ben.hops, 1, "moved once")
	expect(table.find(two.notes, "Ben:Gathering") ~= nil, "Ben was told he is being taken to the others")
	eq(two.pt:beat(), "empty", "an empty server takes its note away")
	eq(world.list.data.two, nil, "note removed")
	eq(one.pt:beat(), "home", "the older server stays home")
	eq(one.moved, 0, "home never moves anybody")
end)

test("play together: whichever order the servers look in, nobody is passed back and forth", function()
	local world = newWorld()
	local one = fakeServer(world, "one", 100)
	local two = fakeServer(world, "two", 100) -- started in the same second
	local ann, ben = person("Ann"), person("Ben")
	table.insert(one.players, ann)
	table.insert(two.players, ben)
	-- both write their notes before either has seen the other's
	two.pt:beat()
	one.pt:beat()
	for _ = 1, 6 do
		two.pt:beat()
		one.pt:beat()
	end
	eq(#one.players, 2, "same second: the lower id is home")
	eq(#two.players, 0, "nobody left behind")
	eq(ann.hops, 0, "Ann never moved")
	eq(ben.hops, 1, "Ben moved exactly once")
end)

test("play together: a full home is left alone; the rest stay where they are", function()
	local world = newWorld()
	local one = fakeServer(world, "one", 100, 2)
	local two = fakeServer(world, "two", 130, 2)
	table.insert(one.players, person("Ann"))
	table.insert(two.players, person("Ben"))
	table.insert(two.players, person("Cat"))
	one.pt:beat()
	two.pt:beat()
	eq(#one.players, 2, "home took the one it had room for")
	eq(#two.players, 1, "the other stays")
	one.pt:beat() -- home's note now says it is full
	eq(two.pt:beat(), "home is full", "and is not sent to a full server")
	eq(two.moved, 1, "one move only")
end)

test("play together: a player is never moved more than twice in one visit", function()
	local world = newWorld()
	local one = fakeServer(world, "one", 100)
	local two = fakeServer(world, "two", 130)
	local ann, ben = person("Ann"), person("Ben")
	ben.hops = PlayTogether.MAX_HOPS
	table.insert(one.players, ann)
	table.insert(two.players, ben)
	one.pt:beat()
	two.pt:beat()
	eq(#two.players, 1, "Ben has been moved enough: he stays")
	eq(two.moved, 0, "no teleport")
end)

test("play together: if the shared list cannot be reached, nobody is moved and nothing breaks", function()
	local world = newWorld()
	local one = fakeServer(world, "one", 100)
	local two = fakeServer(world, "two", 130)
	table.insert(one.players, person("Ann"))
	table.insert(two.players, person("Ben"))
	one.pt:beat()
	world.list.failing = true
	eq(two.pt:beat(), "unknown", "list not available")
	eq(#two.players, 1, "nobody moved")
	expect(two.pt.lastError ~= nil, "the reason is kept for the log")
	world.list.failing = false
	eq(two.pt:beat(), "moving", "works again when the list is back")
	eq(#one.players, 2, "together")
end)

test("play together: a refused teleport is tried twice, then the player is told and left in peace", function()
	local world = newWorld()
	local one = fakeServer(world, "one", 100)
	local two = fakeServer(world, "two", 130)
	local ben = person("Ben")
	table.insert(one.players, person("Ann"))
	table.insert(two.players, ben)
	two.failTeleports = true
	one.pt:beat()
	for _ = 1, 5 do
		two.pt:beat()
	end
	eq(#two.players, 1, "still here")
	eq(two.pt.failures[ben], PlayTogether.MAX_FAILURES, "tried twice")
	expect(table.find(two.notes, "Ben:GatherFailed") ~= nil, "Ben was told")
	-- a failure reported later by Roblox (after the call returned) counts the same way
	local three = fakeServer(world, "three", 160)
	local cat = person("Cat")
	table.insert(three.players, cat)
	local sentTo = nil
	three.pt.options.teleport = function(_, target)
		sentTo = target -- the call returns; the move itself fails afterwards
	end
	three.pt:beat()
	eq(sentTo, "one", "sent towards home")
	three.pt:beat()
	eq(three.pt.failures[cat], nil, "no second try while the first is under way")
	three.pt:teleportFailed(cat, "the server is full")
	eq(three.pt.failures[cat], 1, "counted")
end)

test("play together: switched off, it never reads, writes or moves", function()
	local world = newWorld()
	local server = fakeServer(world, "one", 100)
	server.pt.enabled = false
	server.pt.status = "off"
	table.insert(server.players, person("Ann"))
	eq(server.pt:beat(), "off", "off")
	eq(next(world.list.data), nil, "nothing written")
end)

local Spec = {}
function Spec.run()
	return TestKit.run("PlayTogether", cases)
end
return Spec
