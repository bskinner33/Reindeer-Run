--[[
	Reindeer Run - tests for saving the Toy Book and lifetime numbers.

	These run against a FAKE data store that can be made slow or made to fail,
	so every awkward moment can be staged exactly: a save that fails, two saves
	at once, a player who leaves before their data has loaded, the server
	closing. They prove the logic in PlayerData. They do NOT prove that Roblox's
	real data store behaves the same way: that needs the published private
	experience (see TESTING.md), which is why saving is off by default.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage:WaitForChild("ReindeerRun"):WaitForChild("Config"))
local PlayerData = require(script.Parent.Parent:WaitForChild("PlayerData"))
local Achievements = require(script.Parent.Parent:WaitForChild("Achievements"))
local TestKit = require(script.Parent:WaitForChild("TestKit"))

local expect, eq = TestKit.expect, TestKit.eq

local function fakeStore(initial)
	local store = { data = initial or {}, gets = 0, updates = 0, failGets = 0, failUpdates = 0, hold = false, waiting = {} }
	local function maybeHold()
		if store.hold then
			table.insert(store.waiting, coroutine.running())
			coroutine.yield()
		end
	end
	function store:GetAsync(key)
		self.gets = self.gets + 1
		maybeHold()
		if self.failGets > 0 then
			self.failGets = self.failGets - 1
			error("fake data store: read failed")
		end
		return TestKit.deepCopy(self.data[key])
	end
	function store:UpdateAsync(key, transform)
		self.updates = self.updates + 1
		maybeHold()
		if self.failUpdates > 0 then
			self.failUpdates = self.failUpdates - 1
			error("fake data store: write failed")
		end
		local value = transform(TestKit.deepCopy(self.data[key]))
		if value ~= nil then -- like Roblox: returning nothing cancels the write
			self.data[key] = value
			self.written = (self.written or 0) + 1
		end
	end
	-- let every held call carry on (calls that start afterwards are held again)
	function store:letGo()
		local threads = self.waiting
		self.waiting = {}
		for _, thread in ipairs(threads) do
			task.spawn(thread)
		end
	end
	return store
end

local function fakePlayer(userId, name)
	local player = { UserId = userId, Name = name or ("Tester" .. userId), Parent = true, attrs = {} }
	function player:SetAttribute(key, value)
		self.attrs[key] = value
	end
	return player
end

-- A PlayerData wired to a fake store, a fake clock and a silent warning list.
local function setup(initial, tweak)
	local config = TestKit.deepCopy(Config)
	config.SAVE_RETRIES = 3
	config.SAVE_RETRY_SECONDS = 2
	local env = { store = fakeStore(initial), time = 0, waits = {}, warnings = {}, parkWaits = false, sleepers = {} }
	if tweak then
		tweak(config, env) -- may also set env.schema and env.migrations
	end
	function env.wakeSleepers()
		local threads = env.sleepers
		env.sleepers = {}
		for _, thread in ipairs(threads) do
			task.spawn(thread)
		end
	end
	env.data = PlayerData.new(config, {
		store = env.store,
		schema = env.schema,
		migrations = env.migrations,
		-- pauses take no real time: the fake clock simply jumps forward
		wait = function(seconds)
			table.insert(env.waits, seconds)
			env.time = env.time + seconds
			if env.parkWaits then
				table.insert(env.sleepers, coroutine.running())
				coroutine.yield()
			end
		end,
		clock = function()
			return env.time
		end,
		warn = function(message)
			table.insert(env.warnings, message)
		end,
	})
	return env
end

local cases = {}
local function case(name, fn)
	table.insert(cases, { name, fn })
end

case("saving: switched off by default, and numbers still work for the visit", function()
	eq(Config.SAVE_LIFETIME_STATS, false, "Config.SAVE_LIFETIME_STATS default")
	local data = PlayerData.new(Config, { placeId = 12345 })
	eq(data:isSaving(), false, "saving with the default config, even in a published place")
	local player = fakePlayer(7)
	data:start(player)
	data:apply(player, "Wins", 1)
	data:apply(player, "Toy:Train", 2)
	eq(player.attrs.RRLife_Wins, 1, "wins shown on screen")
	eq(player.attrs.RRLife_Toy_Train, 2, "toy count shown on screen")
	eq(data:save(player), false, "nothing is written")
	eq(data:release(player), true, "leaving is clean")
	eq(data:shutdown(1), true, "closing is clean")
end)

case("saving: never on in an unpublished place, even when switched on", function()
	local config = TestKit.deepCopy(Config)
	config.SAVE_LIFETIME_STATS = true
	local data = PlayerData.new(config, { placeId = 0 })
	eq(data:isSaving(), false, "saving in a local file")
end)

case("load: stored numbers plus this visit's are shown; junk in the store is ignored", function()
	local env = setup({ u7 = { Wins = 2, BestTime = 300, Broken = "text", Negative = -4, ["Toy:Star"] = 1 } })
	local player = fakePlayer(7)
	env.data:start(player)
	eq(player.attrs.RRLife_Wins, 2, "stored wins")
	eq(player.attrs.RRLife_Toy_Star, 1, "stored toy")
	eq(player.attrs.RRLife_Broken, nil, "text value ignored")
	eq(player.attrs.RRLife_Negative, nil, "negative value ignored")
	env.data:apply(player, "Wins", 1)
	env.data:apply(player, "BestTime", 250, "min")
	env.data:apply(player, "BestTime", 280, "min")
	eq(player.attrs.RRLife_Wins, 3, "wins after one more")
	eq(player.attrs.RRLife_BestTime, 250, "best time keeps the smallest")
	env.data:apply(player, "Wins", 0 / 0)
	env.data:apply(player, "Wins", -5)
	eq(env.data:get(player, "Wins"), 3, "nonsense amounts are ignored")
end)

case("save: adds to whatever the store holds now, so another server's save is not overwritten", function()
	local env = setup({ u7 = { Wins = 2, BestTime = 300 } })
	local player = fakePlayer(7)
	env.data:start(player)
	env.data:apply(player, "Wins", 1)
	env.data:apply(player, "BestTime", 320, "min")
	env.store.data.u7.Wins = 5 -- written by another server since we loaded
	env.store.data.u7.BestTime = 200
	eq(env.data:save(player), true, "save")
	eq(env.store.data.u7.Wins, 6, "wins merged")
	eq(env.store.data.u7.BestTime, 200, "the better time is kept")
	eq(env.data:save(player), false, "second save has nothing to do")
	eq(env.store.updates, 1, "writes")
end)

case("save failure: nothing is lost and nothing is counted twice", function()
	local env = setup({ u7 = { Wins = 1 } })
	local player = fakePlayer(7)
	env.data:start(player)
	env.data:apply(player, "Wins", 1)
	env.store.failUpdates = 1
	eq(env.data:save(player), false, "the failed save reports failure")
	eq(env.store.data.u7.Wins, 1, "store unchanged by the failed write")
	eq(env.data:get(player, "Wins"), 2, "the player still sees their win")
	eq(#env.warnings, 1, "one warning")
	env.data:apply(player, "Wins", 1)
	eq(env.data:save(player), true, "the next save works")
	eq(env.store.data.u7.Wins, 3, "both wins written exactly once")
	eq(env.data:get(player, "Wins"), 3, "screen agrees")
end)

case("overlapping saves: only one write runs per player; later earnings go in the next write", function()
	local env = setup({ u7 = { Wins = 1 } })
	local player = fakePlayer(7)
	env.data:start(player)
	env.data:apply(player, "Wins", 1)
	env.store.hold = true
	local first = nil
	task.spawn(function()
		first = env.data:save(player)
	end)
	eq(env.store.updates, 1, "first write started")
	env.data:apply(player, "Wins", 1) -- earned while the write is running
	local second, why = env.data:save(player)
	eq(second, false, "second save while one is running")
	eq(why, "busy", "reason")
	env.data:saveAll()
	eq(env.store.updates, 1, "no second write was started")
	env.store.hold = false
	env.store:letGo()
	eq(first, true, "first write finished")
	eq(env.store.data.u7.Wins, 2, "first write stored the first win only")
	eq(env.data:save(player), true, "third save")
	eq(env.store.data.u7.Wins, 3, "the win earned meanwhile is stored once")
	eq(env.data:get(player, "Wins"), 3, "screen agrees")
end)

case("leaving while a save is running: the last save waits its turn and nothing is lost", function()
	local env = setup({ u7 = { Wins = 1 } })
	local player = fakePlayer(7)
	env.data:start(player)
	env.data:apply(player, "Wins", 1)
	env.store.hold = true
	task.spawn(function()
		env.data:save(player)
	end)
	env.data:apply(player, "Wins", 1)
	local released = nil
	task.spawn(function()
		released = env.data:release(player)
	end)
	eq(released, nil, "leaving waits for the running write")
	eq(env.store.updates, 1, "still only one write")
	env.store:letGo() -- the running write finishes; the last save starts (and is held)
	eq(env.store.updates, 2, "the last save started")
	env.store:letGo()
	eq(released, true, "leaving finished")
	eq(env.store.data.u7.Wins, 3, "everything stored exactly once")
	eq(env.data:pending(), 0, "nothing left running")
end)

case("leaving before the data has loaded: this visit's numbers are still saved on top of the old ones", function()
	local env = setup({ u7 = { Wins = 4, ["Toy:Train"] = 2 } })
	local player = fakePlayer(7)
	env.store.hold = true
	env.data:start(player) -- the read is now stuck
	eq(player.attrs.RRLife_Wins, nil, "nothing loaded yet")
	env.data:apply(player, "Wins", 1)
	eq(player.attrs.RRLife_Wins, 1, "this visit's win shows straight away")
	local released = nil
	task.spawn(function()
		released = env.data:release(player)
	end)
	player.Parent = nil
	player.attrs = {}
	env.store.hold = false
	env.store:letGo() -- both the stuck read and the last save carry on
	eq(released, true, "leaving finished")
	eq(env.store.data.u7.Wins, 5, "old wins kept and the new one added")
	eq(env.store.data.u7["Toy:Train"], 2, "old toys untouched")
	eq(next(player.attrs), nil, "the late answer does not touch a player who has gone")
	eq(env.data:get(player, "Wins"), nil, "no record is left behind")
end)

case("load failure: retried, then the visit carries on and saving still cannot wipe old data", function()
	local env = setup({ u7 = { Wins = 4 } })
	local player = fakePlayer(7)
	env.store.failGets = 99
	env.data:start(player)
	eq(env.store.gets, 3, "three tries")
	eq(#env.waits, 2, "waited between tries")
	eq(#env.warnings, 1, "one warning")
	env.data:apply(player, "Wins", 1)
	eq(player.attrs.RRLife_Wins, 1, "only this visit can be shown")
	eq(env.data:release(player), true, "save on leaving")
	eq(env.store.data.u7.Wins, 5, "the old wins were added to, not replaced")

	local second = setup({ u8 = { Wins = 2 } })
	local other = fakePlayer(8)
	second.store.failGets = 1
	second.data:start(other)
	eq(other.attrs.RRLife_Wins, 2, "a read that works on the second try loads normally")
	eq(#second.warnings, 0, "no warning when a retry works")
end)

case("last save: retried when the store fails, with a pause between tries", function()
	local env = setup({})
	local player = fakePlayer(7)
	env.data:start(player)
	env.data:apply(player, "PresentsOpened", 3)
	env.store.failUpdates = 2
	eq(env.data:release(player), true, "stored on the third try")
	eq(env.store.updates, 3, "tries")
	eq(env.store.data.u7.PresentsOpened, 3, "stored exactly once")
	eq(env.waits[1], 2, "first pause")
	eq(env.waits[2], 4, "second pause is longer")
end)

case("last save: gives up after the retries without an error", function()
	local env = setup({ u7 = { Wins = 1 } })
	local player = fakePlayer(7)
	env.data:start(player)
	env.data:apply(player, "Wins", 1)
	env.store.failUpdates = 99
	eq(env.data:release(player), false, "reports that it was not saved")
	eq(env.store.updates, 3, "tries")
	eq(env.store.data.u7.Wins, 1, "old data untouched")
	expect(#env.warnings >= 2, "the failure is logged")
	eq(env.data:pending(), 0, "nothing left running")
end)

case("rejoining while the earlier visit is still saving: the new visit reads the finished save", function()
	local env = setup({ u7 = { Wins = 1 } })
	local first = fakePlayer(7)
	env.data:start(first)
	env.data:apply(first, "Wins", 2)
	env.store.hold = true
	task.spawn(function()
		env.data:release(first)
	end)
	local again = fakePlayer(7) -- same account, new visit
	env.data:start(again)
	eq(env.store.gets, 1, "the new visit has not read yet")
	env.store.hold = false
	env.store:letGo()
	eq(env.store.data.u7.Wins, 3, "earlier visit stored")
	eq(again.attrs.RRLife_Wins, 3, "new visit shows the up-to-date number")
end)

case("server closing: every player is saved at once and closing waits for the writes", function()
	local env = setup({ u1 = { Wins = 1 } })
	local players = { fakePlayer(1), fakePlayer(2), fakePlayer(3) }
	for i, player in ipairs(players) do
		env.data:start(player)
		env.data:apply(player, "Wins", i)
	end
	-- player 3 already left a moment ago (Roblox also removes players while closing)
	env.store.hold = true
	task.spawn(function()
		env.data:release(players[3])
	end)
	local closed = nil
	env.parkWaits = true
	task.spawn(function()
		closed = env.data:shutdown(20)
	end)
	eq(env.store.updates, 3, "all three writes are running together")
	eq(closed, nil, "closing waits")
	env.wakeSleepers()
	eq(closed, nil, "closing is still waiting while the writes run")
	env.store.hold = false
	env.store:letGo()
	env.parkWaits = false
	env.wakeSleepers()
	eq(closed, true, "closed with nothing left behind")
	eq(env.store.data.u1.Wins, 2, "player 1")
	eq(env.store.data.u2.Wins, 2, "player 2")
	eq(env.store.data.u3.Wins, 3, "player 3")
end)

case("server closing: a data store that never answers cannot hold the server open for ever", function()
	local env = setup({})
	local player = fakePlayer(1)
	env.data:start(player)
	env.data:apply(player, "Wins", 1)
	env.store.hold = true
	eq(env.data:shutdown(20), false, "reports the unfinished save")
	expect(env.time >= 20 and env.time < 21, "gave up at the limit, waited " .. env.time)
	expect(#env.warnings >= 1, "the unfinished save is logged")
end)

case("accounts without a real id (Studio test players) are never stored", function()
	local env = setup({})
	local player = fakePlayer(-1)
	env.data:start(player)
	env.data:apply(player, "Wins", 1)
	eq(player.attrs.RRLife_Wins, 1, "still shown for the visit")
	eq(env.data:save(player), false, "not saved")
	eq(env.data:release(player), true, "leaving is clean")
	eq(env.store.gets + env.store.updates, 0, "the store was never called")
end)

case("regular saves only write for players with something new", function()
	local env = setup({})
	local a, b = fakePlayer(1), fakePlayer(2)
	env.data:start(a)
	env.data:start(b)
	env.data:apply(a, "Escapes", 1)
	env.data:saveAll()
	env.data:saveAll()
	eq(env.store.updates, 1, "one write for the one player who earned something")
	eq(env.store.data.u1.Escapes, 1, "stored")
	eq(env.store.data.u2, nil, "nothing written for the other player")
end)

-- Layout versions ---------------------------------------------------------------

case("layout version: a first save is stamped; an old record is brought up to date in the same write", function()
	local env = setup({ u7 = { Wins = 2, ["Toy:Star"] = 1 } }) -- an old record: no version number
	local player = fakePlayer(7)
	env.data:start(player)
	eq(env.store.updates, 0, "reading never writes")
	eq(env.store.data.u7._v, nil, "the stored record is untouched by reading")
	eq(player.attrs.RRLife__v, nil, "the version number is not shown as a statistic")
	env.data:apply(player, "Wins", 1)
	eq(env.data:save(player), true, "saved")
	eq(env.store.updates, 1, "one write: bringing up to date and adding happen together")
	eq(env.store.data.u7._v, PlayerData.SCHEMA, "stamped with this version's layout")
	eq(env.store.data.u7.Wins, 3, "old wins kept, the new one added")
	eq(env.store.data.u7["Toy:Star"], 1, "old toys kept")
	local newcomer = fakePlayer(8)
	env.data:start(newcomer)
	env.data:apply(newcomer, "Escapes", 1)
	env.data:save(newcomer)
	eq(env.store.data.u8._v, PlayerData.SCHEMA, "a first record is stamped too")
	env.data:apply(player, "_v", 99)
	env.data:save(player)
	eq(env.store.data.u7._v, PlayerData.SCHEMA, "the game's own statistics cannot overwrite the version number")
end)

local function threeSteps(_, env)
	env.runs = { 0, 0, 0 }
	env.schema = 4
	env.migrations = {
		[1] = function(data) -- a toy was renamed
			env.runs[1] = env.runs[1] + 1
			data["Toy:Sleigh"], data["Toy:Sled"] = data["Toy:Sled"], nil
			return data
		end,
		[2] = function(data) -- best time was kept in minutes, now in seconds
			env.runs[2] = env.runs[2] + 1
			if data.BestTime then
				data.BestTime = data.BestTime * 60
			end
			return data
		end,
		-- no step from 3 to 4: nothing changed except the number
	}
end

case("layout version: several steps run in order, each exactly once per record", function()
	local env = setup({ u7 = { ["Toy:Sled"] = 3, BestTime = 5, Wins = 1 }, u8 = { _v = 2, BestTime = 4, ["Toy:Sled"] = 9 } }, threeSteps)
	local old, newer = fakePlayer(7), fakePlayer(8)
	env.data:start(old)
	env.data:start(newer)
	eq(old.attrs.RRLife_Toy_Sleigh, 3, "shown under the new name before anything is saved")
	eq(old.attrs.RRLife_BestTime, 300, "shown in the new unit before anything is saved")
	eq(newer.attrs.RRLife_BestTime, 240, "a record at layout 2 skips the first step and takes the second")
	eq(newer.attrs.RRLife_Toy_Sled, 9, "the first step was not applied to a record that is past it")
	eq(env.store.updates, 0, "still nothing written")
	env.data:apply(old, "BestTime", 280, "min")
	env.data:apply(old, "Toy:Sleigh", 1)
	eq(env.data:save(old), true, "saved")
	local stored = env.store.data.u7
	eq(stored._v, 4, "stamped with the newest layout")
	eq(stored["Toy:Sled"], nil, "old name gone")
	eq(stored["Toy:Sleigh"], 4, "old count carried over and this visit's toy added")
	eq(stored.BestTime, 280, "this visit's better time compared in the new unit")
	eq(stored.Wins, 1, "untouched numbers kept")
	env.data:apply(old, "Wins", 1)
	env.data:save(old)
	eq(env.store.data.u7.BestTime, 280, "a second save does not convert again")
	eq(env.store.data.u7["Toy:Sleigh"], 4, "a second save does not rename again")
	eq(env.store.data.u7.Wins, 2, "and still adds")
end)

case("layout version: a record saved by a NEWER version is shown but never written", function()
	local future = { _v = 9, Wins = 5, Shape = { later = true } }
	local env = setup({ u7 = TestKit.deepCopy(future) })
	local player = fakePlayer(7)
	env.data:start(player)
	eq(player.attrs.RRLife_Wins, 5, "numbers this version understands are shown")
	eq(#env.warnings, 1, "one warning in the server log")
	env.data:apply(player, "Wins", 1)
	eq(player.attrs.RRLife_Wins, 6, "this visit still counts on screen")
	eq(env.data:save(player), false, "no save")
	env.data:saveAll()
	eq(env.data:release(player), true, "leaving is clean")
	eq(env.data:shutdown(1), true, "closing is clean")
	eq(env.store.updates, 0, "the store was never asked to write")
	eq(env.store.data.u7._v, 9, "newer record untouched")
	eq(env.store.data.u7.Wins, 5, "newer numbers untouched")
	eq(env.store.data.u7.Shape.later, true, "newer contents untouched")
end)

case("layout version: a newer record found only when writing (the load had failed) is left alone", function()
	local env = setup({ u7 = { _v = 9, Wins = 5 } })
	env.store.failGets = 3 -- every try to load fails, so the game does not know the record is newer
	local player = fakePlayer(7)
	env.data:start(player)
	env.data:apply(player, "Wins", 1)
	eq(env.data:save(player), false, "the write is refused")
	eq(env.store.updates, 1, "it was tried once")
	eq(env.store.written or 0, 0, "and cancelled inside the store")
	eq(env.store.data.u7.Wins, 5, "newer numbers untouched")
	eq(player.attrs.RRLife_Wins, 1, "this visit's number stays on screen")
	env.data:apply(player, "Wins", 1)
	eq(env.data:save(player), false, "not tried again")
	eq(env.data:release(player), true, "leaving is clean, without retries")
	eq(env.store.updates, 1, "the store was asked only that once")
	eq(#env.waits, 2, "the only pauses were between the tries to load")
end)

case("layout version: a step that breaks writes nothing at all", function()
	local env = setup({ u7 = { Wins = 5 } }, function(_, e)
		e.schema = 2
		e.migrations = {
			[1] = function()
				error("broken step")
			end,
		}
	end)
	local player = fakePlayer(7)
	env.data:start(player)
	eq(player.attrs.RRLife_Wins, 5, "the old numbers are still shown")
	env.data:apply(player, "Wins", 1)
	eq(env.data:save(player), false, "no save")
	eq(env.data:release(player), true, "leaving is clean")
	eq(env.store.updates, 0, "nothing was written")
	eq(env.store.data.u7.Wins, 5, "stored record exactly as it was")
	eq(env.store.data.u7._v, nil, "and not stamped")
end)

-- Trophies -----------------------------------------------------------------------

case("trophies: 1 once earned, whatever any other server writes", function()
	local env = setup({ u7 = { ["Ach:FirstWin"] = 1 } })
	local player = fakePlayer(7)
	env.data:start(player)
	env.data:apply(player, "Ach:FirstWin", 1, "max")
	env.data:apply(player, "Ach:FirstWin", 1, "max")
	env.data:apply(player, "Ach:Gold", 1, "max")
	eq(player.attrs.RRLife_Ach_FirstWin, 1, "shown once")
	env.data:save(player)
	eq(env.store.data.u7["Ach:FirstWin"], 1, "still 1 in the store")
	eq(env.store.data.u7["Ach:Gold"], 1, "new trophy stored")
end)

case("trophies: earned from the server's own counts, each one once", function()
	local env = setup()
	local player = fakePlayer(7)
	env.data:start(player)
	local function get(key)
		return env.data:get(player, key)
	end
	local function award()
		local keys = {}
		for _, trophy in ipairs(Achievements.newlyEarned(Config, get)) do
			env.data:apply(player, "Ach:" .. trophy.key, 1, "max")
			table.insert(keys, trophy.key)
		end
		table.sort(keys)
		return table.concat(keys, " ")
	end
	eq(award(), "", "a new player has no trophies")
	env.data:apply(player, "PresentsOpened", 1)
	env.data:apply(player, "Toy:" .. Config.TOYS[1].key, 1)
	eq(award(), "FirstPresent", "first present")
	eq(award(), "", "not awarded a second time")
	env.data:apply(player, "Toy:" .. Config.TOYS[1].key, 20)
	eq(Achievements.value(Config, get, "ToysFound"), 1, "the same toy twenty times is still one toy found")
	for i = 2, 10 do
		env.data:apply(player, "Toy:" .. Config.TOYS[i].key, 1)
	end
	eq(award(), "Toys10", "ten different toys")
	for _, toy in ipairs(Config.TOYS) do
		env.data:apply(player, "Toy:" .. toy.key, 1)
	end
	eq(award(), "AllToys Mythic", "every toy, which includes a Mythic one")
	env.data:apply(player, "Wins", 10)
	env.data:apply(player, "Finishes", 1)
	eq(award(), "AllSeven FirstWin Wins10", "wins")
end)

case("trophies: every one is reachable, named once, and gives nothing", function()
	local counted = { PresentsOpened = true, GoldOpened = true, Escapes = true, Finishes = true, CleanFinishes = true, RacesPlayed = true, Wins = true, ToysFound = true, MythicsFound = true, AllToys = true }
	local allowed = { key = true, icon = true, name = true, text = true, stat = true, at = true }
	local seen = {}
	expect(#Config.TROPHIES >= 8, "a list of trophies")
	for _, trophy in ipairs(Config.TROPHIES) do
		expect(not seen[trophy.key], "trophy key used twice: " .. trophy.key)
		seen[trophy.key] = true
		expect(counted[trophy.stat], trophy.key .. " looks at a number the server does not count: " .. tostring(trophy.stat))
		expect(type(trophy.at) == "number" and trophy.at >= 1, trophy.key .. " needs a target")
		expect(#trophy.name <= 16 and #trophy.text <= 30, trophy.key .. " has text too long for its place in the Toy Book")
		for field in pairs(trophy) do
			expect(allowed[field], trophy.key .. " has a field that is not a picture, a name or a target: " .. tostring(field))
		end
	end
end)

local PlayerDataSpec = {}

function PlayerDataSpec.run(only)
	return TestKit.run("PlayerData", cases, only)
end

return PlayerDataSpec
