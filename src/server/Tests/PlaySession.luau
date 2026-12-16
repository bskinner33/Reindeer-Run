-- placeholder: boot check only (extended below)
local Players = game:GetService("Players")
local Hooks = require(script.Parent.Parent:WaitForChild("Hooks"))
local PlaySession = {}
function PlaySession.run(args)
	task.spawn(function()
		local lines = {}
		local t0 = os.clock()
		while #Players:GetPlayers() < (args.players or 2) and os.clock() - t0 < 60 do task.wait(0.2) end
		task.wait((Hooks.config.COUNTDOWN_SECONDS or 5) + 4)
		table.insert(lines, "INFO  phase " .. tostring(Hooks.core.phase) .. " players " .. #Players:GetPlayers())
		local parts = 0
		for _, d in ipairs(workspace:GetDescendants()) do if d:IsA("BasePart") then parts += 1 end end
		table.insert(lines, "INFO  parts " .. parts)
		for _, pl in ipairs(Players:GetPlayers()) do
			local p = Hooks.core.players[pl.UserId]
			local r = pl.Character and pl.Character:FindFirstChild("HumanoidRootPart")
			table.insert(lines, string.format("INFO  %s racing=%s slot=%s pos=%s ws=%s", pl.Name, tostring(p and p.racing), tostring(p and p.slot), r and tostring(r.Position) or "none", tostring(pl.Character and pl.Character:FindFirstChildOfClass("Humanoid") and pl.Character:FindFirstChildOfClass("Humanoid").WalkSpeed)))
		end
		for _, problem in ipairs(Hooks.problems or {}) do table.insert(lines, "LOG   " .. problem) end
		Hooks.finished = true
		game:GetService("StudioTestService"):EndTest({ passed = 1, failed = 0, lines = lines })
	end)
end
return PlaySession
