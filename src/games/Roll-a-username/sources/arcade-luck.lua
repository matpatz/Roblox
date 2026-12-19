--!nocheck
-- Roll-a-username: arcade luck farmer ("Signal Lost" / runner game).
--
-- The arcade's luck boost is validated server-side: the client sends its run
-- (seed is issued by `start`, then `result` carries the score + input log) and
-- the server replays that log through the exact same deterministic RunnerSim
-- that lives in ReplicatedStorage.Nameroll.ArcadeSim.RunnerSim.
--
-- So instead of playing, we read the seed, plan a run locally with that same
-- sim (it is a plain ModuleScript replicated to the client), verify it with
-- RunnerSim.replay, and submit the log. A score of 1800 (ArcadeRewards.GOALS.runner)
-- is perf = 1 => the maximum x5 luck on the next roll.
--
-- Server behaviour (measured):
--   * `result` is replayed server-side with the seed from `start`; it returns
--     { ok, score, perf, luck, coffee, banked } and sets the ArcadeLuck attribute.
--   * `result` is time-gated: it is only good for min(ticks, (now - start) / STEP)
--     ticks, so a run must sit for its simulated duration before submitting.
--   * pending runs are tracked per game (starting `flap` does not kill a pending
--     `runner` seed), but a second `start` of the *same* game replaces the first.
--   * two `result` calls in a row are rate-limited ("One moment…"); space them out.
--
-- Usage in an executor:
--   local ArcadeLuck = loadstring(readfile("Roll-a-username/sources/arcade-luck.lua"))()
--
--   local luck = ArcadeLuck.new()
--   luck.OnResult:Connect(function(result)
--       print("luck:", result.luck, "score:", result.score)
--   end)
--
--   local ok, result = luck:Run()   -- one max-luck run (blocks ~78s)
--   luck:Start()                    -- or farm in the background; luck:Stop() to stop
--
--   local plan = luck:Plan(seed)    -- deterministic input log for a seed, no network

local STEP = nil
local GRAVITY = 1150
local JUMP_V = 370

local Signal = {}
Signal.__index = Signal

function Signal.new()
	return setmetatable({ listeners = {} }, Signal)
end

