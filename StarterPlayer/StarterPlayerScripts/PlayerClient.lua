local Players = game:GetService('Players')
local RunService = game:GetService('RunService')
local UserInputService = game:GetService('UserInputService')
local StarterGui = game:GetService('StarterGui')
local ReplicatedStorage = game:GetService('ReplicatedStorage')

local Config = require(ReplicatedStorage:WaitForChild('Config'))
local remotes = ReplicatedStorage:WaitForChild('Remotes')
local positionEvent = remotes:WaitForChild('Position')
local buyEvent = remotes:WaitForChild('BuyClone')
local resetEvent = remotes:WaitForChild('Reset')

local player = Players.LocalPlayer
local leaderstats = player:WaitForChild('leaderstats')
local avatar = workspace:WaitForChild('Avatar_' .. player.UserId)
local camera = workspace.CurrentCamera

pcall(function()
    StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, false)
end)

camera.CameraType = Enum.CameraType.Scriptable

local keyLeft = false
local keyRight = false
local touchLeft = false
local touchRight = false
local jumpQueued = false

local spawnPosition = Vector3.new(Config.SpawnX, Config.SpawnY, 0)
local position = spawnPosition
local velocity = Vector3.zero
local jumpsLeft = Config.BaseJumps

local function respawn()
    position = spawnPosition
    velocity = Vector3.zero
    jumpsLeft = Config.BaseJumps
end

local function simulate(dt)
    if jumpQueued then
        jumpQueued = false
        if jumpsLeft > 0 then
            velocity = Vector3.new(velocity.X, Config.JumpPower, 0)
            jumpsLeft -= 1
        end
    end
    local direction = 0
    if keyLeft or touchLeft then
        direction -= 1
    end
    if keyRight or touchRight then
        direction += 1
    end
    velocity = Vector3.new(direction * Config.MoveSpeed, velocity.Y - Config.Gravity * dt, 0)
    local nextPosition = position + velocity * dt
    local feetBefore = position.Y - Config.HalfHeight
    local feetAfter = nextPosition.Y - Config.HalfHeight
    if velocity.Y <= 0 then
        for _, platform in ipairs(Config.Platforms) do
            local top = platform.y + Config.PlatformThickness / 2
            local halfWidth = platform.w / 2 + Config.HalfWidth
            if math.abs(nextPosition.X - platform.x) <= halfWidth and feetBefore >= top - 0.05 and feetAfter <= top then
                nextPosition = Vector3.new(nextPosition.X, top + Config.HalfHeight, 0)
                velocity = Vector3.new(velocity.X, 0, 0)
                jumpsLeft = Config.BaseJumps
                break
            end
        end
    end
    position = nextPosition
end

local function handleKey(input, isDown)
    local code = input.KeyCode
    if code == Enum.KeyCode.A or code == Enum.KeyCode.Left then
        keyLeft = isDown
    elseif code == Enum.KeyCode.D or code == Enum.KeyCode.Right then
        keyRight = isDown
    elseif isDown and (code == Enum.KeyCode.Space or code == Enum.KeyCode.W or code == Enum.KeyCode.Up) then
        jumpQueued = true
    end
end

UserInputService.InputBegan:Connect(function(input, processed)
    if not processed then
        handleKey(input, true)
    end
end)

UserInputService.InputEnded:Connect(function(input)
    handleKey(input, false)
end)

local gui = Instance.new('ScreenGui')
gui.Name = 'ObbyUI'
gui.ResetOnSpawn = false
gui.Parent = player:WaitForChild('PlayerGui')

local function makeButton(name, text, buttonPosition, buttonSize)
    local button = Instance.new('TextButton')
    button.Name = name
    button.Text = text
    button.TextScaled = true
    button.TextColor3 = Color3.new(1, 1, 1)
    button.BackgroundColor3 = Color3.fromRGB(40, 40, 50)
    button.BackgroundTransparency = 0.2
    button.Position = buttonPosition
    button.Size = buttonSize
    button.Parent = gui
    return button
end

local leftButton = makeButton('Left', '<', UDim2.new(0.03, 0, 0.72, 0), UDim2.new(0.13, 0, 0.2, 0))
local rightButton = makeButton('Right', '>', UDim2.new(0.18, 0, 0.72, 0), UDim2.new(0.13, 0, 0.2, 0))
local jumpButton = makeButton('Jump', 'JUMP', UDim2.new(0.82, 0, 0.72, 0), UDim2.new(0.15, 0, 0.2, 0))
local buyButton = makeButton('Buy', 'Buy clone', UDim2.new(0.66, 0, 0.12, 0), UDim2.new(0.31, 0, 0.08, 0))
local resetButton = makeButton('Reset', 'Reset', UDim2.new(0.03, 0, 0.12, 0), UDim2.new(0.14, 0, 0.08, 0))

local hud = Instance.new('TextLabel')
hud.Name = 'Hud'
hud.BackgroundTransparency = 1
hud.TextColor3 = Color3.new(1, 1, 1)
hud.TextScaled = true
hud.TextXAlignment = Enum.TextXAlignment.Left
hud.Position = UDim2.new(0.2, 0, 0.12, 0)
hud.Size = UDim2.new(0.44, 0, 0.08, 0)
hud.Parent = gui

leftButton.MouseButton1Down:Connect(function()
    touchLeft = true
end)
leftButton.MouseButton1Up:Connect(function()
    touchLeft = false
end)
leftButton.MouseLeave:Connect(function()
    touchLeft = false
end)

rightButton.MouseButton1Down:Connect(function()
    touchRight = true
end)
rightButton.MouseButton1Up:Connect(function()
    touchRight = false
end)
rightButton.MouseLeave:Connect(function()
    touchRight = false
end)

jumpButton.MouseButton1Down:Connect(function()
    jumpQueued = true
end)

buyButton.MouseButton1Click:Connect(function()
    buyEvent:FireServer()
end)

resetButton.MouseButton1Click:Connect(function()
    respawn()
    resetEvent:FireServer()
end)

RunService.RenderStepped:Connect(function(dt)
    simulate(math.min(dt, 1 / 30))
    avatar.CFrame = CFrame.new(position)
    avatar.AssemblyLinearVelocity = Vector3.zero
    positionEvent:FireServer(position)
    if position.Y < Config.KillY then
        respawn()
    end
    local lookAt = Vector3.new(position.X, position.Y + 2, 0)
    camera.CFrame = CFrame.lookAt(lookAt + Vector3.new(0, 0, 30), lookAt)
    local bestValue = leaderstats.Best.Value
    local bestText = '--'
    if bestValue > 0 then
        bestText = string.format('%.2fs', bestValue)
    end
    hud.Text = string.format('Best %s   Coins %d   Clones %d', bestText, leaderstats.Coins.Value, leaderstats.Clones.Value)
    buyButton.Text = string.format('Buy clone (%d)', Config.CloneCost(leaderstats.Clones.Value))
end)
