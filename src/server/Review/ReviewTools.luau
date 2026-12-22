--[[
	Reindeer Run - the owner's review tools (STUDIO ONLY).

	A way to look at every territory and try every magic toy without playing a
	whole race: jump to any reindeer's level, be handed every power at full
	strength, and refill magic and hearts.

	These tools are not part of the game:
	  * this module and the panel that uses it live in folders named "Review",
	    which the file for playing and publishing leaves out altogether
	    (tools/build_place.py; `python tools/build_place.py --review` builds the
	    separate file build/ReindeerRun-review.rbxlx that has them);
	  * the build of the play/publish file stops if their name appears in it, and
	    the `release` test checks the same in the finished file;
	  * even where the module exists it starts only inside Roblox Studio and
	    only in a local file that has never been published (ReviewTools.allowed).

	What a device may ask for here is one word and one small number, checked
	below. A race against these tools is not a fair race, and is not meant to be.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ReviewTools = {}

ReviewTools.REMOTE_NAME = "ReindeerRunReview"

-- The pure decision, so that it can be tested with made-up answers.
-- `testArgs` is what the automated-test tool passed, or nil for a session a person started.
function ReviewTools.allowed(isStudio, placeId, testArgs)
	if isStudio ~= true then
		return false, "not running in Studio"
	end
	if placeId ~= 0 then
		return false, "published place"
	end
	if testArgs ~= nil and testArgs.review ~= true then
		return false, "an automated test that did not ask for them"
	end
	return true, nil
end

--[[
	context = {
		core, layout, config   the rule engine, the world's plan, the settings
		sessions               [Player] = { id = ... }
		actions                the server script's own actions (ready)
		applyEvents            carries out what the rule engine decided
		now                    the rules' clock
	}
]]
function ReviewTools.start(context)
	local core, layout, config = context.core, context.layout, context.config
	local remote = Instance.new("RemoteEvent")
	remote.Name = ReviewTools.REMOTE_NAME
	remote.Parent = ReplicatedStorage

	local function say(player, text)
		remote:FireClient(player, "Say", text)
	end

	local function racer(player)
		local session = context.sessions[player]
		local p = session and core.players[session.id]
		if not p then
			return nil
		end
		if core.phase ~= "Racing" or not p.racing then
			-- the tools work in a race: start one, as the READY TO RACE button would
			context.actions.ready(player)
			say(player, "Starting a race for you. Press the button again when it has begun.")
			return nil
		end
		if (p.timeoutUntil or 0) > 0 then
			say(player, "You are sitting out a time-out. Try again in a few seconds.")
			return nil
		end
		return p
	end

	local commands = {}

	-- To the way in of a reindeer's territory, at that level.
	function commands.Level(player, number)
		if type(number) ~= "number" or number ~= number or number % 1 ~= 0 or number < 1 or number > #config.LEVELS then
			return
		end
		local p = racer(player)
		if not p then
			return
		end
		if p.gift then
			core:_releaseGift(p)
		end
		p.level = number
		p.completed = number - 1
		local region = layout.regions[number]
		core:_teleport(p, region.camp(p.slot), context.now(), region.toWorld(0, 0, -30))
		context.applyEvents()
		say(player, string.format("Level %d: %s. Walk in over the green line.", number, config.LEVELS[number].name))
	end

	-- Every power at full strength.
	function commands.Toys(player)
		local p = racer(player)
		if not p then
			return
		end
		for _, name in ipairs(config.POWER_ORDER) do
			local power = config.POWERS[name]
			if power and name ~= "Heart" then
				p.powers[name] = #power.levels
			end
		end
		core:_applyStats(p)
		p.shield = core:_shieldMax(p)
		p.sparks = core:sparkMax(p)
		p.cooldowns = {}
		say(player, "Every magic toy power is yours, at full strength.")
	end

	-- Magic sparks, rests, the shield and hearts as at the start.
	function commands.Refill(player)
		local p = racer(player)
		if not p then
			return
		end
		p.cooldowns = {}
		p.sparks = core:sparkMax(p)
		p.shield = core:_shieldMax(p)
		p.lives = config.LIVES
		say(player, "Magic and hearts refilled.")
	end

	local lastAt = {}
	remote.OnServerEvent:Connect(function(player, word, number)
		if type(word) ~= "string" or #word > 12 then
			return
		end
		local command = commands[word]
		if not command then
			return
		end
		local t = os.clock()
		if lastAt[player] and t - lastAt[player] < 0.3 then
			return
		end
		lastAt[player] = t
		command(player, number)
	end)
	game:GetService("Players").PlayerRemoving:Connect(function(player)
		lastAt[player] = nil
	end)

	print("[ReindeerRun] REVIEW TOOLS are on (Studio only, this file only): jump to any level, every magic toy, refills. They are not in the file for playing and publishing.")
	return remote
end

return ReviewTools
