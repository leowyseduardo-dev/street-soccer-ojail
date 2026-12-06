--!nonstrict
-- AntiCheat — server-side monitor for the street soccer build.
-- Watches: speed, teleport, sustained air time, vertical velocity, remote flooding.
-- The legit speed cap comes from Config.Movement, never from Humanoid.WalkSpeed:
-- a client can replicate a mutated WalkSpeed, and trusting it would scale the allowance.
--
-- Wire-up (BallService):
--   local AntiCheat = require(script.Parent:WaitForChild("AntiCheat"))
--   AntiCheat.start(Config)
--   AntiCheat.watchRemote(ShootRemote, Config.AntiCheat.RemoteLimits.Shoot)
--   AntiCheat.watchRemote(SprintRemote, Config.AntiCheat.RemoteLimits.Sprint)
--
-- API:
--   AntiCheat.start(configTable)
--   AntiCheat.watchRemote(remote, callsPerSecond)
--   AntiCheat.exempt(playerOrUserId)
--   AntiCheat.flagged(playerOrUserId) -> boolean
--   AntiCheat.flag(player, reason)
--   AntiCheat.setCallback(function(player, reason, count) end)

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local AntiCheat = {}

local settings = nil
local speedCap = 24
local started = false
local records = {}
local exemptions = {}
local onFlag = nil

local function now(): number
	return os.clock()
end

local function logf(...)
	warn("[AntiCheat]", ...)
end

local function resolvePlayer(value: any): Player?
	if typeof(value) == "Instance" and value:IsA("Player") then
		return value
	end
	if type(value) == "number" then
		return Players:GetPlayerByUserId(value)
	end
	return nil
end

function AntiCheat.exempt(value: any)
	local player = resolvePlayer(value)
	if player then
		exemptions[player.UserId] = true
	end
end

function AntiCheat.flagged(value: any): boolean
	local player = resolvePlayer(value)
	local record = player and records[player]
	return record ~= nil and #record.flags > 0
end

function AntiCheat.setCallback(fn: ((Player, string, number) -> ())?)
	onFlag = fn
end

local function flag(player: Player, reason: string)
	if exemptions[player.UserId] then
		return
	end
	local record = records[player]
	if not record then
		return
	end

	local stamp = now()
	local kept = {}
	for _, previous in ipairs(record.flags) do
		if stamp - previous <= settings.FlagWindow then
			table.insert(kept, previous)
		end
	end
	table.insert(kept, stamp)
	record.flags = kept

	logf(("%s — %s (%d/%d)"):format(player.Name, reason, #kept, settings.MaxFlags))

	if onFlag then
		local ok, err = pcall(onFlag, player, reason, #kept)
		if not ok then
			logf("callback error:", tostring(err))
		end
	end

	if #kept >= settings.MaxFlags then
		record.flags = {}
		if settings.Action == "kick" then
			player:Kick("[AntiCheat] " .. reason)
		end
	end
end

AntiCheat.flag = flag

local function inspect(player: Player, dt: number)
	local record = records[player]
	if not record or exemptions[player.UserId] then
		return
	end

	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not humanoid or not root or humanoid.Health <= 0 then
		record.lastPosition = nil
		record.lastStamp = nil
		record.airTime = 0
		return
	end

	-- WalkSpeed mutations replicate from the client; legit range is BaseSpeed..SprintSpeed.
	if humanoid.WalkSpeed > speedCap + 7 then
		flag(player, ("walkspeed %.0f"):format(humanoid.WalkSpeed))
	end

	local position = root.Position
	local stamp = now()
	local lastPosition = record.lastPosition
	local lastStamp = record.lastStamp
	record.lastPosition = position
	record.lastStamp = stamp

	if lastPosition and lastStamp then
		local deltaTime = stamp - lastStamp
		local delta = position - lastPosition
		if deltaTime > 0.01 then
			local flatSpeed = Vector3.new(delta.X, 0, delta.Z).Magnitude / deltaTime
			local allowed = speedCap * settings.SpeedTolerance + settings.SpeedMargin
			if flatSpeed > allowed then
				flag(player, ("speed %.1f studs/s"):format(flatSpeed))
			end
		end
		-- Falling straight down is legit; a large horizontal/upward jump is not.
		if delta.Magnitude > settings.TeleportDistance and delta.Y > -5 then
			flag(player, ("teleport %.0f studs"):format(delta.Magnitude))
		end
	end

	if root.AssemblyLinearVelocity.Y > settings.MaxVerticalVelocity then
		flag(player, "vertical velocity")
	end

	if humanoid.FloorMaterial == Enum.Material.Air then
		record.airTime += dt
		if record.airTime > settings.MaxAirTime then
			flag(player, "sustained air time")
			record.airTime = 0
		end
	else
		record.airTime = 0
	end
end

local function snapshot(dt: number)
	for _, player in ipairs(Players:GetPlayers()) do
		local ok, err = pcall(inspect, player, dt)
		if not ok then
			logf("inspect error:", tostring(err))
		end
	end
end

local function track(player: Player)
	records[player] = {
		flags = {},
		airTime = 0,
	}
	player.CharacterAdded:Connect(function()
		local record = records[player]
		if record then
			record.lastPosition = nil
			record.lastStamp = nil
			record.airTime = 0
		end
	end)
end

function AntiCheat.start(config: any)
	if started then
		return
	end

	settings = config and config.AntiCheat
	if type(settings) ~= "table" or settings.Enabled == false then
		return
	end

	started = true
	speedCap = (config.Movement and config.Movement.SprintSpeed) or 24
	for _, userId in ipairs(settings.ExemptUserIds or {}) do
		exemptions[tonumber(userId) or userId] = true
	end

	for _, player in ipairs(Players:GetPlayers()) do
		track(player)
	end
	Players.PlayerAdded:Connect(track)
	Players.PlayerRemoving:Connect(function(player)
		records[player] = nil
	end)

	local accumulator = 0
	RunService.Heartbeat:Connect(function(dt)
		accumulator += dt
		if accumulator < settings.SnapshotInterval then
			return
		end
		local step = accumulator
		accumulator = 0
		snapshot(step)
	end)

	logf(("started — action=%s interval=%.2fs cap=%.0f studs/s"):format(
		tostring(settings.Action),
		settings.SnapshotInterval,
		speedCap
	))
end

function AntiCheat.watchRemote(remote: RemoteEvent, limitPerSecond: number)
	if not started then
		return
	end
	local windows = {}
	remote.OnServerEvent:Connect(function(player)
		local stamp = now()
		local window = windows[player]
		if not window or stamp - window.start > 1 then
			windows[player] = { start = stamp, count = 1 }
			return
		end
		window.count += 1
		if window.count > limitPerSecond then
			windows[player] = { start = stamp, count = 0 }
			flag(player, "remote flood: " .. remote.Name)
		end
	end)
end

return AntiCheat
