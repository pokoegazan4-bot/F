--[[
    Touch Fling + Shoot Murderer Script
    Для Murder Mystery 2 - убивает мардера, если вы шериф с пистолетом
    Исправленная версия без багов
]]

-- НАСТРОЙКИ FLING
local FLING_POWER = 50000
local FLING_DIRECTION = Vector3.new(0, 1, 0)
local RANDOM_DIRECTION = true
local RANDOM_POWER_MIN = 30000
local RANDOM_POWER_MAX = 100000

-- Сервисы
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local LocalPlayer = Players.LocalPlayer

-- Переменные GUI
local screenGui = nil
local mainFrame = nil
local shootButton = nil
local iconButton = nil
local isGuiOpen = true

-- Функция подбрасывания
local function flingTarget(target)
    local character = target
    if target:IsA("BasePart") then
        local model = target.Parent
        if model and model:FindFirstChild("Humanoid") then
            character = model
        end
    elseif target:IsA("Model") and target:FindFirstChild("Humanoid") then
        character = target
    else
        return
    end

    local humanoid = character:FindFirstChild("Humanoid")
    local rootPart = character:FindFirstChild("HumanoidRootPart") or character:FindFirstChild("Torso")
    if not (humanoid and rootPart) then return end

    if rootPart:FindFirstChild("BodyVelocity") then rootPart.BodyVelocity:Destroy() end
    if rootPart:FindFirstChild("BodyGyro") then rootPart.BodyGyro:Destroy() end

    local power = FLING_POWER
    local direction = FLING_DIRECTION
    if RANDOM_DIRECTION then
        power = math.random(RANDOM_POWER_MIN, RANDOM_POWER_MAX)
        direction = Vector3.new(math.random(-100,100)/100, math.random(50,100)/100, math.random(-100,100)/100).Unit
    end

    local bodyVelocity = Instance.new("BodyVelocity")
    bodyVelocity.MaxForce = Vector3.new(1,1,1) * power * 100
    bodyVelocity.Velocity = direction * power
    bodyVelocity.P = power * 10
    bodyVelocity.Parent = rootPart

    local bodyGyro = Instance.new("BodyGyro")
    bodyGyro.MaxTorque = Vector3.new(1,1,1) * power * 10
    bodyGyro.CFrame = rootPart.CFrame * CFrame.Angles(math.random(), math.random(), math.random())
    bodyGyro.P = 3000
    bodyGyro.Parent = rootPart

    task.delay(0.5, function()
        if bodyVelocity then bodyVelocity:Destroy() end
        if bodyGyro then bodyGyro:Destroy() end
    end)
end

-- Подключение касаний
local function connectTouchEvents(part)
    if part:IsA("BasePart") and not part:GetAttribute("FlingConnected") then
        part:SetAttribute("FlingConnected", true)
        part.Touched:Connect(function(hit)
            if hit and hit.Parent then
                local player = Players:GetPlayerFromCharacter(hit.Parent)
                if player and player ~= LocalPlayer then
                    flingTarget(hit.Parent)
                end
            end
        end)
    end
end

for _, obj in pairs(workspace:GetDescendants()) do connectTouchEvents(obj) end
workspace.DescendantAdded:Connect(connectTouchEvents)

-- Команды
function flingPlayer(playerName)
    for _, player in pairs(Players:GetPlayers()) do
        if player.Name:find(playerName) and player.Character then
            flingTarget(player.Character)
            return true
        end
    end
    return false
end

function flingAllPlayers()
    for _, player in pairs(Players:GetPlayers()) do
        if player ~= LocalPlayer and player.Character then
            flingTarget(player.Character)
        end
    end
end

