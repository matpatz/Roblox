--[[
- makemeud
project that avoids simple detection methods, like parenting a screengui in PlayerGui

TODO:
LogService detections
stack detections
hookmetamethod and hookfunction hooks to make sure Replacement is always same type as Orignal
]]

local makemeud = {
	FunctionHooks = {},
    MetamethodHooks = {}
}

-- Replacement(CallerData, Args) only runs for game calls to Object.
-- NameCallMethod optionally filters which __namecall method triggers Replacement.
makemeud.HookMetaMethod = function(Object, Method, Replacement, NameCallMethod)
	local Target = getrawmetatable(Object)[Method]
	local TargetClone = clonefunction(Target)

	hookmetamethod(Object, Method, function(self, ...)
		if checkcaller() or self ~= Object or (NameCallMethod and getnamecallmethod() ~= NameCallMethod) then
			return TargetClone(self, ...)
		end

		local Args = { ... }
		local CallerData = {
			getcallingscript()
		}

		return Replacement(CallerData, Args)
	end)

	return Target -- Old
end

-- ExecutorOnly makes Replacement run only for executor calls; game calls hit the original.
makemeud.HookFunction = function(Object, Replacement, ExecutorOnly)
	local IsC = debug.info(Object, "s") == "[C]"

	local Old
	local Hook = Replacement
	if ExecutorOnly then
		Hook = function(...)
			if not checkcaller() then
				return Old(...)
			end

			return Replacement(...)
		end
	end

	Old = hookfunction(Object, IsC and newcclosure(Hook) or Hook)
	return Old
end

--[[
local __namecall; __namecall = makemeud.HookMetaMethod(game, "__namecall", function(CallerData, ...)
	return {...}
end)
]]

cloneref = cloneref or function(x)
    return x
end

local Players = game:GetService("Players")
local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer:FindFirstChild("PlayerGui") or LocalPlayer:WaitForChild("PlayerGui")

local SafeParent = gethui and gethui() or cloneref(game:GetService("CoreGui"))

local function IsObjectInPlayerGui(Object)
	return Object == PlayerGui or Object:IsDescendantOf(PlayerGui)
end

-- Executor-made instances never stay under PlayerGui: Instance.new(x, PlayerGui) and .Parent = PlayerGui
makemeud.FunctionHooks.InstanceNew = makemeud.HookFunction(Instance.new, function(ClassName, Parent)
	if typeof(Parent) == "Instance" and IsObjectInPlayerGui(Parent) then
		Parent = SafeParent
	end

	return makemeud.FunctionHooks.InstanceNew(ClassName, Parent)
end, true)

-- Rewrites the Parent before Roblox commits it, so PlayerGui.DescendantAdded never sees the instance
makemeud.MetamethodHooks.NewIndex = hookmetamethod(game, "__newindex", function(self, Property, Value)
	if checkcaller() and Property == "Parent" and typeof(Value) == "Instance" and IsObjectInPlayerGui(Value) then
		Value = SafeParent
	end

	return makemeud.MetamethodHooks.NewIndex(self, Property, Value)
end)