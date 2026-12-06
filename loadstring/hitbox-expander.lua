--[[
	HITBOX EXPANDER — configurable UI, loadstring-ready.
	loadstring(game:HttpGet("https://raw.githubusercontent.com/leowyseduardo-dev/street-soccer-ojail/main/loadstring/hitbox-expander.lua"))()

	Client-side only. Expands other players' HumanoidRootPart (or every BasePart),
	with team/friend filters, optional NPC targets, a visualizer, per-axis sizing,
	keybind toggle and JSON config persistence when the executor exposes writefile.
]]

if not game:IsLoaded() then
	game.Loaded:Wait()
end

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local HttpService = game:GetService("HttpService")
local Workspace = game:GetService("Workspace")

local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")

-- executor global namespace
local env = (typeof(getgenv) == "function" and getgenv()) or _G
local previous = env.HitboxExpander
if previous then
	pcall(function()
		if typeof(previous) == "Instance" then
			previous:Destroy()
		elseif type(previous) == "table" and type(previous.destroy) == "function" then
			previous.destroy()
		end
	end)
end
env.HitboxExpander = nil

-- config
local DEFAULTS = {
	enabled = false,
	uniform = true,
	size = 8,
	sizeX = 8,
	sizeY = 8,
	sizeZ = 8,
	teamCheck = true,
	ignoreFriends = true,
	npcs = false,
	allParts = false,
	visualize = true,
	transparency = 0.55,
	reapply = 0.35,
	keybind = "X",
}
local CONFIG_FILE = "hitbox_expander_config.json"

local cfg = {}
for key, value in pairs(DEFAULTS) do
	cfg[key] = value
end

if typeof(isfile) == "function" and typeof(readfile) == "function" then
	local okFile, exists = pcall(isfile, CONFIG_FILE)
	if okFile and exists then
		local okRead, raw = pcall(readfile, CONFIG_FILE)
		if okRead and raw then
			local okDecode, data = pcall(function()
				return HttpService:JSONDecode(raw)
			end)
			if okDecode and type(data) == "table" then
				for key, value in pairs(data) do
					if DEFAULTS[key] ~= nil and type(value) == type(DEFAULTS[key]) then
						cfg[key] = value
					end
				end
			end
		end
	end
end

local function saveConfig()
	if typeof(writefile) == "function" then
		pcall(writefile, CONFIG_FILE, HttpService:JSONEncode(cfg))
	end
end

-- theme
local COLORS = {
	bg = Color3.fromRGB(13, 14, 17),
	panel = Color3.fromRGB(22, 24, 29),
	panel2 = Color3.fromRGB(31, 33, 40),
	stroke = Color3.fromRGB(48, 50, 60),
	text = Color3.fromRGB(236, 237, 242),
	dim = Color3.fromRGB(148, 151, 162),
	accent = Color3.fromRGB(124, 92, 255),
	off = Color3.fromRGB(51, 53, 62),
	green = Color3.fromRGB(110, 231, 150),
}

local function make(class, props, parent)
	local instance = Instance.new(class)
	for key, value in pairs(props or {}) do
		instance[key] = value
	end
	if parent then
		instance.Parent = parent
	end
	return instance
end

local function corner(parent, radius)
	make("UICorner", { CornerRadius = UDim.new(0, radius) }, parent)
end

local function addStroke(parent)
	make("UIStroke", {
		Color = COLORS.stroke,
		Transparency = 0.35,
		Thickness = 1,
	}, parent)
end

-- window
local gui = make("ScreenGui", {
	Name = "hitbox_expander",
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	DisplayOrder = 9999,
	Parent = PlayerGui,
})

local window = make("Frame", {
	Name = "Window",
	Size = UDim2.fromOffset(304, 486),
	Position = UDim2.new(0.5, -152, 0.5, -243),
	BackgroundColor3 = COLORS.bg,
	BorderSizePixel = 0,
	Parent = gui,
})
corner(window, 12)
addStroke(window)

local header = make("Frame", {
	Name = "Header",
	Size = UDim2.new(1, 0, 0, 42),
	BackgroundColor3 = COLORS.panel,
	BorderSizePixel = 0,
	Parent = window,
})
corner(header, 12)

make("TextLabel", {
	BackgroundTransparency = 1,
	Position = UDim2.fromOffset(14, 6),
	Size = UDim2.new(1, -90, 0, 18),
	Font = Enum.Font.GothamBold,
	TextSize = 13,
	TextColor3 = COLORS.text,
	TextXAlignment = Enum.TextXAlignment.Left,
	Text = "HITBOX EXPANDER",
	Parent = header,
})

