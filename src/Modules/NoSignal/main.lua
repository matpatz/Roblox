--[[ NoSignal / SignalExclude

	Silences a signal for game code:

		NoSignal.Exclude(workspace, "ChildAdded")

	The game then connects to a real RBXScriptSignal that never fires:

		workspace.ChildAdded:Connect(function() print("detected unc") end) -- never runs
		Instance.new("Part").Parent = workspace                   -- nothing fires
]]

local NoSignal = {}

local Excluded = setmetatable({}, { __mode = "k" })
local SilentSignals = setmetatable({}, { __mode = "k" })
local Dummies = {}

local Folder = Instance.new("Folder")

local function GetDummy(Object: Instance): Instance
	local Class = Object.ClassName
	local Dummy = Dummies[Class]
	if not Dummy then
		local Ok, Created = pcall(Instance.new, Class)
		Dummy = Ok and Created or Folder
		Dummies[Class] = Dummy
	end
	return Dummy
end

-- only used when no dummy instance exposes the signal (service-only signals)
local DeadConnection = {
	Connected = false,
	Disconnect = function() end,
}

local DeadSignal = {}

function DeadSignal:Connect()
	return DeadConnection
end

DeadSignal.ConnectParallel = DeadSignal.Connect
DeadSignal.Once = DeadSignal.Connect

function DeadSignal:Wait()
	coroutine.yield()
end

local function GetSilentSignal(Object: Instance, Signal: string)
	local PerObject = SilentSignals[Object]
	if not PerObject then
		PerObject = {}
		SilentSignals[Object] = PerObject
	end
	local Silent = PerObject[Signal]
	if not Silent then
		Silent = GetDummy(Object)[Signal] or Folder[Signal] or DeadSignal
		PerObject[Signal] = Silent
	end
	return Silent
end

local Old

local function SilenceExisting(Object: Instance, Signal: string)
	if not getconnections then
		return
	end
	for _, Connection in getconnections(Old(Object, Signal)) do
		if Connection.Disable then
			Connection:Disable()
		elseif Connection.Disconnect then
			Connection:Disconnect()
		end
	end
end

function NoSignal.Exclude(Object: Instance, Signal: string)
	local PerObject = Excluded[Object]
	if not PerObject then
		PerObject = {}
		Excluded[Object] = PerObject
	end
	PerObject[Signal] = true

	if Old then
		SilenceExisting(Object, Signal)
	end
end

Old = hookmetamethod(game, "__index", newcclosure(function(self, Key)
	local PerObject = Excluded[self]
	if PerObject and PerObject[Key] then
		return GetSilentSignal(self, Key)
	end
	return Old(self, Key)
end))

NoSignal.Exclude(workspace, "ChildAdded")

return NoSignal
