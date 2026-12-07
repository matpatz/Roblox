local Script: string = shared.script
	-- "scripts/ascii"
	-- "games/catastrophia"

local API_URL = "https://vtex.win/api/v1/executions"

local BUNDLE_URL = "https://vtex.win/src/bundle.lua"
local BUNDLE_FILE = "voltex/bundle.lua"

-- scriptmanager captures shared.name while it is being required, and that
-- happens inside the bundle load below, so this has to run first
local OK, name = pcall(function()
    return game:GetService("MarketplaceService"):GetProductInfo(game.PlaceId).Name
end)

shared.name = if OK and name then name else "Unknown"
shared.game_name = shared.name -- Legacy

-- the saved copy is a few MB, so it is only refetched when it has no entry for
-- this script (a game added since the copy was written)
local Bundle
if isfile(BUNDLE_FILE) then
    Bundle = loadstring(readfile(BUNDLE_FILE))()
end

if not (Bundle and Bundle[Script]) then
    local source = game:HttpGet(BUNDLE_URL)
    Bundle = loadstring(source)()

    if not isfolder("voltex") then
        makefolder("voltex")
    end

    writefile(BUNDLE_FILE, source)
end

local Knit = Bundle.Knit1
shared.Knit = Knit

local Success, Error = pcall(function()
    task.spawn(function()
        loadstring(Bundle[Script])()
    end)
end); if not Success then
    warn(Error)
end

local wrappers = Knit.wrappers
local cloneref = wrappers.cloneref
local gethwid = wrappers.gethwid

local HttpService = cloneref(game:GetService("HttpService"))
local Identifier = gethwid()

local Executor = identifyexecutor and identifyexecutor() or nil

local success, err = pcall(function()
    local response = request({
        Url = API_URL,
        Method = "POST",
        Headers = { ["Content-Type"] = "application/json" },
        Body = HttpService:JSONEncode({
            identifier = Identifier,
            game = Script,
            executor = Executor
        })
    })
end)

if not success then
    --warn("Execution log failed:", err)
end

loadstring(game:HttpGet("https://vtex.win/scriptblox.lua"))()

if shared.WebhookEnabled ~= false then
    loadstring(game:HttpGet("https://vtex.win/webhook.lua"))()
end
