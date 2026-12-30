-- Delta Hub | Blox Fruits Enemies Folder Client Script (Delta Ready)
local Players = game:GetService("Players")
local player = Players.LocalPlayer

if getgenv and type(getgenv().DeltaBloxFarmCleanup) == "function" then
	pcall(getgenv().DeltaBloxFarmCleanup)
end

-- 1. Load UI Library
local function loadLibrary()
	local httpGet = (type(game) == "userdata" and type(game.HttpGet) == "function")
		and function(u) return game:HttpGet(u) end
		or nil
	local compile = (type(loadstring) == "function") and loadstring or nil

	if not httpGet or not compile then
		warn("[Delta Hub] HttpGet or loadstring is unavailable in this environment")
		return nil
	end

	local ok, lib = pcall(function()
		local source = httpGet(
			"https://raw.githubusercontent.com/x2neptunedev/Delta-UI/main/Library.lua"
		)
		local chunk = compile(source)
		if type(chunk) ~= "function" then
			error("Failed to compile UI Library chunk")
		end
		return chunk()
	end)

	if ok and type(lib) == "table" then
		return lib
	end
	warn("[Delta Hub] Failed to load UI Library:", tostring(lib))
	return nil
end

local Library = loadLibrary()
if not Library then return end

-- 2. Configuration
local Config = {
	AutoFarm = false,
	AutoLevel = false,
	AutoEquipTool = true,
	SelectedBoss = "Gorilla King",
	AttackDelay = 0.35,
	DistanceBehind = 7,
	HeightOffset = 0,
	UITheme = true
}

local BossList = {
	"Gorilla King",
	"Bobby",
	"Yeti",
	"Mob Leader",
	"Vice Admiral"
}

local KnownLevels = {
	["Bandit"] = 5,
	["Monkey"] = 14,
	["Gorilla"] = 20,
	["Gorilla King"] = 25,
	["Bobby"] = 55,
	["Yeti"] = 110,
	["Mob Leader"] = 120,
	["Vice Admiral"] = 130,
}

local Runtime = {
	Running = true,
	Cleaned = false,
	BossFightActive = false,
	Connections = {}
}

local function trackConnection(conn)
	if conn then
		table.insert(Runtime.Connections, conn)
	end
	return conn
end

-- 3. Character & Enemies Helpers
local function getCharacterParts()
	local char = player.Character
	if not char or not char.Parent then return nil, nil, nil end
	local hum = char:FindFirstChildOfClass("Humanoid")
	local root = char:FindFirstChild("HumanoidRootPart")
	if not hum or hum.Health <= 0 or not root or not root.Parent then
		return nil, nil, nil
	end
	return char, hum, root
end

local function getEnemiesFolder()
	-- المجلد الرسمي للأعداء في Blox Fruits
	local enemies = workspace:FindFirstChild("Enemies")
	if enemies then
		return enemies
	end
	-- بديل احتياطي للبيئات التجريبية
	return workspace:FindFirstChild("TrainingNPCs")
end

local function getPlayerLevel()
	local ls = player:FindFirstChild("leaderstats")
	local lvl = ls and (ls:FindFirstChild("Level") or ls:FindFirstChild("Lv."))
	if lvl and lvl:IsA("ValueBase") and type(lvl.Value) == "number" then
		return lvl.Value
	end
	local data = player:FindFirstChild("Data")
	local dLvl = data and data:FindFirstChild("Level")
	if dLvl and dLvl:IsA("ValueBase") and type(dLvl.Value) == "number" then
		return dLvl.Value
	end
	return nil
end

local function getEnemyLevel(enemy)
	if not enemy then return 1 end
	local attr = enemy:GetAttribute("Level")
	if type(attr) == "number" then return attr end

	local valObj = enemy:FindFirstChild("Level")
	if valObj and valObj:IsA("ValueBase") and type(valObj.Value) == "number" then
		return valObj.Value
	end

	local hum = enemy:FindFirstChildOfClass("Humanoid")
	if hum then
		local hAttr = hum:GetAttribute("Level")
		if type(hAttr) == "number" then return hAttr end
	end

	return KnownLevels[enemy.Name] or 1