-- ============================================
-- ФУНКЦИЯ ПОИСКА МАРДЕРА
-- ============================================
local function findMurderer()
    -- Ищем мардера разными способами
    for _, player in pairs(Players:GetPlayers()) do
        if player ~= LocalPlayer and player.Character then
            -- Способ 1: Через leaderstats
            local leaderstats = player:FindFirstChild("leaderstats")
            if leaderstats then
                local role = leaderstats:FindFirstChild("Role")
                if role and role.Value == "Murderer" then
                    return player
                end
            end
            
            -- Способ 2: Через PlayerGui (некоторые версии MM2)
            local playerGui = player:FindFirstChild("PlayerGui")
            if playerGui then
                local roleGui = playerGui:FindFirstChild("Role") or playerGui:FindFirstChild("MurdererGui")
                if roleGui then
                    return player
                end
            end
            
            -- Способ 3: Проверка по имени (резервный)
            if player.Name:lower():find("murderer") then
                return player
            end
        end
    end
    return nil
end

-- ============================================
-- ФУНКЦИЯ ПРОВЕРКИ НАЛИЧИЯ ПИСТОЛЕТА
-- ============================================
local function hasGun()
    local character = LocalPlayer.Character
    if not character then return false end
    
    -- Проверяем разные возможные названия оружия
    local gunNames = {"Pistol", "Gun", "Revolver", "SheriffGun", "Handgun", "Weapon"}
    
    for _, gunName in ipairs(gunNames) do
        -- Проверка в персонаже
        if character:FindFirstChild(gunName) then
            return true
        end
        
        -- Проверка в рюкзаке
        if LocalPlayer.Backpack:FindFirstChild(gunName) then
            return true
        end
    end
    
    -- Проверка всех Tool в персонаже
    for _, child in pairs(character:GetChildren()) do
        if child:IsA("Tool") then
            return true
        end
    end
    
    return false
end

-- ============================================
-- ФУНКЦИЯ ПРОВЕРКИ ВИДИМОСТИ
-- ============================================
local function isTargetVisible(targetCharacter)
    local myCharacter = LocalPlayer.Character
    if not myCharacter then return false end
    
    local myHead = myCharacter:FindFirstChild("Head")
    local targetHead = targetCharacter:FindFirstChild("Head")
    
    if not (myHead and targetHead) then return false end
    
    -- Проверка расстояния
    local distance = (myHead.Position - targetHead.Position).Magnitude
    if distance > 200 then return false end
    
    -- Raycast проверка прямой видимости
    local rayOrigin = myHead.Position
    local rayDirection = (targetHead.Position - myHead.Position).Unit * distance
    
    local raycastParams = RaycastParams.new()
    raycastParams.FilterDescendantsInstances = {myCharacter}
    raycastParams.FilterType = Enum.RaycastFilterType.Blacklist
    
    local raycastResult = workspace:Raycast(rayOrigin, rayDirection, raycastParams)
    
    if raycastResult and raycastResult.Instance then
        -- Проверяем, является ли то, во что мы попали, частью цели
        if raycastResult.Instance:IsDescendantOf(targetCharacter) then
            return true
        else
            return false
        end
    end
    
    return false
end

-- ============================================
-- ФУНКЦИЯ УБИЙСТВА МАРДЕРА
-- ============================================
local function shootMurderer()
    local character = LocalPlayer.Character
    if not character then
        warn("У вас нет персонажа!")
        return
    end

    -- Проверка наличия оружия
    if not hasGun() then
        warn("У вас нет оружия! Возьмите пистолет.")
        return
    end

    -- Поиск мардера
    local murderer = findMurderer()
    if not murderer or not murderer.Character then
        warn("Мардер не найден!")
        return
    end

    local murdererChar = murderer.Character
    local murdererHumanoid = murdererChar:FindFirstChild("Humanoid")
    if not murdererHumanoid then
        warn("Humanoid мардера не найден!")
        return
    end

    -- Проверка здоровья
    if murdererHumanoid.Health <= 0 then
        warn("Мардер уже мёртв!")
        return
    end

    -- Проверка видимости
    if not isTargetVisible(murdererChar) then
        warn("Мардер не виден! Нет прямой линии видимости.")
        return
    end

    -- Симуляция выстрела
    print("Стреляем в мардера: " .. murderer.Name)
    
    -- Эффект выстрела (опционально)
    local myHead = character:FindFirstChild("Head")
    local targetHead = murdererChar:FindFirstChild("Head")
    if myHead and targetHead then
        -- Создаем луч
        local beam = Instance.new("Beam")
        beam.Attachment0 = Instance.new("Attachment")
        beam.Attachment1 = Instance.new("Attachment")
        beam.Attachment0.Parent = myHead
        beam.Attachment1.Parent = targetHead
        beam.Color = ColorSequence.new(Color3.fromRGB(255, 255, 0))
        beam.Width0 = 0.5
        beam.Width1 = 0.5
        beam.Parent = workspace
        game.Debris:AddItem(beam, 0.1)
    end

    -- Убиваем мардера
    murdererHumanoid.Health = 0
    print("Мардер " .. murderer.Name .. " убит!")
