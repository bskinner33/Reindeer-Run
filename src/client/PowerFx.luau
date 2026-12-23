--[[
	Reindeer Run - what the magic toys look like on a racer (client side,
	cosmetic only). The rules are the server's; this only shows them.

	For every player's character, from the attributes the server sets:
	  * Lucky Shield   a bubble round the racer while the shield is charged; it
	                   bursts when it blocks a catch, and grows back when the
	                   shield does (RRShield)
	  * Swift          a short line of sparkles at the heels, always
	  * Trail Boots    a longer blue one whenever their hands are empty
	  * Zoom, Dash     a long gold streak while the burst of speed lasts - and,
	                   on my own screen, the view widens for that moment
	(the last three are told apart by RRSpeed: how fast the rules let the racer
	run right now, compared with what they could do without that toy)

	With "Fewer effects" switched on there are no streaks and the view does not
	change; the shield bubble stays, because it is information.
]]

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local PowerFx = {}

local SHIELD_COLOR = Color3.fromRGB(130, 205, 255)
local SHIELD_SIZE = 8.4
local STYLES = {
	boost = { color = Color3.fromRGB(255, 214, 90), life = 0.6, width = 2.4 },
	trail = { color = Color3.fromRGB(120, 190, 255), life = 0.38, width = 1.5 },
	swift = { color = Color3.fromRGB(255, 244, 200), life = 0.24, width = 1.0 },
}

local views = {} -- [Player] = view
PowerFx.views = views
PowerFx.shieldBreaks = 0 -- how many bubbles have burst on this screen (read by the automated tests)
PowerFx.dashes = 0 -- how many of my own dashes this device has carried out

local config = nil
local baseFov = nil
local fovNow = 0

local function parsePairs(value)
	local out = {}
	for name, number in string.gmatch(value or "", "(%a+):([%d%.]+)") do
		out[name] = tonumber(number)
	end
	return out
end

local function drop(view)
	for _, item in ipairs({ view.bubble, view.trail, view.a0, view.a1 }) do
		if item then
			item:Destroy()
		end
	end
end

local function viewFor(player)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local view = views[player]
	if view and (view.root ~= root or not root or not root.Parent) then
		drop(view)
		views[player] = nil
		view = nil
	end
	if not root then
		return nil
	end
	if not view then
		local bubble = Instance.new("Part")
		bubble.Name = "ReindeerRunShield"
		bubble.Shape = Enum.PartType.Ball
		bubble.Material = Enum.Material.ForceField
		bubble.Color = SHIELD_COLOR
		bubble.Size = Vector3.new(SHIELD_SIZE, SHIELD_SIZE, SHIELD_SIZE)
		bubble.Transparency = 1
		bubble.Anchored = true
		bubble.CanCollide = false
		bubble.CanQuery = false
		bubble.CanTouch = false
		bubble.CastShadow = false
		bubble.Parent = workspace
		local a0 = Instance.new("Attachment")
		a0.Name = "ReindeerRunHeelLow"
		a0.Position = Vector3.new(0, -2.7, 0.3)
		a0.Parent = root
		local a1 = Instance.new("Attachment")
		a1.Name = "ReindeerRunHeelHigh"
		a1.Position = Vector3.new(0, -1.1, 0.3)
		a1.Parent = root
		local trail = Instance.new("Trail")
		trail.Name = "ReindeerRunSpeedTrail"
		trail.Attachment0 = a0
		trail.Attachment1 = a1
		trail.FaceCamera = true
		trail.LightEmission = 0.9
		trail.LightInfluence = 0
		trail.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.15), NumberSequenceKeypoint.new(1, 1) })
		trail.WidthScale = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 0.2) })
		trail.Enabled = false
		trail.Parent = root
		view = { root = root, bubble = bubble, trail = trail, a0 = a0, a1 = a1, shield = 0, style = "", shown = false }
		views[player] = view
	end
	return view
end

-- The bubble bursts: it swells and fades, with a ring of sparkles.
local function burst(view)
	PowerFx.shieldBreaks = PowerFx.shieldBreaks + 1
	local bubble = view.bubble
	local pop = bubble:Clone()
	pop.Name = "ReindeerRunShieldPop"
	pop.Transparency = 0.1
	pop.Parent = workspace
	local sparkle = Instance.new("ParticleEmitter")
	sparkle.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	sparkle.Rate = 0
	sparkle.Lifetime = NumberRange.new(0.5, 0.9)
	sparkle.Speed = NumberRange.new(14, 24)
	sparkle.SpreadAngle = Vector2.new(180, 180)
	sparkle.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.2), NumberSequenceKeypoint.new(1, 0) })
	sparkle.Color = ColorSequence.new(SHIELD_COLOR, Color3.new(1, 1, 1))
	sparkle.LightEmission = 1
	sparkle.Parent = pop
	sparkle:Emit(36)
	local grow = SHIELD_SIZE * 1.7
	TweenService:Create(pop, TweenInfo.new(0.4, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = Vector3.new(grow, grow, grow), Transparency = 1 }):Play()
	task.delay(1.2, function()
		pop:Destroy()
	end)