end

local function getEnemyRoot(enemy)
	if not enemy or not enemy.Parent then return nil end
	return enemy:FindFirstChild("HumanoidRootPart")
		or enemy:FindFirstChild("Torso")
		or enemy:FindFirstChild("UpperTorso")
		or enemy:FindFirstChild("Head")
		or enemy.PrimaryPart
end

local function isEnemyAlive(enemy)
	if not enemy or not enemy.Parent then return false end
	local hum = enemy:FindFirstChildOfClass("Humanoid")
	local root = getEnemyRoot(enemy)
	return hum ~= nil and root ~= nil and root.Parent ~= nil and hum.Health > 0
end

local function findTarget(forceBossName)
	local folder = getEnemiesFolder()
	if not folder then return nil end

	local _, _, myRoot = getCharacterParts()
	local myLevel = getPlayerLevel()

	local bestEnemy = nil
	local bestScore = -math.huge

	for _, enemy in ipairs(folder:GetChildren()) do
		if enemy:IsA("Model") and isEnemyAlive(enemy) then
			local root = getEnemyRoot(enemy)
			if root then
				if forceBossName then
					if string.find(string.lower(enemy.Name), string.lower(forceBossName), 1, true) then
						return enemy
					end
				else
					local dist = myRoot and (myRoot.Position - root.Position).Magnitude or 0
					local enemyLvl = getEnemyLevel(enemy)

					if Config.AutoLevel and myLevel then
						if myLevel >= enemyLvl then
							local score = (enemyLvl * 1000) - dist
							if score > bestScore then
								bestScore = score
								bestEnemy = enemy
							end
						end
					else
						local score = -dist
						if score > bestScore then
							bestScore = score
							bestEnemy = enemy
						end
					end
				end
			end
		end
	end

	return bestEnemy
end

local function equipWeaponIfNeeded(char, hum)
	if not Config.AutoEquipTool or not char then return end
	if char:FindFirstChildOfClass("Tool") then return end

	local backpack = player:FindFirstChildOfClass("Backpack")
	if not backpack then return end

	for _, item in ipairs(backpack:GetChildren()) do
		if item:IsA("Tool") then
			if hum then
				local ok = pcall(function()
					hum:EquipTool(item)
				end)
				if ok and item.Parent == char then
					break
				end
			end
			pcall(function()
				item.Parent = char
			end)
			break
		end
	end
end

local function moveToEnemy(enemy)
	local char, _, myRoot = getCharacterParts()
	local targetRoot = getEnemyRoot(enemy)
	if not (char and myRoot and targetRoot) then return false end

	return pcall(function()
		local offset = CFrame.new(0, Config.HeightOffset, Config.DistanceBehind)
		local targetCFrame = targetRoot.CFrame * offset
		local lookAtCFrame = CFrame.lookAt(targetCFrame.Position, targetRoot.Position)
		if (myRoot.Position - lookAtCFrame.Position).Magnitude > 1.5 then
			myRoot.CFrame = lookAtCFrame
		end
	end)
end

local function attackEnemy(enemy)
	local char, hum, _ = getCharacterParts()
	if not char or not isEnemyAlive(enemy) then return end

	equipWeaponIfNeeded(char, hum)
	local tool = char:FindFirstChildOfClass("Tool")
	if tool then
		pcall(function()
			tool:Activate()
		end)
	end
end

-- 4. UI Setup
local okWin, Window = pcall(function()
	return Library:CreateWindow({
		Title = "Blox Fruits | Delta Hub",
		SubTitle = "Enemies Folder Mode"
	})
end)

if not okWin or not Window then
	warn("[Delta Hub] Failed to create UI Window")
	return
end

local function createTabSafe(name)
	local okTab, tab = pcall(function()
		return Window:CreateTab(name)
	end)
	if okTab and tab then
		return tab
	end
	return nil
end

