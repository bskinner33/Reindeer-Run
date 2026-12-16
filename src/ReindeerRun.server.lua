-- Reindeer Run v0.3: seven-stage, server-controlled race prototype.
-- Paste into ONE Script in ServerScriptService in a new Baseplate place.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")
local NAMES = {"Comet", "Cupid", "Donner", "Vixen", "Rudolph", "Blitzen", "Dancer"}
local MAX_PLAYERS, LIVES, TIMEOUT = 4, 3, 10
local BASE_SPEED, MAX_SPEED, MAX_GRACE = 12, 17, 1.6
local COUNTDOWN, RESULTS_TIME = 12, 12
local DEER_SPEED = {10, 10.5, 11, 11.5, 12, 12.8, 13.5}
local rng = Random.new()
local snow, green, red = Color3.fromRGB(230,241,250), Color3.fromRGB(37,151,97), Color3.fromRGB(190,51,65)
local gold, brown = Color3.fromRGB(255,214,96), Color3.fromRGB(135,87,55)
local previous = workspace:FindFirstChild("ReindeerRunWorld")
if previous then previous:Destroy() end
local world = Instance.new("Folder", workspace); world.Name = "ReindeerRunWorld"
local function part(parent, name, size, pos, color, collidable)
 local p = Instance.new("Part"); p.Name=name; p.Size=size; p.Position=pos; p.Color=color
 p.Anchored=true; p.CanCollide=collidable~=false; p.TopSurface=Enum.SurfaceType.Smooth; p.BottomSurface=Enum.SurfaceType.Smooth
 p.Parent=parent; return p
end
local function sign(p, message, height)
 local g=Instance.new("BillboardGui",p); g.Size=UDim2.fromOffset(200,52); g.StudsOffset=Vector3.new(0,height or 4,0); g.AlwaysOnTop=true; g.MaxDistance=85
 local t=Instance.new("TextLabel",g); t.Size=UDim2.fromScale(1,1); t.BackgroundTransparency=1; t.Text=message; t.TextScaled=true; t.TextColor3=Color3.new(1,1,1); t.TextStrokeTransparency=.15; t.Font=Enum.Font.GothamBold
 return t
end
local function prompt(p, action, object)
 local q=Instance.new("ProximityPrompt",p); q.ActionText=action; q.ObjectText=object; q.MaxActivationDistance=8; q.RequiresLineOfSight=false; return q
end
local lobby=Vector3.new(0,4,0)
part(world,"Lobby",Vector3.new(110,1,76),Vector3.new(0,0,0),snow)
local basePositions, bases = {}, {}
local states, arenas = {}, {}
local phase, deadline, winner, practice = "LOBBY", 0, nil, false
local roundId=0
local function root(p)
 local c=p.Character; local h=c and c:FindFirstChildOfClass("Humanoid")
 if h and h.Health>0 then return c:FindFirstChild("HumanoidRootPart"),h end
 return nil,nil
end
local function move(p,pos)
 local r=root(p); if r then r.CFrame=CFrame.new(pos); r.AssemblyLinearVelocity=Vector3.zero; r.AssemblyAngularVelocity=Vector3.zero end
end
local function near(p,point,range)
 local r=root(p); return r and (r.Position-point).Magnitude<=range
end
local function active(s) return phase=="RACING" and s and s.round==roundId and s.slot and not s.finished end
local function applySpeed(p,s)
 local _,h=root(p); if h then h.WalkSpeed=(s and s.timeout>0) and 0 or ((s and s.speed) or BASE_SPEED) end
end
local function hideGift(g,hidden)
 g.box.Transparency=hidden and 1 or 0; g.ribbon.Transparency=g.box.Transparency; g.prompt.Enabled=not hidden
end
local function release(s)
 if s.gift then s.gift.owner=nil; hideGift(s.gift,false); s.gift=nil end
 s.escaped=false; s.carryAt=0
end
local function placeHome(p,s) move(p,basePositions[s.slot] or lobby) end
local function catch(p,s)
 if not active(s) or not s.gift or s.escaped or s.timeout>0 then return end
 release(s); s.lives=s.lives-1; s.inArena=false; placeHome(p,s)
 if s.lives==0 then s.timeout=time()+TIMEOUT; s.message="Caught! Ten-second timeout." else s.message="Caught! Present lost. Try again." end
 applySpeed(p,s)