make("TextLabel", {
	BackgroundTransparency = 1,
	Position = UDim2.fromOffset(14, 23),
	Size = UDim2.new(1, -90, 0, 14),
	Font = Enum.Font.Gotham,
	TextSize = 10,
	TextColor3 = COLORS.dim,
	TextXAlignment = Enum.TextXAlignment.Left,
	Text = "ojail · client-side",
	Parent = header,
})

local minBtn = make("TextButton", {
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -38, 0, 12),
	Size = UDim2.fromOffset(20, 20),
	BackgroundColor3 = COLORS.panel2,
	BorderSizePixel = 0,
	AutoButtonColor = false,
	Font = Enum.Font.GothamBold,
	TextSize = 12,
	TextColor3 = COLORS.dim,
	Text = "-",
	Parent = header,
})
corner(minBtn, 5)

local closeBtn = make("TextButton", {
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -12, 0, 12),
	Size = UDim2.fromOffset(20, 20),
	BackgroundColor3 = COLORS.panel2,
	BorderSizePixel = 0,
	AutoButtonColor = false,
	Font = Enum.Font.GothamBold,
	TextSize = 12,
	TextColor3 = COLORS.dim,
	Text = "X",
	Parent = header,
})
corner(closeBtn, 5)

local scroll = make("ScrollingFrame", {
	Position = UDim2.fromOffset(0, 46),
	Size = UDim2.new(1, 0, 1, -46),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	ScrollBarThickness = 3,
	ScrollBarImageColor3 = COLORS.off,
	CanvasSize = UDim2.new(0, 0, 0, 0),
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
	ScrollingDirection = Enum.ScrollingDirection.Y,
	Parent = window,
})

make("UIListLayout", {
	Padding = UDim.new(0, 6),
	SortOrder = Enum.SortOrder.LayoutOrder,
	Parent = scroll,
})

make("UIPadding", {
	PaddingTop = UDim.new(0, 10),
	PaddingBottom = UDim.new(0, 12),
	PaddingLeft = UDim.new(0, 12),
	PaddingRight = UDim.new(0, 12),
	Parent = scroll,
})

local order = 0
local function nextOrder()
	order += 1
	return order
end

local function addSection(text)
	make("TextLabel", {
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 18),
		Font = Enum.Font.GothamBold,
		TextSize = 10,
		TextColor3 = COLORS.dim,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = text,
		LayoutOrder = nextOrder(),
		Parent = scroll,
	})
end

local refreshers = {}
local refreshAll

local function addToggle(text, getValue, setValue)
	local row = make("Frame", {
		Size = UDim2.new(1, 0, 0, 34),
		BackgroundColor3 = COLORS.panel,
		BorderSizePixel = 0,
		LayoutOrder = nextOrder(),
		Parent = scroll,
	})
	corner(row, 8)

	make("TextLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(10, 0),
		Size = UDim2.new(1, -60, 1, 0),
		Font = Enum.Font.GothamMedium,
		TextSize = 12,
		TextColor3 = COLORS.text,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = text,
		Parent = row,
	})

	local switch = make("Frame", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -10, 0.5, 0),
		Size = UDim2.fromOffset(34, 18),
		BackgroundColor3 = COLORS.off,
		BorderSizePixel = 0,
		Parent = row,
	})
	corner(switch, 9)

	local knob = make("Frame", {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 2, 0.5, 0),
		Size = UDim2.fromOffset(14, 14),
		BackgroundColor3 = Color3.fromRGB(245, 246, 250),
		BorderSizePixel = 0,
		Parent = switch,
	})
	corner(knob, 7)

	local function render()
		local on = getValue()
		switch.BackgroundColor3 = on and COLORS.accent or COLORS.off
		TweenService:Create(knob, TweenInfo.new(0.12), {
			Position = on and UDim2.new(1, -16, 0.5, 0) or UDim2.new(0, 2, 0.5, 0),
		}):Play()
	end
	table.insert(refreshers, render)
	render()

	local hit = make("TextButton", {
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Text = "",
		Parent = row,
	})
	hit.MouseButton1Click:Connect(function()
		setValue(not getValue())
		refreshAll()
		saveConfig()
	end)
end

