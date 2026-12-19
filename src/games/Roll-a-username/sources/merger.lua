--!nocheck
-- Roll-a-username: rarity merger ("Trade Up") + auto merger.
--
-- The game's merge takes COST (25) mergeable names of one rarity and turns them
-- into one name of the next rarity up:
--   Remotes.TradeUp:InvokeServer(stepTo, ids)
--     stepTo : "Uncommon" | "Rare" | "Epic" | "Legendary" | "Mythic"
--     ids    : array of 25 item ids, all of stepFrom tier
--   -> { ok = true, item = mergedItem } | { ok = false, reason = "..." }
--
-- Nameroll.TradeUp (replicated module) holds the ladder:
--   COST  = 25
--   STEPS = { { from = "Common", to = "Uncommon" }, ... { from = "Legendary", to = "Mythic" } }
-- A name is mergeable when it has no `slot`, `locked`, `listed` or `ex`
-- (the same filter TradeUp.count uses).
--
-- Inventory comes from Nameroll.InventoryCache:
--   InventoryCache.fetch() -> { items = { item, ... }, capacity, openSlots, slots }
--   item = { id, name, tier, value, odds, luck, t, locked, slot?, listed?, ex? }
--
-- The game also has a pass-only `Remotes.AutoTradeUp` remote ("get" / "set" /
-- "window"); it reports `owned = false`, so the auto merger here is ours:
-- refresh the inventory and merge every full set of the enabled rarities,
-- walking the ladder bottom-up (Common -> Uncommon -> ... -> Mythic).
--
-- Usage:
--   local Merger = loadstring(readfile("Roll-a-username/sources/merger.lua"))()
--
--   local merger = Merger.new({ Interval = 2 })
--   merger.OnChanged:Connect(function(Data, kind)
--       -- Data is a Tier: Data.Rarity, Data.To, Data.Count, Data.Sets, Data.Ready
--       if Data.Ready then
--           merger:Merge(Data)
--       end
--   end)
--   merger:Start()
--
-- Built-in auto merger (same thing, no callback):
--   local merger = Merger.new({
--       Interval = 2,
--       AutoMerge = true,
--       Tiers = { Epic = true, Legendary = true }, -- result tiers to make; nil = all
--   })
--   merger:Start()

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
				warn("[Merger] listener error: " .. tostring(err))
			end
		end
	end
end

local Tier = {}
Tier.__index = Tier

function Tier.new(rarity, to, count, cost, ids)
	local self = setmetatable({}, Tier)
	self.Rarity = rarity
	self.To = to
	self.Count = count
	self.Cost = cost
	self.Sets = count // cost
	self.Ready = count >= cost
	self.Ids = ids
	return self
end

function Tier:CanMerge()
	return self.Ready
end

function Tier:Signature()
	return tostring(self.Count) .. ":" .. tostring(self.To)
end

local Merger = {}
Merger.__index = Merger
Merger.Tier = Tier
Merger.Signal = Signal

