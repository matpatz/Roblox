--[[
	WARNING: Heads up! This script has not been verified by ScriptBlox. Use at your own risk!
]]
local MY_GEN = {}
getgenv()._appleHubGen = MY_GEN

do
	local CoreGui = game:GetService("CoreGui")
	for _, g in ipairs(CoreGui:GetChildren()) do
		if g:IsA("ScreenGui") then
			local stale = false
			for _, d in ipairs(g:GetDescendants()) do
				if d:IsA("TextLabel") and d.Text == "Celery.lol" then
					stale = true
					break
				end
			end
			if stale then g:Destroy() end
		end
	end
end

if Library and Library.Unload then
	pcall(Library.Unload)
end

local repo = "https://raw.githubusercontent.com/violin-suzutsuki/LinoriaLib/main/"

local Library      = loadstring(game:HttpGet(repo .. "Library.lua"))()
local ThemeManager = loadstring(game:HttpGet(repo .. "addons/ThemeManager.lua"))()
local SaveManager  = loadstring(game:HttpGet(repo .. "addons/SaveManager.lua"))()

getgenv().Library = Library
getgenv().ThemeManager = ThemeManager
getgenv().SaveManager = SaveManager


local Window = Library:CreateWindow({
	Title = "Celery.lol",
	Center = true,
	AutoShow = true,
	TabPadding = 8,
	MenuFadeTime = 0.2,
	Size = UDim2.fromOffset(600, 700),
})


local Tabs = {
	Combat   = Window:AddTab("Combat"),
	ESP      = Window:AddTab("ESP"),
	Visuals  = Window:AddTab("Visuals"),
	Settings = Window:AddTab("Settings"),
}

local function notify(text)
	local TweenService = game:GetService("TweenService")
	local CoreGui = game:GetService("CoreGui")
	
	local screen = Instance.new("ScreenGui")
	screen.Name = "AppleNotify"
	screen.ResetOnSpawn = false
	screen.IgnoreGuiInset = true
	screen.Parent = CoreGui
	
	local toast = Instance.new("Frame")
	toast.BackgroundColor3 = Color3.fromRGB(23, 23, 28)
	toast.BorderSizePixel = 0
	toast.Size = UDim2.new(0, 280, 0, 30)
	toast.AnchorPoint = Vector2.new(1, 1)
	toast.Position = UDim2.new(1, -18, 1, -18)
	toast.BackgroundTransparency = 1
	toast.Parent = screen
	
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 6)
	corner.Parent = toast
	
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(42, 42, 50)
	stroke.Thickness = 1
	stroke.Transparency = 1
	stroke.Parent = toast
	
	local accentBar = Instance.new("Frame")
	accentBar.Size = UDim2.new(0, 3, 1, -12)
	accentBar.Position = UDim2.new(0, 8, 0, 6)
	accentBar.BackgroundColor3 = Color3.fromRGB(255, 170, 90)
	accentBar.BorderSizePixel = 0
	accentBar.BackgroundTransparency = 1
	accentBar.Parent = toast
	
	local accentCorner = Instance.new("UICorner")
	accentCorner.CornerRadius = UDim.new(0, 2)
	accentCorner.Parent = accentBar
	
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Position = UDim2.new(0, 18, 0, 0)
	label.Size = UDim2.new(1, -26, 1, 0)
	label.Font = Enum.Font.GothamMedium
	label.Text = tostring(text)
	label.TextColor3 = Color3.fromRGB(234, 234, 240)
	label.TextSize = 12
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextTruncate = Enum.TextTruncate.AtEnd
	label.TextTransparency = 1
	label.Parent = toast
	
	TweenService:Create(toast, TweenInfo.new(0.14), { BackgroundTransparency = 0 }):Play()
	TweenService:Create(stroke, TweenInfo.new(0.14), { Transparency = 0 }):Play()
	TweenService:Create(accentBar, TweenInfo.new(0.14), { BackgroundTransparency = 0 }):Play()
	TweenService:Create(label, TweenInfo.new(0.14), { TextTransparency = 0 }):Play()
	
	task.delay(2.6, function()
		if not toast.Parent then return end
		TweenService:Create(toast, TweenInfo.new(0.2), { BackgroundTransparency = 1 }):Play()
		TweenService:Create(stroke, TweenInfo.new(0.2), { Transparency = 1 }):Play()
		TweenService:Create(accentBar, TweenInfo.new(0.2), { BackgroundTransparency = 1 }):Play()
		TweenService:Create(label, TweenInfo.new(0.2), { TextTransparency = 1 }):Play()
		task.wait(0.24)
		if toast.Parent then screen:Destroy() end
	end)
end

local Players      = game:GetService("Players")
local Workspace    = game:GetService("Workspace")
local RunService   = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Lighting         = game:GetService("Lighting")

local LP        = Players.LocalPlayer
local Camera    = Workspace.CurrentCamera
local MatchInfo = ReplicatedStorage:FindFirstChild("MatchInfo")

local CONFIG = {
	NoRecoil = false,

	Aimbot      = false,
	AimbotPart  = "Head",     
	AimbotFOV   = 150,
	AimbotSensitivity = 1.5,  
	AimbotMaxStep = 15,       
	AimbotVisible = false,
	AimbotCircle = true,
	AimbotColor  = Color3.fromRGB(255, 120, 200),

	Predict = true,
	PredictLead = 1,      
	PredictDrop = 1,      
	PredictSmooth = 0.35, 

	
	AimbotHitChance = 1,   
	AimbotHumanize = false,
	AimbotJitter   = 2,    
	AimbotReaction = 0,    

	ZoomOn     = true,
	ZoomKey    = "LeftControl",
	ZoomFOV    = 10,

	CamOffset   = false,   
	CamOffsetKey= "LeftAlt",
	CamOffsetH  = 20,      

	
	SkyboxEnabled   = false,
	SkyboxBk        = "",
	SkyboxDn        = "",
	SkyboxFt        = "",
	SkyboxLf        = "",
	SkyboxRt        = "",
	SkyboxUp        = "",
	ClockTime       = 14,
	FogEnd          = 100000,
	FogStart        = 0,

	FullBright      = false,

	PlayerESP = false,
	BotESP    = false,
	ShowKnocked = true,
	ShowDead    = false,
	ZoneESP     = false,
	ESPDistance = 2500,

	BotBox        = true,
	BotName       = true,
	BotHealth     = true,
	BotHeadDot    = true,
	HeadDotMaxRadius = 4,
	BotTracer     = false,
	BotDistance   = true,

	FoliageRemover = false,
	FoliageDestroy = true,

	Color = {
		alive   = Color3.fromRGB(255, 170, 90),
		knocked = Color3.fromRGB(255, 225, 90),
		dead    = Color3.fromRGB(130, 130, 140),
		text    = Color3.fromRGB(255, 220, 190),
		dot     = Color3.fromRGB(255, 170, 90),
		tracer  = Color3.fromRGB(255, 170, 90),
		zone    = Color3.fromRGB(120, 200, 255),
	},
}

local function loadExunys()
	local ESP = getgenv().ExunysDeveloperESP
	if not ESP then
		local ok, res = pcall(function()
			return loadstring(game:HttpGet("https://raw.githubusercontent.com/Exunys/Exunys-ESP/main/src/ESP.lua"))()
		end)
		if ok then ESP = res or getgenv().ExunysDeveloperESP else
			warn("[apple-hub] exunys esp load failed: " .. tostring(res))
		end
	end
	ESP = ESP or getgenv().ExunysDeveloperESP

	if ESP then
		pcall(function()
			ESP.Settings.Enabled = false
			ESP.Settings.TeamCheck = false
			ESP.Settings.AliveCheck = true
			ESP.Settings.EnableTeamColors = false
			ESP.Settings.EntityESP = false
			ESP.Settings.LoadConfigOnLaunch = false

			ESP.Properties.Crosshair.Enabled = false
			if ESP.Properties.Crosshair.CenterDot then
				ESP.Properties.Crosshair.CenterDot.Enabled = false
			end

			ESP.Properties.ESP.Enabled = true
			ESP.Properties.ESP.DisplayName = true
			ESP.Properties.ESP.DisplayDisplayName = false
			ESP.Properties.ESP.DisplayDistance = true
			ESP.Properties.ESP.DisplayHealth = true
			ESP.Properties.ESP.DisplayTool = false

			ESP.Properties.Box.Enabled = true
			ESP.Properties.Tracer.Enabled = false
			ESP.Properties.HeadDot.Enabled = true
			ESP.Properties.HealthBar.Enabled = true
			ESP.Properties.Chams.Enabled = false
			ESP.Properties.Skeleton.Enabled = false
			ESP.Properties.Highlight.Enabled = false

			ESP.Load()
		end)
	end
	return ESP
end

local ESP = loadExunys()

local function setPlayerESP(state)
	CONFIG.PlayerESP = state and true or false
	if ESP then pcall(function() ESP.Settings.Enabled = CONFIG.PlayerESP end) end
end

local function attrs(inst)
	local ok, a = pcall(function() return inst:GetAttributes() end)
	return (ok and a) or {}
end

local function isBotModel(m)
	if not m or not m:IsA("Model") then return false end
	return attrs(m).IsBot == true
end

local function myPos()
	local char = LP.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if hrp then return hrp.Position end
	return Camera.CFrame.Position
end

