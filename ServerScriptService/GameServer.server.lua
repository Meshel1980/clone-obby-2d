local Players = game:GetService('Players')
local ReplicatedStorage = game:GetService('ReplicatedStorage')
local RunService = game:GetService('RunService')
local ServerStorage = game:GetService('ServerStorage')

local Config = require(ReplicatedStorage:WaitForChild('Config'))
local remotes = ReplicatedStorage:WaitForChild('Remotes')
local positionEvent = remotes:WaitForChild('Position')
local buyEvent = remotes:WaitForChild('BuyClone')
local resetEvent = remotes:WaitForChild('Reset')

local templates = ServerStorage:WaitForChild('Templates')
local avatarTemplate = templates:WaitForChild('AvatarTemplate')
local cloneTemplate = templates:WaitForChild('CloneTemplate')
local clonesFolder = workspace:WaitForChild('Clones')

Players.CharacterAutoLoads = false

local states = {}

local function samplePosition(frames, elapsed)
    local count = #frames
    if count == 1 then
        return frames[1].p
    end
    local low, high = 1, count
    while high - low > 1 do
        local middle = (low + high) // 2
        if frames[middle].t <= elapsed then
            low = middle
        else
            high = middle
        end
    end
    local a, b = frames[low], frames[high]
    local span = b.t - a.t
    local alpha = 0
    if span > 0 then
        alpha = math.clamp((elapsed - a.t) / span, 0, 1)
    end
    return a.p:Lerp(b.p, alpha)
end

local function clearClones(state)
    for _, part in ipairs(state.clones) do
        part:Destroy()
    end
    state.clones = {}
end

local function rebuildClones(player)
    local state = states[player]
    local leaderstats = player:FindFirstChild('leaderstats')
    if not state or not leaderstats then
        return
    end
    clearClones(state)
    local count = leaderstats.Clones.Value
    if not state.ghost or count < 1 then
        return
    end
    state.interval = state.ghost.duration / count
    for index = 1, count do
        local part = cloneTemplate:Clone()
        part.Name = 'Clone_' .. player.UserId .. '_' .. index
        part.Position = Vector3.new(Config.SpawnX, Config.SpawnY, 0)
        part.Parent = clonesFolder
        table.insert(state.clones, part)
    end
end

local function finishRun(player, state, duration)
    state.recording = false
    local leaderstats = player:FindFirstChild('leaderstats')
    if not leaderstats then
        return
    end
    leaderstats.Coins.Value += Config.LapReward
    local best = leaderstats.Best.Value
    if best <= 0 or duration < best then
        leaderstats.Best.Value = duration
        state.ghost = {duration = duration, frames = state.frames}
        rebuildClones(player)
    end
    state.frames = nil
end

positionEvent.OnServerEvent:Connect(function(player, position)
    local state = states[player]
    if not state or typeof(position) ~= 'Vector3' then
        return
    end
    if position.Y < Config.KillY then
        state.recording = false
        state.frames = nil
        state.lastX = position.X
        return
    end
    local now = os.clock()
    if state.recording then
        local elapsed = now - state.startTime
        table.insert(state.frames, {t = elapsed, p = position})
        if state.lastX < Config.FinishLineX and position.X >= Config.FinishLineX then
            finishRun(player, state, elapsed)
        end
    elseif state.lastX < Config.StartLineX and position.X >= Config.StartLineX then
        state.recording = true
        state.startTime = now
        state.frames = {{t = 0, p = position}}
    end
    state.lastX = position.X
end)

buyEvent.OnServerEvent:Connect(function(player)
    local state = states[player]
    local leaderstats = player:FindFirstChild('leaderstats')
    if not state or not leaderstats or not state.ghost then
        return
    end
    local cost = Config.CloneCost(leaderstats.Clones.Value)
    if leaderstats.Coins.Value < cost then
        return
    end
    leaderstats.Coins.Value -= cost
    leaderstats.Clones.Value += 1
    rebuildClones(player)
end)

resetEvent.OnServerEvent:Connect(function(player)
    local state = states[player]
    if not state then
        return
    end
    state.recording = false
    state.frames = nil
    state.lastX = Config.SpawnX
end)

RunService.Heartbeat:Connect(function()
    local now = os.clock()
    for _, state in pairs(states) do
        if state.ghost and #state.clones > 0 then
            local duration = state.ghost.duration
            for index, part in ipairs(state.clones) do
                local elapsed = (now - (index - 1) * state.interval) % duration
                part.Position = samplePosition(state.ghost.frames, elapsed)
            end
        end
    end
end)

local function onPlayerAdded(player)
    local leaderstats = Instance.new('Folder')
    leaderstats.Name = 'leaderstats'
    leaderstats.Parent = player

    local coins = Instance.new('IntValue')
    coins.Name = 'Coins'
    coins.Parent = leaderstats

    local clones = Instance.new('IntValue')
    clones.Name = 'Clones'
    clones.Parent = leaderstats

    local best = Instance.new('NumberValue')
    best.Name = 'Best'
    best.Parent = leaderstats

    local avatar = avatarTemplate:Clone()
    avatar.Name = 'Avatar_' .. player.UserId
    avatar.Position = Vector3.new(Config.SpawnX, Config.SpawnY, 0)
    avatar.Parent = workspace
    avatar:SetNetworkOwner(player)

    states[player] = {
        clones = {},
        ghost = nil,
        interval = 0,
        recording = false,
        frames = nil,
        startTime = 0,
        lastX = Config.SpawnX,
    }
end

local function onPlayerRemoving(player)
    local state = states[player]
    if state then
        clearClones(state)
    end
    local avatar = workspace:FindFirstChild('Avatar_' .. player.UserId)
    if avatar then
        avatar:Destroy()
    end
    states[player] = nil
end

Players.PlayerAdded:Connect(onPlayerAdded)
Players.PlayerRemoving:Connect(onPlayerRemoving)
for _, player in ipairs(Players:GetPlayers()) do
    task.spawn(onPlayerAdded, player)
end