local DEFAULTS = {
	Interval = 2, -- seconds between inventory refreshes
	AutoMerge = false, -- run the auto merger after every refresh
	Tiers = nil, -- result tiers to merge into, e.g. { Epic = true } = Rare -> Epic
	-- (same keying as the game's AutoTradeUp `tiers`; nil = every step)
	Delay = 0.15, -- seconds between two merges in the auto merger
	Print = true,
}

local function mergeable(item)
	return type(item) == "table"
		and item.id ~= nil
		and item.tier ~= nil
		and not (item.slot or item.locked or item.listed or item.ex)
end

function Merger.new(opts)
	opts = opts or {}
	local self = setmetatable({}, Merger)

	for k, v in DEFAULTS do
		if opts[k] == nil then
			self[k] = v
		else
			self[k] = opts[k]
		end
	end

	local Nameroll = game:GetService("ReplicatedStorage"):WaitForChild("Nameroll")
	self.TradeUp = require(Nameroll:WaitForChild("TradeUp"))
	self.InventoryCache = require(Nameroll:WaitForChild("InventoryCache"))
	self.Remote = Nameroll:WaitForChild("Remotes"):WaitForChild("TradeUp")
	self.Steps = self.TradeUp.STEPS
	self.Cost = self.TradeUp.COST

	self.StepByFrom = {}
	for _, step in self.Steps do
		self.StepByFrom[step.from] = step
	end

	self.OnChanged = Signal.new() -- (tier, "initial" | "changed")
	self.OnMerged = Signal.new() -- (tier, result)
	self.OnError = Signal.new() -- (message)

	self.Items = {} -- last inventory snapshot (all items, mergeable or not)
	self.Pool = {} -- source tier -> mergeable item ids
	self.Status = {} -- source tier -> Tier
	self.Pending = {} -- source tier -> true while a merge is in flight
	self.running = false
	self.stats = { refreshes = 0, merged = 0, failed = 0 }

	return self
end

function Merger:Log(...)
	if self.Print then
		print("[Merger]", ...)
	end
end

function Merger:Refresh()
	local snapshot = self.InventoryCache.fetch()
	local items = snapshot and snapshot.items or {}
	self.Items = items

	local pool = {}
	for _, item in items do
		if mergeable(item) then
			local ids = pool[item.tier]
			if not ids then
				ids = {}
				pool[item.tier] = ids
			end
			ids[#ids + 1] = item.id
		end
	end
	self.Pool = pool
	self.stats.refreshes = self.stats.refreshes + 1

	for _, entry in self:BuildStatus() do
		self.OnChanged:Fire(entry.tier, entry.prev and "changed" or "initial")
	end

	return items
end

function Merger:BuildStatus()
	local changed = {}
	for _, step in self.Steps do
		local ids = self.Pool[step.from] or {}
		local tier = Tier.new(step.from, step.to, #ids, self.Cost, ids)
		local prev = self.Status[step.from]
		self.Status[step.from] = tier
		if not prev or prev:Signature() ~= tier:Signature() then
			changed[#changed + 1] = { tier = tier, prev = prev }
		end
	end
	return changed
end

function Merger:GetTier(rarity)
	return self.Status[rarity]
end

function Merger:IsEnabled(step)
	if self.Tiers == nil then
		return true
	end
	return self.Tiers[step.to] == true
end

-- Merge one set (COST names) of `rarity` into the next tier up.
-- `rarity` may be a tier name or a Tier data object.
function Merger:Merge(rarity)
	local name = type(rarity) == "table" and rarity.Rarity or rarity
	local step = self.StepByFrom[name]
	if not step then
		return false, "no merge step for " .. tostring(name)
	end
	if self.Pending[name] then
		return false, "in flight"
	end

	local ids = self.Pool[name] or {}
	if #ids < self.Cost then
		return false, string.format("need %d %s, have %d", self.Cost, name, #ids)
	end

	local batch = {}
	for i = 1, self.Cost do
		batch[i] = ids[i]
	end

	self.Pending[name] = true
	local ok, res = pcall(function()
		return self.Remote:InvokeServer(step.to, batch)
	end)
	self.Pending[name] = nil

	if not (ok and type(res) == "table" and res.ok) then
		self.stats.failed = self.stats.failed + 1
		return false, ok and res or tostring(res)
	end

	local remaining = {}
	for i = self.Cost + 1, #ids do
		remaining[#remaining + 1] = ids[i]
	end
	self.Pool[name] = remaining

	local merged = res.item
	if mergeable(merged) then
		local toIds = self.Pool[merged.tier] or self.Pool[step.to]
		if not toIds then
			toIds = {}
			self.Pool[step.to] = toIds
		end
		toIds[#toIds + 1] = merged.id
	end

	for _, entry in self:BuildStatus() do
		self.OnChanged:Fire(entry.tier, "changed")
	end

	self.stats.merged = self.stats.merged + 1
	self:Log(string.format("merged %d %s -> %s (%s)", self.Cost, name, step.to, merged and tostring(merged.name) or "?"))
	self.OnMerged:Fire(self.Status[name], res)
	return true, res
end

-- One pass of the auto merger: walk the ladder bottom-up and merge every full
-- set of every enabled rarity (a merge can feed the next step in the same pass).
function Merger:AutoMergeOnce()
	local merged = 0
	for _, step in self.Steps do
		if self:IsEnabled(step) then
			while #(self.Pool[step.from] or {}) >= self.Cost do
				local ok = self:Merge(step.from)
				if not ok then
					break
				end
				merged = merged + 1
				if self.Delay > 0 then
					task.wait(self.Delay)
				end
			end
		end
	end
	return merged
end

function Merger:Start()
	if self.running then
		return self
	end
	self.running = true
	task.spawn(function()
		while self.running do
			local ok, err = pcall(function()
				self:Refresh()
				if self.AutoMerge then
					self:AutoMergeOnce()
				end
			end)
			if not ok then
				self.stats.failed = self.stats.failed + 1
				self.OnError:Fire(tostring(err))
			end
			local started = os.clock()
			while self.running and os.clock() - started < self.Interval do
				task.wait(0.05)
			end
		end
	end)
	return self
end

function Merger:Stop()
	self.running = false
	return self
end

function Merger:Destroy()
	self:Stop()
	self.OnChanged.listeners = {}
	self.OnMerged.listeners = {}
	self.OnError.listeners = {}
end

return Merger
