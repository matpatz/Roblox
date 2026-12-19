local UserInputService = game:GetService("UserInputService")

local Colors = {
	Window = Color3.fromRGB(30, 30, 32),
	Button = Color3.fromRGB(46, 46, 50),
	Line = Color3.fromRGB(66, 66, 72),
	Text = Color3.fromRGB(232, 232, 236),
	Muted = Color3.fromRGB(140, 140, 148),
}

local Connections = {}
local TestOrder = 1
local BoostOrder = 101

local function create(ClassName, Properties)
	local Object = Instance.new(ClassName)
	for Key, Value in Properties do
		if Key ~= "Parent" then
			Object[Key] = Value
		end
	end
	Object.Parent = Properties.Parent
	return Object
end

local Gui = create("ScreenGui", {
	Name = "UncTester",
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	DisplayOrder = 999,
	Parent = (gethui and gethui()) or game:GetService("CoreGui"),
})

local Window = create("Frame", {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromScale(0.9, 0.7),
	BackgroundColor3 = Colors.Window,
	BorderSizePixel = 0,
	ClipsDescendants = true,
	Parent = Gui,
})
create("UICorner", { CornerRadius = UDim.new(0, 12), Parent = Window })
create("UIStroke", { Color = Colors.Line, Parent = Window })
create("UISizeConstraint", {
	MinSize = Vector2.new(280, 220),
	MaxSize = Vector2.new(520, 340),
	Parent = Window,
})

local Header = create("Frame", {
	Size = UDim2.new(1, 0, 0, 56),
	BackgroundTransparency = 1,
	Active = true,
	Parent = Window,
})

create("TextLabel", {
	Position = UDim2.fromOffset(16, 0),
	Size = UDim2.new(1, -64, 1, 0),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamBold,
	TextSize = 18,
	TextColor3 = Colors.Text,
	TextXAlignment = Enum.TextXAlignment.Left,
	Text = "UNC Tester",
	Parent = Header,
})

local CloseButton = create("TextButton", {
	AnchorPoint = Vector2.new(1, 0.5),
	Position = UDim2.new(1, -12, 0.5, 0),
	Size = UDim2.fromOffset(32, 32),
	BackgroundColor3 = Colors.Button,
	BorderSizePixel = 0,
	Font = Enum.Font.GothamBold,
	TextSize = 14,
	TextColor3 = Colors.Muted,
	Text = "X",
	Parent = Header,
})
create("UICorner", { CornerRadius = UDim.new(0, 8), Parent = CloseButton })

local Body = create("ScrollingFrame", {
	Position = UDim2.fromOffset(0, 56),
	Size = UDim2.new(1, 0, 1, -56),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	ScrollBarThickness = 3,
	ScrollBarImageColor3 = Colors.Line,
	CanvasSize = UDim2.new(),
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
	Parent = Window,
})
create("UIPadding", {
	PaddingTop = UDim.new(0, 2),
	PaddingBottom = UDim.new(0, 14),
	PaddingLeft = UDim.new(0, 14),
	PaddingRight = UDim.new(0, 14),
	Parent = Body,
})
create("UIListLayout", {
	Padding = UDim.new(0, 8),
	SortOrder = Enum.SortOrder.LayoutOrder,
	Parent = Body,
})

local TestsLabel = create("TextLabel", {
	Size = UDim2.new(1, 0, 0, 18),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamBold,
	TextSize = 12,
	TextColor3 = Colors.Muted,
	TextXAlignment = Enum.TextXAlignment.Left,
	Text = "TESTS",
	LayoutOrder = 0,
	Visible = false,
	Parent = Body,
})

local BoostLabel = create("TextLabel", {
	Size = UDim2.new(1, 0, 0, 18),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamBold,
	TextSize = 12,
	TextColor3 = Colors.Muted,
	TextXAlignment = Enum.TextXAlignment.Left,
	Text = "BOOST",
	LayoutOrder = 100,
	Visible = false,
	Parent = Body,
})

