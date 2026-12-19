--!nocheck
-- Roll-a-username: market ("Trade" board) listener + auto-buyer.
--
-- The board is server-side. The client asks for the whole board with
--   Trade:InvokeServer("browse")  ->  { ok = true, now = serverTime, list = { rawListing, ... } }
-- and buys with
--   Trade:InvokeServer("buy", listingId)  ->  { ok = true } | { ok = false, gone = true } | { ok = false, reason = "..." }
-- Auctions ("k" == "a") are bid on instead:
--   Trade:InvokeServer("bid", listingId, amount)  ->  { ok = true, listing = rawListing } | { ok = false, reason = "..." }
--
-- Raw listing fields: id, k ("m" market / "a" auction), t (rarity: Common, Rare, Epic,
-- Legendary, Mythic, Secret, Celestial), n (name), p (price), sp (start price), v (value),
-- s (seller id), sn (seller name), b (bid count), l (leader id), ln (leader name),
-- c (created), e (expires), st (state), g, m, it.
--
-- Usage:
--   local Market = loadstring(readfile("Roll-a-username/sources/market-listener.lua"))()
--
--   local market = Market.new({ Interval = 2 })
--   market.OnChanged:Connect(function(Data, kind)
--       -- kind is "existing" (already on the board when Start() ran),
--       -- "new" (listed after that), or "changed" (price/bid/state changed)
--       if Data.Rarity == "Legendary" and Data.Price > 1e6 then
--           market:Purchase(Data)
--       end
--   end)
--   market:Start()
--
-- Built-in auto-buyer (same rule, no callback; existing listings are checked too):
--   local market = Market.new({
--       Interval = 2,
--       AutoBuy = true,
--       Rarities = { Legendary = true, Celestial = true },
--       MinPrice = 1e6,
--       Priority = "Rarest", -- buy the rarest matching listings first
--   })
--   market:Start()
--
-- Priority (optional, applies to AutoBuy, ScanExisting and RetryPending):
--   "Rarest"      highest rarity first (ties: cheapest first)
--   "Cheapest"    lowest price first
--   "Priciest"    highest price first
--   "Newest"      most recently listed first
--   "EndingSoon"  soonest to expire first
--   function(a, b) -> boolean   custom comparator (a before b)
--   nil           board order (default)
--
-- AuctionsFirst (default true): auto-buy auctions before market listings, then
-- Priority within each group. Set AuctionsFirst = false to sort purely by Priority.
--
-- Existing listings are handled on the first poll automatically
-- (IncludeExisting = true). Set IncludeExisting = false to ignore the board
-- that was already there, and call market:ScanExisting() to re-run that pass
-- later (e.g. after changing filters).

local Players = game:GetService("Players")
local LocalPlayer = Players.LocalPlayer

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
				warn("[Market] listener error: " .. tostring(err))
			end
		end
	end
end

local TradingModule = nil

local Listing = {}
Listing.__index = Listing

function Listing.new(raw, serverNow)
	local self = setmetatable({}, Listing)
	self.ID = raw.id
	self.Rarity = raw.t
	self.Price = tonumber(raw.p) or 0
	self.Name = raw.n
	self.Kind = raw.k
	self.StartPrice = tonumber(raw.sp)
	self.Value = tonumber(raw.v)
	self.SellerId = raw.s
	self.Seller = raw.sn
	self.Bids = tonumber(raw.b) or 0
	self.LeaderId = raw.l
	self.Leader = raw.ln
	self.Created = tonumber(raw.c)
	self.Expires = tonumber(raw.e)
	self.State = raw.st
	self.ServerNow = serverNow
	self.Raw = raw
	return self
end

function Listing:IsMarket()
	return self.Kind == "m"
end

function Listing:IsAuction()
	return self.Kind == "a"
end

function Listing:IsOwn()
	return self.SellerId == LocalPlayer.UserId
end

function Listing:TimeLeft(now)
	return (self.Expires or 0) - (now or self.ServerNow or 0)
end

function Listing:InDraw(now)
	return TradingModule ~= nil and TradingModule.inDraw(self.Raw, now or self.ServerNow or 0) or false
end

function Listing:ShortPrice()
	return TradingModule and TradingModule.short(self.Price) or tostring(self.Price)
end

function Listing:Signature()
	return table.concat({
		tostring(self.Raw.p),
		tostring(self.Raw.b or 0),
		tostring(self.Raw.l),
		tostring(self.Raw.e),
		tostring(self.Raw.st),
		tostring(self.Raw.k),
	}, ":")
end

local Market = {}
Market.__index = Market
Market.Listing = Listing
Market.Signal = Signal