end
local function rollToy(s)
 local roll=rng:NextNumber(); local name, rarity, boost, grace
 if roll<.70 then name,rarity,boost,grace="Wind-up Train","Common",.4,0
 elseif roll<.95 then name,rarity,boost,grace="Magic Snow Globe","Rare",.8,.2
 else name,rarity,boost,grace="Comet's Toy Sleigh","Epic",1.2,.5 end
 s.speed=math.min(MAX_SPEED,s.speed+boost); s.grace=math.min(MAX_GRACE,s.grace+grace)
 table.insert(s.toys,rarity.." "..name); return rarity.." "..name
end
local function finish(p,s)
 s.finished=true; winner=p.DisplayName; phase="RESULTS"; deadline=time()+RESULTS_TIME
end
for i=1,MAX_PLAYERS do
 local pos=Vector3.new(-39+(i-1)*26,4,16); basePositions[i]=pos
 local pad=part(world,"Base "..i,Vector3.new(20,.4,20),pos-Vector3.new(0,3.25,0),Color3.fromHSV((i-1)/MAX_PLAYERS,.65,.8))
 local label=sign(pad,"BASE "..i,5)
 local enterPart=part(world,"Travel "..i,Vector3.new(5,5,2),pos+Vector3.new(-5,0,-6),green)
 local openPart=part(world,"Open "..i,Vector3.new(4,3,3),pos+Vector3.new(5,-.7,-6),red)
 local enter=prompt(enterPart,"Enter level","Travel gate"); local open=prompt(openPart,"Open present","Your toy chest")
 bases[i]={label=label}
 enter.Triggered:Connect(function(p)
  local s=states[p]; if not active(s) or s.slot~=i or s.timeout>0 or s.gift or s.inArena or not near(p,enterPart.Position,10) then return end
  local a=arenas[s.level]; if not a then return end
  s.inArena=true; s.message="Grab a present and run to the green line!"; move(p,a.entry)
 end)
 open.Triggered:Connect(function(p)
  local s=states[p]; if not active(s) or s.slot~=i or s.timeout>0 or not s.gift or not s.escaped or s.gift.owner~=p or not near(p,openPart.Position,10) then return end
  release(s); local toy=rollToy(s); applySpeed(p,s)
  s.message="Found: "..toy
  if s.level==#NAMES then finish(p,s) else s.level=s.level+1; s.inArena=false end
 end)
end
local function buildArena(i,name)
 local center=Vector3.new(i*125,0,-110)
 local a={center=center,entry=center+Vector3.new(0,4,33),home=center+Vector3.new(0,3,-6),gifts={}}
 arenas[i]=a
 part(world,name.." Snow",Vector3.new(86,1,96),center,snow)
 for _,x in ipairs({-43,43}) do part(world,"Fence",Vector3.new(1,8,96),center+Vector3.new(x,4,0),brown) end
 for _,z in ipairs({-48,48}) do part(world,"Fence",Vector3.new(86,8,1),center+Vector3.new(0,4,z),brown) end
 local line=part(world,"Safe line",Vector3.new(84,.25,3),center+Vector3.new(0,.65,26),green,false); sign(line,"SAFE LINE • Return to base",3)
 -- Static, four-legged original placeholder reindeer. No imported assets.
 local model=Instance.new("Model",world); model.Name=name
 local function limb(n,size,offset,col) return part(model,n,size,a.home+offset,col,false) end
 local body=limb("Body",Vector3.new(3.4,2,5),Vector3.zero,brown); model.PrimaryPart=body
 limb("Neck",Vector3.new(1.5,2.7,1.5),Vector3.new(0,1,-1.7),brown)
 limb("Head",Vector3.new(1.8,1.6,2.4),Vector3.new(0,2,-2.7),brown)
 limb("Nose",Vector3.new(1,.7,.7),Vector3.new(0,1.7,-4),i==5 and red or Color3.fromRGB(50,36,30))
 for _,x in ipairs({-1,1}) do
  for _,z in ipairs({-1.6,1.6}) do limb("Leg",Vector3.new(.55,2.1,.55),Vector3.new(x,-1.8,z),brown) end
  limb("Antler",Vector3.new(.25,2,.3),Vector3.new(x,3.6,-2.5),brown)
  limb("Antler branch",Vector3.new(.9,.25,.3),Vector3.new(x*1.25,4.1,-2.5),brown)
  limb("Ear",Vector3.new(.75,.45,.4),Vector3.new(x*1.2,2.45,-2.4),brown)
 end
 a.deer=model; a.label=sign(body,name.." • Zzz",5)
 for j=1,4 do
  local pos=center+Vector3.new(-27+(j-1)*18,1.7,-30)
  local box=part(world,"Present",Vector3.new(2.4,2.4,2.4),pos,red,false)
  local ribbon=part(world,"Ribbon",Vector3.new(.45,2.5,2.5),pos,gold,false)
  local q=prompt(box,"Grab","Present"); local g={box=box,ribbon=ribbon,prompt=q,owner=nil}; table.insert(a.gifts,g)
  q.Triggered:Connect(function(p)
   local s=states[p]; if not active(s) or s.timeout>0 or not s.inArena or s.level~=i or s.gift or g.owner or not near(p,pos,10) then return end
   g.owner=p; s.gift=g; s.escaped=false; s.carryAt=time(); hideGift(g,true); s.message="RUN! Cross the green line!"
  end)
 end
