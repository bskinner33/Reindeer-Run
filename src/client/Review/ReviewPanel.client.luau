--[[
	Reindeer Run - the owner's review panel (STUDIO ONLY).

	A small panel at the left of the screen with a button for each reindeer's
	level, one for every magic toy, and one to refill magic and hearts. It
	shows only when the server has switched the review tools on
	(src/server/Review/ReviewTools.luau: inside Studio, in a local file that was
	never published). The file for playing and publishing does not contain this
	script at all. F2 folds the panel away.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local remote = ReplicatedStorage:WaitForChild("ReindeerRunReview", 20)
if not remote then
	return -- the tools are off in this session
end

local shared = ReplicatedStorage:WaitForChild("ReindeerRun")
local Config = require(shared:WaitForChild("Config"))
local player = Players.LocalPlayer

local NAVY = Color3.fromRGB(22, 30, 58)
local GOLD = Color3.fromRGB(255, 205, 80)
local WHITE = Color3.fromRGB(255, 255, 255)

local gui = Instance.new("ScreenGui")
gui.Name = "ReindeerRunReview"
gui.ResetOnSpawn = false
gui.DisplayOrder = 40
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

local panel = Instance.new("Frame")
panel.Name = "Panel"
panel.AnchorPoint = Vector2.new(0, 0.5)
panel.Position = UDim2.new(0, 8, 0.5, 0)
panel.Size = UDim2.fromOffset(176, 0)
panel.AutomaticSize = Enum.AutomaticSize.Y
panel.BackgroundColor3 = NAVY
panel.BackgroundTransparency = 0.15
panel.BorderSizePixel = 0
panel.Parent = gui
local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 10)
corner.Parent = panel
local stroke = Instance.new("UIStroke")
stroke.Color = GOLD
stroke.Thickness = 2
stroke.Parent = panel
local padding = Instance.new("UIPadding")
padding.PaddingTop = UDim.new(0, 6)
padding.PaddingBottom = UDim.new(0, 6)
padding.PaddingLeft = UDim.new(0, 6)
padding.PaddingRight = UDim.new(0, 6)
padding.Parent = panel
local list = Instance.new("UIListLayout")
list.SortOrder = Enum.SortOrder.LayoutOrder
list.Padding = UDim.new(0, 4)
list.Parent = panel

local order = 0
local function label(name, text, height, color, size)
	order = order + 1
	local one = Instance.new("TextLabel")
	one.Name = name
	one.LayoutOrder = order
	one.Size = UDim2.new(1, 0, 0, height)
	one.BackgroundTransparency = 1
	one.Font = Enum.Font.GothamBold
	one.TextSize = size
	one.TextColor3 = color
	one.TextWrapped = true
	one.Text = text
	one.Parent = panel
	return one
end

local folding = {} -- what F2 hides
local function button(name, text, color, word, number)
	order = order + 1
	local one = Instance.new("TextButton")
	one.Name = name
	one.LayoutOrder = order
	one.Size = UDim2.new(1, 0, 0, 26)
	one.BackgroundColor3 = color
	one.AutoButtonColor = true
	one.BorderSizePixel = 0
	one.Font = Enum.Font.GothamBold
	one.TextSize = 13
	one.TextColor3 = WHITE
	one.Text = text
	one.Parent = panel
	local round = Instance.new("UICorner")
	round.CornerRadius = UDim.new(0, 6)
	round.Parent = one
	one.Activated:Connect(function()
		remote:FireServer(word, number)
	end)
	table.insert(folding, one)
	return one
end

label("Title", "REVIEW TOOLS", 18, GOLD, 14)
table.insert(folding, label("Where", "Studio only. Not in the published game. F2 hides this.", 30, WHITE, 10))
for level, info in ipairs(Config.LEVELS) do
	-- (nine levels: the buttons are a little lower than the others so the panel stays short;
	-- the last level is the final boss, and says so)
	local one
	if info.boss then
		one = button("Level" .. level, string.format("%d  %s  (final boss)", level, info.name), Color3.fromRGB(190, 140, 30), "Level", level)
	else
		one = button("Level" .. level, string.format("%d  %s", level, info.name), Color3.fromRGB(52, 110, 190), "Level", level)
	end
	one.Size = UDim2.new(1, 0, 0, 22)
end
button("Toys", "ALL MAGIC TOYS", Color3.fromRGB(150, 80, 200), "Toys")
button("Refill", "REFILL MAGIC + HEARTS", Color3.fromRGB(40, 150, 90), "Refill")
local note = label("Note", "Press READY TO RACE first, or any button here.", 44, WHITE, 11)
table.insert(folding, note)

remote.OnClientEvent:Connect(function(kind, text)
	if kind == "Say" and type(text) == "string" then
		note.Text = text
	end
end)

local folded = false
UserInputService.InputBegan:Connect(function(input, processed)
	if processed or input.KeyCode ~= Enum.KeyCode.F2 then
		return
	end
	folded = not folded
	for _, one in ipairs(folding) do
		one.Visible = not folded
	end
end)

gui.Parent = player:WaitForChild("PlayerGui")