-- Rarity ladder, lowest to highest (matches Nameroll.Config).
local RARITY_ORDER = {
	Common = 1,
	Uncommon = 2,
	Rare = 3,
	Epic = 4,
	Legendary = 5,
	Mythic = 6,
	Secret = 7,
	Celestial = 8,
	Limited = 9,
}
Market.RARITY_ORDER = RARITY_ORDER

function Market.RarityRank(rarity)
	return RARITY_ORDER[rarity] or 0
end

-- Priority comparators for AutoBuy / RetryPending. `Priority` can be one of
-- these names or a custom function(a, b) -> boolean.
local PRIORITIES = {
	Rarest = function(a, b)
		local ra, rb = Market.RarityRank(a.Rarity), Market.RarityRank(b.Rarity)
		if ra ~= rb then
			return ra > rb
		end
		return a.Price < b.Price
	end,
	Cheapest = function(a, b)
		return a.Price < b.Price
	end,
	Priciest = function(a, b)
		return a.Price > b.Price
	end,
	Newest = function(a, b)
		return (a.Created or 0) > (b.Created or 0)
	end,
	EndingSoon = function(a, b)
		return (a.Expires or 0) < (b.Expires or 0)
	end,
}
Market.PRIORITIES = PRIORITIES

local DEFAULTS = {
	Interval = 2, -- seconds between `browse` polls
	AutoBuy = false, -- purchase listings that pass the filter without a callback
	Filter = nil, -- optional function(listing) -> boolean
	Rarities = nil, -- e.g. { Legendary = true, Celestial = true }; nil = any
	MinPrice = 0,
	MaxPrice = math.huge,
	SkipOwn = true, -- never buy/bid on your own listings
	BidOnAuctions = false, -- with AutoBuy, also bid on auction listings that match
	BidStep = 1, -- index into Trading.BID_STEPS ({ 0.1, 0.25, 0.5 })
	AuctionsFirst = true, -- auto-buy auctions before market listings (auctions are usually cheaper)
	Priority = nil, -- "Rarest" | "Cheapest" | "Priciest" | "Newest" | "EndingSoon" | function(a, b)
	IncludeExisting = true, -- on start, also fire OnChanged(listing, "existing") + auto-buy for the board that is already there
	Print = true,
}

function Market.new(opts)
	opts = opts or {}
	local self = setmetatable({}, Market)

	for k, v in DEFAULTS do
		if opts[k] == nil then
			self[k] = v
		else
			self[k] = opts[k]
		end
	end
	self.Filter = opts.Filter
	self.Priority = opts.Priority
	self.Rarities = opts.Rarities

	local Nameroll = game:GetService("ReplicatedStorage"):WaitForChild("Nameroll")
	self.Trade = Nameroll:WaitForChild("Remotes"):WaitForChild("Trade")
	if not TradingModule then
		TradingModule = require(Nameroll:WaitForChild("Trading"))
	end

	self.OnChanged = Signal.new() -- (listing, "existing" | "new" | "changed")
	self.OnRemoved = Signal.new() -- (listing)
	self.OnBought = Signal.new() -- (listing, result) -- market purchases only
	self.OnBid = Signal.new() -- (listing, result) -- auction bids
	self.OnError = Signal.new() -- (message)

	self.known = {} -- id -> { listing, sig }
	self.pending = {} -- id -> true while a request is in flight
	self.done = {} -- id -> "bought" | "bid"
	self.retry = {} -- id -> listing that failed transiently (rate limit / network) and should be re-tried
	self.running = false
	self.seeded = false
	self.now = nil -- server time of the last successful browse
	self.stats = { polls = 0, added = 0, changed = 0, removed = 0, bought = 0, bid = 0, failed = 0, rateLimited = 0 }

	return self
end

function Market:Log(...)
	if self.Print then
		print("[Market]", ...)
	end
end

function Market:IdOf(data)
	if type(data) == "table" then
		return data.ID or data.id
	end
	return data
end

function Market:ListingOf(data)
	if type(data) == "table" and data.Raw then
		return data
	end
	local id = self:IdOf(data)
	local known = id and self.known[id]
	return known and known.listing
end

-- The auto-buy rules (everything except the action itself).
function Market:Matches(listing)
	if self.Filter and not self.Filter(listing) then
		return false
	end
	if self.SkipOwn and listing:IsOwn() then
		return false
	end
	if self.Rarities and not self.Rarities[listing.Rarity] then
		return false
	end
	if listing.Price < self.MinPrice or listing.Price > self.MaxPrice then
		return false
	end
	return true
end