local function addSlider(text, min, max, step, getValue, setValue, formatter)
	local row = make("Frame", {
		Size = UDim2.new(1, 0, 0, 46),
		BackgroundColor3 = COLORS.panel,
		BorderSizePixel = 0,
		LayoutOrder = nextOrder(),
		Parent = scroll,
	})
	corner(row, 8)

	make("TextLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(10, 5),
		Size = UDim2.new(1, -100, 0, 16),
		Font = Enum.Font.GothamMedium,
		TextSize = 12,
		TextColor3 = COLORS.text,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = text,
		Parent = row,
	})

	local valueLabel = make("TextLabel", {
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -10, 5, 0),
		Size = UDim2.fromOffset(80, 16),
		Font = Enum.Font.GothamMedium,
		TextSize = 12,
		TextColor3 = COLORS.accent,
		TextXAlignment = Enum.TextXAlignment.Right,
		Text = "",
		Parent = row,
	})

	local track = make("Frame", {
		Position = UDim2.new(0, 10, 1, -16),
		Size = UDim2.new(1, -20, 0, 4),
		BackgroundColor3 = COLORS.panel2,
		BorderSizePixel = 0,
		Parent = row,
	})
	corner(track, 2)

	local fill = make("Frame", {
		Size = UDim2.fromScale(0, 1),
		BackgroundColor3 = COLORS.accent,
		BorderSizePixel = 0,
		Parent = track,
	})
	corner(fill, 2)

	local knob = make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0, 0.5),
		Size = UDim2.fromOffset(10, 10),
		BackgroundColor3 = Color3.fromRGB(250, 250, 255),
		BorderSizePixel = 0,
		Parent = track,
	})
	corner(knob, 5)

	local dragging = false

	local function render()
		local value = getValue()
		local ratio = (value - min) / (max - min)
		if ratio ~= ratio then
			ratio = 0
		end
		ratio = math.clamp(ratio, 0, 1)
		fill.Size = UDim2.fromScale(ratio, 1)
		knob.Position = UDim2.fromScale(ratio, 0.5)
		valueLabel.Text = formatter and formatter(value) or string.format("%.1f", value)
	end

	local function setFromInput(position)
		local width = math.max(track.AbsoluteSize.X, 1)
		local ratio = math.clamp((position.X - track.AbsolutePosition.X) / width, 0, 1)
		local raw = min + (max - min) * ratio
		local snapped = math.floor(raw / step + 0.5) * step
		snapped = math.clamp(snapped, min, max)
		setValue(snapped)
		render()
	end

	local hitArea = make("TextButton", {
		Position = UDim2.new(0, 0, 1, -24),
		Size = UDim2.new(1, 0, 0, 24),
		BackgroundTransparency = 1,
		Text = "",
		Parent = row,
	})

	hitArea.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			setFromInput(input.Position)
		end
	end)

	UserInputService.InputChanged:Connect(function(input)
		if not dragging then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseMovement
			or input.UserInputType == Enum.UserInputType.Touch then
			setFromInput(input.Position)
		end
	end)

	UserInputService.InputEnded:Connect(function(input)
		if not dragging then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch then
			dragging = false
			saveConfig()
		end
	end)

	table.insert(refreshers, render)
	render()
	return row
end

local function addKeybind()
	local row = make("Frame", {
		Size = UDim2.new(1, 0, 0, 34),
		BackgroundColor3 = COLORS.panel,
		BorderSizePixel = 0,
		LayoutOrder = nextOrder(),
		Parent = scroll,
	})
	corner(row, 8)

	make("TextLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(10, 0),
		Size = UDim2.new(1, -110, 1, 0),
		Font = Enum.Font.GothamMedium,
		TextSize = 12,
		TextColor3 = COLORS.text,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = "Tecla de toggle",
		Parent = row,
	})

	local bindBtn = make("TextButton", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -10, 0.5, 0),
		Size = UDim2.fromOffset(84, 22),
		BackgroundColor3 = COLORS.panel2,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Font = Enum.Font.GothamMedium,
		TextSize = 11,
		TextColor3 = COLORS.text,
		Text = cfg.keybind,
		Parent = row,
	})
	corner(bindBtn, 6)

	local listening = false
	bindBtn.MouseButton1Click:Connect(function()
		if listening then
			return
		end
		listening = true
		bindBtn.Text = "presiona..."
		local connection
		connection = UserInputService.InputBegan:Connect(function(input)
			if input.UserInputType ~= Enum.UserInputType.Keyboard then
				return
			end
			cfg.keybind = input.KeyCode.Name
			bindBtn.Text = cfg.keybind
			listening = false
			saveConfig()
			connection:Disconnect()
		end)
	end)

	table.insert(refreshers, function()
		if not listening then
			bindBtn.Text = cfg.keybind
		end
	end)
