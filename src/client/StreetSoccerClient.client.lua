--!nonstrict
-- Client: charge/aim/curve shooting, sprint, HUD.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local Config = require(ReplicatedStorage:WaitForChild("BallConfig"))

local remotes = ReplicatedStorage:WaitForChild("BallRemotes")
local ShootRemote = remotes:WaitForChild("Shoot")
local SprintRemote = remotes:WaitForChild("Sprint")
local StateRemote = remotes:WaitForChild("State")
local EventRemote = remotes:WaitForChild("Event")

-- HUD
local gui = Instance.new("ScreenGui")
gui.Name = "StreetSoccerHUD"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = playerGui

local function corner(parent: Instance, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = parent
end

local scoreFrame = Instance.new("Frame")
scoreFrame.AnchorPoint = Vector2.new(0.5, 0)
scoreFrame.Position = UDim2.new(0.5, 0, 0, 14)
scoreFrame.Size = UDim2.fromOffset(380, 44)
scoreFrame.BackgroundColor3 = Color3.fromRGB(16, 17, 19)
scoreFrame.BackgroundTransparency = 0.2
scoreFrame.BorderSizePixel = 0
scoreFrame.Parent = gui
corner(scoreFrame, 10)

local scoreLabel = Instance.new("TextLabel")
scoreLabel.Size = UDim2.fromScale(1, 1)
scoreLabel.BackgroundTransparency = 1
scoreLabel.Font = Enum.Font.GothamBold
scoreLabel.TextSize = 20
scoreLabel.TextColor3 = Color3.fromRGB(244, 244, 244)
scoreLabel.Text = "HOME  0  -  0  AWAY"
scoreLabel.Parent = scoreFrame

local powerHolder = Instance.new("Frame")
powerHolder.AnchorPoint = Vector2.new(0.5, 1)
powerHolder.Position = UDim2.new(0.5, 0, 1, -72)
powerHolder.Size = UDim2.fromOffset(280, 14)
powerHolder.BackgroundColor3 = Color3.fromRGB(12, 13, 15)
powerHolder.BackgroundTransparency = 0.25
powerHolder.BorderSizePixel = 0
powerHolder.Visible = false
powerHolder.Parent = gui
corner(powerHolder, 6)

local powerFill = Instance.new("Frame")
powerFill.Size = UDim2.fromScale(0, 1)
powerFill.BackgroundColor3 = Color3.fromRGB(120, 220, 90)
powerFill.BorderSizePixel = 0
powerFill.Parent = powerHolder
corner(powerFill, 6)

local curveHolder = Instance.new("Frame")
curveHolder.AnchorPoint = Vector2.new(0.5, 1)
curveHolder.Position = UDim2.new(0.5, 0, 1, -94)
curveHolder.Size = UDim2.fromOffset(280, 6)
curveHolder.BackgroundColor3 = Color3.fromRGB(12, 13, 15)
curveHolder.BackgroundTransparency = 0.35
curveHolder.BorderSizePixel = 0
curveHolder.Visible = false
curveHolder.Parent = gui
corner(curveHolder, 3)

local curveDot = Instance.new("Frame")
curveDot.AnchorPoint = Vector2.new(0.5, 0.5)
curveDot.Position = UDim2.fromScale(0.5, 0.5)
curveDot.Size = UDim2.fromOffset(12, 12)
curveDot.BackgroundColor3 = Color3.fromRGB(255, 214, 92)
curveDot.BorderSizePixel = 0
curveDot.Parent = curveHolder
corner(curveDot, 6)

local staminaHolder = Instance.new("Frame")
staminaHolder.AnchorPoint = Vector2.new(0, 1)
staminaHolder.Position = UDim2.new(0, 24, 1, -28)
staminaHolder.Size = UDim2.fromOffset(220, 12)
staminaHolder.BackgroundColor3 = Color3.fromRGB(12, 13, 15)
staminaHolder.BackgroundTransparency = 0.3
staminaHolder.BorderSizePixel = 0
staminaHolder.Parent = gui
corner(staminaHolder, 6)

local staminaFill = Instance.new("Frame")
staminaFill.Size = UDim2.fromScale(1, 1)
staminaFill.BackgroundColor3 = Color3.fromRGB(92, 200, 255)
staminaFill.BorderSizePixel = 0
staminaFill.Parent = staminaHolder
corner(staminaFill, 6)

local message = Instance.new("TextLabel")
message.AnchorPoint = Vector2.new(0.5, 0.5)
message.Position = UDim2.fromScale(0.5, 0.3)
message.Size = UDim2.fromOffset(720, 90)
message.BackgroundTransparency = 1
message.Font = Enum.Font.GothamBlack
message.TextSize = 44
message.TextColor3 = Color3.fromRGB(255, 255, 255)
message.TextTransparency = 1
message.TextStrokeTransparency = 1
message.Text = ""
message.Parent = gui

local hint = Instance.new("TextLabel")
hint.AnchorPoint = Vector2.new(1, 1)
hint.Position = UDim2.new(1, -24, 1, -22)
hint.Size = UDim2.fromOffset(420, 20)
hint.BackgroundTransparency = 1
hint.Font = Enum.Font.Gotham
hint.TextSize = 13
hint.TextXAlignment = Enum.TextXAlignment.Right
hint.TextColor3 = Color3.fromRGB(200, 200, 200)
hint.TextTransparency = 0.45
hint.Text = "LMB mantener/soltar: chute   mouse: curva   Shift: sprint"
hint.Parent = gui

local flashToken = 0
local function flash(text: string, color: Color3, hold: number?)
	flashToken += 1
	local token = flashToken
	message.Text = text
	message.TextColor3 = color
	message.TextTransparency = 0
	message.TextStrokeTransparency = 0.35
	task.delay(hold or 1.6, function()
		if flashToken ~= token then
			return
		end
		TweenService:Create(message, TweenInfo.new(0.45), {
			TextTransparency = 1,
			TextStrokeTransparency = 1,
		}):Play()
	end)
end

-- input + charging
local charging = false
local chargeStart = 0
local curveInput = 0
local lastShotAt = 0

local function canAct(): boolean
	local char = player.Character
	if not char then
		return false
	end
	local hum = char:FindFirstChildOfClass("Humanoid")
	return hum ~= nil and hum.Health > 0
end

local function setMeters(power: number, curve: number)
	powerHolder.Visible = true
	curveHolder.Visible = true
	powerFill.Size = UDim2.fromScale(power, 1)
	local green = math.floor(220 - 120 * power)
	local red = math.floor(120 + 110 * power)
	powerFill.BackgroundColor3 = Color3.fromRGB(red, green, 90)
	curveDot.Position = UDim2.fromScale(0.5 + curve * 0.5, 0.5)
end

local function hideMeters()
	powerHolder.Visible = false
	curveHolder.Visible = false
end

local function beginCharge()
	if charging or os.clock() - lastShotAt < 0.2 or not canAct() then
		return
	end
	charging = true
	chargeStart = os.clock()
	curveInput = 0
	setMeters(0, 0)
end

local function cancelCharge()
	charging = false
	hideMeters()
end

local function releaseCharge()
	if not charging then
		return
	end
	local cam = workspace.CurrentCamera
	if not cam or not canAct() then
		cancelCharge()
		return
	end
	local power = math.clamp((os.clock() - chargeStart) / Config.Shoot.ChargeTime, 0.06, 1)
	charging = false
	lastShotAt = os.clock()
	hideMeters()
	ShootRemote:FireServer(power, cam.CFrame.LookVector, curveInput)
end

UserInputService.InputBegan:Connect(function(input, processed)
	if processed then
		return
	end
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		beginCharge()
	elseif input.KeyCode == Enum.KeyCode.LeftShift then
		SprintRemote:FireServer(true)
	end
end)

UserInputService.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		releaseCharge()
	elseif input.KeyCode == Enum.KeyCode.LeftShift then
		SprintRemote:FireServer(false)
	end
end)

