--[[
	OJail Anti-Cheat Bypass — Realistic Street Soccer
	-------------------------------------------------
	Movimiento dentro de los límites del servidor:
	  · 0.4 s de ventana deslizante, 14.4 studs máximo (36.0 studs/s)
	  · WalkSpeed nunca por encima de 29
	  · velocidad vertical máxima 88
	  · aterrizaje forzado después de 7.5 s en el aire
	  · modo seguro de 10 s cuando un pico supera el presupuesto
	  · límite de disparo y sprint si el executor permite hookfunction

	Tecla: RightControl (activar / desactivar)
	Píldora arrastrable abajo a la izquierda.
]]

if not game:IsLoaded() then
	game.Loaded:Wait()
end

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")
local env = (typeof(getgenv) == "function" and getgenv()) or _G

local previous = env.OJailACBypass
if previous and previous.destroy then
	pcall(previous.destroy)
end

local CONFIG = {
	window = 0.4,
	maxDistance = 14.4,
	maxWalkSpeed = 29,
	maxVertical = 88,
	maxAirTime = 7.5,
	riskSeconds = 10,
	riskDistance = 6.4,
	toggleKey = Enum.KeyCode.RightControl,
	remoteLimits = {
		Shoot = 0.21,
		Sprint = 0.09,
	},
}

local state = {
	enabled = true,
	samples = {},
	riskUntil = 0,
	airSince = nil,
	lastPosition = nil,
}

local connections = {}
local hooks = {}
local destroyed = false

local function getCharacter()
	local character = LocalPlayer.Character
	if not character or not character.Parent then
		return nil, nil, nil
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart")
	if not humanoid or not root or humanoid.Health <= 0 then
		return nil, nil, nil
	end
	return character, humanoid, root
end

local function flat(vector)
	return Vector3.new(vector.X, 0, vector.Z)
end

local function resetState()
	table.clear(state.samples)
	state.airSince = nil
	state.lastPosition = nil
end

-- ------------------------------------------------------------
-- HUD
-- ------------------------------------------------------------

local COLORS = {
	on = {
		text = Color3.fromRGB(130, 255, 180),
		stroke = Color3.fromRGB(60, 220, 130),
	},
	safe = {
		text = Color3.fromRGB(255, 200, 100),
		stroke = Color3.fromRGB(255, 170, 45),
	},
	off = {
		text = Color3.fromRGB(150, 155, 165),
		stroke = Color3.fromRGB(90, 95, 105),
	},
}

local gui = Instance.new("ScreenGui")
gui.Name = "OJailACBypass"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 100000
gui.Parent = PlayerGui

local button = Instance.new("TextButton")
button.Name = "Status"
button.Size = UDim2.fromOffset(158, 30)
button.Position = UDim2.new(0, 16, 1, -16)
button.AnchorPoint = Vector2.new(0, 1)
button.BackgroundColor3 = Color3.fromRGB(11, 12, 16)
button.BackgroundTransparency = 0.08
button.BorderSizePixel = 0
button.Text = "BYPASS AC · ACTIVO"
button.TextColor3 = COLORS.on.text
button.TextSize = 12
button.Font = Enum.Font.GothamBold
button.AutoButtonColor = false
button.Active = true
button.Parent = gui

local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 8)
corner.Parent = button

local stroke = Instance.new("UIStroke")
stroke.Color = COLORS.on.stroke
stroke.Thickness = 1
stroke.Transparency = 0.2
stroke.Parent = button

local lastLabel = nil

local function refreshStatus()
	local label, mode
	if not state.enabled then
		label, mode = "BYPASS AC · APAGADO", "off"
	elseif os.clock() < state.riskUntil then
		label, mode = "BYPASS AC · SEGURO", "safe"
	else
		label, mode = "BYPASS AC · ACTIVO", "on"
	end
	if label ~= lastLabel then
		lastLabel = label
		button.Text = label
		button.TextColor3 = COLORS[mode].text
		stroke.Color = COLORS[mode].stroke
	end
end

-- ------------------------------------------------------------
-- Gobernador de movimiento
-- ------------------------------------------------------------

