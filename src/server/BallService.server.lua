--!nonstrict
-- Server authority: ball forces, dribble touches, shots, goals, score, stamina.
-- Anti-cheat: AntiCheat module watches movement and remote floods; shots stay validated here.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("BallConfig"))
local AntiCheat = require(script.Parent:WaitForChild("AntiCheat"))
local court = workspace:WaitForChild("StreetCourt")
local ball = court:WaitForChild("StreetBall")

local remotes = ReplicatedStorage:FindFirstChild("BallRemotes")
if not remotes then
	remotes = Instance.new("Folder")
	remotes.Name = "BallRemotes"
	remotes.Parent = ReplicatedStorage
end

local function remote(name: string, className: string): RemoteEvent
	local existing = remotes:FindFirstChild(name)
	if existing then
		return existing
	end
	local r = Instance.new(className)
	r.Name = name
	r.Parent = remotes
	return r
end

local ShootRemote = remote("Shoot", "RemoteEvent")
local SprintRemote = remote("Sprint", "RemoteEvent")
local StateRemote = remote("State", "RemoteEvent")
local EventRemote = remote("Event", "RemoteEvent")

-- anti-cheat: movement snapshots + remote flood limits
AntiCheat.start(Config)
AntiCheat.watchRemote(ShootRemote, Config.AntiCheat.RemoteLimits.Shoot)
AntiCheat.watchRemote(SprintRemote, Config.AntiCheat.RemoteLimits.Sprint)

-- ball setup
local r = Config.Ball.Radius
ball.Shape = Enum.PartType.Ball
ball.Size = Vector3.new(r * 2, r * 2, r * 2)
ball.Anchored = false
ball.CanCollide = true
ball.CustomPhysicalProperties = PhysicalProperties.new(
	Config.Ball.Density,
	Config.Ball.Friction,
	Config.Ball.Elasticity,
	1,
	1
)

local function attachForce(name: string): VectorForce
	local att = ball:FindFirstChild(name)
	if not att then
		att = Instance.new("Attachment")
		att.Name = name
		att.Parent = ball
	end
	local force = att:FindFirstChildOfClass("VectorForce")
	if not force then
		force = Instance.new("VectorForce")
		force.Name = name .. "Force"
		force.ApplyAtCenterOfMass = true
		force.RelativeTo = Enum.ActuatorRelativeTo.World
		force.Force = Vector3.zero
		force.Parent = att
	end
	return force
end

local dragForce = attachForce("Drag")
local magnusForce = attachForce("Magnus")

-- match state
local score = { Home = 0, Away = 0 }
local matchLocked = false
local scoringBusy = false
local resetting = false

local stamina: { [Player]: any } = {}
local touchCooldown: { [Player]: number } = {}
local lastTouchPlayer: Player? = nil
local lastTouchTime = 0

-- helpers
local function characterParts(player: Player)
	local char = player.Character
	if not char then
		return nil, nil
	end
	local hum = char:FindFirstChildOfClass("Humanoid")
	local root = char:FindFirstChild("HumanoidRootPart")
	if not hum or not root or hum.Health <= 0 then
		return nil, nil
	end
	return hum, root
end

local function ballReachable(player: Player): boolean
	local hum, root = characterParts(player)
	if not hum then
		return false
	end
	local d = ball.Position - root.Position
	local flat = Vector3.new(d.X, 0, d.Z).Magnitude
	return flat <= Config.Shoot.Reach and math.abs(d.Y) <= 4.5
end

local halfLength = Config.Court.Length / 2
local halfWidth = Config.Court.Width / 2
local goalHalf = Config.Court.GoalWidth / 2

local function goalTeam(pos: Vector3): string?
	if pos.Y > Config.Court.GoalHeight or math.abs(pos.Z) > goalHalf then
		return nil
	end
	if pos.X > halfLength + 0.25 then
		return "Home" -- Home attacks +X
	end
	if pos.X < -halfLength - 0.25 then
		return "Away"
	end
	return nil
end

local function outOfBounds(pos: Vector3): boolean
	if pos.Y < Config.Match.OutOfBoundsY then
		return true
	end
	if math.abs(pos.X) > halfLength + Config.Court.GoalDepth + Config.Match.OutOfBoundsMargin then
		return true
	end
	return math.abs(pos.Z) > halfWidth + Config.Match.OutOfBoundsMargin
end

local function sendState()
	for _, plr in ipairs(Players:GetPlayers()) do
		local s = stamina[plr]
		StateRemote:FireClient(plr, {
			home = score.Home,
			away = score.Away,
			stamina = s and s.value or 0,
			maxStamina = Config.Movement.MaxStamina,
			scoreLimit = Config.Match.ScoreLimit,
		})
	end
end

