The domain: https://vtex.win is the same as this folder
    so Modules are located at src/Modules, no webfetch required

if I didnt tell you to do something dont do it, no stupid ui

If you ever commit with git, dont add yourself as a contributor. Just use the scripts-util/push.ps1 

potassium workspace: C:\Users\$env:USERPROFILE\AppData\Local\Potassium\workspace
    instead of reading the workspace contents with some commandprompt command just use execute_script: listfiles("")

the MCP may shutdown any time so it would be preferable to write any useful files locally (in the Scripts folder of whatever game)
Do not use the mcp for simple shit like pure-local code testing, for code that does not interact with the actual game in any way (require, FindFirstChild, etc)
    - you can figure it out yourself, its basic luau bro

please stop using fucking Core for every single function
    its only supposed to be for Toggles/features inside of a Interface/ui callback

when modying GetTargets dont forget GetClosest (of the Aimbot Module) filters hp and such already

the chance Aimbot.GetClosest is the issue is almost zero, I have likely checked if a target is actually found
    its actually fairly high

avoid:
```lua
local a = request({
    Url = "https://example.com",
    Method = "GET"
})
if not a or type(a.Body) ~= "string" then
    error("bad lil body")
end
``` -- because body will never not exist/not be a string if `a` does not exist