end

-- ============================================
-- СОЗДАНИЕ ИНТЕРФЕЙСА
-- ============================================
local function createShootButton()
    if shootButton then shootButton:Destroy() end
    
    shootButton = Instance.new("TextButton")
    shootButton.Name = "ShootButton"
    shootButton.Size = UDim2.new(0, 200, 0, 50)
    shootButton.Position = UDim2.new(0.5, -100, 0.7, 0)
    shootButton.BackgroundColor3 = Color3.fromRGB(255, 50, 50)
    shootButton.TextColor3 = Color3.fromRGB(255, 255, 255)
    shootButton.Text = "SHOOT MURDERER"
    shootButton.Font = Enum.Font.SourceSansBold
    shootButton.TextSize = 18
    shootButton.BorderSizePixel = 0
    shootButton.ZIndex = 10
    shootButton.Parent = screenGui
    
    -- Делаем кнопку перетаскиваемой
    local dragging = false
    local dragStart = nil
    local startPos = nil
    
    shootButton.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 then
            dragging = true
            dragStart = input.Position
            startPos = shootButton.Position
        elseif input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            dragStart = input.Position
            startPos = shootButton.Position
        end
    end)
    
    shootButton.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or 
           input.UserInputType == Enum.UserInputType.Touch then
            if not dragging then
                -- Если не двигали - значит клик
                shootMurderer()
            end
            dragging = false
        end
    end)
    
    UserInputService.InputChanged:Connect(function(input)
        if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or 
                        input.UserInputType == Enum.UserInputType.Touch) then
            local delta = input.Position - dragStart
            shootButton.Position = UDim2.new(
                startPos.X.Scale, startPos.X.Offset + delta.X,
                startPos.Y.Scale, startPos.Y.Offset + delta.Y
            )
        end
    end)
    
    -- Анимация при появлении
    shootButton.BackgroundTransparency = 1
    local tweenInfo = TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
    local tween = game:GetService("TweenService"):Create(shootButton, tweenInfo, {BackgroundTransparency = 0})
    tween:Play()
end

local function removeShootButton()
    if shootButton then
        shootButton:Destroy()
        shootButton = nil
    end
end