end

local dashUntil = 0 -- my own Dash: until when (this device's clock)

function PowerFx.start(gameConfig)
	config = gameConfig
	-- My own Dash. For a third of a second the server lets the character go much
	-- faster, but a Roblox character takes longer than that to get up to a new
	-- speed by itself: measured on a real client, the dash was nearly over before
	-- it showed. So for as long as the server says the dash lasts, this device
	-- moves its own character at the speed the server has set - no faster, and
	-- forwards if the player is standing still. (The server judges the result
	-- with its movement checks, like any other step.)
	local remotes = game:GetService("ReplicatedStorage"):WaitForChild("ReindeerRunRemotes")
	remotes:WaitForChild("Notify").OnClientEvent:Connect(function(kind, data)
		if kind == "PowerUsed" and type(data) == "table" and data.power == "Dash" then
			dashUntil = os.clock() + math.clamp(tonumber(data.seconds) or 0, 0, 1)
			PowerFx.dashes = PowerFx.dashes + 1
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		if views[player] then
			drop(views[player])
			views[player] = nil
		end
	end)
end

-- Ten times a second: what should be showing on each racer?
function PowerFx.refresh(calm)
	if not config then
		return
	end
	for _, player in ipairs(Players:GetPlayers()) do
		local view = viewFor(player)
		if view then
			local racing = player:GetAttribute("RRRacing") == true
			local shield = racing and (player:GetAttribute("RRShield") or 0) or 0
			if shield < view.shield and racing and player:GetAttribute("RRCarry") == "Carrying" then
				burst(view) -- it has just blocked a catch
			end
			view.shield = shield
			-- (a shield needs a magic spark to work: no spark, no bubble)
			local charged = shield > 0 and (player:GetAttribute("RRSparks") or 0) > 0
			view.shown = charged
			view.bubble.Transparency = charged and (player:GetAttribute("RRCarry") == "Carrying" and 0.2 or 0.55) or 1

			local owned = parsePairs(player:GetAttribute("RRPowers"))
			local carrying = player:GetAttribute("RRCarry") == "Carrying"
			local speed = player:GetAttribute("RRSpeed") or 0
			local swift = owned.Swift and config.POWERS.Swift.levels[math.min(owned.Swift, #config.POWERS.Swift.levels)].speed or 0
			local boots = owned.Trail and config.POWERS.Trail.levels[math.min(owned.Trail, #config.POWERS.Trail.levels)].speed or 0
			local usual = carrying and (config.BASE_SPEED + swift) or (math.max(config.BASE_SPEED + swift, config.TRAVEL_SPEED) + boots)
			local style = ""
			if racing and not calm then
				if speed > usual * 1.12 then
					style = "boost"
				elseif not carrying and boots > 0 then
					style = "trail"
				elseif swift > 0 then
					style = "swift"
				end
			end
			if style ~= view.style then
				view.style = style
				local look = STYLES[style]
				view.trail.Enabled = look ~= nil
				if look then
					view.trail.Color = ColorSequence.new(look.color)
					view.trail.Lifetime = look.life
					view.a1.Position = Vector3.new(0, -2.7 + look.width, 0.3)
				end
			end
			if player:GetAttribute("RRFx") ~= style then
				player:SetAttribute("RRFx", style) -- (on this device only: read by the automated tests)
			end
			if player:GetAttribute("RRBubble") ~= charged then
				player:SetAttribute("RRBubble", charged)
			end
		end
	end
end

-- Every frame: the bubbles follow their racers, and my own view widens during a burst of speed.
function PowerFx.step(dt, camera, calm)
	for _, view in pairs(views) do
		if view.shown and view.root.Parent then
			view.bubble.CFrame = CFrame.new(view.root.Position)
		end
	end
	local mine = views[Players.LocalPlayer]
	if os.clock() < dashUntil then
		local character = Players.LocalPlayer.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if humanoid and root and humanoid.Health > 0 and humanoid.WalkSpeed > 0 then
			local dir = humanoid.MoveDirection
			if dir.Magnitude < 0.1 then
				local look = root.CFrame.LookVector
				dir = Vector3.new(look.X, 0, look.Z)
			end
			if dir.Magnitude > 0.1 then
				dir = dir.Unit
				local velocity = root.AssemblyLinearVelocity
				local speed = humanoid.WalkSpeed
				if velocity.X * dir.X + velocity.Z * dir.Z < speed then
					root.AssemblyLinearVelocity = Vector3.new(dir.X * speed, velocity.Y, dir.Z * speed)
				end
			end
		end
	end
	if camera then
		baseFov = baseFov or camera.FieldOfView
		local want = (mine and mine.style == "boost" and not calm) and 9 or 0
		if math.abs(want - fovNow) > 0.05 then
			fovNow = fovNow + (want - fovNow) * math.min(1, dt * 8)
			camera.FieldOfView = baseFov + fovNow
		elseif fovNow ~= want then
			fovNow = want
			camera.FieldOfView = baseFov + fovNow
		end
	end
end

return PowerFx
