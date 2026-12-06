--[[
	OJail CFrame Test - Realistic Street Soccer
	--------------------------------------------
	Prueba mínima: sin UI, sin hooks, sin remotes, sin config.
	Solo CFrame sobre la base de 16. No escribe AssemblyLinearVelocity.

	Si con esto te banean al cargar o al moverte, el ban no viene
	del hub ni de los hooks: viene de la cuenta, del dispositivo o
	de una detección server-side que ningún loadstring puede evitar.

	SPEED = 20 para el primer test. Subí de a 2 (20 -> 22 -> 24 -> 26).
]]

if not game:IsLoaded() then
	game.Loaded:Wait()
end

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local LocalPlayer = Players.LocalPlayer

local SPEED = 20
local BASE = 16
local env = (typeof(getgenv) == "function" and getgenv()) or _G

local previous = env.OJailCFrameTest
if previous and previous.destroy then
	pcall(previous.destroy)
end

local destroyed = false
local connection

local function flat(vector)
	return Vector3.new(vector.X, 0, vector.Z)
end

local function step(dt)
	if destroyed then
		return
	end
	local character = LocalPlayer.Character
	if not character or not character.Parent then
		return
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart")
	if not humanoid or not root or humanoid.Health <= 0 then
		return
	end

	humanoid.WalkSpeed = BASE

	local direction = flat(humanoid.MoveDirection)
	if direction.Magnitude < 0.05 then
		local horizontal = flat(root.AssemblyLinearVelocity)
		if horizontal.Magnitude > 1 then
			direction = horizontal.Unit
		end
	end
	if direction.Magnitude < 0.01 then
		return
	end

	local extra = math.max(tonumber(SPEED) or 20, BASE) - BASE
	if extra <= 0 then
		return
	end
	root.CFrame = root.CFrame + direction.Unit * (extra * math.clamp(dt, 0, 1 / 30))
end

connection = RunService.Heartbeat:Connect(step)

local function destroy()
	if destroyed then
		return
	end
	destroyed = true
	pcall(function()
		connection:Disconnect()
	end)
	if env.OJailCFrameTest and env.OJailCFrameTest.destroy == destroy then
		env.OJailCFrameTest = nil
	end
end

env.OJailCFrameTest = {
	version = "1.0",
	speed = SPEED,
	destroy = destroy,
}