local function botModels()
	local out = {}
	local live = Workspace:FindFirstChild("Live")
	if not live then return out end
	for _, m in ipairs(live:GetChildren()) do
		if m:IsA("Model") and m:FindFirstChildOfClass("Humanoid") and isBotModel(m) then
			out[#out + 1] = m
		end
	end
	return out
end

local function targetModels()
	local out = {}
	local live = Workspace:FindFirstChild("Live")
	if not live then return out end
	for _, m in ipairs(live:GetChildren()) do
		if m:IsA("Model") then
			local hum = m:FindFirstChildOfClass("Humanoid")
			if hum and hum.Health > 0 then
				out[#out + 1] = m
			end
		end
	end
	return out
end

local function w2s(p)
	local v, on = Camera:WorldToViewportPoint(p)
	return Vector2.new(v.X, v.Y), on, v.Z
end

local function draw(kind, props)
	local ok, d = pcall(function() return Drawing.new(kind) end)
	if not ok or not d then return nil end
	for k, v in pairs(props or {}) do pcall(function() d[k] = v end) end
	return d
end

local function setProps(d, props)
	if not d then return end
	for k, v in pairs(props) do pcall(function() d[k] = v end) end
end

local CORNERS = {}
for _, sx in ipairs({ -0.5, 0.5 }) do
	for _, sy in ipairs({ -0.5, 0.5 }) do
		for _, sz in ipairs({ -0.5, 0.5 }) do
			CORNERS[#CORNERS + 1] = Vector3.new(sx, sy, sz)
		end
	end
end

local _bodyCache = {}
local function bodyParts(m)
	local entry = _bodyCache[m]
	local now = os.clock()
	if entry and entry.childCount == #m:GetChildren() and (now - entry.stamp) < 1.5 then
		return entry.parts
	end
	local parts = {}
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BasePart") and d.Transparency < 1 and d.Size.Magnitude > 0.05 then
			parts[#parts + 1] = d
		end
	end
	_bodyCache[m] = { parts = parts, childCount = #m:GetChildren(), stamp = now }
	return parts
end

local function modelBox(m)
	local minX, minY = math.huge, math.huge
	local maxX, maxY = -math.huge, -math.huge
	local anyVisible = false
	for _, part in ipairs(bodyParts(m)) do
		local cf, sz = part.CFrame, part.Size
		for _, c in ipairs(CORNERS) do
			local sp, on = w2s(cf * Vector3.new(c.X * sz.X, c.Y * sz.Y, c.Z * sz.Z))
			if on then
				anyVisible = true
				if sp.X < minX then minX = sp.X end
				if sp.Y < minY then minY = sp.Y end
				if sp.X > maxX then maxX = sp.X end
				if sp.Y > maxY then maxY = sp.Y end
			end
		end
	end
	if not anyVisible then return nil end
	if maxX - minX < 2 or maxY - minY < 2 then return nil end
	return minX, minY, maxX, maxY
end

local function stateOf(m, hum)
	local a = attrs(m)
	if a.Eliminated or (hum and hum.Health <= 0) then return "dead", a end
	if a.Knocked then return "knocked", a end
	return "alive", a
end

local _botDraw = {}
local _zoneLines = {}

local function botDrawing(m)
	local d = _botDraw[m]
	if d then return d end
	d = {
		box = draw("Square", { Thickness = 1, Filled = false, Visible = false }),
		name = draw("Text", { Center = true, Outline = true, Size = 13, Font = 2, Visible = false }),
		dist = draw("Text", { Center = true, Outline = true, Size = 12, Font = 2, Visible = false }),
		hpBg = draw("Square", { Thickness = 0, Filled = true, Visible = false }),
		hpFill = draw("Square", { Thickness = 0, Filled = true, Visible = false }),
		dot = draw("Circle", { Thickness = 1, Filled = true, NumSides = 12, Visible = false }),
		tracer = draw("Line", { Thickness = 1, Visible = false }),
	}
	_botDraw[m] = d
	return d
end

local function hideBot(d)
	if not d then return end
	setProps(d.box, { Visible = false })
	setProps(d.name, { Visible = false })
	setProps(d.dist, { Visible = false })
	setProps(d.hpBg, { Visible = false })
	setProps(d.hpFill, { Visible = false })
	setProps(d.dot, { Visible = false })
	setProps(d.tracer, { Visible = false })
end

local function killBot(m)
	local d = _botDraw[m]
	if not d then return end
	for _, obj in pairs(d) do pcall(function() obj:Remove() end) end
	_botDraw[m] = nil
end

local function renderBots()
	if not Camera then return end
	screenCenter = Vector2.new(Camera.ViewportSize.X / 2, Camera.ViewportSize.Y / 2)
	local seen = {}
	local origin = myPos()

	if CONFIG.BotESP then
		for _, m in ipairs(botModels()) do
			seen[m] = true
			local hum = m:FindFirstChildOfClass("Humanoid")
			local st, a = stateOf(m, hum)
			local skip = (st == "dead" and not CONFIG.ShowDead) or (st == "knocked" and not CONFIG.ShowKnocked)

			local hull = m:FindFirstChild("WallHull") or m:FindFirstChild("HumanoidRootPart")
			local head = m:FindFirstChild("Head")
			local dist = hull and (origin - hull.Position).Magnitude or math.huge

			if skip or not hull or dist > CONFIG.ESPDistance then
				hideBot(_botDraw[m])
			else
				local d = botDrawing(m)
				local col = CONFIG.Color[st] or CONFIG.Color.alive
				local minX, minY, maxX, maxY = modelBox(m)

				if not minX then
					hideBot(d)
				else
					local w, h = maxX - minX, maxY - minY
					local boxVisible = CONFIG.BotBox
					setProps(d.box, {
						Visible = boxVisible, Color = col, Thickness = 1,
						Size = Vector2.new(w, h), Position = Vector2.new(minX, minY),
					})

					if CONFIG.BotHeadDot and head then
						local hp2, on = w2s(head.Position)
						local maxR = CONFIG.HeadDotMaxRadius or 4
						local radius = math.clamp(maxR - dist / 100, 1, maxR)
						setProps(d.dot, {
							Visible = on, Color = CONFIG.Color.dot, Radius = radius,
							Position = hp2, Thickness = 1,
						})
					else
						setProps(d.dot, { Visible = false })
					end

					if CONFIG.BotHealth and boxVisible then
						local hp = hum and math.max(hum.Health, 0) or 0
						local maxHp = hum and math.max(hum.MaxHealth, 1) or 100
						local frac = math.clamp(hp / maxHp, 0, 1)
						local barW, barX = 2, minX - 6
						setProps(d.hpBg, {
							Visible = true, Color = Color3.fromRGB(15, 15, 18),
							Filled = true, Size = Vector2.new(barW, h),
							Position = Vector2.new(barX, minY),
						})
						local fillH = h * frac
						local fillCol = frac > 0.6 and Color3.fromRGB(120, 235, 140)
							or frac > 0.3 and Color3.fromRGB(250, 210, 90)
							or Color3.fromRGB(250, 90, 90)
						setProps(d.hpFill, {
							Visible = true, Color = fillCol, Filled = true,
							Size = Vector2.new(barW, fillH),
							Position = Vector2.new(barX, minY + (h - fillH)),
						})
					else
						setProps(d.hpBg, { Visible = false })
						setProps(d.hpFill, { Visible = false })
					end

					if CONFIG.BotName then
						local tag = st == "knocked" and " KNOCKED" or (st == "dead" and " DEAD" or "")
						setProps(d.name, {
							Visible = true, Color = CONFIG.Color.text,
							Text = "[BOT]" .. tag,
							Position = Vector2.new((minX + maxX) / 2, minY - 15),
						})
					else
						setProps(d.name, { Visible = false })
					end

					if CONFIG.BotDistance then
						setProps(d.dist, {
							Visible = true, Color = CONFIG.Color.text,
							Text = tostring(math.floor(dist)) .. "m",
							Position = Vector2.new((minX + maxX) / 2, maxY + 3),
						})
					else
						setProps(d.dist, { Visible = false })
					end

					if CONFIG.BotTracer then
						local baseY = Camera.ViewportSize.Y - 90
						setProps(d.tracer, {
							Visible = true, Color = CONFIG.Color.tracer, Thickness = 1,
							From = Vector2.new(screenCenter.X, baseY),
							To = Vector2.new((minX + maxX) / 2, maxY),
						})
					else
						setProps(d.tracer, { Visible = false })
					end
				end
			end
		end
	end

	for m in pairs(_botDraw) do
		if not seen[m] or not CONFIG.BotESP then
			killBot(m)
		end
	end
end

local function zoneState()
	if not MatchInfo then return nil end
	local a = attrs(MatchInfo)
	if not a.ZoneNextCX or not a.ZoneNextR then return nil end
	return {
		cx = a.ZoneNextCX, cz = a.ZoneNextCZ, r = a.ZoneNextR,
		curX = a.ZoneCX, curZ = a.ZoneCZ, curR = a.ZoneR,
		shrinking = a.ZoneState == "Shrinking",
	}
end

local function ensureZoneLines(n)
	while #_zoneLines < n do
		_zoneLines[#_zoneLines + 1] = draw("Line", { Thickness = 2, Visible = false })
	end
end

local function renderZone()
	local z = CONFIG.ZoneESP and zoneState() or nil
	if not z then
		for _, l in ipairs(_zoneLines) do setProps(l, { Visible = false }) end
		return
	end

	local groundY = myPos().Y
	local segments = 48
	ensureZoneLines(segments)

	local prev
	for i = 1, segments + 1 do
		local ang = (i / segments) * math.pi * 2
		local world = Vector3.new(z.cx + math.cos(ang) * z.r, groundY, z.cz + math.sin(ang) * z.r)
		local sp, on = w2s(world)
		if prev and on then
			setProps(_zoneLines[i - 1], {
				Visible = true, Color = CONFIG.Color.zone, Thickness = 2,
				From = prev, To = sp,
			})
		elseif i > 1 then
			setProps(_zoneLines[i - 1], { Visible = false })
		end
		prev = on and sp or nil
	end
end

local _foliageCache = {}
local _foliageLastRun = 0
local FOLIAGE_KEYWORDS = {
	"Leaf", "Leaves", "Foliage", "Bush", "Shrub", "Grass", "Vine",
}

local function isLeafPart(o)
	if not o:IsA("BasePart") then return false end
	local name = o.Name:lower()
	for _, kw in ipairs(FOLIAGE_KEYWORDS) do
		if name:find(kw:lower()) then return true end
	end
	return false
end

local function removeFoliage()
	if not CONFIG.FoliageRemover then return end
	local now = os.clock()
	if (now - _foliageLastRun) < 2 then return end
	_foliageLastRun = now
	for _, o in ipairs(Workspace:GetDescendants()) do
		if isLeafPart(o) then
			if CONFIG.FoliageDestroy then
				pcall(function() o:Destroy() end)
			else
				o.Transparency = 1
			end
		end
	end
end

local recoilHooks = {}
local cameraService

local function resolveModule(path)
	local ok, res = pcall(function()
		local node = ReplicatedStorage
		for _, part in ipairs(string.split(path, ".")) do
			node = node and node:FindFirstChild(part)
		end
		if not node then return nil end
		return require(node)
	end)
	return ok and res or nil
end

local function installRecoilHooks()
	if #recoilHooks > 0 then return true end

	cameraService = cameraService or resolveModule(
		"RELOCATED_MODULES.Systems.Presentation.CameraSystem.SystemPackage.CameraClientService"
	)
	if not cameraService then
		warn("[apple-combat] camera service not found - no recoil unavailable")
		return false
	end

	local swaps = {
		{ name = "addRecoil", replacement = function() end },
		{ name = "kick", replacement = function() end },
		{ name = "getKick", replacement = function() return 0 end },
	}

	for _, swap in ipairs(swaps) do
		local fn = cameraService[swap.name]
		if type(fn) == "function" then
			local hooked = false
			if type(hookfunction) == "function" then
				local ok, original = pcall(hookfunction, fn, swap.replacement)
				if ok and type(original) == "function" then
					recoilHooks[#recoilHooks + 1] = { name = swap.name, fn = fn, original = original, viaHook = true }
					hooked = true
				end
			end
			if not hooked then
				cameraService[swap.name] = swap.replacement
				recoilHooks[#recoilHooks + 1] = { name = swap.name, owner = cameraService, original = fn, viaHook = false }
			end
		end
	end

	return #recoilHooks > 0
end

local function removeRecoilHooks()
	for i = #recoilHooks, 1, -1 do
		local h = recoilHooks[i]
		if h.viaHook then
			pcall(hookfunction, h.fn, h.original)
		else
			pcall(function() h.owner[h.name] = h.original end)
		end
	end
	recoilHooks = {}
end

local function setNoRecoil(state)
	CONFIG.NoRecoil = state and true or false
	if CONFIG.NoRecoil then
		if not installRecoilHooks() then
			CONFIG.NoRecoil = false
			return false
		end
	else
		removeRecoilHooks()
	end
	return CONFIG.NoRecoil
end

local STATE = {
	aimTarget = "-",
}

local _camOffset = {
	enabled = false,
	active  = false,
	height  = 20,
	key     = Enum.KeyCode.LeftAlt,
}

local PREDICT = {
	STUDS_PER_M = 2.7777777777777777,
	G = 27.25,
	DRAG = 0.45,
	V0 = 2444.4444444444443,
}

local Ballistics, WeaponConfig, WeaponClientService
do
	local ok, pkg = pcall(function()
		return ReplicatedStorage.RELOCATED_MODULES.Systems.Gameplay.WeaponSystem.SystemPackage
	end)
	if ok and pkg then
		local function req(name)
			local ok2, m = pcall(require, pkg:FindFirstChild(name))
			if ok2 then return m end
		end
		Ballistics = req("Ballistics")
		WeaponConfig = req("WeaponConfig")
		WeaponClientService = req("WeaponClientService")
		if Ballistics and tonumber(Ballistics.G) then
			PREDICT.G = Ballistics.G
		elseif WeaponConfig and tonumber(WeaponConfig.GravityMps2) then
			PREDICT.G = WeaponConfig.GravityMps2 * PREDICT.STUDS_PER_M
		end
	end
end

local _wpnCache = { at = 0, stats = nil }

local function currentWeaponStats()
	local now = os.clock()
	if _wpnCache.stats and (now - _wpnCache.at) < 0.5 then return _wpnCache.stats end
	local stats
	if WeaponClientService then
		local ok, s = pcall(WeaponClientService.getStats)
		if ok and type(s) == "table" and tonumber(s.v0) then stats = s end
	end
	if not stats and WeaponConfig then
		local gear = LP.Character and LP.Character:FindFirstChild("CombatGear")
		if gear then
			for _, m in ipairs(gear:GetChildren()) do
				local ok, cfg = pcall(WeaponConfig.get, m.Name)
				if ok and type(cfg) == "table" and tonumber(cfg.Velocity) then
					stats = { id = m.Name, v0 = cfg.Velocity * PREDICT.STUDS_PER_M, drag = PREDICT.DRAG }
					break
				end
			end
		end
	end
	stats = stats or { id = "default", v0 = PREDICT.V0, drag = PREDICT.DRAG }
	stats.v0 = tonumber(stats.v0) or PREDICT.V0
	stats.drag = tonumber(stats.drag) or PREDICT.DRAG
	if stats.drag <= 0 then stats.drag = PREDICT.DRAG end
	stats.id = stats.id or tostring(stats.ammo or "gun")
	_wpnCache = { at = now, stats = stats }
	return stats
end

local _zeroCache = { at = 0, m = 0 }
local function currentZeroing()
	local now = os.clock()
	if (now - _zeroCache.at) < 1 then return _zeroCache.m end
	local m = 0
	if WeaponClientService then
		local ok, z = pcall(WeaponClientService.getZeroing)
		if ok and tonumber(z) then m = z end
	end
	_zeroCache = { at = now, m = m }
	return m
end


local function flightTime(dist, v0, drag)
	if v0 <= 0 or dist <= 0 then return 0 end
	if drag <= 0 then return dist / v0 end
	local ratio = math.clamp(dist * drag / v0, 0, 0.999)
	return -math.log(1 - ratio) / drag
end

local function fallAt(t)
	if t <= 0 then return 0 end
	return 0.5 * PREDICT.G * t * t
end

local _velTrack = {}

local driveK = 1
local lastYaw, lastMoveMag = nil, 0
local _humanFrame = 0   
local _humanLastTarget = nil
local _humanJitterX = 0 
local _humanJitterY = 0

local function aimDrive(aimWorld)
	local camPos = Camera.CFrame.Position
	local look = Camera.CFrame.LookVector
	local want = aimWorld - camPos
	if want.Magnitude < 0.5 then return end
	want = want.Unit

	local flatLook = Vector3.new(look.X, 0, look.Z)
	local flatWant = Vector3.new(want.X, 0, want.Z)
	local errYaw = 0
	if flatLook.Magnitude > 0.01 and flatWant.Magnitude > 0.01 then
		flatLook, flatWant = flatLook.Unit, flatWant.Unit
		errYaw = math.deg(math.atan2(flatLook:Cross(flatWant).Y, flatLook:Dot(flatWant)))
	end


	if lastYaw and lastMoveMag > 0.5
		and math.abs(errYaw) > 0.03 and math.abs(lastYaw) > 0.03 then
		if lastYaw * errYaw < 0 then
			driveK = math.clamp(driveK * 0.6, 0.05, 4)
		else
			driveK = math.clamp(driveK * 1.2, 0.05, 4)
		end
	end
	lastYaw = errYaw

	local screenPos = Camera:WorldToViewportPoint(aimWorld)
	if screenPos.Z <= 0 then return end
	local mousePos = UserInputService:GetMouseLocation()
	local delta = (Vector2.new(screenPos.X, screenPos.Y) - mousePos)
		* driveK / math.max(tonumber(CONFIG.AimbotSensitivity) or 1.5, 0.1)

	local maxStep = math.max(tonumber(CONFIG.AimbotMaxStep) or 15, 1)
	if delta.Magnitude > maxStep then
		delta = delta.Unit * maxStep
	end
	lastMoveMag = delta.Magnitude
	mousemoverel(delta.X, delta.Y)

	STATE.err = math.abs(errYaw)
	STATE.driveK = driveK
end

local function trackVelocity(model, pos)
	local now = os.clock()
	local e = _velTrack[model]
	if not e then
		_velTrack[model] = { pos = pos, vel = Vector3.zero, at = now }
		return Vector3.zero
	end
	local dt = now - e.at
	if dt < 0.004 then return e.vel end
	local raw = (pos - e.pos) / dt
	e.pos, e.at = pos, now
	if raw.Magnitude > 200 then return e.vel end
	local alpha = math.clamp(tonumber(CONFIG.PredictSmooth) or 0.35, 0.05, 1)
	e.vel = e.vel:Lerp(raw, alpha)
	return e.vel
end

local function predictAim(part, model, originPos)
	local stats = currentWeaponStats()
	local aimPos = part.Position
	local torso = model:FindFirstChild("HumanoidRootPart") or model:FindFirstChild("Torso")
	local vel = trackVelocity(model, torso and torso.Position or aimPos)
	local camPos = originPos or Camera.CFrame.Position

	local dist = (aimPos - camPos).Magnitude
	local t = flightTime(dist, stats.v0, stats.drag)
	local ls = tonumber(CONFIG.PredictLead) or 1
	local lead = vel * t * ls

	local ds = tonumber(CONFIG.PredictDrop) or 1
	local zeroStuds = currentZeroing() * PREDICT.STUDS_PER_M
	local fallTarget = fallAt(t)
	local fallZero = fallAt(flightTime(zeroStuds, stats.v0, stats.drag))
	local rise = (fallTarget - fallZero) * ds

	return aimPos + lead + Vector3.new(0, rise, 0), t, lead.Magnitude, rise, stats
end

local function resolveKey(keyName)
	if not keyName then return nil end
	local keyCode = Enum.KeyCode[keyName]
	if keyCode then
		return { key = keyCode }
	end
	local userInputType = Enum.UserInputType[keyName]
	if userInputType then
		return { mouse = userInputType }
	end

	local success, enum = pcall(function() return Enum.KeyCode[keyName] end)
	if success and enum then
		return { key = enum }
	end
	success, enum = pcall(function() return Enum.UserInputType[keyName] end)
	if success and enum then
		return { mouse = enum }
	end
	return nil
end

local aimStatusLabel
local _lastStatus

local function setStatus(text)
	if _lastStatus == text or not aimStatusLabel then return end
	_lastStatus = text
	pcall(function() aimStatusLabel:SetText(text) end)
end

local function aimActive()
	if not CONFIG.Aimbot then return false end
	if getgenv()._appleAimForce then return true end

	return UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2)
end

local function aimPartOf(m)
	local want = CONFIG.AimbotPart
	if want == "Random" then want = (math.random() < 0.5) and "Head" or "Torso" end
	if want == "Torso" then
		return m:FindFirstChild("WallHull") or m:FindFirstChild("HumanoidRootPart")
	end
	return m:FindFirstChild("HeadHB") or m:FindFirstChild("Head")
end

local function aimPick()
	if not CONFIG.Aimbot then return nil end
	local mid = Vector2.new(Camera.ViewportSize.X / 2, Camera.ViewportSize.Y / 2)
	local best, bestPx
	for _, m in ipairs(targetModels()) do
		local hum = m:FindFirstChildOfClass("Humanoid")
		if hum and hum.Health > 0 then
			local part = aimPartOf(m)
			if part then
				local sp = Camera:WorldToViewportPoint(part.Position)
				if sp.Z > 0 then
					local px = (Vector2.new(sp.X, sp.Y) - Vector2.new(mid.X, mid.Y)).Magnitude
					if px <= CONFIG.AimbotFOV and (not bestPx or px < bestPx) then
						if not CONFIG.AimbotVisible then
							best, bestPx = { model = m, part = part }, px
						else
							local origin = Camera.CFrame.Position
							local rayParams = RaycastParams.new()
							rayParams.FilterDescendantsInstances = {LP.Character}
							rayParams.FilterType = Enum.RaycastFilterType.Exclude
							local hit = Workspace:Raycast(origin, part.Position - origin, rayParams)
							if not hit then
								best, bestPx = { model = m, part = part }, px
							end
						end
					end
				end
			end
		end
	end
	return best
end

local aimCircle = Drawing.new("Circle")
aimCircle.Thickness = 1
aimCircle.NumSides = 64
aimCircle.Filled = false
aimCircle.Visible = false

local function aimStep()
	aimCircle.Visible = CONFIG.Aimbot and CONFIG.AimbotCircle
	if aimCircle.Visible then
		aimCircle.Position = Vector2.new(Camera.ViewportSize.X / 2, Camera.ViewportSize.Y / 2)
		aimCircle.Radius = CONFIG.AimbotFOV
		aimCircle.Color = CONFIG.AimbotColor
	end
	if not CONFIG.Aimbot then
		STATE.aimTarget = "-"
		setStatus("idle — right click to lock")
		lastYaw, lastMoveMag = nil, 0
		return
	end
	if not aimActive() then
		STATE.aimTarget = "-"
		setStatus("idle — right click to lock")
		lastYaw, lastMoveMag = nil, 0
		return
	end
	local pick = aimPick()
	if pick then
		STATE.aimTarget = "[TGT] " .. pick.model.Name

		if STATE.aimTarget ~= _humanLastTarget then
			_humanLastTarget = STATE.aimTarget
			_humanFrame = 0
		end
		_humanFrame = _humanFrame + 1

		_humanJitterX = math.random() * 2 - 1
		_humanJitterY = math.random() * 2 - 1

		local targetPos = pick.part.Position
		local tFlight, leadMag, riseAmt, wpnId = 0, 0, 0, "-"
		if CONFIG.Predict then
			local aim, t, lead, rise, st = predictAim(pick.part, pick.model)
			targetPos, tFlight, leadMag, riseAmt = aim, t, lead, rise
			wpnId = tostring(st.id)
		end

		if CONFIG.AimbotHitChance < 1 and math.random() > CONFIG.AimbotHitChance then
			local missOffset = Vector3.new(
				math.random() * 4 - 2,
				math.random() * 4 - 2,
				0
			)
			targetPos = targetPos + missOffset
		end

		if CONFIG.AimbotHumanize then
			targetPos = targetPos + Vector3.new(_humanJitterX * CONFIG.AimbotJitter, _humanJitterY * CONFIG.AimbotJitter, 0)
		end

		STATE.pred = { t = tFlight, lead = leadMag, rise = riseAmt, weapon = wpnId }
		setStatus(string.format(
			"target: %s (%s)  t=%.2fs  lead=%.1f",
			pick.model.Name, pick.part.Name, tFlight, leadMag
		))
		local velVec = trackVelocity(pick.model, pick.part.Position)
		print(string.format("[AIM_LOG] tgt=%s part=%s dist=%.1f t=%.3f lead=%.1f rise=%.1f vel=%.1f wpn=%s",
			pick.model.Name, pick.part.Name, (pick.part.Position - Camera.CFrame.Position).Magnitude,
			tFlight, leadMag, riseAmt, velVec.Magnitude, wpnId))
		local screenPos = Camera:WorldToViewportPoint(targetPos)
		if screenPos.Z > 0 then

			if _humanFrame >= CONFIG.AimbotReaction then
				aimDrive(targetPos)
			end
		end
	else
		STATE.aimTarget = "-"
		setStatus("idle — right click to lock")
		lastYaw, lastMoveMag = nil, 0
		_humanLastTarget = nil
		_humanFrame = 0
	end
end

local ZOOM_PRIORITY = 500
local zoomBase = nil   
local zoomHeld = false

local function zoomStep()
	local spec = CONFIG.ZoomOn and resolveKey(CONFIG.ZoomKey)
	local held = spec and (
		(spec.key and UserInputService:IsKeyDown(spec.key)) or
		(spec.mouse and UserInputService:IsMouseButtonPressed(spec.mouse))
	)
	if getgenv()._appleZoomForce then held = true end

	if held then

		if not zoomHeld then
			zoomBase = Camera.FieldOfView
			zoomHeld = true
		end
		Camera.FieldOfView = math.clamp(tonumber(CONFIG.ZoomFOV) or 10, 1, 120)
	else
		if zoomHeld then
			zoomHeld = false
			if zoomBase then Camera.FieldOfView = zoomBase end
		end
		zoomBase = Camera.FieldOfView
	end
end

local DEFAULT_SKYBOX = {
	SkyboxBk = "rbxassetid://91458024",
	SkyboxDn = "rbxassetid://91457980",
	SkyboxFt = "rbxassetid://91458024",
	SkyboxLf = "rbxassetid://91458024",
	SkyboxRt = "rbxassetid://91458024",
	SkyboxUp = "rbxassetid://91458002",
}

local function applySkybox()
	local faces
	if not CONFIG.SkyboxEnabled then
		faces = DEFAULT_SKYBOX
	else
		faces = {
			SkyboxBk = CONFIG.SkyboxBk,
			SkyboxDn = CONFIG.SkyboxDn,
			SkyboxFt = CONFIG.SkyboxFt,
			SkyboxLf = CONFIG.SkyboxLf,
			SkyboxRt = CONFIG.SkyboxRt,
			SkyboxUp = CONFIG.SkyboxUp,
		}
	end

	for _, sky in ipairs(Lighting:GetChildren()) do
		if sky:IsA("Sky") then
			for face, url in pairs(faces) do
				if url and url ~= "" then
					pcall(function() sky[face] = url end)
				end
			end
		end
	end
end

local _lightOrig = {}   

do
	_lightOrig.ClockTime = Lighting.ClockTime
	_lightOrig.Brightness = Lighting.Brightness
	_lightOrig.Ambient = Lighting.Ambient
	_lightOrig.OutdoorAmbient = Lighting.OutdoorAmbient
	_lightOrig.FogEnd = Lighting.FogEnd
	_lightOrig.FogStart = Lighting.FogStart
end

local function lightingStep()

	applySkybox()

	if CONFIG.FullBright then
		pcall(function() Lighting.ClockTime = 14 end)
		pcall(function() Lighting.Brightness = 2 end)
		pcall(function() Lighting.Ambient = Color3.new(1, 1, 1) end)
		pcall(function() Lighting.OutdoorAmbient = Color3.new(1, 1, 1) end)
		pcall(function() Lighting.FogEnd = 100000 end)
		pcall(function() Lighting.FogStart = 0 end)
	else
		local ct = tonumber(CONFIG.ClockTime)
		if ct then
			pcall(function() Lighting.ClockTime = ct end)
		end

		local fe = tonumber(CONFIG.FogEnd)
		if fe then pcall(function() Lighting.FogEnd = fe end) end
		local fs = tonumber(CONFIG.FogStart)
		if fs then pcall(function() Lighting.FogStart = fs end) end

		pcall(function() Lighting.Brightness = _lightOrig.Brightness end)
		pcall(function() Lighting.Ambient = _lightOrig.Ambient end)
		pcall(function() Lighting.OutdoorAmbient = _lightOrig.OutdoorAmbient end)
	end
end

local _origZoomStep = zoomStep
zoomStep = function()
	_origZoomStep()
	lightingStep()
end

RunService.RenderStepped:Connect(function()
	if getgenv()._appleHubGen ~= MY_GEN then return end
	pcall(function()
		lightingStep()
	end)
end)

local _lastErrAt = 0

RunService:BindToRenderStep("applehub_zoom", ZOOM_PRIORITY, function()
	if getgenv()._appleHubGen ~= MY_GEN then return end
	pcall(function()
		local cam = Workspace.CurrentCamera
		if cam then Camera = cam end
		zoomStep()
	end)
end)

RunService:BindToRenderStep("applehub_camOffset", ZOOM_PRIORITY + 100, function()
	if getgenv()._appleHubGen ~= MY_GEN then return end
	if not CONFIG.CamOffset or not _camOffset.active then return end
	pcall(function()
		local cam = Workspace.CurrentCamera
		if not cam then return end
		local cf = cam.CFrame
		local look = cf.LookVector
		cam.CFrame = CFrame.new(cf.Position + Vector3.new(0, CONFIG.CamOffsetH, 0), cf.Position + Vector3.new(0, CONFIG.CamOffsetH, 0) + look)
	end)
end)

RunService:BindToRenderStep("applehub_foliage", ZOOM_PRIORITY + 200, function()
	if getgenv()._appleHubGen ~= MY_GEN then return end
	pcall(function()
		removeFoliage()
	end)
end)

RunService.RenderStepped:Connect(function()
	if getgenv()._appleHubGen ~= MY_GEN then return end
	STATE.frame = (STATE.frame or 0) + 1
	local ok, err = pcall(function()
		Camera = Workspace.CurrentCamera
		renderBots()
		renderZone()
		aimStep()
	end)
	if not ok then

		local now = os.clock()
		if now - _lastErrAt > 1 then
			_lastErrAt = now
			warn("[apple-hub] render error: " .. tostring(err))
		end
	end
end)

local INV = {
	Enabled  = false,
	Panel    = true,   
	TextStack = false, 
	Weapon   = true,
	Armor    = true,
	Ammo     = true,
	Kills    = false,
	Distance = true,
	Scale    = 1.0,    
	Color    = Color3.fromRGB(255, 255, 255),
}

local _invDraw = {}
local _invHud = { obj = nil }
local _panel = { gui = nil, cards = {}, target = nil, key = nil }
getgenv().CeleryInv = INV

local function invWeaponText(m)
	local eq = m:GetAttribute("Equipped")
	if not eq or eq == "" then return nil end
	local txt = tostring(eq)
	local cg = m:FindFirstChild("CombatGear")
	if cg then
		for _, w in ipairs(cg:GetChildren()) do
			if w:IsA("Model") and (w:GetAttribute("WeaponId") == eq or w.Name == eq) then
				local optic = w:GetAttribute("Att_Optic")
				if optic and optic ~= "" then txt = txt .. " [" .. tostring(optic) .. "]" end
				break
			end
		end
	end
	return txt
end

local function invArmorText(m)
	local a = attrs(m)
	local h = tonumber(a.HelmetLevel) or 0
	local v = tonumber(a.VestLevel) or 0
	local b = tonumber(a.BackpackLevel) or 0
	local s = string.format("H%d V%d B%d", h, v, b)
	if a.Ghillie == true then s = s .. " Ghillie" end
	return s
end

local function invAmmoState()
	if not WeaponClientService or not WeaponClientService.getState then return nil end
	local ok, st = pcall(WeaponClientService.getState)
	if not ok or type(st) ~= "table" then return nil end
	if st.isGun == false then return nil end
	local ammo = tonumber(st.ammo)
	if not ammo then return nil end
	local reserve = tonumber(st.reserve) or 0
	local label = tostring(st.weaponId or "gun")
	if ammo <= 0 then label = label .. " — RELOAD" end
	return label .. "   " .. tostring(ammo) .. "/" .. tostring(reserve)
end

local function renderAmmoHud(cam)
	local obj = _invHud.obj
	local txt = nil
	if INV.Ammo then txt = invAmmoState() end
	if not txt then
		if obj then obj.Visible = false end
		return
	end
	if not obj then
		obj = Drawing.new("Text")
		_invHud.obj = obj
	end
	obj.Visible = true
	obj.Center = true
	obj.Outline = true
	obj.Size = 18
	obj.Font = 2
	obj.Color = INV.Color
	obj.Text = txt
	local vp = cam.ViewportSize
	obj.Position = Vector2.new(vp.X / 2, vp.Y - 96)
	INV._hudText = txt
	INV._hudPos = tostring(obj.Position)
end

local function renderInventory()
	local origin = myPos()
	local seen = {}
	local cam = Workspace.CurrentCamera
	if not cam then return end
	local mid = Vector2.new(cam.ViewportSize.X / 2, cam.ViewportSize.Y / 2)
	local fov = tonumber(CONFIG.AimbotFOV) or 150
	for _, m in ipairs(targetModels()) do
		seen[m] = true

		local isSelf = (m == LP.Character)
		if isSelf then
			local sd = _invDraw[m]
			if sd then for _, t in ipairs(sd.lines) do t.Visible = false end end
		end
		local minX, minY, maxX = modelBox(m)
		local inFov = false
		if minX then
			local ref = m:FindFirstChild("HeadHB") or m:FindFirstChild("Head")
				or m:FindFirstChild("WallHull") or m:FindFirstChild("HumanoidRootPart")
			if ref then
				local sp = cam:WorldToViewportPoint(ref.Position)
				if sp.Z > 0 then
					inFov = (Vector2.new(sp.X, sp.Y) - mid).Magnitude <= fov
				end
			end
		end
		local lines = nil
		if minX and inFov and not isSelf then
			lines = {}
			if INV.Weapon then
				local w = invWeaponText(m)
				if w then lines[#lines + 1] = "[WPN] " .. w end
			end
			if INV.Armor then
				lines[#lines + 1] = "[ARM] " .. invArmorText(m)
			end
			if INV.Kills then
				local k = m:GetAttribute("Kills")
				if k then lines[#lines + 1] = "[K] " .. tostring(k) end
			end
			if INV.Distance then
				local hull = m:FindFirstChild("WallHull") or m:FindFirstChild("HumanoidRootPart")
				if hull then
					lines[#lines + 1] = tostring(math.floor((origin - hull.Position).Magnitude)) .. "m"
				end
			end
		end
		local d = _invDraw[m]
		if not d then d = { lines = {} } _invDraw[m] = d end
		if lines and #lines > 0 then
			local baseX, baseY = maxX + 6, minY
			for i = 1, #lines do
				local t = d.lines[i]
				if not t then
					t = Drawing.new("Text")
					d.lines[i] = t
				end
				t.Visible = true
				t.Center = false
				t.Outline = true
				t.Size = 12
				t.Font = 2
				t.Color = INV.Color
				t.Text = lines[i]
				t.Position = Vector2.new(baseX, baseY + (i - 1) * 13)
			end
			for i = #lines + 1, #d.lines do
				if d.lines[i] then d.lines[i].Visible = false end
			end
		else
			for _, t in ipairs(d.lines) do t.Visible = false end
		end
	end
	for m, d in pairs(_invDraw) do
		if not seen[m] then
			for _, o in ipairs(d.lines) do pcall(function() o:Remove() end) end
			_invDraw[m] = nil
		end
	end
	renderAmmoHud(cam)
end

local ATLAS_ID = {
	[1] = "rbxassetid://116324416999671",
	[2] = "rbxassetid://98154313410794",
	[3] = "rbxassetid://103513258564461",
	[4] = "rbxassetid://140341270587788",
}
local ICON_SELF = {
	AKM          = { 136118603576357, 21, 5, 469, 182 },
	AUG          = { 87919038093461, 27, 5, 458, 182 },
	AWM          = { 76582836906465, 5, 58, 502, 76 },
	BerylM762    = { 138299076441864, 12, 5, 487, 182 },
	Crossbow     = { 118827903190331, 5, 46, 502, 100 },
	Crowbar      = { 91142589761768, 5, 43, 502, 105 },
	DBS          = { 83682052996802, 5, 31, 502, 129 },
	FlareGun     = { 88109691877549, 129, 5, 253, 182 },
	Frag         = { 91822229769058, 199, 5, 114, 182 },
	Groza        = { 125502591152167, 83, 5, 345, 182 },
	HK416        = { 75480352720055, 5, 10, 502, 172 },
	Kar98k       = { 90739407046125, 5, 50, 502, 91 },
	M16A4        = { 82012583157327, 5, 22, 502, 147 },
	M24          = { 106269816344865, 5, 52, 502, 88 },
	M249         = { 137329088451700, 5, 34, 502, 124 },
	Machete      = { 114244420012469, 5, 67, 502, 57 },
	MicroUZI     = { 116453680159832, 167, 5, 178, 182 },
	Mini14       = { 95764084533627, 5, 43, 502, 105 },
	Mk14         = { 73310342469842, 5, 42, 502, 108 },
	Molotov      = { 94362176204488, 229, 5, 54, 182 },
	P18C         = { 90232724313734, 132, 5, 248, 182 },
	P92          = { 81444246146062, 116, 5, 280, 182 },
	Pan          = { 72367666307259, 16, 5, 480, 182 },
	R1895        = { 77767601308983, 129, 5, 254, 182 },
	S12K         = { 117670395151902, 5, 42, 502, 108 },
	S1897        = { 137481849911503, 5, 51, 502, 90 },
	S686         = { 120305300238479, 5, 56, 502, 80 },
	SCARL        = { 131910970902141, 5, 13, 502, 165 },
	SKS          = { 135967127897534, 5, 44, 502, 103 },
	SLR          = { 126660392613375, 5, 47, 502, 98 },
	Sickle       = { 81484605322360, 81, 5, 349, 182 },
	Smoke        = { 129790257579897, 212, 5, 87, 182 },
	Stun         = { 80246381081987, 215, 5, 82, 182 },
	Tommy        = { 87703034950234, 5, 13, 502, 166 },
	UMP45        = { 81378999480722, 24, 5, 464, 182 },
	VSS          = { 80417723796089, 5, 31, 502, 129 },
	Vector       = { 113567504757099, 16, 5, 479, 182 },
}
local ICON_ATLAS = {
	RedDot       = { 3, 402, 260, 91, 120 },
	Holo         = { 3, 132, 147, 120, 90 },
	Canted       = { 2, 13, 4, 102, 120 },
	Scope2x      = { 3, 132, 403, 120, 90 },
	Scope3x      = { 3, 260, 406, 120, 83 },
	Scope4x      = { 3, 388, 417, 120, 62 },
	Scope6x      = { 4, 4, 45, 120, 38 },
	Scope8x      = { 4, 132, 48, 120, 32 },
	Scope15x     = { 3, 4, 434, 120, 28 },
	Helmet1      = { 3, 260, 12, 120, 104 },
	Helmet2      = { 3, 388, 14, 120, 100 },
	Helmet3      = { 3, 4, 133, 120, 118 },
	Vest1        = { 4, 138, 260, 108, 120 },
	Vest2        = { 4, 266, 260, 108, 120 },
	Vest3        = { 4, 395, 260, 106, 120 },
	Backpack1    = { 1, 266, 260, 107, 120 },
	Backpack2    = { 1, 390, 260, 116, 120 },
	Backpack3    = { 1, 17, 388, 94, 120 },
	Ghillie      = { 2, 388, 405, 120, 86 },
}

local function invApplyIcon(img, key)
	if not img or type(key) ~= "string" then return false end
	local own = ICON_SELF[key]
	if own then
		img.Image = "rbxassetid://" .. tostring(own[1])
		img.ImageRectOffset = Vector2.new(own[2], own[3])
		img.ImageRectSize = Vector2.new(own[4], own[5])
		return true
	end
	local at = ICON_ATLAS[key]
	if at then
		img.Image = ATLAS_ID[at[1]]
		img.ImageRectOffset = Vector2.new(at[2], at[3])
		img.ImageRectSize = Vector2.new(at[4], at[5])
		return true
	end
	return false
end

local function invWeaponConfig()
	if _panel.wcfg ~= nil then return _panel.wcfg or nil end
	local ok, mod = pcall(function()
		return require(game:GetService("ReplicatedStorage").RELOCATED_MODULES.Systems.Gameplay.WeaponSystem.SystemPackage.WeaponConfig)
	end)
	_panel.wcfg = (ok and type(mod) == "table" and type(mod.get) == "function") and mod or false
	return _panel.wcfg or nil
end

local function invMagCap(weaponId)
	local wc = invWeaponConfig()
	if not wc or not weaponId then return nil end
	local ok, w = pcall(function() return wc.get(weaponId) end)
	if ok and type(w) == "table" then return tonumber(w.MagSize) end
	return nil
end

local function invLiveAmmo(m)
	if not m or m ~= LP.Character then return nil end
	if not WeaponClientService or not WeaponClientService.getState then return nil end
	local ok, st = pcall(WeaponClientService.getState)
	if ok and type(st) == "table" and tonumber(st.ammo) then
		return tonumber(st.ammo), tonumber(st.reserve) or 0
	end
	return nil
end

local function invTargetWeapons(m)
	local out, seen = {}, {}
	local cg = m:FindFirstChild("CombatGear")
	local function opticOf(id)
		if not cg then return nil end
		for _, w in ipairs(cg:GetChildren()) do
			if w:IsA("Model") and (w:GetAttribute("WeaponId") == id or w.Name == id) then
				local o = w:GetAttribute("Att_Optic")
				if o and o ~= "" then return tostring(o) end
				return nil
			end
		end
		return nil
	end
	local function add(id, optic)
		if type(id) ~= "string" or id == "" or seen[id] then return end
		seen[id] = true
		out[#out + 1] = { id = id, optic = optic or opticOf(id) }
	end
	add(tostring(m:GetAttribute("Equipped") or ""))
	local stow = m:GetAttribute("SwapStow")
	if type(stow) == "string" then add(string.match(stow, ":(.+)$") or stow) end
	if cg then
		for _, w in ipairs(cg:GetChildren()) do
			if w:IsA("Model") then
				local o = w:GetAttribute("Att_Optic")
				add(tostring(w:GetAttribute("WeaponId") or w.Name), (o and o ~= "") and tostring(o) or nil)
			end
		end
	end
	return out
end

local function panelParent()
	local ok, h = pcall(function() return gethui and gethui() end)
	if ok and h then return h end
	local ok2, cg = pcall(function() return game:GetService("CoreGui") end)
	if ok2 and cg then return cg end
	return LP:FindFirstChild("PlayerGui")
end

local function makeLabel(parent, size, pos, textSize, font, align)
	local l = Instance.new("TextLabel")
	l.Size = size
	l.Position = pos
	l.BackgroundTransparency = 1
	l.Font = font or Enum.Font.Gotham
	l.TextSize = textSize
	l.TextXAlignment = align or Enum.TextXAlignment.Left
	l.TextYAlignment = Enum.TextYAlignment.Center
	l.TextColor3 = INV.Color
	l.Text = ""
	l.RichText = false
	l.Parent = parent
	return l
end

local function makeCard(parent, width, height, order)
	local card = Instance.new("Frame")
	card.Size = UDim2.fromOffset(width, height)
	card.BackgroundColor3 = Color3.fromRGB(26, 26, 30)
	card.BackgroundTransparency = 0.18
	card.BorderSizePixel = 0
	card.LayoutOrder = order
	card.Parent = parent
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 6)
	c.Parent = card

	local icon = Instance.new("ImageLabel")
	icon.Size = UDim2.fromOffset(width - 12, 56)
	icon.Position = UDim2.fromOffset(6, 6)
	icon.BackgroundTransparency = 1
	icon.ImageTransparency = 1
	icon.ScaleType = Enum.ScaleType.Fit
	icon.Parent = card

	local name = makeLabel(card, UDim2.fromOffset(width - 12, 16), UDim2.fromOffset(6, 64), 13, Enum.Font.GothamMedium)

	local optRow = Instance.new("Frame")
	optRow.Size = UDim2.fromOffset(width - 12, 22)
	optRow.Position = UDim2.fromOffset(6, 82)
	optRow.BackgroundTransparency = 1
	optRow.Parent = card

	local optIcon = Instance.new("ImageLabel")
	optIcon.Size = UDim2.fromOffset(20, 20)
	optIcon.Position = UDim2.fromOffset(0, 1)
	optIcon.BackgroundTransparency = 1
	optIcon.ImageTransparency = 1
	optIcon.ScaleType = Enum.ScaleType.Fit
	optIcon.Parent = optRow

	local optName = makeLabel(optRow, UDim2.fromOffset(width - 36, 22), UDim2.fromOffset(24, 0), 11)
	optName.TextColor3 = Color3.fromRGB(176, 176, 184)

	local ammo = nil
	if height >= 150 then
		local box = Instance.new("Frame")
		box.Size = UDim2.fromOffset(width - 12, 44)
		box.Position = UDim2.fromOffset(6, 106)
		box.BackgroundColor3 = Color3.fromRGB(16, 16, 20)
		box.BackgroundTransparency = 0.05
		box.BorderSizePixel = 0
		box.Parent = card
		local bc = Instance.new("UICorner")
		bc.CornerRadius = UDim.new(0, 5)
		bc.Parent = box
		local bs = Instance.new("UIStroke")
		bs.Color = INV.Color
		bs.Transparency = 0.7
		bs.Thickness = 1
		bs.Parent = box
		local main = makeLabel(box, UDim2.fromOffset(width - 20, 24), UDim2.fromOffset(4, 2), 18, Enum.Font.GothamBold)
		local sub = makeLabel(box, UDim2.fromOffset(width - 20, 12), UDim2.fromOffset(4, 27), 10)
		sub.TextColor3 = Color3.fromRGB(146, 146, 156)
		ammo = { box = box, main = main, sub = sub }
	end

	return { card = card, icon = icon, name = name, optIcon = optIcon, optName = optName, ammo = ammo }
end

local function makeGearCard(parent, width, height, order)
	local card = Instance.new("Frame")
	card.Size = UDim2.fromOffset(width, height)
	card.BackgroundColor3 = Color3.fromRGB(26, 26, 30)
	card.BackgroundTransparency = 0.18
	card.BorderSizePixel = 0
	card.LayoutOrder = order
	card.Parent = parent
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 6)
	c.Parent = card

	local icon = Instance.new("ImageLabel")
	icon.Size = UDim2.fromOffset(width - 12, 62)
	icon.Position = UDim2.fromOffset(6, 4)
	icon.BackgroundTransparency = 1
	icon.ImageTransparency = 1
	icon.ScaleType = Enum.ScaleType.Fit
	icon.Parent = card

	local level = makeLabel(card, UDim2.fromOffset(width - 12, 16), UDim2.fromOffset(6, 70), 12, Enum.Font.GothamMedium, Enum.TextXAlignment.Center)
	return { card = card, icon = icon, level = level }
end


local function ensurePanel()
	if _panel.gui and _panel.gui.Parent then return _panel.gui end
	local parent = panelParent()
	if not parent then return nil end

	local gui = Instance.new("ScreenGui")
	gui.Name = "CeleryTargetPanel"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 999
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Enabled = false
	gui.Parent = parent

	local root = Instance.new("Frame")
	root.Name = "Root"
	root.Size = UDim2.fromOffset(352, 0)
	root.AutomaticSize = Enum.AutomaticSize.Y
	root.Position = UDim2.fromOffset(60, 180)
	root.BackgroundColor3 = Color3.fromRGB(14, 14, 17)
	root.BackgroundTransparency = 0.10
	root.BorderSizePixel = 0
	root.Parent = gui
	local rc = Instance.new("UICorner")
	rc.CornerRadius = UDim.new(0, 8)
	rc.Parent = root
	local rs = Instance.new("UIStroke")
	rs.Color = INV.Color
	rs.Transparency = 0.45
	rs.Thickness = 1
	rs.Parent = root

	local uiscale = Instance.new("UIScale")
	uiscale.Scale = tonumber(INV.Scale) or 1
	uiscale.Parent = root

	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 8)
	pad.PaddingBottom = UDim.new(0, 8)
	pad.PaddingLeft = UDim.new(0, 8)
	pad.PaddingRight = UDim.new(0, 8)
	pad.Parent = root

	local list = Instance.new("UIListLayout")
	list.FillDirection = Enum.FillDirection.Vertical
	list.Padding = UDim.new(0, 6)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = root

	local header = Instance.new("Frame")
	header.Size = UDim2.new(1, 0, 0, 20)
	header.BackgroundTransparency = 1
	header.LayoutOrder = 1
	header.Parent = root
	local nameLabel = makeLabel(header, UDim2.new(1, -130, 1, 0), UDim2.fromOffset(0, 0), 14, Enum.Font.GothamBold)
	local killsLabel = makeLabel(header, UDim2.fromOffset(50, 20), UDim2.new(1, -120, 0, 0), 12, Enum.Font.GothamBold, Enum.TextXAlignment.Right)
	killsLabel.TextColor3 = Color3.fromRGB(196, 196, 204)
	killsLabel.Text = ""
	local distLabel = makeLabel(header, UDim2.fromOffset(70, 20), UDim2.new(1, -70, 0, 0), 14, Enum.Font.GothamBold, Enum.TextXAlignment.Right)
	distLabel.TextColor3 = Color3.fromRGB(196, 196, 204)

	local weaponRow = Instance.new("Frame")
	weaponRow.Size = UDim2.new(1, 0, 0, 154)
	weaponRow.BackgroundTransparency = 1
	weaponRow.LayoutOrder = 2
	weaponRow.Parent = root
	local wl = Instance.new("UIListLayout")
	wl.FillDirection = Enum.FillDirection.Horizontal
	wl.Padding = UDim.new(0, 6)
	wl.SortOrder = Enum.SortOrder.LayoutOrder
	wl.Parent = weaponRow

	local primary = makeCard(weaponRow, 160, 154, 1)
	local secondary = makeCard(weaponRow, 160, 108, 2)

	local gearRow = Instance.new("Frame")
	gearRow.Size = UDim2.new(1, 0, 0, 92)
	gearRow.BackgroundTransparency = 1
	gearRow.LayoutOrder = 3
	gearRow.Parent = root
	local gl = Instance.new("UIListLayout")
	gl.FillDirection = Enum.FillDirection.Horizontal
	gl.Padding = UDim.new(0, 6)
	gl.SortOrder = Enum.SortOrder.LayoutOrder
	gl.Parent = gearRow

	local helm = makeGearCard(gearRow, 105, 92, 1)
	local vest = makeGearCard(gearRow, 105, 92, 2)
	local bag = makeGearCard(gearRow, 105, 92, 3)

	_panel.gui = gui
	_panel.root = root
	_panel.header = header
	_panel.weaponRow = weaponRow
	_panel.gearRow = gearRow
	_panel.nameLabel = nameLabel
	_panel.killsLabel = killsLabel
	_panel.distLabel = distLabel
	_panel.cards = { primary = primary, secondary = secondary }
	_panel.armor = { helm = helm, vest = vest, bag = bag }
	_panel.stroke = rs
	_panel.uiscale = uiscale

	local dragging, dragStart, startPos = false, nil, nil
	root.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			dragStart = input.Position
			startPos = root.Position
			input.Changed:Connect(function()
				if input.UserInputState == Enum.UserInputState.End then dragging = false end
			end)
		end
	end)
	game:GetService("UserInputService").InputChanged:Connect(function(input)
		if not dragging or not dragStart then return end
		if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
			local d = input.Position - dragStart
			root.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
		end
	end)
	return gui
end

local function syncPanelLayout()
	if not _panel.root then return end
	local showWeapon = INV.Weapon ~= false
	local showArmor  = INV.Armor ~= false
	local showAmmo   = INV.Ammo ~= false
	local showDist   = INV.Distance ~= false
	local showKills  = INV.Kills ~= false
	local primary = _panel.cards and _panel.cards.primary
	if _panel.weaponRow then
		_panel.weaponRow.Visible = showWeapon
		_panel.weaponRow.Size = UDim2.new(1, 0, 0, showAmmo and 154 or 108)
	end
	if primary then
		primary.card.Size = UDim2.fromOffset(160, showAmmo and 154 or 108)
		if primary.ammo then primary.ammo.box.Visible = showAmmo end
	end
	if _panel.gearRow then _panel.gearRow.Visible = showArmor end
	if _panel.distLabel then _panel.distLabel.Visible = showDist end
	if _panel.killsLabel then _panel.killsLabel.Visible = showKills end
	if _panel.nameLabel then
		local right = (showKills and 50 or 0) + (showDist and 70 or 0)
		_panel.nameLabel.Size = UDim2.new(1, -right, 1, 0)
	end
end

local function fillWeaponCard(card, w, model)
	if not card then return end
	if not w then
		card.icon.ImageTransparency = 1
		card.name.Text = "EMPTY"
		card.name.TextColor3 = Color3.fromRGB(130, 130, 138)
		card.optIcon.ImageTransparency = 1
		card.optName.Text = "NO WEAPON"
		if card.ammo then
			card.ammo.main.Text = "— / —"
			card.ammo.sub.Text = "MAG / RESERVE"
		end
		return
	end
	card.name.TextColor3 = INV.Color
	if invApplyIcon(card.icon, w.id) then card.icon.ImageTransparency = 0 else card.icon.ImageTransparency = 1 end
	card.name.Text = w.id
	if w.optic then
		if invApplyIcon(card.optIcon, w.optic) then card.optIcon.ImageTransparency = 0 else card.optIcon.ImageTransparency = 1 end
		card.optName.Text = w.optic
	else
		card.optIcon.ImageTransparency = 1
		card.optName.Text = "IRON SIGHTS"
	end
	if card.ammo then
		local mag, res = invLiveAmmo(model)
		if mag then
			card.ammo.main.Text = string.format("%d / %d", mag, res)
			card.ammo.sub.Text = "MAG / RESERVE"
		else
			local cap = invMagCap(w.id)
			card.ammo.main.Text = cap and string.format("%d / ?", cap) or "? / ?"
			card.ammo.sub.Text = "MAG / RESERVE"
		end
	end
end

local function fillGearCard(slot, level, base, note)
	if not slot then return end
	local lv = tonumber(level) or 0
	if lv <= 0 then
		slot.icon.ImageTransparency = 1
		slot.level.Text = "NONE"
		slot.level.TextColor3 = Color3.fromRGB(130, 130, 138)
		return
	end
	slot.level.TextColor3 = INV.Color
	if invApplyIcon(slot.icon, base .. tostring(lv)) then slot.icon.ImageTransparency = 0 else slot.icon.ImageTransparency = 1 end
	slot.level.Text = "LV " .. tostring(lv) .. (note and (" · " .. note) or "")
end

local function applyPanelData(m, a)
	local weapons = invTargetWeapons(m)
	fillWeaponCard(_panel.cards.primary, weapons[1], m)
	fillWeaponCard(_panel.cards.secondary, weapons[2], m)
	fillGearCard(_panel.armor.helm, a.HelmetLevel, "Helmet")
	fillGearCard(_panel.armor.vest, a.VestLevel, "Vest")
	fillGearCard(_panel.armor.bag, a.BackpackLevel, "Backpack", a.Ghillie == true and "GHILLIE" or nil)
	_panel.nameLabel.Text = tostring(a.DisplayName or m.Name)
end

local function renderPanel()
	if not INV.Panel then
		if _panel.gui then _panel.gui.Enabled = false end
		return
	end
	if _panel.root then syncPanelLayout() end
	local cam = Workspace.CurrentCamera
	if not cam then return end
	local mid = Vector2.new(cam.ViewportSize.X / 2, cam.ViewportSize.Y / 2)
	local fov = tonumber(CONFIG.AimbotFOV) or 150
	local best, bestDist = nil, nil
	for _, m in ipairs(targetModels()) do
		if m ~= LP.Character or INV._forceSelf then
			local ref = m:FindFirstChild("HeadHB") or m:FindFirstChild("Head")
				or m:FindFirstChild("WallHull") or m:FindFirstChild("HumanoidRootPart")
			if ref then
				local sp = cam:WorldToViewportPoint(ref.Position)
				if sp.Z > 0 then
					local d = (Vector2.new(sp.X, sp.Y) - mid).Magnitude
					if d <= fov and (not bestDist or d < bestDist) then best, bestDist = m, d end
				end
			end
		end
	end
	if not best then
		if _panel.gui then _panel.gui.Enabled = false end
		_panel.key = nil
		return
	end
	local gui = ensurePanel()
	if not gui then return end
	gui.Enabled = true
	local a = attrs(best)
	local sig = table.concat({
		best.Name,
		tostring(a.Equipped), tostring(a.SwapStow),
		tostring(a.HelmetLevel), tostring(a.VestLevel), tostring(a.BackpackLevel),
		tostring(a.Ghillie), tostring(a.DisplayName),
	}, "|")
	if sig ~= _panel.key then
		_panel.key = sig
		applyPanelData(best, a)
	end
	local hull = best:FindFirstChild("WallHull") or best:FindFirstChild("HumanoidRootPart")
	if hull and _panel.distLabel then
		_panel.distLabel.Text = tostring(math.floor((myPos() - hull.Position).Magnitude)) .. "m"
	end
	if _panel.killsLabel then
		_panel.killsLabel.Text = tostring(a.Kills or 0) .. " K"
	end
end

pcall(invWeaponConfig)
pcall(ensurePanel)

getgenv().CeleryInvInternal = {
	weaponConfig = invWeaponConfig,
	targetWeapons = invTargetWeapons,
	applyPanelData = applyPanelData,
	panel = _panel,
	ensure = ensurePanel,
}

RunService.RenderStepped:Connect(function()
	if getgenv()._appleHubGen ~= MY_GEN then
		for m, d in pairs(_invDraw) do
			for _, o in ipairs(d.lines) do pcall(function() o:Remove() end) end
			_invDraw[m] = nil
		end
		if _invHud.obj then pcall(function() _invHud.obj:Remove() end) _invHud.obj = nil end
		if _panel.gui then pcall(function() _panel.gui:Destroy() end) _panel.gui = nil end
		return
	end
	if not INV.Enabled then
		for m, d in pairs(_invDraw) do
			for _, t in ipairs(d.lines) do t.Visible = false end
		end
		if _invHud.obj then _invHud.obj.Visible = false end
		if _panel.gui then _panel.gui.Enabled = false end
		return
	end
	local ok, err = pcall(renderPanel)
	if not ok then
		local now = os.clock()
		if now - (INV._errAt or 0) > 1 then
			INV._errAt = now
			warn("[inventory-panel] error: " .. tostring(err))
		end
	end
	if INV.TextStack then
		local ok2, err2 = pcall(renderInventory)
		if not ok2 then
			local now = os.clock()
			if now - (INV._errAt or 0) > 1 then
				INV._errAt = now
				warn("[inventory-esp] error: " .. tostring(err2))
			end
		end
	else
		for m, d in pairs(_invDraw) do
			for _, t in ipairs(d.lines) do t.Visible = false end
		end
	end
end)

getgenv().AppleHub = { CONFIG = CONFIG, STATE = STATE }

local combatGroup = Tabs.Combat:AddLeftGroupbox("No Recoil")
combatGroup:AddToggle("Combat_NoRecoil", {
	Text = "No Recoil",
	Default = CONFIG.NoRecoil,
	Tooltip = "hooks CameraClientService.addRecoil/kick/getKick",
	Callback = function(v)
		local applied = setNoRecoil(v)
		notify("no recoil: " .. tostring(applied))
	end,
})

local predGroup = Tabs.Combat:AddLeftGroupbox("Prediction & Humaniser")
predGroup:AddToggle("Combat_Predict", {
	Text = "Ballistic Prediction",
	Default = CONFIG.Predict,
	Tooltip = "leads moving targets and compensates drop from the weapon's real velocity, drag and current zeroing",
	Callback = function(v) CONFIG.Predict = v end,
})
predGroup:AddSlider("Combat_PredictLead", {
	Text = "Lead Scale",
	Min = 0, Max = 2, Default = CONFIG.PredictLead, Rounding = 2,
	Tooltip = "1 = true lead (target speed x flight time), 0 = aim at body",
	Callback = function(v) CONFIG.PredictLead = v end,
})
predGroup:AddSlider("Combat_PredictDrop", {
	Text = "Drop Scale",
	Min = 0, Max = 2, Default = CONFIG.PredictDrop, Rounding = 2,
	Tooltip = "1 = full drop compensation relative to the current zero, 0 = ignore drop",
	Callback = function(v) CONFIG.PredictDrop = v end,
})
predGroup:AddSlider("Combat_PredictSmooth", {
	Text = "Track Smoothing",
	Min = 0.05, Max = 1, Default = CONFIG.PredictSmooth, Rounding = 2,
	Tooltip = "higher = steadier lead, slower to react to direction changes",
	Callback = function(v) CONFIG.PredictSmooth = v end,
})
predGroup:AddButton("Weapon ballistics", function()
	local s = currentWeaponStats()
	notify(string.format("%s  v0=%.0f studs/s  drag=%.2f  G=%.1f  zero=%dm  t@300m=%.2fs",
		tostring(s.id), s.v0, s.drag, PREDICT.G, currentZeroing(),
		flightTime(300 * PREDICT.STUDS_PER_M, s.v0, s.drag)))
end)
predGroup:AddSlider("Combat_AimbotHitChance", {
	Text = "Hit Chance",
	Min = 0, Max = 1, Default = CONFIG.AimbotHitChance, Rounding = 2,
	Tooltip = "chance each shot lands on target. Lower = more misses.",
	Callback = function(v) CONFIG.AimbotHitChance = v end,
})
predGroup:AddToggle("Combat_AimbotHumanize", {
	Text = "Humanise Aim",
	Default = CONFIG.AimbotHumanize,
	Tooltip = "adds random jitter so aim looks less robotic.",
	Callback = function(v) CONFIG.AimbotHumanize = v end,
})
predGroup:AddSlider("Combat_AimbotJitter", {
	Text = "Jitter (px)",
	Min = 0, Max = 10, Default = CONFIG.AimbotJitter, Rounding = 0.1,
	Tooltip = "random aim offset per frame when humanising is on.",
	Callback = function(v) CONFIG.AimbotJitter = v end,
})
predGroup:AddSlider("Combat_AimbotReaction", {
	Text = "Reaction (frames)",
	Min = 0, Max = 30, Default = CONFIG.AimbotReaction, Rounding = 1,
	Tooltip = "frames to wait before tracking a new target.",
	Callback = function(v) CONFIG.AimbotReaction = v end,
})

local aimGroup = Tabs.Combat:AddRightGroupbox("Aimbot (Bots)")
aimStatusLabel = aimGroup:AddLabel("idle — right click to lock")
aimGroup:AddToggle("Combat_Aimbot", {
	Text = "Aimbot",
	Default = CONFIG.Aimbot,
	Tooltip = "locks camera onto nearest bot within FOV",
	Callback = function(v)
		CONFIG.Aimbot = v
		notify("aimbot: " .. tostring(v))
	end,
})
aimGroup:AddLabel("activates while holding RightClick")
aimGroup:AddDropdown("Combat_AimbotPart", {
	Text = "Target Part",
	Values = { "Head", "Torso", "Random" },
	Default = CONFIG.AimbotPart,
	Callback = function(v) CONFIG.AimbotPart = v end,
})
aimGroup:AddSlider("Combat_AimbotFOV", {
	Text = "FOV (pixels)",
	Min = 50, Max = 500, Default = CONFIG.AimbotFOV, Rounding = 1,
	Callback = function(v) CONFIG.AimbotFOV = v end,
})
aimGroup:AddSlider("Combat_AimbotSensitivity", {
	Text = "mousemoverel Sensitivity",
	Min = 0.1, Max = 10, Default = CONFIG.AimbotSensitivity, Rounding = 1,
	Callback = function(v) CONFIG.AimbotSensitivity = v end,
})
aimGroup:AddSlider("Combat_AimbotMaxStep", {
	Text = "Max Step (px/frame)",
	Min = 3, Max = 60, Default = CONFIG.AimbotMaxStep, Rounding = 1,
	Tooltip = "hard cap so the camera can never be shoved off target; lower = smoother",
	Callback = function(v) CONFIG.AimbotMaxStep = v end,
})
aimGroup:AddToggle("Combat_AimbotVisible", {
	Text = "Visible Only",
	Default = CONFIG.AimbotVisible,
	Callback = function(v) CONFIG.AimbotVisible = v end,
})
aimGroup:AddToggle("Combat_AimbotCircle", {
	Text = "Draw FOV Circle",
	Default = CONFIG.AimbotCircle,
	Callback = function(v) CONFIG.AimbotCircle = v end,
})

local aimColorRow = aimGroup:AddLabel("FOV Color")
aimColorRow:AddColorPicker("Combat_AimbotColor", {
	Title = "FOV Color",
	Default = CONFIG.AimbotColor,
	Callback = function(c) CONFIG.AimbotColor = c end,
})

local espPlayerGroup = Tabs.ESP:AddLeftGroupbox("Real Players (Exunys)")
espPlayerGroup:AddToggle("ESP_PlayerESP", {
	Text = "Player ESP",
	Default = CONFIG.PlayerESP,
	Tooltip = "Exunys ESP for real players only",
	Callback = function(v) setPlayerESP(v) notify("player esp: " .. tostring(v)) end,
})
espPlayerGroup:AddLabel("players = exunys esp | bots = native (IsBot gate)")

local espBotGroup = Tabs.ESP:AddLeftGroupbox("Bots / AI (Native)")
espBotGroup:AddToggle("ESP_BotESP", {
	Text = "Bot ESP",
	Default = CONFIG.BotESP,
	Tooltip = "native Drawing renderer for IsBot models in Workspace.Live",
	Callback = function(v) CONFIG.BotESP = v notify("bot esp: " .. tostring(v)) end,
})
espBotGroup:AddToggle("ESP_ShowKnocked", {
	Text = "Show Knocked",
	Default = CONFIG.ShowKnocked,
	Callback = function(v) CONFIG.ShowKnocked = v end,
})
espBotGroup:AddToggle("ESP_ShowDead", {
	Text = "Show Dead",
	Default = CONFIG.ShowDead,
	Callback = function(v) CONFIG.ShowDead = v end,
})
espBotGroup:AddToggle("ESP_ZoneESP", {
	Text = "Zone ESP (next circle)",
	Default = CONFIG.ZoneESP,
	Tooltip = "draws next safe zone from MatchInfo attrs",
	Callback = function(v) CONFIG.ZoneESP = v notify("zone esp: " .. tostring(v)) end,
})

local espDist = espBotGroup:AddSlider("ESP_ESPDistance", {
	Text = "ESP Distance",
	Min = 250, Max = 5000, Default = CONFIG.ESPDistance, Rounding = 50,
	Callback = function(v) CONFIG.ESPDistance = v end,
})

local espBotElements = Tabs.ESP:AddRightGroupbox("Bot Elements")
espBotElements:AddToggle("ESP_BotBox", { Text = "Box", Default = CONFIG.BotBox, Callback = function(v) CONFIG.BotBox = v end })
espBotElements:AddToggle("ESP_BotName", { Text = "Name / Team / Dist / HP", Default = CONFIG.BotName, Callback = function(v) CONFIG.BotName = v end })
espBotElements:AddToggle("ESP_BotHealth", { Text = "Health Bar", Default = CONFIG.BotHealth, Callback = function(v) CONFIG.BotHealth = v end })
espBotElements:AddToggle("ESP_BotHeadDot", { Text = "Head Dot", Default = CONFIG.BotHeadDot, Callback = function(v) CONFIG.BotHeadDot = v end })
espBotElements:AddSlider("ESP_HeadDotMaxRadius", { Text = "Head Dot Max Radius (px)", Min = 1, Max = 8, Default = CONFIG.HeadDotMaxRadius, Rounding = 1, Callback = function(v) CONFIG.HeadDotMaxRadius = v end })
espBotElements:AddToggle("ESP_BotTracer", { Text = "Tracer", Default = CONFIG.BotTracer, Callback = function(v) CONFIG.BotTracer = v end })
espBotElements:AddToggle("ESP_BotDistance", { Text = "Distance (under box)", Default = CONFIG.BotDistance, Callback = function(v) CONFIG.BotDistance = v end })

local espColors = Tabs.ESP:AddRightGroupbox("Colors")
espColors:AddLabel("colors apply live · click a swatch row to open the palette")

local function addColorPicker(label, colorKey)
	local row = espColors:AddLabel(label)
	row:AddColorPicker("ESP_Color_" .. colorKey, {
		Title = label,
		Default = CONFIG.Color[colorKey],
		Callback = function(c) CONFIG.Color[colorKey] = c end,
	})
end

addColorPicker("Box — Alive", "alive")
addColorPicker("Box — Knocked", "knocked")
addColorPicker("Box — Dead", "dead")
addColorPicker("Name Text", "text")
addColorPicker("Head Dot", "dot")
addColorPicker("Tracer", "tracer")

local invGroup = Tabs.ESP:AddLeftGroupbox("Inventory ESP")
invGroup:AddToggle("Inv_Enabled", {
	Text = "Enable Inventory ESP",
	Default = INV.Enabled,
	Tooltip = "shows weapon, attachments, armor and gear beside each model",
	Callback = function(v) INV.Enabled = v notify("inventory esp: " .. tostring(v)) end,
})
invGroup:AddToggle("Inv_Weapon", {
	Text = "Weapon + Sight",
	Tooltip = "weapon name and its equipped optic only",
	Default = INV.Weapon,
	Callback = function(v) INV.Weapon = v end,
})
invGroup:AddToggle("Inv_Armor", {
	Text = "Armor (Helmet/Vest/Bag)",
	Default = INV.Armor,
	Callback = function(v) INV.Armor = v end,
})
invGroup:AddToggle("Inv_Ammo", {
	Text = "Ammo HUD (self)",
	Default = INV.Ammo,
	Tooltip = "ammo is client-local, so it renders as a fixed bottom-centre HUD for your own weapon",
	Callback = function(v) INV.Ammo = v end,
})
invGroup:AddToggle("Inv_Kills", {
	Text = "Kills",
	Default = INV.Kills,
	Callback = function(v) INV.Kills = v end,
})
invGroup:AddToggle("Inv_Distance", {
	Text = "Distance",
	Default = INV.Distance,
	Callback = function(v) INV.Distance = v end,
})
invGroup:AddToggle("Inv_Panel", {
	Text = "Target Panel",
	Default = INV.Panel,
	Tooltip = "draggable box showing weapons, armour and ammo for the target in the FOV",
	Callback = function(v) INV.Panel = v end,
})
invGroup:AddSlider("Inv_Scale", {
	Text = "Panel Scale",
	Min = 50, Max = 200, Default = 100, Rounding = 1,
	Tooltip = "scales the whole target box larger or smaller",
	Callback = function(v)
		INV.Scale = v / 100
		if _panel.uiscale then _panel.uiscale.Scale = INV.Scale end
	end,
})
invGroup:AddToggle("Inv_TextStack", {
	Text = "Old Text Stack",
	Default = INV.TextStack,
	Tooltip = "legacy per-model text list (off by default)",
	Callback = function(v) INV.TextStack = v end,
})
local invColorRow = invGroup:AddLabel("Text Color")
invColorRow:AddColorPicker("Inv_Color", {
	Title = "Text Color",
	Default = INV.Color,
	Callback = function(c) INV.Color = c end,
})


local visGroup = Tabs.Visuals:AddLeftGroupbox("World")
visGroup:AddButton("Print bot count", function() notify("bots: " .. tostring(#botModels())) end)

visGroup:AddToggle("Visuals_ZoomOn", {
	Text = "Zoom Enabled",
	Default = CONFIG.ZoomOn,
	Tooltip = "hold zoom key to zoom in",
	Callback = function(v) 
		CONFIG.ZoomOn = v 
	end,
})
visGroup:AddSlider("Visuals_ZoomFOV", {
	Text = "Zoom FOV",
	Min = 1, Max = 60, Default = CONFIG.ZoomFOV, Rounding = 1,
	Callback = function(v) CONFIG.ZoomFOV = v end,
})

local zoomKeyRow = visGroup:AddLabel("Zoom Key")
zoomKeyRow:AddKeyPicker("Visuals_ZoomKey", {
	Text = "Zoom Key",
	Default = CONFIG.ZoomKey,
	Mode = "Always",
	Callback = function(v) CONFIG.ZoomKey = v end,
})

local lightGroup = Tabs.Visuals:AddRightGroupbox("Sky editor")
lightGroup:AddToggle("Visuals_SkyboxEnabled", {
	Text = "Custom Skybox",
	Default = CONFIG.SkyboxEnabled,
	Tooltip = "replaces all skybox faces with your asset IDs (upload images to Roblox first)",
	Callback = function(v) CONFIG.SkyboxEnabled = v end,
})


lightGroup:AddInput("Visuals_SkyboxID", {
	Text = "Skybox Asset ID",
	Default = CONFIG.SkyboxBk or "",
	Placeholder = "rbxassetid://0",
	Tooltip = "paste one rbxassetid://... — applies to all 6 skybox faces",
	Callback = function(v)
		local id = v or ""
		for _, k in ipairs({ "SkyboxBk", "SkyboxDn", "SkyboxFt", "SkyboxLf", "SkyboxRt", "SkyboxUp" }) do
			CONFIG[k] = id
		end
	end,
})


lightGroup:AddToggle("Visuals_FullBright", {
	Text = "Full Bright",
	Default = CONFIG.FullBright,
	Tooltip = "makes the game bright even at night",
	Callback = function(v) CONFIG.FullBright = v end,
})
lightGroup:AddToggle("Visuals_FoliageRemover", {
	Text = "Foliage Remover",
	Default = CONFIG.FoliageRemover,
	Tooltip = "removes leaf parts for visibility",
	Callback = function(v) CONFIG.FoliageRemover = v end,
})
lightGroup:AddToggle("Visuals_FoliageDestroy", {
	Text = "Destroy Foliage",
	Default = CONFIG.FoliageDestroy,
	Tooltip = "destroy leaf parts instead of making them transparent",
	Callback = function(v) CONFIG.FoliageDestroy = v end,
})

local function applySkyPreset(id, name)
	CONFIG.SkyboxEnabled = true
	local t = Toggles["Visuals_SkyboxEnabled"]
	if t then t:SetValue(true) end
	for _, k in ipairs({ "SkyboxBk", "SkyboxDn", "SkyboxFt", "SkyboxLf", "SkyboxRt", "SkyboxUp" }) do
		CONFIG[k] = id
	end
	local d = Options["Visuals_SkyboxID"]
	if d then d:SetValue(id) end
	notify("sky: " .. name)
end

lightGroup:AddButton("Apple Sky", function() applySkyPreset("rbxassetid://99733742420279", "Apple Sky") end)
lightGroup:AddButton("Night", function() applySkyPreset("rbxassetid://151112238", "Night") end)
lightGroup:AddButton("Restore Default Sky", function()
	CONFIG.SkyboxEnabled = false
	local t = Toggles["Visuals_SkyboxEnabled"]
	if t then t:SetValue(false) end
	local d = Options["Visuals_SkyboxID"]
	if d then d:SetValue("") end

	local defaults = {
		SkyboxBk = "rbxassetid://91458024",
		SkyboxDn = "rbxassetid://91457980",
		SkyboxFt = "rbxassetid://91458024",
		SkyboxLf = "rbxassetid://91458024",
		SkyboxRt = "rbxassetid://91458024",
		SkyboxUp = "rbxassetid://91458002",
	}
	for _, sky in ipairs(Lighting:GetChildren()) do
		if sky:IsA("Sky") then
			for face, url in pairs(defaults) do
				pcall(function() sky[face] = url end)
			end
		end
	end
	notify("sky: default restored")
end)

lightGroup:AddSlider("Visuals_ClockTime", {
	Text = "Clock Time",
	Min = 0, Max = 24, Default = CONFIG.ClockTime, Rounding = 1,
	Callback = function(v) CONFIG.ClockTime = v end,
})
lightGroup:AddSlider("Visuals_FogEnd", {
	Text = "Fog End",
	Min = 100, Max = 100000, Default = CONFIG.FogEnd, Rounding = 100,
	Callback = function(v) CONFIG.FogEnd = v end,
})
lightGroup:AddSlider("Visuals_FogStart", {
	Text = "Fog Start",
	Min = 0, Max = 10000, Default = CONFIG.FogStart, Rounding = 10,
	Callback = function(v) CONFIG.FogStart = v end,
})

local camOffsetGroup = Tabs.Visuals:AddLeftGroupbox("Camera Offset")
camOffsetGroup:AddToggle("CamOffset_Enabled", {
	Text = "Enable Camera Offset",
	Default = CONFIG.CamOffset,
	Tooltip = "elevate your camera above cover while your real position stays put",
	Callback = function(v) CONFIG.CamOffset = v _camOffset.enabled = v end,
})
camOffsetGroup:AddSlider("CamOffset_Height", {
	Text = "Height (studs)",
	Min = 10, Max = 60, Default = CONFIG.CamOffsetH, Rounding = 1,
	Tooltip = "how far above your real position the camera floats",
	Callback = function(v) CONFIG.CamOffsetH = v _camOffset.height = v end,
})
camOffsetGroup:AddLabel("Offset Key"):AddKeyPicker("CamOffset_Key", {
	Text = "Offset Key",
	Default = CONFIG.CamOffsetKey,
	Mode = "Toggle",
	Callback = function(v)
		CONFIG.CamOffsetKey = v
		_camOffset.active = false
	end,
})

local menuGroup = Tabs.Settings:AddLeftGroupbox("Menu")
menuGroup:AddButton("Unload", function() Library:Unload() end)
menuGroup:AddLabel("Menu bind"):AddKeyPicker("MenuKeybind", { Default = "RightShift", NoUI = true, Text = "Menu keybind" })
Library.ToggleKeybind = Options.MenuKeybind

ThemeManager:SetLibrary(Library)
SaveManager:SetLibrary(Library)
SaveManager:IgnoreThemeSettings()
SaveManager:SetIgnoreIndexes({ "MenuKeybind", "Visuals_ZoomKey", "Visuals_ZoomOn", "Combat_Aimbot", "Combat_AimbotSensitivity" })
ThemeManager:SetFolder("AppleHubLinoria")
SaveManager:SetFolder("AppleHubLinoria/apple_hub")
SaveManager:BuildConfigSection(Tabs.Settings)
ThemeManager:ApplyToTab(Tabs.Settings)
SaveManager:LoadAutoloadConfig()

CONFIG.ZoomOn = true
local t = Toggles["Visuals_ZoomOn"]
if t then t:SetValue(true) end

CONFIG.Aimbot = true
local aimTog = Toggles["Combat_Aimbot"]
if aimTog then aimTog:SetValue(true) end

	local function cleanup()
		for m in pairs(_botDraw) do killBot(m) end
		_bodyCache = {}
		for _, l in ipairs(_zoneLines) do pcall(function() l:Remove() end) end
		_zoneLines = {}
		if ESP then pcall(function() ESP.Settings.Enabled = false end) end
		removeRecoilHooks()
		if aimCircle then pcall(function() aimCircle:Remove() end) end
		pcall(function()
			RunService:UnbindFromRenderStep("applehub_zoom")
			if Workspace.CurrentCamera and zoomBase then
				Workspace.CurrentCamera.FieldOfView = zoomBase
			end
		end)
		pcall(function()
			RunService:UnbindFromRenderStep("applehub_camOffset")
		end)
		pcall(function()
			RunService:UnbindFromRenderStep("applehub_foliage")
		end)
		print("[apple-hub] unloaded")
	end

local oldUnload = Library.Unload
Library.Unload = function(...)
	cleanup()
	if oldUnload then oldUnload(...) end
end

print("[apple-hub] build 12-09-C loaded — RightShift for menu")

local zoomToggleKey = Enum.KeyCode.RightControl
UserInputService.InputBegan:Connect(function(input, gp)
	if gp then return end
	if input.KeyCode == zoomToggleKey then
		CONFIG.ZoomOn = not CONFIG.ZoomOn
		local t = Toggles["Visuals_ZoomOn"]
		if t then t:SetValue(CONFIG.ZoomOn) end
		notify("Zoom " .. (CONFIG.ZoomOn and "enabled" or "disabled") .. " (RightControl)")
	end
end)

UserInputService.InputBegan:Connect(function(input, gp)
	if gp then return end
	local spec = resolveKey(CONFIG.CamOffsetKey) or { key = Enum.KeyCode.LeftAlt }
	if spec.key and input.KeyCode == spec.key then
		_camOffset.active = not _camOffset.active
		notify("Camera Offset " .. (_camOffset.active and "elevated" or "grounded") .. " (" .. tostring(CONFIG.CamOffsetKey) .. ")")
	end
end)

do
	local SILENT = {
		Enabled = false,
		Part = "Head",
		FOV = 260,
		Predict = true,
		PredictLead = 1,
		PredictDrop = 1,
		VisibleOnly = false,
		Smart = false,
		Base = false,
		Circle = true,
		CircleColor = Color3.fromRGB(0, 210, 255),
		_hooked = false,
		_orig = {},
		_status = nil,
		_circle = nil,
		_part = nil,
	}

	getgenv()._appleSilent = SILENT

	local function validTarget(model)
		if not model then return false end
		local hum = model:FindFirstChildOfClass("Humanoid")
		if not (hum and hum.Health > 0) then return false end
		return true
	end

	local function partVisible(model, part)
		if not SILENT.VisibleOnly then return true end
		local params = RaycastParams.new()
		params.FilterDescendantsInstances = { LP.Character }
		params.FilterType = Enum.RaycastFilterType.Exclude
		local hit = Workspace:Raycast(Camera.CFrame.Position, part.Position - Camera.CFrame.Position, params)
		if not hit then return true end
		return hit.Instance:IsDescendantOf(model)
	end

	local function silentPartOf(model)
		if SILENT.Part == "Torso" then
			return model:FindFirstChild("WallHull") or model:FindFirstChild("HumanoidRootPart") or model:FindFirstChild("Torso")
		end
		return model:FindFirstChild("HeadHB") or model:FindFirstChild("Head")
	end

	local function partCandidates(model)
		local out = {}
		for _, p in ipairs(model:GetChildren()) do
			if p:IsA("BasePart") then
				local name = p.Name
				if name == "Head" or name == "HeadHB" or name == "Torso" then
					out[#out + 1] = p
				end
			end
		end
		return out
	end

	local function playerTargets()
		local out = {}
		for _, plr in ipairs(Players:GetPlayers()) do
			if plr == LP then continue end
			local char = plr.Character
			if not char then continue end
			local hum = char:FindFirstChildOfClass("Humanoid")
			if hum and hum.Health > 0 then
				out[#out + 1] = char
			end
		end
		return out
	end

	local function silentPick()
		if not SILENT.Smart and not SILENT.Base then return nil end
		local cursor = UserInputService:GetMouseLocation()
		local best, bestPx = nil, nil
		local function tryModel(model)
			if not validTarget(model) then return end
			local parts
			if SILENT.Smart then
				parts = partCandidates(model)
			else
				local p = silentPartOf(model)
				if p then parts = { p } end
			end
			if not parts then return end
			for _, part in ipairs(parts) do
				local sp = Camera:WorldToViewportPoint(part.Position)
				if not (sp and sp.Z > 0) then continue end
				local px = (Vector2.new(sp.X, sp.Y) - cursor).Magnitude
				if not (px <= SILENT.FOV and (not bestPx or px < bestPx)) then continue end
				if not partVisible(model, part) then continue end
				best, bestPx = { model = model, part = part }, px
			end
		end
		for _, model in ipairs(botModels()) do tryModel(model) end
		for _, char in ipairs(playerTargets()) do tryModel(char) end
		if best then
			local torso = best.model:FindFirstChild("HumanoidRootPart") or best.model:FindFirstChild("Torso")
			if torso then trackVelocity(best.model, torso.Position) end
		end
		return best
	end

	local function silentDirection(from)
		local pick = silentPick()
		if not pick then return nil end
		local aimWorld = pick.part.Position
		if SILENT.Predict then
			aimWorld = predictAim(pick.part, pick.model, from)
		end
		local delta = aimWorld - from
		if delta.Magnitude < 0.01 then return nil end
		SILENT._target = pick.model.Name
		SILENT._part = pick.part.Name
		return delta.Unit
	end

	local function installSilentHooks()
		if SILENT._hooked then return true end
		local ok, camSvc = pcall(function()
			return resolveModule("RELOCATED_MODULES.Systems.Presentation.CameraSystem.SystemPackage.CameraClientService")
		end)
		if not ok or type(camSvc) ~= "table" then
			warn("[apple-silent] camera service unavailable")
			return false
		end

		local ray = camSvc.getAimRay
		local look = camSvc.getAimLook
		local from = camSvc.getAimFrom
		if type(ray) ~= "function" or type(look) ~= "function" then
			warn("[apple-silent] aim ray hooks unavailable")
			return false
		end

		local origRay
		local origLook

		getgenv()._appleSilentHookRay = hookfunction(ray, function(...)
			local origin, dir = origRay(...)
			if SILENT.Enabled then
				local redirect = silentDirection(origin)
				if redirect then return origin, redirect end
			end
			return origin, dir
		end)
		origRay = getgenv()._appleSilentHookRay
		SILENT._orig.getAimRay = origRay

		getgenv()._appleSilentHookLook = hookfunction(look, function(...)
			local dir = origLook(...)
			if SILENT.Enabled then
				local origin = type(from) == "function" and from() or Camera.CFrame.Position
				local redirect = silentDirection(origin)
				if redirect then return redirect end
			end
			return dir
		end)
		origLook = getgenv()._appleSilentHookLook
		SILENT._orig.getAimLook = origLook

		SILENT._hooked = true
		return true
	end

	local function restoreSilentHooks()
		if not SILENT._hooked then return end
		local ok, camSvc = pcall(function()
			return resolveModule("RELOCATED_MODULES.Systems.Presentation.CameraSystem.SystemPackage.CameraClientService")
		end)
		if ok and type(camSvc) == "table" then
			for name, original in pairs(SILENT._orig) do
				if type(camSvc[name]) == "function" then
					pcall(hookfunction, camSvc[name], original)
				end
			end
		end
		SILENT._orig = {}
		SILENT._hooked = false
		SILENT._target = nil
		SILENT._part = nil
	end

	SILENT.install = installSilentHooks
	SILENT.restore = restoreSilentHooks

	local silentGroup = Tabs.Combat:AddRightGroupbox("Silent Aim")
	silentGroup:AddToggle("Combat_SilentAim", {
		Text = "Silent Aim",
		Default = SILENT.Enabled,
		Tooltip = "redirects the weapon's fire ray to the closest bot; camera stays on your crosshair",
		Callback = function(v)
			SILENT.Enabled = v
			if v then
				local applied = installSilentHooks()
				notify("silent aim: " .. tostring(applied and "on" or "hook failed"))
			else
				notify("silent aim: off")
			end
		end,
	})
	silentGroup:AddDropdown("Combat_SilentPart", {
		Text = "Target Part",
		Values = { "Head", "Torso" },
		Default = SILENT.Part,
		Callback = function(v) SILENT.Part = v end,
	})
	silentGroup:AddToggle("Combat_SmartSilentAim", {
		Text = "Smart Silent Aim",
		Default = SILENT.Smart,
		Tooltip = "targets whichever body part is nearest your cursor",
		Callback = function(v) SILENT.Smart = v end,
	})
	silentGroup:AddToggle("Combat_BaseSilentAim", {
		Text = "Base Silent Aim",
		Default = SILENT.Base,
		Tooltip = "locks the fixed Target Part above, ignoring cursor position",
		Callback = function(v) SILENT.Base = v end,
	})
	silentGroup:AddSlider("Combat_SilentFOV", {
		Text = "Silent FOV (pixels)",
		Min = 50, Max = 500, Default = SILENT.FOV, Rounding = 1,
		Tooltip = "independent from the Aimbot FOV slider",
		Callback = function(v) SILENT.FOV = v end,
	})
	silentGroup:AddToggle("Combat_SilentCircle", {
		Text = "Show Silent FOV Circle",
		Default = SILENT.Circle,
		Callback = function(v) SILENT.Circle = v end,
	})
	local silentColorRow = silentGroup:AddLabel("Silent FOV Color")
	silentColorRow:AddColorPicker("Combat_SilentColor", {
		Title = "Silent FOV Color",
		Default = SILENT.CircleColor,
		Callback = function(c) SILENT.CircleColor = c end,
	})
	silentGroup:AddToggle("Combat_SilentPredict", {
		Text = "Lead + Drop",
		Default = SILENT.Predict,
		Callback = function(v) SILENT.Predict = v end,
	})
	silentGroup:AddSlider("Combat_SilentLead", {
		Text = "Silent Lead Scale",
		Min = 0, Max = 3, Default = SILENT.PredictLead, Rounding = 2,
		Tooltip = "higher = more lead for moving targets",
		Callback = function(v) SILENT.PredictLead = v end,
	})
	silentGroup:AddSlider("Combat_SilentDrop", {
		Text = "Silent Drop Scale",
		Min = 0, Max = 3, Default = SILENT.PredictDrop, Rounding = 2,
		Tooltip = "higher = more bullet-drop compensation",
		Callback = function(v) SILENT.PredictDrop = v end,
	})
	silentGroup:AddToggle("Combat_SilentVisible", {
		Text = "Visible Only",
		Default = SILENT.VisibleOnly,
		Callback = function(v) SILENT.VisibleOnly = v end,
	})
	SILENT._status = silentGroup:AddLabel("idle")

	pcall(function()
		SILENT._circle = Drawing.new("Circle")
		SILENT._circle.Thickness = 1
		SILENT._circle.NumSides = 64
		SILENT._circle.Filled = false
		SILENT._circle.Visible = false
	end)

	pcall(function()
		SILENT._tracer = Drawing.new("Line")
		SILENT._tracer.Thickness = 2
		SILENT._tracer.Transparency = 0.85
		SILENT._tracer.Visible = false
	end)

	RunService:BindToRenderStep("applehub_silent_status", Enum.RenderPriority.Last.Value, function()
		if SILENT._circle then
			local show = SILENT.Enabled and SILENT.Circle
			pcall(function()
				SILENT._circle.Visible = show
				if show then
					SILENT._circle.Position = Vector2.new(Camera.ViewportSize.X / 2, Camera.ViewportSize.Y / 2)
					SILENT._circle.Radius = SILENT.FOV
					SILENT._circle.Color = SILENT.CircleColor
				end
			end)
		end

		if SILENT._tracer then
			local pick = SILENT.Enabled and silentPick() or nil
			local show = pick ~= nil and SILENT.Enabled
			pcall(function()
				SILENT._tracer.Visible = show
				if show and pick and pick.part then
					local sp = Camera:WorldToViewportPoint(pick.part.Position)
					if sp and sp.Z > 0 then
						local mid = Vector2.new(Camera.ViewportSize.X / 2, Camera.ViewportSize.Y / 2)
						SILENT._tracer.From = mid
						SILENT._tracer.To = Vector2.new(sp.X, sp.Y)
						SILENT._tracer.Color = SILENT.CircleColor
					else
						SILENT._tracer.Visible = false
					end
				end
			end)
		end

		if not SILENT._status then return end
		local text
		if not SILENT.Enabled then
			text = "idle"
		elseif not SILENT._hooked then
			text = "hook failed"
		else
			text = "tracking " .. tostring(SILENT._target or "-") .. " [" .. tostring(SILENT._part or "-") .. "]"
		end
		pcall(function() SILENT._status:SetText(text) end)
	end)

	local function warmVelocities()
		for _, model in ipairs(botModels()) do
			if validTarget(model) then
				local hrp = model:FindFirstChild("HumanoidRootPart") or model:FindFirstChild("Torso")
				if hrp then trackVelocity(model, hrp.Position) end
			end
		end
		for _, char in ipairs(playerTargets()) do
			if validTarget(char) then
				local hrp = char:FindFirstChild("HumanoidRootPart") or char:FindFirstChild("Torso")
				if hrp then trackVelocity(char, hrp.Position) end
			end
		end
	end

	RunService:BindToRenderStep("applehub_silent_vel", Enum.RenderPriority.Last.Value, function()
		pcall(warmVelocities)
	end)

	local oldSilentUnload = Library.Unload
	Library.Unload = function(...)
		restoreSilentHooks()
		pcall(function() RunService:UnbindFromRenderStep("applehub_silent_status") end)
		pcall(function() RunService:UnbindFromRenderStep("applehub_silent_vel") end)
		if SILENT._circle then pcall(function() SILENT._circle:Remove() end) SILENT._circle = nil end
		if SILENT._tracer then pcall(function() SILENT._tracer:Remove() end) SILENT._tracer = nil end
		if oldSilentUnload then return oldSilentUnload(...) end
	end
end

print("[apple-hub] silent aim module loaded")