local function AddButton(Url, Content, Order, Section)
	Content = Content or {}
	local Name = Content.Name or (Url:match("([^/]+)$") or Url):gsub("%.%w+$", "")
	local Button = create("TextButton", {
		Size = UDim2.new(1, 0, 0, 44),
		BackgroundColor3 = Colors.Button,
		BorderSizePixel = 0,
		Font = Enum.Font.GothamMedium,
		TextSize = 14,
		TextColor3 = Colors.Text,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = Name,
		LayoutOrder = Order,
		Parent = Body,
	})
	create("UICorner", { CornerRadius = UDim.new(0, 8), Parent = Button })
	create("UIPadding", { PaddingLeft = UDim.new(0, 14), Parent = Button })
	if Content.Creator then
		create("TextLabel", {
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -14, 0.5, 0),
			Size = UDim2.new(0.4, 0, 1, 0),
			BackgroundTransparency = 1,
			Font = Enum.Font.Gotham,
			TextSize = 12,
			TextColor3 = Colors.Muted,
			TextXAlignment = Enum.TextXAlignment.Right,
			TextTruncate = Enum.TextTruncate.AtEnd,
			Text = `by {Content.Creator}`,
			Parent = Button,
		})
	end
	Section.Visible = true
	Button.Activated:Connect(function()
		local Success, Error = pcall(function()
			if Content.Setup then
				Content.Setup()
			end
			loadstring(game:HttpGet(Url))()
		end)
		if not Success then
			warn(`{Name}: {Error}`)
		end
	end)
end

local function newtest(Url, Content)
	AddButton(Url, Content, TestOrder, TestsLabel)
	TestOrder += 1
end

local function newboost(Url, Content)
	AddButton(Url, Content, BoostOrder, BoostLabel)
	BoostOrder += 1
end

local Dragging, DragStart, DragOrigin

Header.InputBegan:Connect(function(Input)
	if Input.UserInputType == Enum.UserInputType.MouseButton1 or Input.UserInputType == Enum.UserInputType.Touch then
		Dragging = true
		DragStart = Input.Position
		DragOrigin = Window.Position
	end
end)

table.insert(Connections, UserInputService.InputChanged:Connect(function(Input)
	if Dragging and (Input.UserInputType == Enum.UserInputType.MouseMovement or Input.UserInputType == Enum.UserInputType.Touch) then
		local Delta = Input.Position - DragStart
		Window.Position = UDim2.new(
			DragOrigin.X.Scale, DragOrigin.X.Offset + Delta.X,
			DragOrigin.Y.Scale, DragOrigin.Y.Offset + Delta.Y
		)
	end
end))

table.insert(Connections, UserInputService.InputEnded:Connect(function(Input)
	if Input.UserInputType == Enum.UserInputType.MouseButton1 or Input.UserInputType == Enum.UserInputType.Touch then
		Dragging = false
	end
end))

table.insert(Connections, UserInputService.InputBegan:Connect(function(Input, Processed)
	if not Processed and Input.KeyCode == Enum.KeyCode.RightShift then
		Window.Visible = not Window.Visible
	end
end))

CloseButton.Activated:Connect(function()
	for _, Connection in Connections do
		Connection:Disconnect()
	end
	Gui:Destroy()
end)

newtest("https://raw.githubusercontent.com/unified-naming-convention/NamingStandard/main/UNCCheckEnv.lua", {
	Name = "UNC",
	Creator = "UNC",
})

newtest("https://github.com/Fatality-Wins-FW/NamingStandard/raw/refs/heads/main/UNCCheckEnv.lua", {
	Name = "Soriix",
	Creator = "FatalityWins",
})

newtest("https://raw.githubusercontent.com/EnhancedUNC/eUNC/main/src/main.lua", {
	Name = "EUNC",
	Creator = "RealDuckycash",
	Setup = function()
		getgenv().eUNCDebug = {
			["printindividualresults"] = true,
			["printsubtests"] = true,
			["printsubtestdetails"] = false,
			["printtestdetails"] = false,
			["delaybetweentests"] = 0,
			["printtesttimetaken"] = false,
			["savetodevice"] = false,
		}
	end,
})

newboost("https://vtex.win/init.lua", {
	Name = "MoreUNC v4",
	Creator = "Voltex",
	Setup = function()
		shared.script = "scripts/MoreUnc-v4"
	end,
})

newboost("https://scriptblox.com/raw/Universal-Script-MoreUNC-V3-27493", {
	Name = "MoreUNC v3",
	Creator = "vxsty",
})