local function createMainGui()
    if screenGui then
        screenGui:Destroy()
    end
    
    screenGui = Instance.new("ScreenGui")
    screenGui.Name = "MurderScriptGui"
    screenGui.ResetOnSpawn = false
    screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    screenGui.Parent = game:GetService("CoreGui")
    
    -- Основной фрейм
    mainFrame = Instance.new("Frame")
    mainFrame.Name = "MainFrame"
    mainFrame.Size = UDim2.new(0, 250, 0, 280)
    mainFrame.Position = UDim2.new(0.5, -125, 0.5, -140)
    mainFrame.BackgroundColor3 = Color3.fromRGB(35, 35, 45)
    mainFrame.BorderSizePixel = 0
    mainFrame.ZIndex = 5
    mainFrame.Parent = screenGui
    
    -- Скругление углов
    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 8)
    corner.Parent = mainFrame
    
    -- Тень
    local shadow = Instance.new("ImageLabel")
    shadow.Size = UDim2.new(1, 20, 1, 20)
    shadow.Position = UDim2.new(0, -10, 0, -10)
    shadow.BackgroundTransparency = 1
    shadow.Image = "rbxassetid://6014261993"
    shadow.ImageColor3 = Color3.fromRGB(0, 0, 0)
    shadow.ImageTransparency = 0.5
    shadow.ScaleType = Enum.ScaleType.Slice
    shadow.SliceCenter = Rect.new(49, 49, 49, 49)
    shadow.ZIndex = 4
    shadow.Parent = mainFrame
    
    -- Заголовок
    local titleBar = Instance.new("Frame")
    titleBar.Size = UDim2.new(1, 0, 0, 40)
    titleBar.BackgroundColor3 = Color3.fromRGB(45, 45, 55)
    titleBar.BorderSizePixel = 0
    titleBar.ZIndex = 6
    titleBar.Parent = mainFrame
    
    local titleCorner = Instance.new("UICorner")
    titleCorner.CornerRadius = UDim.new(0, 8)
    titleCorner.Parent = titleBar
    
    local title = Instance.new("TextLabel")
    title.Size = UDim2.new(1, -40, 1, 0)
    title.Position = UDim2.new(0, 10, 0, 0)
    title.BackgroundTransparency = 1
    title.TextColor3 = Color3.fromRGB(255, 255, 255)
    title.Text = "Murder Script v2.0"
    title.Font = Enum.Font.SourceSansBold
    title.TextSize = 16
    title.TextXAlignment = Enum.TextXAlignment.Left
    title.ZIndex = 7
    title.Parent = titleBar
    
    -- Кнопка закрытия
    local closeButton = Instance.new("TextButton")
    closeButton.Size = UDim2.new(0, 30, 0, 30)
    closeButton.Position = UDim2.new(1, -35, 0, 5)
    closeButton.BackgroundColor3 = Color3.fromRGB(255, 80, 80)
    closeButton.TextColor3 = Color3.fromRGB(255, 255, 255)
    closeButton.Text = "X"
    closeButton.Font = Enum.Font.SourceSansBold
    closeButton.TextSize = 16
    closeButton.ZIndex = 8
    closeButton.Parent = titleBar
    
    local closeCorner = Instance.new("UICorner")
    closeCorner.CornerRadius = UDim.new(1, 0)
    closeCorner.Parent = closeButton
    
    closeButton.MouseButton1Click:Connect(function()
        hideGui()
    end)
    
    -- Контент
    local contentY = 50
    
    -- Статус
    local statusLabel = Instance.new("TextLabel")
    statusLabel.Name = "StatusLabel"
    statusLabel.Size = UDim2.new(0.9, 0, 0, 25)
    statusLabel.Position = UDim2.new(0.05, 0, 0, contentY)
    statusLabel.BackgroundTransparency = 1
    statusLabel.TextColor3 = Color3.fromRGB(200, 200, 200)
    statusLabel.Text = "Status: Ready"
    statusLabel.Font = Enum.Font.SourceSans
    statusLabel.TextSize = 14
    statusLabel.TextXAlignment = Enum.TextXAlignment.Left
    statusLabel.ZIndex = 6
    statusLabel.Parent = mainFrame
    
    contentY = contentY + 35
    
    -- Кнопка Fling All
    local flingAllBtn = Instance.new("TextButton")
    flingAllBtn.Size = UDim2.new(0.9, 0, 0, 35)
    flingAllBtn.Position = UDim2.new(0.05, 0, 0, contentY)
    flingAllBtn.BackgroundColor3 = Color3.fromRGB(65, 130, 225)
    flingAllBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
    flingAllBtn.Text = "FLING ALL PLAYERS"
    flingAllBtn.Font = Enum.Font.SourceSansBold
    flingAllBtn.TextSize = 14
    flingAllBtn.ZIndex = 6
    flingAllBtn.Parent = mainFrame
    
    local flingCorner = Instance.new("UICorner")
    flingCorner.CornerRadius = UDim.new(0, 5)
    flingCorner.Parent = flingAllBtn
    
    flingAllBtn.MouseButton1Click:Connect(function()
        flingAllPlayers()
        updateStatus("Flinging all players...")
    end)
    
    contentY = contentY + 45
    
    -- Переключатель Random Direction
    local randomToggle = Instance.new("TextButton")
    randomToggle.Name = "RandomToggle"
    randomToggle.Size = UDim2.new(0.9, 0, 0, 35)
    randomToggle.Position = UDim2.new(0.05, 0, 0, contentY)
    randomToggle.BackgroundColor3 = Color3.fromRGB(50, 180, 50)
    randomToggle.TextColor3 = Color3.fromRGB(255, 255, 255)
    randomToggle.Text = "RANDOM DIRECTION: ON"
    randomToggle.Font = Enum.Font.SourceSansBold
    randomToggle.TextSize = 14
    randomToggle.ZIndex = 6
    randomToggle.Parent = mainFrame
    
    local randomCorner = Instance.new("UICorner")
    randomCorner.CornerRadius = UDim.new(0, 5)
    randomCorner.Parent = randomToggle
    
    randomToggle.MouseButton1Click:Connect(function()
        RANDOM_DIRECTION = not RANDOM_DIRECTION
        if RANDOM_DIRECTION then
            randomToggle.BackgroundColor3 = Color3.fromRGB(50, 180, 50)
            randomToggle.Text = "RANDOM DIRECTION: ON"
        else
            randomToggle.BackgroundColor3 = Color3.fromRGB(180, 50, 50)
            randomToggle.Text = "RANDOM DIRECTION: OFF"
        end
    end)
    
    contentY = contentY + 45
    
    -- Кнопка поиска мардера
    local findMurdererBtn = Instance.new("TextButton")
    findMurdererBtn.Size = UDim2.new(0.9, 0, 0, 35)
    findMurdererBtn.Position = UDim2.new(0.05, 0, 0, contentY)
    findMurdererBtn.BackgroundColor3 = Color3.fromRGB(220, 150, 30)
    findMurdererBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
    findMurdererBtn.Text = "FIND MURDERER"
    findMurdererBtn.Font = Enum.Font.SourceSansBold
    findMurdererBtn.TextSize = 14
    findMurdererBtn.ZIndex = 6
    findMurdererBtn.Parent = mainFrame
    
    local findCorner = Instance.new("UICorner")
    findCorner.CornerRadius = UDim.new(0, 5)
    findCorner.Parent = findMurdererBtn
    
    findMurdererBtn.MouseButton1Click:Connect(function()
        local murderer = findMurderer()
        if murderer then
            updateStatus("Murderer found: " .. murderer.Name)
            -- Подсветка мардера
            if murderer.Character then
                local highlight = Instance.new("Highlight")
                highlight.FillColor = Color3.fromRGB(255, 0, 0)
                highlight.OutlineColor = Color3.fromRGB(255, 255, 255)
                highlight.FillTransparency = 0.5
                highlight.Parent = murderer.Character
                game.Debris:AddItem(highlight, 3)
            end
        else
            updateStatus("Murderer not found!")
        end
    end)
    
    contentY = contentY + 45
    
    -- Кнопка Shoot Murderer
    local shootBtn = Instance.new("TextButton")
    shootBtn.Size = UDim2.new(0.9, 0, 0, 45)
    shootBtn.Position = UDim2.new(0.05, 0, 0, contentY)
    shootBtn.BackgroundColor3 = Color3.fromRGB(255, 50, 50)
    shootBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
    shootBtn.Text = "SHOOT MURDERER"
    shootBtn.Font = Enum.Font.SourceSansBold
    shootBtn.TextSize = 16
    shootBtn.ZIndex = 6
    shootBtn.Parent = mainFrame
    
    local shootCorner = Instance.new("UICorner")
    shootCorner.CornerRadius = UDim.new(0, 5)
    shootCorner.Parent = shootBtn
    
    shootBtn.MouseButton1Click:Connect(function()
        if not hasGun() then
            updateStatus("No weapon! Pick up a gun first.")
            return
        end
        
        local murderer = findMurderer()
        if not murderer then
            updateStatus("Murderer not found!")
            return
        end
        
        updateStatus("Shooting " .. murderer.Name + "...")
        
        -- Показываем большую кнопку для стрельбы
        showGui()
        createShootButton()
        
        wait(0.5)
        updateStatus("Press SHOOT button to kill murderer")
    end)
    
    -- Перетаскивание окна
    local dragging = false
    local dragStart = nil
    local startPos = nil
    
    titleBar.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 then
            dragging = true
            dragStart = input.Position
            startPos = mainFrame.Position
            input.Changed:Connect(function()
                if input.UserInputState == Enum.UserInputState.End then
                    dragging = false
                end
            end)
        end
    end)
    
    UserInputService.InputChanged:Connect(function(input)
        if dragging and input.UserInputType == Enum.UserInputType.MouseMovement then
            local delta = input.Position - dragStart
            mainFrame.Position = UDim2.new(
                startPos.X.Scale, startPos.X.Offset + delta.X,
                startPos.Y.Scale, startPos.Y.Offset + delta.Y
            )
        end
    end)