local function initPlayer(player: Player)
	stamina[player] = {
		value = Config.Movement.MaxStamina,
		sprint = false,
		blocked = false,
		lastShot = 0,
	}
	player.CharacterAdded:Connect(function(char)
		local hum = char:WaitForChild("Humanoid")
		hum.WalkSpeed = Config.Movement.BaseSpeed
	end)
	local hum = characterParts(player)
	if hum then
		hum.WalkSpeed = Config.Movement.BaseSpeed
	end
	sendState()
end

Players.PlayerAdded:Connect(initPlayer)
for _, plr in ipairs(Players:GetPlayers()) do
	initPlayer(plr)
end

Players.PlayerRemoving:Connect(function(player)
	stamina[player] = nil
	touchCooldown[player] = nil
end)

SprintRemote.OnServerEvent:Connect(function(player, sprinting)
	local s = stamina[player]
	if not s or type(sprinting) ~= "boolean" then
		return
	end
	s.sprint = sprinting
end)

-- shot: power 0..1, direction from camera, curve -1 (left) .. 1 (right)
ShootRemote.OnServerEvent:Connect(function(player, power, direction, curve)
	if matchLocked or scoringBusy or resetting or ball.Anchored then
		return
	end
	if typeof(power) ~= "number" or typeof(direction) ~= "Vector3" or typeof(curve) ~= "number" then
		return
	end
	local s = stamina[player]
	if not s then
		return
	end
	local now = os.clock()
	if now - s.lastShot < Config.Shoot.Cooldown then
		return
	end
	if not ballReachable(player) then
		return
	end

	local flatDir = Vector3.new(direction.X, 0, direction.Z)
	if flatDir.Magnitude < 0.05 or direction.Magnitude < 0.05 then
		return
	end

	local dir = direction.Unit
	dir = Vector3.new(dir.X, math.clamp(dir.Y, Config.Shoot.MaxPitchDown, Config.Shoot.MaxPitchUp), dir.Z)
	if Vector3.new(dir.X, 0, dir.Z).Magnitude < 0.05 then
		return
	end
	dir = dir.Unit

	local p = math.clamp(power, 0, 1)
	local speed = Config.Shoot.MinSpeed + (Config.Shoot.MaxSpeed - Config.Shoot.MinSpeed) * p
	local spin = Vector3.yAxis * (-math.clamp(curve, -1, 1) * Config.Shoot.MaxSpin)
	local sideAxis = dir:Cross(Vector3.yAxis)
	if sideAxis.Magnitude > 0.01 then
		spin += sideAxis.Unit * Config.Shoot.Backspin
	end

	s.lastShot = now
	ball.AssemblyAngularVelocity = spin
	ball.AssemblyLinearVelocity = dir * speed
	lastTouchPlayer = player
	lastTouchTime = now
end)

-- dribble touch: nearest player facing the ball gets a nudge at foot pace
local function pickHolder(): Player?
	local ballPos = ball.Position
	if ballPos.Y > Config.Ball.Radius + 2.6 then
		return nil
	end
	local holder: Player? = nil
	local best = math.huge
	for _, plr in ipairs(Players:GetPlayers()) do
		local hum, root = characterParts(plr)
		if hum and root then
			local d = ballPos - root.Position
			local flat = Vector3.new(d.X, 0, d.Z)
			local dist = flat.Magnitude
			if dist > 0.01 and dist <= Config.Dribble.Radius and dist < best then
				local look = root.CFrame.LookVector
				local lookFlat = Vector3.new(look.X, 0, look.Z)
				if lookFlat.Magnitude > 0.01 and lookFlat.Unit:Dot(flat.Unit) >= Config.Dribble.FacingDot then
					best = dist
					holder = plr
				end
			end
		end
	end
	return holder
end

local function updateDribble()
	if matchLocked or scoringBusy or resetting or ball.Anchored then
		return
	end
	local v = ball.AssemblyLinearVelocity
	local flatBall = Vector3.new(v.X, 0, v.Z).Magnitude
	if flatBall > Config.Dribble.MaxBallSpeed then
		return
	end

	local holder = pickHolder()
	if not holder then
		return
	end
	local now = os.clock()
	if now < (touchCooldown[holder] or 0) then
		return
	end
	local hum, root = characterParts(holder)
	if not hum or not root then
		return
	end

	local move = hum.MoveDirection
	local dir = Vector3.new(move.X, 0, move.Z)
	if dir.Magnitude < 0.05 then
		local look = root.CFrame.LookVector
		dir = Vector3.new(look.X, 0, look.Z)
	end
	if dir.Magnitude < 0.05 then
		return
	end
	dir = dir.Unit

	local rootVel = root.AssemblyLinearVelocity
	local flatSpeed = Vector3.new(rootVel.X, 0, rootVel.Z).Magnitude
	local touchSpeed = math.max(Config.Dribble.MinTouchSpeed, flatSpeed * 1.05)
	local s = stamina[holder]
	if s and s.sprint then
		touchSpeed *= Config.Dribble.SprintScale
	end

	ball.AssemblyLinearVelocity = Vector3.new(dir.X * touchSpeed, v.Y, dir.Z * touchSpeed)
	touchCooldown[holder] = now + Config.Dribble.TouchInterval