end
for i,name in ipairs(NAMES) do buildArena(i,name) end
local spawn=Instance.new("SpawnLocation",world); spawn.Name="LobbySpawn"; spawn.Size=Vector3.new(6,1,6); spawn.Position=lobby-Vector3.new(0,3,0); spawn.Anchored=true; spawn.Neutral=true; spawn.Duration=0
Lighting.ClockTime=17; Lighting.Brightness=2
local function createState(p)
 if states[p] then return end
 local s={level=1,lives=LIVES,speed=BASE_SPEED,grace=.65,timeout=0,toys={},message="Waiting for next race",inArena=false,carryAt=0,escaped=false,round=0}; states[p]=s
 local function character(c)
  local r=c:WaitForChild("HumanoidRootPart",10); if not r or states[p]~=s or p.Character~=c then return end
  if s.inArena then release(s); s.inArena=false end
  if active(s) then placeHome(p,s) else move(p,lobby) end; applySpeed(p,s)
 end
 p.CharacterAdded:Connect(character); if p.Character then task.spawn(character,p.Character) end
 local pg=p:WaitForChild("PlayerGui",10); if not pg or states[p]~=s then return end
 local gui=Instance.new("ScreenGui",pg); gui.Name="ReindeerRunHUD"; gui.ResetOnSpawn=false
 local label=Instance.new("TextLabel",gui); label.Size=UDim2.new(.9,0,0,92); label.Position=UDim2.new(.05,0,0,10); label.BackgroundColor3=Color3.fromRGB(19,42,59); label.BackgroundTransparency=.15; label.TextColor3=Color3.new(1,1,1); label.TextWrapped=true; label.TextScaled=true; label.Font=Enum.Font.GothamBold
 local limit=Instance.new("UITextSizeConstraint",label); limit.MaxTextSize=20; s.hud=label
