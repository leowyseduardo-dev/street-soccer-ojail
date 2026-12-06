--[[
	OJail Anti-Cheat Bypass — Realistic Street Soccer
	-------------------------------------------------
	Protección activa desde que se ejecuta:
	  · movimiento CFrame: no infla AssemblyLinearVelocity
	  · WalkSpeed y velocidad horizontal clavados a 23
	  · ventana de 0.4 s, 13.6 studs máximo (34.0 studs/s)
	  · corrección de posición si un script externo rompe la ventana
	  · velocidad vertical máxima 88
	  · aterrizaje forzado después de 7.5 s en el aire
	  · bloqueo de Kick del anti-cheat cliente
	  · bloqueo de remotes de reporte con nombre de anti-cheat
	  · límite de disparo y sprint si el executor permite hooks

	Siempre activo desde que se ejecuta: no hay que activar nada.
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
	maxDistance = 13.6,
	maxWalkSpeed = 23,
	maxVelocity = 23,
	maxVertical = 88,
	maxAirTime = 7.5,
	riskSeconds = 10,
	riskDistance = 6.4,
	maxCorrection = 6,
	remoteLimits = {
		Shoot = 0.21,
		Sprint = 0.09,
	},
}

local state = {
	samples = {},
	riskUntil = 0,
	airSince = nil,
	lastPosition = nil,
}

local connections = {}
local hooks = {}
local restores = {}
local destroyed = false

-- ============================================================
-- GUARDIA CLIENTE
-- El anti-cheat del juego es cliente: revisa
-- AssemblyLinearVelocity y llama player:Kick. El movimiento
-- CFrame no sube esa velocidad; el hook de Kick es la segunda capa.
-- ============================================================

local BLOCKED_REMOTE_PATTERNS = {
	"anticheat",
	"anti_cheat",
	"anti-cheat",
	"acreport",
	"acflag",
	"ac_kick",
	"acban",
	"reportcheat",
	"cheatdetect",
	"exploitreport",
	"banrequest",
	"kickrequest",
}

local ANTI_CHEAT_SCRIPT_PATTERNS = {
	"anticheat",
	"anti_cheat",
	"anti-cheat",
	"acguard",
	"acscript",
	"exploitguard",
	"cheatdetector",
	"cheatguard",
}

local function matchesAny(name, patterns)
	local lower = tostring(name):lower()
	for _, pattern in ipairs(patterns) do
		if lower:find(pattern, 1, true) then
			return true
		end
	end
	return false
end

local function isBlockedRemote(remote)
	if typeof(remote) ~= "Instance" then
		return false
	end
	return matchesAny(remote.Name, BLOCKED_REMOTE_PATTERNS)
end

local function installKickGuard()
	if type(hookmetamethod) == "function" and type(getnamecallmethod) == "function" then
		local original
		local ok = pcall(function()
			original = hookmetamethod(game, "__namecall", function(self, ...)
				if destroyed then
					return original(self, ...)
				end
				local method = getnamecallmethod()
				if method == "Kick" and self == LocalPlayer then
					return
				end
				if (method == "FireServer" or method == "InvokeServer") and isBlockedRemote(self) then
					return
				end
				return original(self, ...)
			end)
		end)
		if ok and original then
			table.insert(restores, function()
				pcall(hookmetamethod, game, "__namecall", original)
			end)
			return
		end
	end

	if type(getrawmetatable) == "function"
		and type(setreadonly) == "function"
		and type(getnamecallmethod) == "function"
	then
		local okMeta, meta = pcall(getrawmetatable, game)
		if not okMeta or not meta or type(meta.__namecall) ~= "function" then
			return
		end
		local original = meta.__namecall
		local okReadonly = pcall(setreadonly, meta, false)
		if not okReadonly then
			return
		end
		local wrap = type(newcclosure) == "function" and newcclosure or function(fn)
			return fn
		end
		meta.__namecall = wrap(function(self, ...)
			if destroyed then
				return original(self, ...)
			end
			local method = getnamecallmethod()
			if method == "Kick" and self == LocalPlayer then
				return
			end
			if (method == "FireServer" or method == "InvokeServer") and isBlockedRemote(self) then
				return
			end
			return original(self, ...)
		end)
		pcall(setreadonly, meta, true)
		table.insert(restores, function()
			pcall(setreadonly, meta, false)
			meta.__namecall = original
			pcall(setreadonly, meta, true)
		end)
	end
end

local function hookBlockedRemote(remote)
	if destroyed or not remote then
		return
	end
	if type(hookfunction) ~= "function" or type(restorefunction) ~= "function" then
		return
	end
	local method = remote:IsA("RemoteFunction") and "InvokeServer" or "FireServer"
	local original
	local ok = pcall(function()
		original = hookfunction(remote[method], function(self, ...)
			if destroyed then
				return original(self, ...)
			end
			return
		end)
	end)
	if ok and original then
		table.insert(hooks, function()
			pcall(restorefunction, original)
		end)
	end
end

local function scanBlockedRemotes(root)
	if destroyed or not root then
		return
	end
	for _, item in ipairs(root:GetDescendants()) do
		if (item:IsA("RemoteEvent") or item:IsA("RemoteFunction")) and isBlockedRemote(item) then
			hookBlockedRemote(item)
		end
	end
end

local function disableAntiCheatScripts(root)
	if destroyed or not root then
		return
	end
	for _, item in ipairs(root:GetDescendants()) do
		if item:IsA("LocalScript") and matchesAny(item.Name, ANTI_CHEAT_SCRIPT_PATTERNS) then
			pcall(function()
				item.Disabled = true
			end)
		end
	end
end

local function protectClient()
	installKickGuard()
	local playerScripts = LocalPlayer:FindFirstChild("PlayerScripts")
		or LocalPlayer:WaitForChild("PlayerScripts", 5)
	local replicatedFirst = game:GetService("ReplicatedFirst")

	scanBlockedRemotes(ReplicatedStorage)
	disableAntiCheatScripts(playerScripts)
	disableAntiCheatScripts(PlayerGui)
	disableAntiCheatScripts(replicatedFirst)
	disableAntiCheatScripts(ReplicatedStorage)

	local function watch(root)
		if not root then
			return
		end
		table.insert(connections, root.DescendantAdded:Connect(function(item)
			if destroyed then
				return
			end
			if (item:IsA("RemoteEvent") or item:IsA("RemoteFunction")) and isBlockedRemote(item) then
				hookBlockedRemote(item)
			elseif item:IsA("LocalScript") and matchesAny(item.Name, ANTI_CHEAT_SCRIPT_PATTERNS) then
				pcall(function()
					item.Disabled = true
				end)
			end
		end))
	end

	watch(ReplicatedStorage)
	watch(playerScripts)
	watch(PlayerGui)
end

protectClient()

-- ============================================================
-- ESTADO DEL PERSONAJE
-- ============================================================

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

-- ============================================================
-- HUD
-- ============================================================

local COLORS = {
	on = {
		text = Color3.fromRGB(130, 255, 180),
		stroke = Color3.fromRGB(60, 220, 130),
	},
	safe = {
		text = Color3.fromRGB(255, 200, 100),
		stroke = Color3.fromRGB(255, 170, 45),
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
	if os.clock() < state.riskUntil then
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

-- ============================================================
-- GOBERNADOR
-- ============================================================

local function governorTick(dt)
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
	local vertical = math.min(velocity.Y, CONFIG.maxVertical)
	local horizontal = flat(velocity)
	if horizontal.Magnitude > CONFIG.maxVelocity then
		horizontal = horizontal.Unit * CONFIG.maxVelocity
	end
	if vertical ~= velocity.Y or horizontal ~= flat(velocity) then
		root.AssemblyLinearVelocity = Vector3.new(horizontal.X, vertical, horizontal.Z)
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
	-- Un pico chico se corrige sin entrar en modo seguro; el modo
	-- seguro solo salta si la ventana pasa de 37 studs/s.
	if used > CONFIG.maxDistance + 1.2 and now >= state.riskUntil then
		state.riskUntil = now + CONFIG.riskSeconds
	end

	local limit = now < state.riskUntil and CONFIG.riskDistance or CONFIG.maxDistance
	local excess = used - limit
	if excess > 0.25 then
		local away = flat(position - samples[1].p)
		if away.Magnitude > 0.01 then
			local pull = math.min(excess, CONFIG.maxCorrection)
			root.CFrame = root.CFrame - away.Unit * pull
			local corrected = root.Position
			state.lastPosition = corrected
			local last = samples[#samples]
			if last then
				last.p = corrected
			end
		end
	end

	-- Compatibilidad con versiones viejas del hub que usan LinearVelocity.
	local constraint = root:FindFirstChild("OJailMove")
	if constraint and constraint:IsA("LinearVelocity") and constraint.MaxAxesForce.Magnitude > 0 then
		local target = flat(constraint.VectorVelocity)
		if target.Magnitude > CONFIG.maxVelocity then
			constraint.VectorVelocity = target.Unit * CONFIG.maxVelocity
		end
	end
end

-- Primer clamp antes del primer Heartbeat.
governorTick(1 / 60)

-- ============================================================
-- LÍMITE DE REMOTOS
-- ============================================================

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
			if destroyed then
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

-- ============================================================
-- INTERFAZ: PÍLDORA ARRASTRABLE
-- ============================================================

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

-- Clamp extra antes del render: el anti-cheat cliente puede correr
-- en RenderStepped o en Heartbeat y ver la velocidad un frame antes.
table.insert(connections, RunService.RenderStepped:Connect(function()
	local _, humanoid, root = getCharacter()
	if not root then
		return
	end
	if humanoid.WalkSpeed > CONFIG.maxWalkSpeed then
		humanoid.WalkSpeed = CONFIG.maxWalkSpeed
	end
	local velocity = root.AssemblyLinearVelocity
	local horizontal = flat(velocity)
	if horizontal.Magnitude > CONFIG.maxVelocity then
		horizontal = horizontal.Unit * CONFIG.maxVelocity
		root.AssemblyLinearVelocity = Vector3.new(horizontal.X, velocity.Y, horizontal.Z)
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

-- ============================================================
-- LIMPIEZA / REEJECUCIÓN
-- ============================================================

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
	-- Los hooks no se restauran: si otro script quedó encadenado debajo,
	-- restaurar acá lo borraría. destroyed=true los deja en pass-through.
	table.clear(restores)
	table.clear(hooks)
	pcall(function()
		gui:Destroy()
	end)
	if env.OJailACBypass and env.OJailACBypass.destroy == destroy then
		env.OJailACBypass = nil
	end
end

env.OJailACBypass = {
	version = "1.2",
	destroy = destroy,
	config = CONFIG,
}