end

-- reset + goal flow
local function resetBall(freeze: number, eventKind: string?)
	if resetting then
		return
	end
	resetting = true
	matchLocked = true
	ball.Anchored = true
	ball.AssemblyLinearVelocity = Vector3.zero
	ball.AssemblyAngularVelocity = Vector3.zero
	ball.CFrame = CFrame.new(0, Config.Ball.Radius + 0.06, 0)
	if eventKind then
		EventRemote:FireAllClients({ kind = eventKind })
	end
	task.wait(freeze)
	ball.AssemblyLinearVelocity = Vector3.zero
	ball.AssemblyAngularVelocity = Vector3.zero
	touchCooldown = {}
	ball.Anchored = false
	matchLocked = false
	resetting = false
end

local function goalScored(team: string)
	if scoringBusy then
		return
	end
	scoringBusy = true
	matchLocked = true
	score[team] += 1

	local scorer = nil
	if lastTouchPlayer and lastTouchPlayer.Parent and os.clock() - lastTouchTime <= 10 then
		scorer = lastTouchPlayer.DisplayName
	end

	EventRemote:FireAllClients({
		kind = "goal",
		team = team,
		scorer = scorer,
		home = score.Home,
		away = score.Away,
	})
	sendState()

	task.wait(Config.Match.GoalHold)

	if score[team] >= Config.Match.ScoreLimit then
		EventRemote:FireAllClients({ kind = "matchover", team = team })
		task.wait(2)
		score.Home = 0
		score.Away = 0
		sendState()
	end

	scoringBusy = false
	task.spawn(resetBall, Config.Match.KickoffFreeze, "kickoff")
end

-- physics
local function applyBallForces(dt: number)
	local v = ball.AssemblyLinearVelocity
	local speed = v.Magnitude
	local mass = ball:GetMass()

	if speed > 0.01 then
		dragForce.Force = -v.Unit * (Config.Physics.DragK * speed * speed * mass)
	else
		dragForce.Force = Vector3.zero
	end

	local omega = ball.AssemblyAngularVelocity
	local cross = omega:Cross(v)
	local accel = cross * Config.Physics.MagnusK
	if accel.Magnitude > Config.Physics.MagnusAccelCap then
		accel = accel.Unit * Config.Physics.MagnusAccelCap
	end
	magnusForce.Force = accel * mass

	if omega.Magnitude > 0.01 then
		ball.AssemblyAngularVelocity = omega * (Config.Physics.SpinDecayPerSecond ^ dt)
	end

	if speed < Config.Physics.SleepSpeed and ball.Position.Y < Config.Ball.Radius + 0.6 then
		ball.AssemblyLinearVelocity = Vector3.zero
		ball.AssemblyAngularVelocity = Vector3.zero
	end
end

local function updateStamina(dt: number)
	for plr, s in pairs(stamina) do
		local hum = characterParts(plr)
		local moving = hum and hum.MoveDirection.Magnitude > 0.1

		if s.blocked and s.value >= Config.Movement.SprintReady then
			s.blocked = false
		end

		local sprinting = s.sprint and not s.blocked and s.value > 0 and moving
		if sprinting then
			s.value = math.max(0, s.value - Config.Movement.SprintDrain * dt)
			if s.value <= Config.Movement.SprintFloor then
				s.blocked = true
			end
		else
			s.value = math.min(Config.Movement.MaxStamina, s.value + Config.Movement.StaminaRegen * dt)
		end

		if hum then
			local target = if sprinting then Config.Movement.SprintSpeed else Config.Movement.BaseSpeed
			if hum.WalkSpeed ~= target then
				hum.WalkSpeed = target
			end
		end
	end
end

-- main loop
local stateClock = 0

RunService.Heartbeat:Connect(function(dt)
	if not ball.Parent then
		return
	end

	if not ball.Anchored then
		applyBallForces(dt)
	end

	updateStamina(dt)
	updateDribble()

	stateClock += dt
	if stateClock >= 0.1 then
		stateClock = 0
		sendState()
	end

	if matchLocked or scoringBusy or resetting or ball.Anchored then
		return
	end

	local pos = ball.Position
	local team = goalTeam(pos)
	if team then
		task.spawn(goalScored, team)
		return
	end

	if outOfBounds(pos) then
		task.spawn(resetBall, 0.9, "outofbounds")
	end
end)