local function governorTick(dt)
	if not state.enabled then
		return
	end
	local _, humanoid, root = getCharacter()
	if not root then
		resetState()
		return
	end

	local now = os.clock()
	if humanoid.WalkSpeed > CONFIG.maxWalkSpeed then
		humanoid.WalkSpeed = CONFIG.maxWalkSpeed
	end

	local velocity = root.AssemblyLinearVelocity
	if velocity.Y > CONFIG.maxVertical then
		root.AssemblyLinearVelocity = Vector3.new(velocity.X, CONFIG.maxVertical, velocity.Z)
	end

	if humanoid.FloorMaterial == Enum.Material.Air then
		state.airSince = state.airSince or now
		if now - state.airSince > CONFIG.maxAirTime then
			local current = root.AssemblyLinearVelocity
			root.AssemblyLinearVelocity = Vector3.new(current.X, -45, current.Z)
		end
	else
		state.airSince = nil
	end

	local position = root.Position
	if state.lastPosition and (position - state.lastPosition).Magnitude > 35 then
		table.clear(state.samples)
	end
	state.lastPosition = position

	local samples = state.samples
	table.insert(samples, { t = now, p = position })
	while #samples > 1 and now - samples[1].t > CONFIG.window do
		table.remove(samples, 1)
	end

	local used = flat(position - samples[1].p).Magnitude
	if used > CONFIG.maxDistance + 0.35 and now >= state.riskUntil then
		state.riskUntil = now + CONFIG.riskSeconds
	end

	local limit = now < state.riskUntil and CONFIG.riskDistance or CONFIG.maxDistance
	local remaining = math.max(limit - used, 0)
	local maxSpeed = remaining / math.max(dt, 1 / 240)
	velocity = root.AssemblyLinearVelocity
	local horizontal = flat(velocity)
	if horizontal.Magnitude > maxSpeed then
		horizontal = maxSpeed > 0 and horizontal.Unit * maxSpeed or Vector3.zero
		root.AssemblyLinearVelocity = Vector3.new(horizontal.X, velocity.Y, horizontal.Z)
	end

	-- Compatibilidad con el hub: su LinearVelocity puede reponer la
	-- velocidad objetivo después de este Heartbeat.
	local constraint = root:FindFirstChild("OJailMove")
	if constraint and constraint:IsA("LinearVelocity") and constraint.MaxAxesForce.Magnitude > 0 then
		local target = constraint.VectorVelocity
		local targetHorizontal = flat(target)
		if targetHorizontal.Magnitude > maxSpeed then
			targetHorizontal = maxSpeed > 0 and targetHorizontal.Unit * maxSpeed or Vector3.zero
			constraint.VectorVelocity = Vector3.new(targetHorizontal.X, target.Y, targetHorizontal.Z)
		end
	end
end

-- Primer clamp antes de que el usuario toque nada.
governorTick(1 / 60)

-- ------------------------------------------------------------
-- Límite de remotos (opcional, depende del executor)
-- ------------------------------------------------------------

local function installRemoteLimit(remote, interval)
	if destroyed or not remote then
		return
	end
	if type(hookfunction) ~= "function" or type(restorefunction) ~= "function" then
		return
	end

	local original
	local last = 0
	local ok = pcall(function()
		original = hookfunction(remote.FireServer, function(self, ...)
			if destroyed or not state.enabled then
				return original(self, ...)
			end
			local now = os.clock()
			if now - last < interval then
				return
			end
			last = now
			return original(self, ...)
		end)
	end)

	if ok and original then
		if destroyed then
			pcall(restorefunction, original)
			return
		end
		table.insert(hooks, function()
			pcall(restorefunction, original)
		end)
	end
end

local function installRemoteSet(folder)
	installRemoteLimit(folder:FindFirstChild("Shoot"), CONFIG.remoteLimits.Shoot)
	installRemoteLimit(folder:FindFirstChild("Sprint"), CONFIG.remoteLimits.Sprint)
end

-- Si el juego ya cargó, los hooks quedan puestos en el mismo tick.
-- Si no, el gobernador ya está activo y los hooks entran al aparecer.
local existingFolder = ReplicatedStorage:FindFirstChild("BallRemotes")
if existingFolder then
	installRemoteSet(existingFolder)
else
	task.spawn(function()
		local folder = ReplicatedStorage:WaitForChild("BallRemotes", 15)
		if destroyed or not folder then
			return
		end
		installRemoteSet(folder)
	end)
end

-- ------------------------------------------------------------
-- Interfaz: clic para alternar, arrastrar para mover
-- ------------------------------------------------------------

local dragging = false
local moved = false
local dragStart = nil
local dragOrigin = nil

local function toggle()
	if not state.enabled then
		state.enabled = true
		state.riskUntil = 0
		resetState()
	else
		state.enabled = false
	end
	refreshStatus()
end

table.insert(connections, button.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1
		or input.UserInputType == Enum.UserInputType.Touch
	then
		dragging = true
		moved = false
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
		if math.abs(delta.X) > 4 or math.abs(delta.Y) > 4 then
			moved = true
		end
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
		if not moved then
			toggle()
		end
	end
end))

table.insert(connections, UserInputService.InputBegan:Connect(function(input, processed)
	if processed then
		return
	end
	if input.KeyCode == CONFIG.toggleKey then
		toggle()
	end
end))

table.insert(connections, RunService.Heartbeat:Connect(function(dt)
	governorTick(dt)
	refreshStatus()
end))

table.insert(connections, LocalPlayer.CharacterAdded:Connect(function()
	resetState()
	state.riskUntil = 0
	refreshStatus()
end))

refreshStatus()

-- ------------------------------------------------------------
-- Limpieza / reejecución
-- ------------------------------------------------------------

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
	for _, restore in ipairs(hooks) do
		pcall(restore)
	end
	table.clear(hooks)
	pcall(function()
		gui:Destroy()
	end)
	if env.OJailACBypass and env.OJailACBypass.destroy == destroy then
		env.OJailACBypass = nil
	end
end

env.OJailACBypass = {
	version = "1.0",
	destroy = destroy,
	toggle = toggle,
	config = CONFIG,
}