function Signal:Connect(fn)
	assert(type(fn) == "function", "Signal:Connect expects a function")
	local conn = { Connected = true, fn = fn }
	conn.Disconnect = function()
		conn.Connected = false
		for i, c in self.listeners do
			if c == conn then
				table.remove(self.listeners, i)
				break
			end
		end
	end
	self.listeners[#self.listeners + 1] = conn
	return conn
end

function Signal:Fire(...)
	local args = table.pack(...)
	for _, c in table.clone(self.listeners) do
		if c.Connected then
			local ok, err = xpcall(function()
				c.fn(table.unpack(args, 1, args.n))
			end, debug.traceback)
			if not ok then
				warn("[ArcadeLuck] listener error: " .. tostring(err))
			end
		end
	end
end

local ArcadeLuck = {}
ArcadeLuck.__index = ArcadeLuck
ArcadeLuck.Signal = Signal

local DEFAULTS = {
	Width = 300, -- runner width passed to `start` (the sim clamps 150..700)
	TargetScore = 1800, -- ArcadeRewards.GOALS.runner: perf = 1 -> max x5 luck
	MaxTicks = 30000,
	PlayMargin = 1.5, -- extra real seconds on top of the run length before submitting
	Delay = 10, -- seconds between runs in Start(); closer results get rate-limited
	Runs = nil, -- nil = farm until Stop()
	Print = true,
}

function ArcadeLuck.new(opts)
	opts = opts or {}
	local self = setmetatable({}, ArcadeLuck)

	for k, v in DEFAULTS do
		if opts[k] == nil then
			self[k] = v
		else
			self[k] = opts[k]
		end
	end

	local Nameroll = game:GetService("ReplicatedStorage"):WaitForChild("Nameroll")
	self.Remote = Nameroll:WaitForChild("Remotes"):WaitForChild("Arcade")
	self.RunnerSim = require(Nameroll:WaitForChild("ArcadeSim"):WaitForChild("RunnerSim"))
	STEP = self.RunnerSim.STEP

	self.OnResult = Signal.new() -- (result, plan)
	self.OnError = Signal.new() -- (message)

	self.running = false
	self.stats = { runs = 0, ok = 0, failed = 0, luck = 0 }

	return self
end

function ArcadeLuck:Log(...)
	if self.Print then
		print("[ArcadeLuck]", ...)
	end
end

function ArcadeLuck:Summarize(res)
	if type(res) ~= "table" then
		return tostring(res)
	end
	local parts = {}
	for k, v in res do
		parts[#parts + 1] = tostring(k) .. "=" .. tostring(v)
	end
	return "{" .. table.concat(parts, ", ") .. "}"
end

-- Walks a throwaway sim through the seed (it is fine if the idle "player" dies;
-- the obstacle stream only depends on the seed, tick, and distance) and turns it
-- into per-tick height constraints:
--   lowReq[t]    -> player.y must be >= this at tick t (walls and low drones)
--   highDrone[t] -> player.y must be <= 13 or >= 37 at tick t (ceiling drone overlap)
function ArcadeLuck:BuildConstraints(seed, width)
	local sim = self.RunnerSim.new(seed, width)
	local lowReq, highDrone = {}, {}
	local targetTick

	for t = 1, self.MaxTicks do
		self.RunnerSim.step(sim)
		sim.dead = false

		local l, hd = -1, false
		for _, w in sim.walls do
			if w.active and w.x < 47 and 37 < w.x + w.w then
				local need = w.h - 2
				if need > l then
					l = need
				end
			end
		end
		for _, d in sim.drones do
			if d.active and d.x + 2 < 47 and 37 < d.x + d.w - 2 then
				if d.y < 20 then
					if l < 9 then
						l = 9
					end
				else
					hd = true
				end
			end
		end
		lowReq[t] = l
		highDrone[t] = hd

		if not targetTick and self.RunnerSim.score(sim) >= self.TargetScore then
			targetTick = t
			break
		end
	end

	return lowReq, highDrone, targetTick
end

function ArcadeLuck:DeadAt(y, lowReq, highDrone, t)
	if y < lowReq[t] then
		return true
	end
	if highDrone[t] and y > 13 and y < 37 then
		return true
	end
	return false
end

-- A full (no release, no duck) jump whose input is applied while sim.tick == tau.
-- Returns ok, landingTick.
function ArcadeLuck:SimulateJump(tau, lowReq, highDrone, lastTick)
	local y, vy = 0.0, JUMP_V
	local t = tau
	while true do
		t = t + 1
		vy = vy - GRAVITY * STEP
		y = y + vy * STEP
		if y <= 0 then
			y = 0
			vy = 0
		end
		if t > lastTick then
			return true, t
		end
		if self:DeadAt(y, lowReq, highDrone, t) then
			return false, t
		end
		if y <= 0 then
			return true, t
		end
	end
end

-- Greedy: stay grounded until the latest tick that still clears the next
-- unavoidable wall / low drone, then jump.
function ArcadeLuck:PlanRun(lowReq, highDrone, targetTick)
	local unsafe = {}
	for k = 1, targetTick do
		if lowReq[k] > 0 then
			unsafe[#unsafe + 1] = k
		end
	end

	local log = {}
	local ui = 1
	local t = 0
	while t < targetTick do
		while ui <= #unsafe and unsafe[ui] <= t do
			ui = ui + 1
		end
		local a = unsafe[ui]
		if not a then
			break
		end

		-- Input applied at tick index tau first affects frame tau + 1, so to
		-- survive frame a the jump has to happen at tau <= a - 1.
		local jumpAt, landAt
		for tau = a - 1, t, -1 do
			local ok, land = self:SimulateJump(tau, lowReq, highDrone, targetTick)
			if ok then
				jumpAt, landAt = tau, land
				break
			end
		end
		if not jumpAt then
			return nil
		end

		if jumpAt == t then
			log[#log + 1] = t * 4 -- input 1 (jump) -> tick * 4 + (1 - 1)
			t = landAt
		else
			t = t + 1
		end
	end

	return log
end

function ArcadeLuck:Plan(seed, width)
	width = width or self.Width
	local lowReq, highDrone, targetTick = self:BuildConstraints(seed, width)
	if not targetTick then
		return nil, "target score not reached in sim"
	end
	local log = self:PlanRun(lowReq, highDrone, targetTick)
	if not log then
		return nil, "no jump schedule found"
	end
	return {
		ticks = targetTick,
		log = log,
		score = self.RunnerSim.replay(seed, width, log, targetTick),
	}
end

-- One complete run: `start` -> plan -> sit the run duration out while pinging
-- like the real client -> `result`. Blocks for the run's real duration (~78s).
function ArcadeLuck:Run()
	self.stats.runs = self.stats.runs + 1

	local started = self.Remote:InvokeServer("start", "runner", self.Width)
	if type(started) ~= "table" or not started.ok or not tonumber(started.seed) then
		local message = "start rejected: " .. self:Summarize(started)
		self.stats.failed = self.stats.failed + 1
		self.OnError:Fire(message)
		return false, message
	end

	local seed = tonumber(started.seed)
	local plan, err = self:Plan(seed, self.Width)
	if not plan then
		self.stats.failed = self.stats.failed + 1
		self.OnError:Fire(err)
		return false, err
	end
	if plan.score < self.TargetScore then
		local message = "local replay mismatch (score " .. tostring(plan.score) .. ")"
		self.stats.failed = self.stats.failed + 1
		self.OnError:Fire(message)
		return false, message
	end

	-- The server rejects a `result` that arrives before the run's real duration
	-- has elapsed, so sit through the run while pinging like the real client.
	local deadline = os.clock() + plan.ticks * STEP + self.PlayMargin
	while true do
		local left = deadline - os.clock()
		if left <= 0 then
			break
		end
		self.Remote:InvokeServer("ping", true, "runner")
		task.wait(math.min(2, left))
	end
	self.Remote:InvokeServer("ping", false, "runner")

	local res = self.Remote:InvokeServer("result", "runner", plan.score, {
		ticks = plan.ticks,
		log = plan.log,
	})

	local ok = type(res) == "table" and res.ok == true
	if ok then
		self.stats.ok = self.stats.ok + 1
		self.stats.luck = self.stats.luck + (tonumber(res.luck) or 0)
	else
		self.stats.failed = self.stats.failed + 1
		self.OnError:Fire("result rejected: " .. self:Summarize(res))
	end

	self:Log(string.format("score=%s luck=%s %s", tostring(res and res.score), tostring(res and res.luck), self:Summarize(res)))
	self.OnResult:Fire(res, plan)
	return ok, res
end

function ArcadeLuck:Start()
	if self.running then
		return self
	end
	self.running = true
	task.spawn(function()
		local done = 0
		while self.running do
			local ok, err = pcall(function()
				self:Run()
			end)
			if not ok then
				self.stats.failed = self.stats.failed + 1
				self.OnError:Fire(tostring(err))
			end

			done = done + 1
			if self.Runs and done >= self.Runs then
				self.running = false
				break
			end

			local waitUntil = os.clock() + self.Delay
			while self.running and os.clock() < waitUntil do
				task.wait(0.25)
			end
		end
	end)
	return self
end

function ArcadeLuck:Stop()
	self.running = false
	return self
end

function ArcadeLuck:Destroy()
	self:Stop()
	self.OnResult.listeners = {}
	self.OnError.listeners = {}
end

return ArcadeLuck