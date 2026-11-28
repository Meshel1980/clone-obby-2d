local Config = {}

Config.SaveKey = 'CloneObbyV1'
Config.SaveVersion = 1

Config.Gravity = 90
Config.MoveSpeed = 22
Config.JumpPower = 42
Config.BaseJumps = 1

Config.AvatarSize = Vector3.new(2, 3, 2)
Config.HalfHeight = 1.5
Config.HalfWidth = 1
Config.AvatarColor = Color3.fromRGB(255, 170, 60)
Config.CloneColor = Color3.fromRGB(150, 200, 255)

Config.PlatformThickness = 2
Config.PlatformDepth = 10

Config.SpawnX = -6
Config.SpawnY = 2.5
Config.KillY = -30
Config.StartLineX = -2
Config.FinishLineX = 95

Config.LapReward = 10
Config.CloneBaseCost = 10

Config.Platforms = {
    {x = 0, y = 0, w = 20},
    {x = 16, y = 3, w = 6},
    {x = 26, y = 6, w = 5},
    {x = 36, y = 8, w = 4},
    {x = 45, y = 6, w = 5},
    {x = 55, y = 9, w = 4},
    {x = 65, y = 12, w = 4},
    {x = 74, y = 10, w = 6},
    {x = 85, y = 13, w = 4},
    {x = 95, y = 15, w = 8},
}

function Config.CloneCost(count)
    return math.floor(Config.CloneBaseCost * 1.5 ^ count)
end

return Config
