--[[
	Reindeer Run - loading screen.

	Runs first on a player's device (ReplicatedFirst) and covers the screen
	with the game's name until the world and the game's own screen are ready.
	Purely cosmetic: it listens to nothing and sends nothing.
]]

local Players = game:GetService("Players")
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local NIGHT = Color3.fromRGB(18, 32, 56)
local GOLD = Color3.fromRGB(255, 210, 80)
local RED = Color3.fromRGB(224, 60, 70)
local SNOW = Color3.fromRGB(245, 248, 255)

local gui = Instance.new("ScreenGui")
gui.Name = "ReindeerRunLoading"
gui.IgnoreGuiInset = true
gui.ResetOnSpawn = false
gui.DisplayOrder = 100

local back = Instance.new("Frame")
back.Name = "Back"
back.BackgroundColor3 = NIGHT
back.BorderSizePixel = 0
back.Size = UDim2.fromScale(1, 1)
back.Parent = gui

local title = Instance.new("TextLabel")
title.Name = "Title"
title.BackgroundTransparency = 1
title.AnchorPoint = Vector2.new(0.5, 0.5)
title.Position = UDim2.fromScale(0.5, 0.42)
title.Size = UDim2.fromScale(0.86, 0.22)
title.Font = Enum.Font.FredokaOne
title.Text = "REINDEER RUN"
title.TextScaled = true
title.TextColor3 = GOLD
title.TextStrokeColor3 = RED
title.TextStrokeTransparency = 0
title.Parent = back
local limit = Instance.new("UITextSizeConstraint")
limit.MaxTextSize = 96
limit.Parent = title

local sub = Instance.new("TextLabel")
sub.Name = "Sub"
sub.BackgroundTransparency = 1
sub.AnchorPoint = Vector2.new(0.5, 0.5)
sub.Position = UDim2.fromScale(0.5, 0.62)
sub.Size = UDim2.fromScale(0.86, 0.08)
sub.Font = Enum.Font.GothamBold
sub.Text = "Waking up the North Pole"
sub.TextScaled = true
sub.TextColor3 = SNOW
sub.Parent = back
local subLimit = Instance.new("UITextSizeConstraint")
subLimit.MaxTextSize = 28
subLimit.MinTextSize = 12
subLimit.Parent = sub

gui.Parent = playerGui
pcall(function()
	ReplicatedFirst:RemoveDefaultLoadingScreen()
end)

local shownAt = os.clock()
local alive = true
task.spawn(function()
	local dots = 0
	while alive do
		dots = dots % 3 + 1
		sub.Text = "Waking up the North Pole" .. string.rep(".", dots)
		task.wait(0.4)
	end
end)

if not game:IsLoaded() then
	game.Loaded:Wait()
end
-- until the game's own screen says it is ready (but never for ever)
local deadline = os.clock() + 20
while os.clock() < deadline do
	local hud = playerGui:FindFirstChild("ReindeerRunHud")
	if hud and hud:GetAttribute("Ready") == true then
		break
	end
	task.wait(0.2)
end
-- long enough to read, never a flash
local remaining = 1.2 - (os.clock() - shownAt)
if remaining > 0 then
	task.wait(remaining)
end
alive = false
local info = TweenInfo.new(0.5)
TweenService:Create(back, info, { BackgroundTransparency = 1 }):Play()
TweenService:Create(title, info, { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
TweenService:Create(sub, info, { TextTransparency = 1 }):Play()
task.wait(0.55)
gui:Destroy()
