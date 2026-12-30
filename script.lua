local Players, RS, TS, HS, VIM, L = game:GetService("Players"), game:GetService("ReplicatedStorage"), game:GetService("TeleportService"), game:GetService("HttpService"), game:GetService("VirtualInputManager"), game:GetService("Lighting")
local lp = Players.LocalPlayer
if getgenv and getgenv().DeltaCleanup then pcall(getgenv().DeltaCleanup) end

local C = { Farm=false, Quest=true, Equip=true, Haki=true, Skills=false, Bring=false, Retreat=true, Stats=false, Stat="Melee", Store=true, ESP=true, Alert=true, Stealth=false, FPS=false, AFK=true, Boss=1, Dist=7.5, Mode="Above", QTime=0, STime=0, HTime=0, Target=nil, Home=nil, WP={}, Seen={} }
local Bosses = {"Diamond","Jeremy","Fajita","Smoke Admiral","Cursed Captain"}
local Stats = {"Melee","Defense","Sword","Demon Fruit"}
local Islands = {
	{"Kingdom of Rose",CFrame.new(-390,73,299),700,"Raider"},
	{"Green Zone",CFrame.new(-2448,73,-3210),875,"Factory Staff"},
	{"Graveyard",CFrame.new(-9515,142,6078),950,"Zombie"},
	{"Snow Mountain",CFrame.new(753,408,-5274),1000,"Snow Trooper"},
	{"Hot and Cold",CFrame.new(-5428,16,-5297),1100,"Lab Subordinate"},
	{"Cursed Ship",CFrame.new(923,125,32852),1350,"Ship Engineer"},
	{"Forgotten Island",CFrame.new(-3054,236,-10147),1425,"Water Fighter"}
}
local R = { Run=true, Boss=false, Conns={}, Gui=nil, Status=nil, Esp=nil, Ghost={}, Fps=nil }
local function on(c) if c then table.insert(R.Conns,c) end return c end
local function parts() local ch=lp.Character; local h=ch and ch:FindFirstChildOfClass("Humanoid"); local r=ch and ch:FindFirstChild("HumanoidRootPart"); return (h and h.Health>0 and r) and ch or nil,h,r end
local function alive(e) local h=e and e:FindFirstChildOfClass("Humanoid"); local r=e and (e:FindFirstChild("HumanoidRootPart") or e:FindFirstChild("Torso") or e.PrimaryPart); return h and r and h.Health>0 end
local function comm() local rm=RS:FindFirstChild("Remotes"); return rm and rm:FindFirstChild("CommF_") or RS:FindFirstChild("CommF_",true) end
local function lv() local d=lp:FindFirstChild("Data") or lp:FindFirstChild("leaderstats"); local v=d and (d:FindFirstChild("Level") or d:FindFirstChild("Lv.")); return v and v.Value or 700 end
local function isl() local l,pick=lv(),Islands[1]; for _,x in ipairs(Islands) do if l>=x[3] then pick=x end end return pick end
local function tp(cf) local _,_,r=parts(); if r and cf then r.AssemblyLinearVelocity=Vector3.zero; r.CFrame=cf; return true end end

local function findMob(force)
	local f=workspace:FindFirstChild("Enemies") or workspace:FindFirstChild("TrainingNPCs"); if not f then return end
	local _,_,r=parts(); local best,bd=nil,math.huge
	for _,e in ipairs(f:GetChildren()) do
		if e:IsA("Model") and alive(e) then
			local er=e:FindFirstChild("HumanoidRootPart") or e:FindFirstChild("Torso") or e.PrimaryPart
			if er then
				if force and e.Name:lower():find(force:lower(),1,true) then return e end
				local d=r and (r.Position-er.Position).Magnitude or 0
				if d<bd then bd,best=d,e end
			end
		end
	end
	return best
end

local function stealth(onOff)
	local ch=lp.Character; if not ch then return end
	if onOff then
		for _,o in ipairs(ch:GetDescendants()) do
			if o:IsA("BasePart") and R.Ghost[o]==nil then R.Ghost[o]=o.LocalTransparencyModifier; o.LocalTransparencyModifier=1
			elseif o:IsA("BillboardGui") and R.Ghost[o]==nil then R.Ghost[o]=o.Enabled; o.Enabled=false end
		end
	else
		for o,v in pairs(R.Ghost) do if o and o.Parent then pcall(function() if o:IsA("BasePart") then o.LocalTransparencyModifier=v else o.Enabled=v end end) end end
		table.clear(R.Ghost)
	end