end

-- build the panel
addSection("HITBOX")
addToggle("Activar", function()
	return cfg.enabled
end, function(value)
	cfg.enabled = value
end)
addToggle("Tamaño uniforme", function()
	return cfg.uniform
end, function(value)
	cfg.uniform = value
end)

local sizeRow = addSlider("Tamaño", 2, 30, 0.5, function()
	return cfg.size
end, function(value)
	cfg.size = value
	cfg.sizeX = value
	cfg.sizeY = value
	cfg.sizeZ = value
end, function(value)
	return string.format("%.1f studs", value)
end)

local axisXRow = addSlider("X", 0.5, 30, 0.5, function()
	return cfg.sizeX
end, function(value)
	cfg.sizeX = value
end, function(value)
	return string.format("%.1f", value)
end)
local axisYRow = addSlider("Y", 0.5, 30, 0.5, function()
	return cfg.sizeY
end, function(value)
	cfg.sizeY = value
end, function(value)
	return string.format("%.1f", value)
end)
local axisZRow = addSlider("Z", 0.5, 30, 0.5, function()
	return cfg.sizeZ
end, function(value)
	cfg.sizeZ = value
end, function(value)
	return string.format("%.1f", value)
end)

table.insert(refreshers, function()
	local visible = not cfg.uniform
	sizeRow.Visible = cfg.uniform
	axisXRow.Visible = visible
	axisYRow.Visible = visible
	axisZRow.Visible = visible
end)

addSection("FILTROS")
addToggle("Ignorar equipo", function()
	return cfg.teamCheck
end, function(value)
	cfg.teamCheck = value
end)
addToggle("Ignorar amigos", function()
	return cfg.ignoreFriends
end, function(value)
	cfg.ignoreFriends = value
end)
addToggle("Incluir NPCs", function()
	return cfg.npcs
end, function(value)
	cfg.npcs = value
end)

addSection("VISUALES")
addToggle("Cuerpo completo", function()
	return cfg.allParts
end, function(value)
	cfg.allParts = value
end)
addToggle("Visualizar", function()
	return cfg.visualize
end, function(value)
	cfg.visualize = value
end)
addSlider("Transparencia", 0, 0.95, 0.05, function()
	return cfg.transparency
end, function(value)
	cfg.transparency = value
end, function(value)
	return string.format("%.2f", value)
end)

addSection("SISTEMA")
addKeybind()

refreshAll = function()
	for _, render in ipairs(refreshers) do
		local ok, err = pcall(render)
		if not ok then
			warn("[Hitbox UI]", err)
		end
	end
end
refreshAll()

-- action row
do
	local row = make("Frame", {
		Size = UDim2.new(1, 0, 0, 30),
		BackgroundTransparency = 1,
		LayoutOrder = nextOrder(),
		Parent = scroll,
	})

	local saveBtn = make("TextButton", {
		Size = UDim2.new(0.5, -3, 1, 0),
		BackgroundColor3 = COLORS.panel,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Font = Enum.Font.GothamMedium,
		TextSize = 11,
		TextColor3 = COLORS.green,
		Text = "Guardar config",
		Parent = row,
	})
	corner(saveBtn, 7)
	saveBtn.MouseButton1Click:Connect(function()
		saveConfig()
		saveBtn.Text = "Guardado"
		task.delay(1, function()
			saveBtn.Text = "Guardar config"
		end)
	end)

	local resetBtn = make("TextButton", {
		Position = UDim2.new(0.5, 3, 0, 0),
		Size = UDim2.new(0.5, -3, 1, 0),
		BackgroundColor3 = COLORS.panel,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Font = Enum.Font.GothamMedium,
		TextSize = 11,
		TextColor3 = COLORS.dim,
		Text = "Reset",
		Parent = row,
	})
	corner(resetBtn, 7)
	resetBtn.MouseButton1Click:Connect(function()
		for key, value in pairs(DEFAULTS) do
			cfg[key] = value
		end
		refreshAll()
		saveConfig()
	end)
end

-- hitbox engine
local originals = {}
local friendCache = {}

local function isFriend(player)
	local cached = friendCache[player.UserId]
	if cached ~= nil then
		return cached
	end
	local ok, result = pcall(function()
		return LocalPlayer:IsFriendsWith(player.UserId)
	end)
	local value = ok and result == true
	friendCache[player.UserId] = value
	return value
end

