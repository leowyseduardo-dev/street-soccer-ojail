--[[
	OJail CFrame Movement - Realistic Street Soccer
	------------------------------------------------
	Versión segura: sin hooks, sin remotes, sin desactivar scripts.
	El movimiento va por CFrame sobre la base de 16 studs/s.
	No escribe AssemblyLinearVelocity, así que el chequeo cliente
	de velocidad (24) no se dispara.

	Si el hub OJail ya está cargado, este script no hace nada:
	el hub maneja el movimiento. Si no hay hub, aplica 26 studs/s.

	Píldora arrastrable abajo a la izquierda. Sin key.
]]

if not game:IsLoaded() then
	game.Loaded:Wait()
end

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")
local env = (typeof(getgenv) == "function" and getgenv()) or _G

local previous = env.OJailCFrame
if previous and previous.destroy then
	pcall(previous.destroy)
end

local CONFIG = {
	speed = 26,
	minSpeed = 16,
	maxSpeed = 30,
	baseSpeed = 16,
}

local connections = {}
local destroyed = false
local enabled = true

local function getCharacter()
	local character = LocalPlayer.Character
	if not character or not character.Parent then
		return nil, nil
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart")
	if not humanoid or not root or humanoid.Health <= 0 then
		return nil, nil
	end
	return humanoid, root
end

local function flat(vector)
	return Vector3.new(vector.X, 0, vector.Z)
end

local gui = Instance.new("ScreenGui")
gui.Name = "OJailCFrame"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 100000
gui.Parent = PlayerGui

local button = Instance.new("TextButton")
button.Name = "Status"
button.Size = UDim2.fromOffset(170, 30)
button.Position = UDim2.new(0, 16, 1, -16)
button.AnchorPoint = Vector2.new(0, 1)
button.BackgroundColor3 = Color3.fromRGB(11, 12, 16)
button.BackgroundTransparency = 0.08
button.BorderSizePixel = 0
button.Text = "CFRAME 26 · ACTIVO"
button.TextColor3 = Color3.fromRGB(130, 255, 180)
button.TextSize = 12
button.Font = Enum.Font.GothamBold
button.AutoButtonColor = false
button.Active = true
button.Parent = gui

local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 8)
corner.Parent = button

local stroke = Instance.new("UIStroke")
stroke.Color = Color3.fromRGB(60, 220, 130)
stroke.Thickness = 1
stroke.Transparency = 0.2
stroke.Parent = button

local dragging = false
local dragStart = nil
local dragOrigin = nil

table.insert(connections, button.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1
		or input.UserInputType == Enum.UserInputType.Touch
	then
		dragging = true
		dragStart = input.Position
		dragOrigin = button.Position
	end
end))

table.insert(connections, UserInputService.InputChanged:Connect(function(input)
	if not dragging then
		return
	end
	if input.UserInputType == Enum.UserInputType.MouseMovement
		or input.UserInputType == Enum.UserInputType.Touch
	then
		local delta = input.Position - dragStart
		button.Position = UDim2.new(
			dragOrigin.X.Scale,
			dragOrigin.X.Offset + delta.X,
			dragOrigin.Y.Scale,
			dragOrigin.Y.Offset + delta.Y
		)
	end
end))

table.insert(connections, UserInputService.InputEnded:Connect(function(input)
	if not dragging then
		return
	end
	if input.UserInputType == Enum.UserInputType.MouseButton1
		or input.UserInputType == Enum.UserInputType.Touch
	then
		dragging = false
	end
end))

local lastLabel = nil
local function refresh()
	local label
	if env.OJailHub then
		label = "HUB OJAIL · ACTIVO"
	elseif enabled then
		label = string.format("CFRAME %d · ACTIVO", CONFIG.speed)
	else
		label = "CFRAME · APAGADO"
	end
	if label ~= lastLabel then
		lastLabel = label
		button.Text = label
	end
end

local function step(dt)
	if destroyed then
		return
	end
	refresh()
	if not enabled or env.OJailHub then
		return
	end
	local humanoid, root = getCharacter()
	if not root then
		return
	end

	-- Base fija: el CFrame aporta exactamente speed - 16.
	humanoid.WalkSpeed = CONFIG.baseSpeed

	local move = humanoid.MoveDirection
	if move.Magnitude < 0.05 then
		local horizontal = flat(root.AssemblyLinearVelocity)
		if horizontal.Magnitude > 1 then
			move = horizontal.Unit
		end
	end

	local direction = flat(move)
	if direction.Magnitude < 0.01 then
		return
	end

	local extra = math.clamp(CONFIG.speed, CONFIG.minSpeed, CONFIG.maxSpeed) - CONFIG.baseSpeed
	if extra <= 0 then
		return
	end
	root.CFrame = root.CFrame + direction.Unit * (extra * dt)
end

table.insert(connections, RunService.Heartbeat:Connect(step))

table.insert(connections, LocalPlayer.CharacterAdded:Connect(function()
	lastLabel = nil
	refresh()
end))

refresh()

local function destroy()
	if destroyed then
		return
	end
	destroyed = true
	for _, connection in ipairs(connections) do
		pcall(function()
			connection:Disconnect()
		end)
	end
	table.clear(connections)
	pcall(function()
		gui:Destroy()
	end)
	if env.OJailCFrame and env.OJailCFrame.destroy == destroy then
		env.OJailCFrame = nil
	end
end

env.OJailCFrame = {
	version = "2.0",
	destroy = destroy,
	config = CONFIG,
}