end

local function fps(onOff)
	if onOff and not R.Fps then
		R.Fps=L.GlobalShadows; pcall(function() L.GlobalShadows=false; settings().Rendering.QualityLevel=Enum.QualityLevel.Level01 end)
		for _,p in ipairs(workspace:GetDescendants()) do if p:IsA("BasePart") then p.Material=Enum.Material.SmoothPlastic elseif p:IsA("ParticleEmitter") then p.Enabled=false end end
	elseif not onOff and R.Fps~=nil then
		pcall(function() L.GlobalShadows=R.Fps end); R.Fps=nil
	end
end

local function fruits()
	local t={}
	for _,o in ipairs(workspace:GetDescendants()) do
		if not o:IsDescendantOf(lp) and o.Name:lower():find("fruit",1,true) then
			local p=o:IsA("Tool") and o:FindFirstChild("Handle") or (o:IsA("Model") and (o.PrimaryPart or o:FindFirstChild("Handle")))
			if p then table.insert(t,{o,p}) end
		end
	end
	return t
end

local function scanESP()
	if R.Esp then pcall(function() R.Esp:Destroy() end); R.Esp=nil end
	local list=fruits(); local pg=lp:FindFirstChild("PlayerGui"); local _,_,r=parts()
	if C.ESP and pg then
		local f=Instance.new("Folder",pg); f.Name="DeltaFruitESP"; R.Esp=f
		for _,x in ipairs(list) do
			local g=Instance.new("BillboardGui",f); g.Adornee=x[2]; g.Size=UDim2.new(0,150,0,30); g.StudsOffset=Vector3.new(0,3,0); g.AlwaysOnTop=true
			local l=Instance.new("TextLabel",g); l.Size=UDim2.new(1,0,1,0); l.BackgroundTransparency=0.3; l.TextColor3=Color3.fromRGB(255,215,70); l.Font=Enum.Font.GothamBold; l.TextSize=11
			l.Text=x[1].Name.." ["..math.floor(r and (r.Position-x[2].Position).Magnitude or 0).."m]"
		end
	end
	for _,x in ipairs(list) do
		local id=x[1]:GetDebugId()
		if not C.Seen[id] then C.Seen[id]=true; if C.Alert then warn("[Delta S2] Fruit:",x[1].Name) end end
	end
end

local function hop()
	task.spawn(function()
		local ok,body=pcall(function() return game:HttpGet(("https://games.roblox.com/v1/games/%d/servers/Public?sortOrder=Asc&limit=30"):format(game.PlaceId)) end)
		local data=ok and select(2,pcall(function() return HS:JSONDecode(body) end))
		if type(data)=="table" and type(data.data)=="table" then
			for _,s in ipairs(data.data) do if tostring(s.id)~=tostring(game.JobId) and (s.playing or 0)<(s.maxPlayers or 12) then pcall(function() TS:TeleportToPlaceInstance(game.PlaceId,s.id,lp) end); return end end
		end
		pcall(function() TS:TeleportToPlaceInstance(game.PlaceId,game.JobId,lp) end)
	end)
end

local function act(e)
	local ch,h,r=parts(); local er=e and (e:FindFirstChild("HumanoidRootPart") or e:FindFirstChild("Torso") or e.PrimaryPart)
	if not (ch and h and r and er) then return end
	if C.Retreat and (h.Health/math.max(h.MaxHealth,1))*100<=25 then tp(r.CFrame+Vector3.new(0,80,0)); return end
	local off=C.Mode=="Behind" and CFrame.new(0,0,C.Dist) or CFrame.new(0,C.Dist,0)
	r.CFrame=CFrame.lookAt((er.CFrame*off).Position,er.Position)
	if C.Bring then
		local f=workspace:FindFirstChild("Enemies")
		if f then for _,m in ipairs(f:GetChildren()) do local mr=m~=e and alive(m) and m:FindFirstChild("HumanoidRootPart"); if mr and (mr.Position-er.Position).Magnitude<130 then mr.CanCollide=false; mr.CFrame=er.CFrame*CFrame.new(0,0,-4) end end end
	end
	if C.Equip and not ch:FindFirstChildOfClass("Tool") then local bp=lp:FindFirstChild("Backpack"); local t=bp and bp:FindFirstChildOfClass("Tool"); if t then pcall(function() h:EquipTool(t) end) end end
	local t=ch:FindFirstChildOfClass("Tool"); if t then pcall(function() t:Activate() end) end
	if C.Skills and os.clock()-C.STime>1.8 then C.STime=os.clock(); for _,k in ipairs({Enum.KeyCode.Z,Enum.KeyCode.X,Enum.KeyCode.C,Enum.KeyCode.V}) do pcall(function() VIM:SendKeyEvent(true,k,false,game); task.wait(0.05); VIM:SendKeyEvent(false,k,false,game) end) end end