end

local function createIconButton()
    if iconButton then iconButton:Destroy() end
    
    iconButton = Instance.new("ImageButton")
    iconButton.Name = "IconButton"
    iconButton.Size = UDim2.new(0, 50, 0, 50)
    iconButton.Position = UDim2.new(0, 10, 0, 10)
    iconButton.BackgroundColor3 = Color3.fromRGB(35, 35, 45)
    iconButton.BorderSizePixel = 0
    iconButton.ZIndex = 10
    iconButton.Image = "rbxassetid://6031060921" -- Иконка прицела
    iconButton.Parent = screenGui
    
    local iconCorner = Instance.new("UICorner")
    iconCorner.CornerRadius = UDim.new(1, 0)
    iconCorner.Parent = iconButton
    
    iconButton.MouseButton1Click:Connect(function()
        showGui()
    end)
    
    -- Делаем иконку перетаскиваемой
    local dragging = false
    local dragStart = nil
    local startPos = nil
    
    iconButton.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 then
            dragging = true
            dragStart = input.Position
            startPos = iconButton.Position
        end
    end)
    
    iconButton.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 then
            if not dragging then
                showGui()
            end
            dragging = false
        end
    end)
    
    UserInputService.InputChanged:Connect(function(input)
        if dragging and input.UserInputType == Enum.UserInputType.MouseMovement then
            local delta = input.Position - dragStart
            iconButton.Position = UDim2.new(
                startPos.X.Scale, startPos.X.Offset + delta.X,
                startPos.Y.Scale, startPos.Y.Offset + delta.Y
            )
        end
    end)
