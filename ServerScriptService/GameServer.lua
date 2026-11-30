local Players = game:GetService('Players')
local DataStoreService = game:GetService('DataStoreService')
local ReplicatedStorage = game:GetService('ReplicatedStorage')
local RunService = game:GetService('RunService')

local Config = require(ReplicatedStorage:WaitForChild('Config'))

-- Build the course from Config so the game does not depend on imported Workspace parts.
local platformFolder = workspace:FindFirstChild('GeneratedPlatforms')
if not platformFolder then
    platformFolder = Instance.new('Folder')
    platformFolder.Name = 'GeneratedPlatforms'
    platformFolder.Parent = workspace
end

for index, platformData in ipairs(Config.Platforms) do
    local platformName = 'Platform' .. index
    local part = workspace:FindFirstChild(platformName) or platformFolder:FindFirstChild(platformName)

    if not part or not part:IsA('BasePart') then
        part = Instance.new('Part')
    end

    part.Name = platformName
    part.Anchored = true
    part.Size = Vector3.new(platformData.w, Config.PlatformThickness, Config.PlatformDepth)
    part.Position = Vector3.new(platformData.x, platformData.y, 0)
    part.Parent = platformFolder
end

Players.CharacterAutoLoads = false

local remotes = Instance.new('Folder')
remotes.Name = 'Remotes'
remotes.Parent = ReplicatedStorage

local positionEvent = Instance.new('UnreliableRemoteEvent')
positionEvent.Name = 'Position'
positionEvent.Parent = remotes

local buyEvent = Instance.new('RemoteEvent')
buyEvent.Name = 'BuyClone'
buyEvent.Parent = remotes

local resetEvent = Instance.new('RemoteEvent')
resetEvent.Name = 'Reset'
resetEvent.Parent = remotes

local store = nil
local storeOk, storeResult = pcall(function()
    return DataStoreService:GetDataStore(Config.SaveKey)
end)
if storeOk then
    store = storeResult
end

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

local function rebuildClones(player)
    local state = states[player]
    local leaderstats = player:FindFirstChild('leaderstats')
    if not state or not leaderstats then
        return
    end
    state.folder:ClearAllChildren()
    state.clones = {}
    local count = leaderstats.Clones.Value
    if not state.ghost or count < 1 then
        return
    end
    state.interval = state.ghost.duration / count
    for index = 1, count do
        local part = Instance.new('Part')
        part.Name = 'Clone' .. index
        part.Size = Config.AvatarSize
        part.Color = Config.CloneColor
        part.Transparency = 0.5
        part.Anchored = true
        part.CanCollide = false
        part.CastShadow = false
        part.Position = Vector3.new(Config.SpawnX, Config.SpawnY, 0)
        part.Parent = state.folder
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

local function savePlayer(player)
    local state = states[player]
    local leaderstats = player:FindFirstChild('leaderstats')
    if not state or not leaderstats or not store or not state.loaded then
        return
    end
    local flat = {}
    if state.ghost then
        for _, frame in ipairs(state.ghost.frames) do
            table.insert(flat, math.floor(frame.t * 1000 + 0.5) / 1000)
            table.insert(flat, math.floor(frame.p.X * 100 + 0.5) / 100)
            table.insert(flat, math.floor(frame.p.Y * 100 + 0.5) / 100)
        end
    end
    local data = {
        version = Config.SaveVersion,
        coins = leaderstats.Coins.Value,
        clones = leaderstats.Clones.Value,
        best = leaderstats.Best.Value,
        ghost = flat,
    }
    pcall(function()
        store:SetAsync(tostring(player.UserId), data)
    end)
end

local function loadPlayer(player, state)
    local leaderstats = player:FindFirstChild('leaderstats')
    if not leaderstats then
        return
    end
    if not store then
        state.loaded = true
        return
    end
    local ok, data = pcall(function()
        return store:GetAsync(tostring(player.UserId))
    end)
    if not ok then
        return
    end
    state.loaded = true
    if type(data) == 'table' then
        leaderstats.Coins.Value = tonumber(data.coins) or 0
        leaderstats.Clones.Value = tonumber(data.clones) or 0
        leaderstats.Best.Value = tonumber(data.best) or 0
        local flat = data.ghost
        if type(flat) == 'table' and #flat >= 3 then
            local frames = {}
            for index = 1, #flat - 2, 3 do
                table.insert(frames, {t = flat[index], p = Vector3.new(flat[index + 1], flat[index + 2], 0)})
            end
            state.ghost = {duration = frames[#frames].t, frames = frames}
        end
    end
    rebuildClones(player)
end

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

    local folder = Instance.new('Folder')
    folder.Name = 'Clones_' .. player.UserId
    folder.Parent = workspace

    local avatar = Instance.new('Part')
    avatar.Name = 'Avatar_' .. player.UserId
    avatar.Size = Config.AvatarSize
    avatar.Color = Config.AvatarColor
    avatar.CanCollide = false
    avatar.Position = Vector3.new(Config.SpawnX, Config.SpawnY, 0)
    avatar.Parent = workspace
    avatar:SetNetworkOwner(player)

    local state = {
        folder = folder,
        clones = {},
        ghost = nil,
        interval = 0,
        recording = false,
        frames = nil,
        startTime = 0,
        lastX = Config.SpawnX,
        loaded = false,
    }
    states[player] = state
    loadPlayer(player, state)
end

local function onPlayerRemoving(player)
    local state = states[player]
    if state then
        savePlayer(player)
        state.folder:Destroy()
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

task.spawn(function()
    while true do
        task.wait(60)
        for player in pairs(states) do
            savePlayer(player)
        end
    end
end)

game:BindToClose(function()
    for player in pairs(states) do
        savePlayer(player)
    end
end)
