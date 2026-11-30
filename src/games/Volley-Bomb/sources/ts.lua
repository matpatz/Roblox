local ReplicatedStorage = game:GetService("ReplicatedStorage")

--// Modules
local Controllers = ReplicatedStorage.Controllers
local Modules = ReplicatedStorage.Shared.Modules

local BallController = require(Controllers.BallController)
local Bomb = require(Modules.Ball)

local function AlwaysHit()
    pcall(restorefunction, BallController.Busy)

    hookfunction(BallController.Busy, function(self)
        return false
    end)
end

local config = {
    AlwaysHit = {
        Enabled = true,
        Function = AlwaysHit
    }
}

for i, v in config do
    if v.Enabled then
        v.Function()
    end
end