end

-- Функции управления GUI
function showGui()
    if mainFrame then
        mainFrame.Visible = true
    end
    if iconButton then
        iconButton.Visible = false
    end
    if screenGui then
        screenGui.Enabled = true
    end
    isGuiOpen = true
end

function hideGui()
    if mainFrame then
        mainFrame.Visible = false
    end
    if not iconButton then
        createIconButton()
    end
    if iconButton then
        iconButton.Visible = true
    end
    isGuiOpen = false
end

function updateStatus(message)
    if mainFrame then
        local statusLabel = mainFrame:FindFirstChild("StatusLabel")
        if statusLabel then
            statusLabel.Text = "Status: " .. message
            -- Мигание статуса
            spawn(function()
                statusLabel.TextColor3 = Color3.fromRGB(255, 255, 0)
                wait(2)
                statusLabel.TextColor3 = Color3.fromRGB(200, 200, 200)
            end)
        end
    end
end

-- ============================================
-- ИНИЦИАЛИЗАЦИЯ
-- ============================================
local function initialize()
    createMainGui()
    showGui()
    
    -- Проверка при загрузке персонажа
    if LocalPlayer.Character then
        updateStatus("Character loaded")
    end
    
    LocalPlayer.CharacterAdded:Connect(function(character)
        updateStatus("Character respawned")
        wait(1)
    end)
    
    -- Автоматическая проверка оружия
    spawn(function()
        while true do
            wait(2)
            if hasGun() then
                updateStatus("Weapon detected - Ready to shoot")
            else
                updateStatus("Waiting for weapon...")
            end
        end
    end)
end

-- Запуск скрипта
initialize()

print("Touch Fling + Shoot Murderer Script v2.0 Loaded!")
print("Commands: flingPlayer('name'), flingAllPlayers(), shootMurderer()")
print("GUI: Click X to minimize to icon, click icon to restore")