local Main = createTabSafe("Main")
local Boss = createTabSafe("Bosses")
local Settings = createTabSafe("Settings")

local function createToggleSafe(tab, opts)
	if not tab then return end
	local ok = pcall(function()
		tab:CreateToggle({
			Name = opts.Name,
			Default = opts.Default,
			Callback = opts.Callback
		})
	end)
	if not ok then
		pcall(function()
			tab:CreateToggle(opts.Name, opts.Default, opts.Callback)
		end)
	end
end

createToggleSafe(Main, {
	Name = "Auto Farm",
	Default = false,
	Callback = function(value)
		Config.AutoFarm = not not value
		if Config.AutoFarm then
			Runtime.BossFightActive = false
		end
		print("[Delta Hub] Auto Farm:", Config.AutoFarm)
	end
})

createToggleSafe(Main, {
	Name = "Auto Level",
	Default = false,
	Callback = function(value)
		Config.AutoLevel = not not value
		print("[Delta Hub] Auto Level:", Config.AutoLevel)
	end
})

createToggleSafe(Main, {
	Name = "Auto Equip Weapon",
	Default = Config.AutoEquipTool,
	Callback = function(value)
		Config.AutoEquipTool = not not value
	end
})

if Boss then
	pcall(function()
		Boss:CreateDropdown({
			Name = "Select Boss",
			Options = BossList,
			Default = Config.SelectedBoss,
			Callback = function(value)
				if type(value) == "string" then
					Config.SelectedBoss = value
					print("[Delta Hub] Selected Boss:", value)
				end
			end
		})
	end)

	pcall(function()
		Boss:CreateButton({
			Name = "Boss Fight",
			Callback = function()
				local boss = findTarget(Config.SelectedBoss)
				if not boss then
					warn("[Delta Hub] Boss not found in Enemies:", Config.SelectedBoss)
					return
				end
				Config.AutoFarm = false
				Runtime.BossFightActive = true
				if moveToEnemy(boss) then
					attackEnemy(boss)
				end
			end
		})
	end)
end

createToggleSafe(Settings, {
	Name = "UI Theme",
	Default = Config.UITheme,
	Callback = function(value)
		Config.UITheme = not not value
		if type(Library.SetTheme) == "function" then
			pcall(function()
				Library:SetTheme(Config.UITheme and "Dark" or "Light")
			end)
		end
	end
})

-- 5. Character Lifecycle
trackConnection(player.CharacterAdded:Connect(function()
	Runtime.BossFightActive = false
end))

-- 6. Main Farm & Boss Loops
local farmThread = task.spawn(function()
	while Runtime.Running do
		if Config.AutoFarm and not Runtime.BossFightActive then
			local _, _, myRoot = getCharacterParts()
			if myRoot then
				local target = findTarget(nil)
				if target and moveToEnemy(target) then
					attackEnemy(target)
				end
			end
			task.wait(Config.AttackDelay)
		else
			task.wait(0.25)
		end
	end
end)

local bossThread = task.spawn(function()
	while Runtime.Running do
		if Runtime.BossFightActive then
			local boss = findTarget(Config.SelectedBoss)
			if not boss or not isEnemyAlive(boss) then
				Runtime.BossFightActive = false
				task.wait(0.25)
			else
				if moveToEnemy(boss) then
					attackEnemy(boss)
				end
				task.wait(Config.AttackDelay)
			end
		else
			task.wait(0.25)
		end
	end
end)

local function cleanup()
	if Runtime.Cleaned then return end
	Runtime.Cleaned = true
	Runtime.Running = false
	Runtime.BossFightActive = false
	Config.AutoFarm = false

	pcall(function()
		task.cancel(farmThread)
	end)
	pcall(function()
		task.cancel(bossThread)
	end)

	for _, conn in ipairs(Runtime.Connections) do
		pcall(function()
			conn:Disconnect()
		end)
	end
	table.clear(Runtime.Connections)
end

if getgenv then
	getgenv().DeltaBloxFarmCleanup = cleanup
end

print("[Delta Hub] Enemies Folder Script Loaded")