end
Players.PlayerAdded:Connect(createState)
Players.PlayerRemoving:Connect(function(p) local s=states[p]; if s then release(s); if s.slot then bases[s.slot].label.Text="BASE "..s.slot end; states[p]=nil end end)
for _,p in ipairs(Players:GetPlayers()) do task.spawn(createState,p) end
local function beginRound()
 roundId=roundId+1; winner=nil; local roster={}
 for p in pairs(states) do if root(p) then table.insert(roster,p) end end
 table.sort(roster,function(a,b) return a.UserId<b.UserId end)
 if #roster==0 then phase="LOBBY"; deadline=0; return end
 practice=#roster==1; phase="RACING"
 for p,s in pairs(states) do
  release(s); s.slot=nil; s.finished=false; s.timeout=0; s.inArena=false; s.speed=BASE_SPEED; s.grace=.65; s.lives=LIVES; s.level=1; s.toys={}; s.message="Waiting for next race"; applySpeed(p,s); move(p,lobby)
 end
 for i=1,MAX_PLAYERS do bases[i].label.Text="BASE "..i end
 for i=1,math.min(#roster,MAX_PLAYERS) do
  local p=roster[i]; local s=states[p]; s.slot=i; s.round=roundId; s.message="Use your travel gate!"; bases[i].label.Text=p.DisplayName.."'s base"; placeHome(p,s)
 end
 for _,a in ipairs(arenas) do a.deer:PivotTo(CFrame.new(a.home)) end
end
local function resetLobby()
 phase="LOBBY"; deadline=0; winner=nil
 for p,s in pairs(states) do release(s); s.slot=nil; s.inArena=false; s.timeout=0; s.speed=BASE_SPEED; applySpeed(p,s); move(p,lobby) end
 for i=1,MAX_PLAYERS do bases[i].label.Text="BASE "..i end
end
local hudClock=0
RunService.Heartbeat:Connect(function(dt)
 local now=time(); dt=math.min(dt,.1)
 if phase=="LOBBY" then
  if next(states) then if deadline==0 then deadline=now+COUNTDOWN elseif now>=deadline then beginRound() end else deadline=0 end
 elseif phase=="RESULTS" then if now>=deadline then resetLobby() end
 elseif phase=="RACING" then
  local count=0
  for p,s in pairs(states) do
   if active(s) then
    count=count+1
    if s.timeout>0 and now>=s.timeout then s.timeout=0; s.lives=LIVES; applySpeed(p,s); placeHome(p,s); s.message="You're back in the race!" end
    local r=root(p)
    if s.inArena and r then
     local a=arenas[s.level]; local rel=r.Position-a.center
     if math.abs(rel.X)>45 or rel.Z< -50 or rel.Z>50 or rel.Y< -6 then release(s); s.inArena=false; placeHome(p,s); s.message="Returned to base: left arena."
     elseif s.gift and rel.Z>=26 then s.escaped=true; s.inArena=false; placeHome(p,s); s.message="Safe! Open the present at your base."
     end
    end
   end
  end
  if count==0 then resetLobby() end
 end
 for i,a in ipairs(arenas) do
  local target, targetState, best=nil,nil,math.huge; local current=a.deer:GetPivot().Position
  if phase=="RACING" then
   for p,s in pairs(states) do
    if active(s) and s.level==i and s.inArena and s.gift and not s.escaped and s.timeout==0 then
     local r=root(p); if r then local d=(Vector3.new(r.Position.X,current.Y,r.Position.Z)-current).Magnitude; if d<best or (d==best and target and p.UserId<target.UserId) then best=d; target=p; targetState=s end end
    end
   end
  end
  local goal=a.home
  if target then local r=root(target); if r then goal=Vector3.new(r.Position.X,current.Y,r.Position.Z) end end
  local delta=goal-current; local dist=delta.Magnitude
  if dist>.05 then local dir=delta.Unit; local new=current+dir*math.min(dist,DEER_SPEED[i]*dt); a.deer:PivotTo(CFrame.lookAt(new,new+dir)) end
  a.label.Text=NAMES[i]..(target and " • AWAKE!" or " • Zzz")
  if target and targetState and best<=3.8 and now-targetState.carryAt>=targetState.grace then catch(target,targetState) end
 end
 hudClock=hudClock+dt; if hudClock<.2 then return end; hudClock=0
 for p,s in pairs(states) do
  if s.hud then
   if phase=="LOBBY" then s.hud.Text="REINDEER RUN\nNext race in "..math.max(0,math.ceil(deadline-now)).."s • solo practice if alone"
   elseif phase=="RESULTS" then s.hud.Text=(practice and "PRACTICE COMPLETE: " or "WINNER: ")..(winner or "—").."\nNew race in "..math.max(0,math.ceil(deadline-now)).."s"
   elseif active(s) then
    local info=s.timeout>0 and ("Timeout: "..math.max(0,math.ceil(s.timeout-now)).."s") or s.message
    s.hud.Text=string.format("%s | Level %d/7 • %s\nLives %d/3 | Speed %.1f | Toys %d\n%s",practice and "PRACTICE" or "RACE",s.level,NAMES[s.level],s.lives,s.speed,#s.toys,info)
   else s.hud.Text="Race in progress • waiting for next round" end
  end
 end
end)
