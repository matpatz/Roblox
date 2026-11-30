local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local LocalPlayer = Players.LocalPlayer
local Ball = require(ReplicatedStorage.Shared.Modules.Ball)
local BallController = require(ReplicatedStorage.Shared.Controllers.BallController)

local CONFIG = {
    Enabled = true,
    MaxRange = 16,
    RequireSameZone = true,
    LeadTime = 0.08,
    StepTowardBall = true,
    StepMax = 8,
    AimOffsetStuds = 3,
    AimHeightOffset = 1,
}

local function getArenaName()
    return LocalPlayer:GetAttribute("InRound") or "Main"
end

local function pickTarget()
    local candidates = {}
    for _, plr in Players:GetPlayers() do
        if plr == LocalPlayer then continue end
        local char = plr.Character
        local hrp = char and char:FindFirstChild("HumanoidRootPart")
        if hrp and plr:GetAttribute("InRound") == LocalPlayer:GetAttribute("InRound") then
            table.insert(candidates, hrp)
        end
    end
    if #candidates == 0 then return nil end
    return candidates[math.random(1, #candidates)]
end

local function tryBump()
    local ball = BallController._balls[getArenaName()]
    if not ball or not ball.State or not ball.Part then return end
    if ball.State.Dead then return end

    local char = LocalPlayer.Character
    local hrp = char and char:FindFirstChild("HumanoidRootPart")
    local humanoid = char and char:FindFirstChildOfClass("Humanoid")
    if not hrp or not humanoid then return end

    local now = workspace:GetServerTimeNow()

    -- predict ball position slightly ahead
    local predictTime = now + CONFIG.LeadTime
    local ballPos = Ball.At(ball.State, predictTime)
    local contained = Ball.Contain(ballPos)

    local toBall = contained - hrp.Position
    local dist = toBall.Magnitude
    if dist > CONFIG.MaxRange then return end

    local zones = ball.Zones
    if not zones then return end

    if CONFIG.RequireSameZone then
        if Ball.ZoneAt(zones, hrp.Position) ~= Ball.ZoneAt(zones, contained) then return end
    end

    -- step toward ball so it's inside the perfect region
    if CONFIG.StepTowardBall and dist > 0.5 then
        local step = math.min(CONFIG.StepMax, dist)
        local dir = toBall.Unit
        hrp.CFrame = hrp.CFrame + dir * step * 0.1
    end

    if not Ball.InRange("Bump", Ball.Reach("Bump", hrp.Position, char), contained) then return end

    if ball.State.HitZone
        and ball.State.HitZone == Ball.ZoneAt(zones, hrp.Position)
        and ball.State.HitBy ~= LocalPlayer
        and now - ball.State.HitAt < Ball.TeamCooldown then
        return
    end

    if not Ball.CanTouch(ball.State, Ball.ZoneAt(zones, hrp.Position)) then return end

    if now - BallController._lastBump < Ball.BumpCooldown then return end
    BallController._lastBump = now

    -- aim toward a random enemy with a small offset
    local target = pickTarget()
    if target then
        local aimPos = target.Position
            + Vector3.new(
                (math.random() - 0.5) * 2 * CONFIG.AimOffsetStuds,
                (math.random() - 0.5) * 2 * CONFIG.AimHeightOffset,
                (math.random() - 0.5) * 2 * CONFIG.AimOffsetStuds
            )
        local look = aimPos - hrp.Position
        look = Vector3.new(look.X, 0, look.Z)
        if look.Magnitude > 0.1 then
            hrp.CFrame = CFrame.lookAt(hrp.Position, hrp.Position + look.Unit)
        end
    end

    BallController._spiked = false
    BallController:Hit("Bump")
end

RunService.Heartbeat:Connect(function()
    if not CONFIG.Enabled then return end
    tryBump()
end)