UserInputService.WindowFocusReleased:Connect(function()
	SprintRemote:FireServer(false)
	cancelCharge()
end)

player.CharacterAdded:Connect(function()
	charging = false
	hideMeters()
	SprintRemote:FireServer(false)
end)

RunService.RenderStepped:Connect(function()
	if not charging then
		return
	end
	if not canAct() then
		cancelCharge()
		return
	end
	local held = os.clock() - chargeStart
	local power = math.clamp(held / Config.Shoot.ChargeTime, 0, 1)
	local delta = UserInputService:GetMouseDelta()
	curveInput = math.clamp(curveInput + delta.X * 0.006, -1, 1)
	setMeters(power, curveInput)
end)

-- server state -> HUD
StateRemote.OnClientEvent:Connect(function(state)
	scoreLabel.Text = string.format("HOME  %d  -  %d  AWAY", state.home, state.away)
	local ratio = math.clamp(state.stamina / math.max(state.maxStamina, 1), 0, 1)
	staminaFill.Size = UDim2.fromScale(ratio, 1)
	if ratio < 0.25 then
		staminaFill.BackgroundColor3 = Color3.fromRGB(255, 96, 96)
	elseif ratio < 0.5 then
		staminaFill.BackgroundColor3 = Color3.fromRGB(255, 190, 80)
	else
		staminaFill.BackgroundColor3 = Color3.fromRGB(92, 200, 255)
	end
end)

EventRemote.OnClientEvent:Connect(function(ev)
	if ev.kind == "goal" then
		local side = if ev.team == "Home" then "HOME" else "AWAY"
		local scorer = if ev.scorer and ev.scorer ~= "" then "  -  " .. ev.scorer else ""
		flash(side .. " SCORES" .. scorer, Color3.fromRGB(255, 214, 92), 1.9)
	elseif ev.kind == "kickoff" then
		flash("KICKOFF", Color3.fromRGB(235, 235, 235), 1.0)
	elseif ev.kind == "outofbounds" then
		flash("OUT OF BOUNDS", Color3.fromRGB(190, 190, 190), 1.0)
	elseif ev.kind == "matchover" then
		local side = if ev.team == "Home" then "HOME" else "AWAY"
		flash(side .. " WINS", Color3.fromRGB(140, 255, 140), 2.8)
	end
end)