-- Resolve self.Priority to a comparator function (or nil for board order).
function Market:PriorityCompare()
	local priority = self.Priority
	if type(priority) == "function" then
		return priority
	end
	if type(priority) == "string" then
		return PRIORITIES[priority]
	end
	return nil
end

-- Sort a list of listings in place by the configured Priority.
function Market:SortByPriority(listings)
	local compare = self:PriorityCompare()
	if not compare then
		return listings
	end
	table.sort(listings, compare)
	return listings
end

-- Sort candidates for auto-buy: auctions first (when AuctionsFirst), then Priority.
function Market:SortCandidates(listings)
	local compare = self:PriorityCompare()
	local auctionsFirst = self.AuctionsFirst
	table.sort(listings, function(a, b)
		if auctionsFirst then
			local aa, ba = a:IsAuction(), b:IsAuction()
			if aa ~= ba then
				return aa
			end
		end
		if compare then
			return compare(a, b)
		end
		return false
	end)
	return listings
end

function Market:MaybeAuto(listing)
	if not self.AutoBuy then
		return
	end
	if not self:Matches(listing) then
		return
	end

	if listing:IsAuction() then
		if self.BidOnAuctions then
			self:Bid(listing)
		end
	else
		self:Purchase(listing)
	end
end

-- Run the auto-buy over a batch of listings, in Priority order when set.
function Market:AutoBuyBatch(listings)
	if not self.AutoBuy or #listings == 0 then
		return
	end
	local candidates = {}
	for _, listing in listings do
		if self:Matches(listing) then
			candidates[#candidates + 1] = listing
		end
	end
	self:SortCandidates(candidates)
	for _, listing in candidates do
		if listing:IsAuction() then
			if self.BidOnAuctions then
				self:Bid(listing)
			end
		else
			self:Purchase(listing)
		end
	end
end

function Market:Refresh()
	if self.busy then
		return nil, "busy"
	end
	self.busy = true
	local ok, res = pcall(function()
		return self.Trade:InvokeServer("browse")
	end)
	self.busy = false

	if not (ok and type(res) == "table" and res.ok and type(res.list) == "table") then
		self.stats.failed = self.stats.failed + 1
		local message = ok and "bad browse response" or tostring(res)
		self.OnError:Fire(message)
		return nil, message
	end

	self.stats.polls = self.stats.polls + 1
	local now = tonumber(res.now) or workspace:GetServerTimeNow()
	self.now = now
	local seen = {}
	local added = {}
	local changed = {}

	for _, raw in res.list do
		-- the board occasionally returns the same listing id twice (with a stale price)
		if type(raw) == "table" and raw.id and not seen[raw.id] then
			seen[raw.id] = true
			local prev = self.known[raw.id]
			local listing = Listing.new(raw, now)
			local sig = listing:Signature()
			if not prev then
				self.known[raw.id] = { listing = listing, sig = sig }
				added[#added + 1] = listing
			elseif prev.sig ~= sig then
				prev.listing = listing
				prev.sig = sig
				changed[#changed + 1] = listing
			end
		end
	end

	local removed = {}
	for id, prev in self.known do
		if not seen[id] then
			removed[#removed + 1] = prev.listing
			self.known[id] = nil
		end
	end

	self.stats.added = self.stats.added + #added
	self.stats.changed = self.stats.changed + #changed
	self.stats.removed = self.stats.removed + #removed

	local seeded = self.seeded
	self.seeded = true

	if not seeded then
		-- first board: everything in it already existed before we started listening
		if self.IncludeExisting then
			for _, listing in added do
				self.OnChanged:Fire(listing, "existing")
			end
			self:AutoBuyBatch(added)
		end
	else
		for _, listing in added do
			self.OnChanged:Fire(listing, "new")
		end
		for _, listing in changed do
			self.OnChanged:Fire(listing, "changed")
		end
		self:AutoBuyBatch(added)
		self:AutoBuyBatch(changed)
		for _, listing in removed do
			self.OnRemoved:Fire(listing)
		end
	end

	return res.list
end

function Market:Start()
	if self.running then
		return self
	end
	self.running = true
	task.spawn(function()
		while self.running do
			local ok, err = pcall(function()
				self:Refresh()
				self:RetryPending()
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

function Market:Stop()
	self.running = false
	return self
end

-- Re-run the "existing" pass over everything currently known (fires
-- OnChanged(listing, "existing") and applies the auto-buy filter). Use it after
-- changing filters/options mid-session, or after a stop/start gap.
function Market:ScanExisting()
	local count = 0
	local listings = {}
	for _, entry in self.known do
		local listing = entry.listing
		self.OnChanged:Fire(listing, "existing")
		listings[#listings + 1] = listing
		count = count + 1
	end
	self:AutoBuyBatch(listings)
	return count
end

function Market:Purchase(data)
	local id = self:IdOf(data)
	if not id then
		return false, "no listing id"
	end
	if self.pending[id] then
		return false, "in flight"
	end
	if self.done[id] then
		return false, self.done[id]
	end

	local listing = self:ListingOf(data)
	if listing and self.SkipOwn and listing:IsOwn() then
		return false, "own listing"
	end

	self.pending[id] = true
	local ok, res = pcall(function()
		return self.Trade:InvokeServer("buy", id)
	end)
	self.pending[id] = nil

	if ok and type(res) == "table" and res.ok then
		self.done[id] = "bought"
		self.known[id] = nil
		self.retry[id] = nil
		self.stats.bought = self.stats.bought + 1
		self:Log(string.format(
			"bought %s [%s] for %s",
			listing and tostring(listing.Name) or "?",
			listing and tostring(listing.Rarity) or "?",
			listing and listing:ShortPrice() or tostring(id)
		))
		self.OnBought:Fire(listing, res)
		return true, res
	end

	if ok and type(res) == "table" and res.gone then
		self.known[id] = nil
		self.retry[id] = nil
		return false, res
	end

	-- "One moment…" is the server's buy rate limit (~15s after a successful
	-- purchase). Queue the listing so the next poll retries it instead of
	-- dropping it forever.
	if ok and type(res) == "table" and res.reason == "One moment…" then
		self.retry[id] = listing or self.retry[id]
		self.stats.rateLimited = self.stats.rateLimited + 1
		return false, res
	end

	return false, ok and res or tostring(res)
end

-- Re-try listings that failed transiently (rate limit / network). Called from
-- the Start loop after every Refresh; safe to call manually too.
function Market:RetryPending()
	local queue = {}
	for id, listing in self.retry do
		if self.done[id] or self.pending[id] or not self.known[id] then
			self.retry[id] = nil
		else
			queue[#queue + 1] = listing or self.known[id].listing
		end
	end
	self:SortCandidates(queue)

	local count = 0
	local attempts = 0
	for _, listing in queue do
		local id = self:IdOf(listing)
		if not id or not self.retry[id] then
			continue
		end
		count = count + 1
		attempts = attempts + 1
		local ok, res
		if listing:IsAuction() then
			ok, res = self:Bid(listing)
		else
			ok, res = self:Purchase(listing)
		end
		if not ok and type(res) == "table" and res.reason == "One moment…" then
			-- still rate-limited: stop hammering, try again next poll
			break
		end
		if attempts >= 5 then
			break
		end
	end
	return count
end

-- Bid on an auction listing.
--   amount == nil  -> step bid: sends the BidStep index (1/2/3) like the game's
--                     "+10% / +25% / +50%" buttons
--   amount == number -> custom bid: sends ("custom", amount) like the game's
--                     typed bid box
function Market:Bid(data, amount)
	local id = self:IdOf(data)
	if not id then
		return false, "no listing id"
	end
	if self.pending[id] then
		return false, "in flight"
	end

	local listing = self:ListingOf(data)
	local step = self.BidStep
	local custom = type(amount) == "number" and amount or nil
	if not custom and not TradingModule.BID_STEPS[step] then
		return false, "bad BidStep " .. tostring(step)
	end

	self.pending[id] = true
	local ok, res = pcall(function()
		if custom then
			return self.Trade:InvokeServer("bid", id, "custom", custom)
		end
		return self.Trade:InvokeServer("bid", id, step)
	end)
	self.pending[id] = nil

	if ok and type(res) == "table" and res.ok then
		self.done[id] = "bid"
		self.retry[id] = nil
		self.stats.bid = self.stats.bid + 1
		local raw = type(res.listing) == "table" and res.listing or nil
		if raw and self.known[id] then
			local fresh = Listing.new(raw, self.now)
			self.known[id] = { listing = fresh, sig = fresh:Signature() }
		end
		self:Log(string.format("bid %s on %s", custom and tostring(custom) or ("step " .. tostring(step)), tostring(id)))
		self.OnBid:Fire(listing, res)
		return true, res
	end

	if ok and type(res) == "table" and res.reason == "One moment…" then
		self.retry[id] = listing or self.retry[id]
		self.stats.rateLimited = self.stats.rateLimited + 1
	end
	return false, ok and res or tostring(res)
end

function Market:Destroy()
	self:Stop()
	self.OnChanged.listeners = {}
	self.OnRemoved.listeners = {}
	self.OnBought.listeners = {}
	self.OnBid.listeners = {}
	self.OnError.listeners = {}
end

return Market