end

local function buildGUI()
	local pg=lp:WaitForChild("PlayerGui",15); if not pg then return end
	local old=pg:FindFirstChild("DeltaSea2"); if old then old:Destroy() end
	local g=Instance.new("ScreenGui",pg); g.Name="DeltaSea2"; g.ResetOnSpawn=false; R.Gui=g
	local bub=Instance.new("TextButton",g); bub.Size=UDim2.new(0,104,0,30); bub.Position=UDim2.new(0,12,0,84); bub.Text="Delta S2"; bub.Active=true; bub.Draggable=true; Instance.new("UICorner",bub)
	local p=Instance.new("Frame",g); p.Size=UDim2.new(0,360,0,260); p.Position=UDim2.new(0.5,-180,0.5,-130); p.BackgroundColor3=Color3.fromRGB(18,20,28); p.Active=true; p.Draggable=true; Instance.new("UICorner",p)
	local st=Instance.new("TextLabel",p); st.Size=UDim2.new(1,-40,0,24); st.Position=UDim2.new(0,10,0,4); st.BackgroundTransparency=1; st.TextColor3=Color3.new(1,1,1); st.TextXAlignment=Enum.TextXAlignment.Left; st.Text="Sea 2 Ready"; R.Status=st
	local x=Instance.new("TextButton",p); x.Size=UDim2.new(0,24,0,24); x.Position=UDim2.new(1,-30,0,4); x.Text="X"; x.MouseButton1Click:Connect(function() p.Visible=false end)
	bub.MouseButton1Click:Connect(function() p.Visible=not p.Visible end)
	local bar=Instance.new("Frame",p); bar.Size=UDim2.new(0,95,1,-36); bar.Position=UDim2.new(0,8,0,30); bar.BackgroundTransparency=1
	local body=Instance.new("ScrollingFrame",p); body.Size=UDim2.new(1,-118,1,-36); body.Position=UDim2.new(0,110,0,30); body.BackgroundTransparency=1; body.ScrollBarThickness=3
	local pages={}
	local function addBtn(parent,y,h,txt,fn) local b=Instance.new("TextButton",parent); b.Size=UDim2.new(1,0,0,h); b.Position=UDim2.new(0,0,0,y); b.BackgroundColor3=Color3.fromRGB(36,42,58); b.TextColor3=Color3.new(1,1,1); b.TextSize=11; b.Text=txt; Instance.new("UICorner",b); b.MouseButton1Click:Connect(function() fn(b) end); return b end
	for i,name in ipairs({"Main","TP","More"}) do
		local pgF=Instance.new("ScrollingFrame",body); pgF.Size=UDim2.new(1,0,1,0); pgF.Visible=i==1; pgF.BackgroundTransparency=1; pgF.ScrollBarThickness=2; pages[name]=pgF
		addBtn(bar,(i-1)*34,30,name,function() for k,v in pairs(pages) do v.Visible=k==name end end)
	end
	local function tog(pgF,y,k,lbl) addBtn(pgF,y,28,lbl..": "..(C[k] and "ON" or "OFF"),function(b) C[k]=not C[k]; b.Text=lbl..": "..(C[k] and "ON" or "OFF"); if k=="Stealth" then stealth(C.Stealth) elseif k=="FPS" then fps(C.FPS) end end) end
	tog(pages.Main,0,"Farm","Auto Farm"); tog(pages.Main,32,"Quest","Auto Quest"); tog(pages.Main,64,"Haki","Auto Haki"); tog(pages.Main,96,"Skills","Skills Z-X-C-V"); tog(pages.Main,128,"Bring","Bring Mobs"); tog(pages.Main,160,"Stealth","Stealth")
	addBtn(pages.Main,192,28,"Boss: "..Bosses[C.Boss],function(b) C.Boss=(C.Boss%#Bosses)+1; b.Text="Boss: "..Bosses[C.Boss]; C.Farm=false; R.Boss=true end)
	for i,x in ipairs(Islands) do addBtn(pages.TP,(i-1)*32,28,x[1],function() tp(x[2]) end) end
	tog(pages.More,0,"ESP","Fruit ESP"); tog(pages.More,32,"Store","Auto Store"); tog(pages.More,64,"Stats","Auto Stats"); tog(pages.More,96,"FPS","FPS Boost")
	addBtn(pages.More,128,28,"TP Fruit",function() local f=fruits(); table.sort(f,function(a,b) local _,_,r=parts(); return r and (r.Position-a[2].Position).Magnitude<(r.Position-b[2].Position).Magnitude end); if f[1] then tp(f[1][2].CFrame+Vector3.new(0,4,0)) end end)
	addBtn(pages.More,160,28,"Set/TP Home",function(b) local _,_,r=parts(); if not C.Home and r then C.Home=r.CFrame; b.Text="TP Home" elseif C.Home then tp(C.Home) end end)
	addBtn(pages.More,192,28,"Hop / Rejoin",hop)
	pages.Main.CanvasSize,pages.TP.CanvasSize,pages.More.CanvasSize=UDim2.new(0,0,0,230),UDim2.new(0,0,0,#Islands*32+8),UDim2.new(0,0,0,230)
end
task.spawn(buildGUI)

on(lp.Idled:Connect(function() if C.AFK then pcall(function() VIM:SendMouseButtonEvent(0,0,0,true,game,0); VIM:SendMouseButtonEvent(0,0,0,false,game,0) end) end end))
on(lp.CharacterAdded:Connect(function() R.Boss=false; C.Target=nil; task.wait(0.8); if C.Stealth then stealth(true) end end))

local t1=task.spawn(function()
	while R.Run do
		if C.Farm and not R.Boss then
			local rm=comm()
			if C.Haki and rm and os.clock()-C.HTime>8 then C.HTime=os.clock(); pcall(function() rm:InvokeServer("Buso") end) end
			if C.Quest and rm and os.clock()-C.QTime>4 then C.QTime=os.clock(); pcall(function() rm:InvokeServer("StartQuest",isl()[4],1) end) end
			if C.Stats and rm and os.clock()-C.STime>2 then pcall(function() rm:InvokeServer("AddPoint",C.Stat,1) end) end
			if C.Store and rm then for _,c in ipairs({lp:FindFirstChild("Backpack"),lp.Character}) do if c then for _,it in ipairs(c:GetChildren()) do if it:IsA("Tool") and it.Name:lower():find("fruit",1,true) then pcall(function() rm:InvokeServer("StoreFruit",it.Name,it) end) end end end end
			if not alive(C.Target) then C.Target=findMob() end
			if C.Target then act(C.Target); if R.Status then R.Status.Text="S2 Farm: "..C.Target.Name end end
			task.wait(0.22)
		elseif R.Boss then
			local b=findMob(Bosses[C.Boss]); if not b then R.Boss=false else act(b); if R.Status then R.Status.Text="S2 Boss: "..b.Name end end
			task.wait(0.22)
		else task.wait(0.25) end
	end
end)

local t2=task.spawn(function()
	while R.Run do
		pcall(scanESP)
		if R.Status and not C.Farm and not R.Boss then R.Status.Text=("S2 Idle | Lv.%d | Fruits:%d"):format(lv(),#fruits()) end
		task.wait(2.5)
	end
end)

getgenv().DeltaCleanup=function()
	R.Run=false; C.Farm=false; R.Boss=false; pcall(task.cancel,t1); pcall(task.cancel,t2)
	for _,c in ipairs(R.Conns) do pcall(function() c:Disconnect() end) end
	stealth(false); fps(false); if R.Esp then pcall(function() R.Esp:Destroy() end) end; if R.Gui then pcall(function() R.Gui:Destroy() end) end
end
print("[Delta] Sea 2 Script Loaded")
