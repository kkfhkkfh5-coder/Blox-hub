-- Delta Hub | Blox Fruits Enemies Folder Client Script (Delta Ready + Fallback GUI)
local Players = game:GetService("Players")
local player = Players.LocalPlayer

if getgenv and type(getgenv().DeltaBloxFarmCleanup) == "function" then
	pcall(getgenv().DeltaBloxFarmCleanup)
end

-- 1. Configuration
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
	Connections = {},
	FallbackGui = nil
}

local function trackConnection(conn)
	if conn then
		table.insert(Runtime.Connections, conn)
	end
	return conn
end

-- 2. Character & Enemies Helpers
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
	local enemies = workspace:FindFirstChild("Enemies")
	if enemies then
		return enemies
	end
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

local function startBossFight()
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

-- 3. UI Library Loader (with safe fallback)
local function loadLibrary()
	local httpGet = (type(game) == "userdata" and type(game.HttpGet) == "function")
		and function(u) return game:HttpGet(u) end
		or nil
	local compile = (type(loadstring) == "function") and loadstring or nil

	if not httpGet or not compile then
		warn("[Delta Hub] HttpGet or loadstring unavailable")
		return nil
	end

	local urls = {
		"https://raw.githubusercontent.com/x2neptunedev/Delta-UI/main/Library.lua",
	}

	for _, url in ipairs(urls) do
		local ok, lib = pcall(function()
			local source = httpGet(url)
			if type(source) ~= "string" or #source == 0 then
				error("Empty UI Library response")
			end
			local trimmed = source:match("^%s*(.-)%s*$") or ""
			if trimmed:sub(1, 1) == "<" or trimmed:lower():find("<!doctype html", 1, true) then
				error("HTML response instead of Lua")
			end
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
	end

	return nil
end

local function createFallbackGUI()
	local playerGui = player:FindFirstChildOfClass("PlayerGui") or player:WaitForChild("PlayerGui", 10)
	if not playerGui then
		warn("[Delta Hub] PlayerGui not found for fallback UI")
		return
	end

	local oldGui = playerGui:FindFirstChild("DeltaHubFallbackGui")
	if oldGui then
		oldGui:Destroy()
	end

	local gui = Instance.new("ScreenGui")
	gui.Name = "DeltaHubFallbackGui"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = playerGui
	Runtime.FallbackGui = gui

	local frame = Instance.new("Frame")
	frame.Size = UDim2.new(0, 240, 0, 225)
	frame.Position = UDim2.new(0, 20, 0.5, -112)
	frame.BackgroundColor3 = Color3.fromRGB(22, 24, 30)
	frame.BorderSizePixel = 0
	frame.Active = true
	frame.Draggable = true
	frame.Parent = gui

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = frame

	local title = Instance.new("TextLabel")
	title.Size = UDim2.new(1, -40, 0, 34)
	title.Position = UDim2.new(0, 10, 0, 4)
	title.BackgroundTransparency = 1
	title.Text = "Delta Hub (Fallback)"
	title.TextColor3 = Color3.fromRGB(255, 255, 255)
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.Font = Enum.Font.GothamBold
	title.TextSize = 14
	title.Parent = frame

	local closeBtn = Instance.new("TextButton")
	closeBtn.Size = UDim2.new(0, 28, 0, 28)
	closeBtn.Position = UDim2.new(1, -34, 0, 7)
	closeBtn.BackgroundColor3 = Color3.fromRGB(160, 45, 55)
	closeBtn.Text = "X"
	closeBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	closeBtn.Font = Enum.Font.GothamBold
	closeBtn.TextSize = 13
	closeBtn.Parent = frame

	local closeCorner = Instance.new("UICorner")
	closeCorner.CornerRadius = UDim.new(0, 6)
	closeCorner.Parent = closeBtn

	local function makeToggleButton(textPrefix, yPos, initialState, onToggle)
		local btn = Instance.new("TextButton")
		btn.Size = UDim2.new(1, -20, 0, 34)
		btn.Position = UDim2.new(0, 10, 0, yPos)
		btn.BackgroundColor3 = initialState and Color3.fromRGB(45, 130, 85) or Color3.fromRGB(45, 49, 60)
		btn.Text = textPrefix .. ": " .. (initialState and "ON" or "OFF")
		btn.TextColor3 = Color3.fromRGB(255, 255, 255)
		btn.Font = Enum.Font.GothamSemibold
		btn.TextSize = 13
		btn.Parent = frame

		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0, 7)
		c.Parent = btn

		btn.MouseButton1Click:Connect(function()
			local nextState = onToggle()
			btn.Text = textPrefix .. ": " .. (nextState and "ON" or "OFF")
			btn.BackgroundColor3 = nextState and Color3.fromRGB(45, 130, 85) or Color3.fromRGB(45, 49, 60)
		end)
		return btn
	end

	makeToggleButton("Auto Farm", 46, Config.AutoFarm, function()
		Config.AutoFarm = not Config.AutoFarm
		if Config.AutoFarm then
			Runtime.BossFightActive = false
		end
		return Config.AutoFarm
	end)

	makeToggleButton("Auto Level", 88, Config.AutoLevel, function()
		Config.AutoLevel = not Config.AutoLevel
		return Config.AutoLevel
	end)

	makeToggleButton("Auto Equip", 130, Config.AutoEquipTool, function()
		Config.AutoEquipTool = not Config.AutoEquipTool
		return Config.AutoEquipTool
	end)

	local bossBtn = Instance.new("TextButton")
	bossBtn.Size = UDim2.new(1, -20, 0, 34)
	bossBtn.Position = UDim2.new(0, 10, 0, 172)
	bossBtn.BackgroundColor3 = Color3.fromRGB(65, 95, 175)
	bossBtn.Text = "Boss Fight (" .. Config.SelectedBoss .. ")"
	bossBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	bossBtn.Font = Enum.Font.GothamSemibold
	bossBtn.TextSize = 12
	bossBtn.Parent = frame

	local bossCorner = Instance.new("UICorner")
	bossCorner.CornerRadius = UDim.new(0, 7)
	bossCorner.Parent = bossBtn

	bossBtn.MouseButton1Click:Connect(function()
		startBossFight()
	end)

	closeBtn.MouseButton1Click:Connect(function()
		gui.Enabled = false
	end)
end

-- 4. UI Setup
local Library = loadLibrary()
local Window = nil

if Library then
	local okWin, win = pcall(function()
		return Library:CreateWindow({
			Title = "Blox Fruits | Delta Hub",
			SubTitle = "Enemies Folder Mode"
		})
	end)
	if okWin and win then
		Window = win
	end
end

if Window then
	local function createTabSafe(name)
		local okTab, tab = pcall(function()
			return Window:CreateTab(name)
		end)
		return (okTab and tab) and tab or nil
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
					startBossFight()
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
else
	warn("[Delta Hub] Using fallback built-in GUI")
	task.spawn(createFallbackGUI)
end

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

	if Runtime.FallbackGui then
		pcall(function()
			Runtime.FallbackGui:Destroy()
		end)
		Runtime.FallbackGui = nil
	end
end

if getgenv then
	getgenv().DeltaBloxFarmCleanup = cleanup
end

print("[Delta Hub] Enemies Folder Script Loaded")