local function shouldSkip(player)
	if player == LocalPlayer then
		return true
	end
	if cfg.teamCheck and LocalPlayer.Team ~= nil and player.Team == LocalPlayer.Team then
		return true
	end
	if cfg.ignoreFriends and isFriend(player) then
		return true
	end
	return false
end

local function computeSize()
	if cfg.uniform then
		local value = math.clamp(cfg.size, 0.5, 30)
		return Vector3.new(value, value, value)
	end
	return Vector3.new(
		math.clamp(cfg.sizeX, 0.5, 30),
		math.clamp(cfg.sizeY, 0.5, 30),
		math.clamp(cfg.sizeZ, 0.5, 30)
	)
end

local function applyPart(part, size)
	local original = originals[part]
	if not original then
		original = {
			size = part.Size,
			transparency = part.Transparency,
		}
		originals[part] = original
	end

	pcall(function()
		part.Size = size
	end)

	if cfg.visualize then
		pcall(function()
			part.Transparency = cfg.transparency
		end)
	else
		pcall(function()
			part.Transparency = original.transparency
		end)
	end
end

local function restorePart(part, original)
	if part.Parent then
		pcall(function()
			part.Size = original.size
			part.Transparency = original.transparency
		end)
	end
end

local function applyCharacter(model, size, keep)
	if not model or not model.Parent then
		return
	end
	local root = model:FindFirstChild("HumanoidRootPart")
	if not root then
		return
	end

	if cfg.allParts then
		for _, item in ipairs(model:GetDescendants()) do
			if item:IsA("BasePart") then
				keep[item] = true
				applyPart(item, size)
			end
		end
	else
		keep[root] = true
		applyPart(root, size)
	end
end

local function applyAll()
	local keep = {}

	if cfg.enabled then
		local size = computeSize()
		for _, player in ipairs(Players:GetPlayers()) do
			if not shouldSkip(player) then
				applyCharacter(player.Character, size, keep)
			end
		end

		if cfg.npcs then
			for _, child in ipairs(Workspace:GetChildren()) do
				if child:IsA("Model") and Players:GetPlayerFromCharacter(child) == nil then
					local humanoid = child:FindFirstChildOfClass("Humanoid")
					if humanoid and humanoid.Health > 0 then
						applyCharacter(child, size, keep)
					end
				end
			end
		end
	end

	for part, original in pairs(originals) do
		if not keep[part] then
			restorePart(part, original)
			originals[part] = nil
		end
	end
end

local active = true

task.spawn(function()
	while active do
		local ok, err = pcall(applyAll)
		if not ok then
			warn("[Hitbox]", err)
		end
		task.wait(cfg.enabled and cfg.reapply or 0.5)
	end
end)

-- keybind toggle
UserInputService.InputBegan:Connect(function(input, processed)
	if processed then
		return
	end
	if input.UserInputType == Enum.UserInputType.Keyboard and input.KeyCode.Name == cfg.keybind then
		cfg.enabled = not cfg.enabled
		refreshAll()
		saveConfig()
	end
end)

-- window controls + cleanup
local minimized = false
minBtn.MouseButton1Click:Connect(function()
	minimized = not minimized
	scroll.Visible = not minimized
	window.Size = UDim2.fromOffset(304, minimized and 44 or 486)
end)

local function cleanup()
	if not active then
		return
	end
	active = false
	cfg.enabled = false
	pcall(applyAll)
	for part, original in pairs(originals) do
		restorePart(part, original)
	end
	originals = {}
	pcall(function()
		gui:Destroy()
	end)
	pcall(function()
		env.HitboxExpander = nil
	end)
end

closeBtn.MouseButton1Click:Connect(cleanup)
env.HitboxExpander = { destroy = cleanup }

-- drag
local dragStart = nil
local windowStart = nil

header.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1
		or input.UserInputType == Enum.UserInputType.Touch then
		dragStart = input.Position
		windowStart = window.Position
	end
end)

UserInputService.InputChanged:Connect(function(input)
	if not dragStart then
		return
	end
	if input.UserInputType == Enum.UserInputType.MouseMovement
		or input.UserInputType == Enum.UserInputType.Touch then
		local delta = input.Position - dragStart
		window.Position = UDim2.new(
			windowStart.X.Scale,
			windowStart.X.Offset + delta.X,
			windowStart.Y.Scale,
			windowStart.Y.Offset + delta.Y
		)
	end
end)

UserInputService.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1
		or input.UserInputType == Enum.UserInputType.Touch then
		dragStart = nil
	end
end)
