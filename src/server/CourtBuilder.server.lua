--!strict
-- Builds the court once: asphalt, lines, cage, goals, ball, spawn.
-- Delete Workspace.StreetCourt to regenerate.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage:WaitForChild("BallConfig"))
local C = Config.Court
local HALF_L = C.Length / 2
local HALF_W = C.Width / 2

if workspace:FindFirstChild("StreetCourt") then
	return
end

local court = Instance.new("Folder")
court.Name = "StreetCourt"
court.Parent = workspace

local function part(parent: Instance, props: { [string]: any }): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.Material = Enum.Material.SmoothPlastic
	p.Color = Color3.fromRGB(235, 235, 235)
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for key, value in pairs(props) do
		p[key] = value
	end
	p.Parent = parent
	return p
end

-- ground
part(court, {
	Name = "Ground",
	Size = Vector3.new(C.Length + 16, 2, C.Width + 16),
	Position = Vector3.new(0, -1, 0),
	Material = Enum.Material.Asphalt,
	Color = Color3.fromRGB(44, 46, 50),
})

-- painted lines
local LINE_Y = 0.011
local LW = 0.28

local function paint(name: string, size: Vector3, position: Vector3, rotation: CFrame?)
	part(court, {
		Name = name,
		Size = size,
		CFrame = CFrame.new(position) * (rotation or CFrame.identity),
		CanCollide = false,
		Color = Color3.fromRGB(238, 238, 238),
	})
end

paint("CenterLine", Vector3.new(LW, 0.02, C.Width), Vector3.new(0, LINE_Y, 0))
paint("TouchNorth", Vector3.new(C.Length, 0.02, LW), Vector3.new(0, LINE_Y, HALF_W))
paint("TouchSouth", Vector3.new(C.Length, 0.02, LW), Vector3.new(0, LINE_Y, -HALF_W))
paint("GoalLineEast", Vector3.new(LW, 0.02, C.Width), Vector3.new(HALF_L, LINE_Y, 0))
paint("GoalLineWest", Vector3.new(LW, 0.02, C.Width), Vector3.new(-HALF_L, LINE_Y, 0))

-- center spot (cylinder axis is X, rotate onto Y)
part(court, {
	Name = "CenterSpot",
	Shape = Enum.PartType.Cylinder,
	Size = Vector3.new(0.02, 0.8, 0.8),
	CFrame = CFrame.new(0, LINE_Y, 0) * CFrame.Angles(0, 0, math.rad(90)),
	CanCollide = false,
	Color = Color3.fromRGB(238, 238, 238),
})

-- cage
local cage = Instance.new("Folder")
cage.Name = "Cage"
cage.Parent = court

local function cagePanel(name: string, size: Vector3, position: Vector3)
	part(cage, {
		Name = name,
		Size = size,
		Position = position,
		Material = Enum.Material.Metal,
		Color = Color3.fromRGB(68, 72, 78),
		Transparency = 0.5,
	})
end

cagePanel("WallNorth", Vector3.new(C.Length, C.CageHeight, 0.4), Vector3.new(0, C.CageHeight / 2, HALF_W))
cagePanel("WallSouth", Vector3.new(C.Length, C.CageHeight, 0.4), Vector3.new(0, C.CageHeight / 2, -HALF_W))

local stripW = (C.Width - C.GoalWidth) / 2
local stripZ = C.GoalWidth / 2 + stripW / 2
local bandH = C.CageHeight - C.GoalHeight

for _, sign in ipairs({ 1, -1 }) do
	local x = sign * HALF_L
	cagePanel("EndStripA" .. sign, Vector3.new(0.4, C.CageHeight, stripW), Vector3.new(x, C.CageHeight / 2, stripZ))
	cagePanel("EndStripB" .. sign, Vector3.new(0.4, C.CageHeight, stripW), Vector3.new(x, C.CageHeight / 2, -stripZ))
	cagePanel("EndBand" .. sign, Vector3.new(0.4, bandH, C.GoalWidth), Vector3.new(x, C.GoalHeight + bandH / 2, 0))
end

-- goals: white frame, collidable fabric net
local goals = Instance.new("Folder")
goals.Name = "Goals"
goals.Parent = court

local function buildGoal(sign: number)
	local g = Instance.new("Folder")
	g.Name = if sign > 0 then "GoalEast" else "GoalWest"
	g.Parent = goals

	local lineX = sign * HALF_L
	local midX = sign * (HALF_L + C.GoalDepth / 2)
	local postH = C.GoalHeight + 0.5

	for _, zSign in ipairs({ 1, -1 }) do
		part(g, {
			Name = "Post" .. zSign,
			Size = Vector3.new(0.5, postH, 0.5),
			Position = Vector3.new(lineX, postH / 2, zSign * C.GoalWidth / 2),
			Material = Enum.Material.Metal,
			Color = Color3.fromRGB(250, 250, 250),
		})
	end

	part(g, {
		Name = "Crossbar",
		Size = Vector3.new(0.5, 0.5, C.GoalWidth + 0.5),
		Position = Vector3.new(lineX, C.GoalHeight, 0),
		Material = Enum.Material.Metal,
		Color = Color3.fromRGB(250, 250, 250),
	})

	local netProps = {
		Material = Enum.Material.Fabric,
		Color = Color3.fromRGB(240, 240, 240),
		Transparency = 0.45,
	}
	local function net(name: string, size: Vector3, position: Vector3)
		local props = table.clone(netProps)
		props.Name = name
		props.Size = size
		props.Position = position
		part(g, props)
	end

	net("NetBack", Vector3.new(0.12, C.GoalHeight, C.GoalWidth), Vector3.new(sign * (HALF_L + C.GoalDepth), C.GoalHeight / 2, 0))
	net("NetSideA", Vector3.new(C.GoalDepth, C.GoalHeight, 0.12), Vector3.new(midX, C.GoalHeight / 2, C.GoalWidth / 2))
	net("NetSideB", Vector3.new(C.GoalDepth, C.GoalHeight, 0.12), Vector3.new(midX, C.GoalHeight / 2, -C.GoalWidth / 2))
	net("NetTop", Vector3.new(C.GoalDepth, 0.12, C.GoalWidth), Vector3.new(midX, C.GoalHeight, 0))
end

buildGoal(1)
buildGoal(-1)

-- ball
local r = Config.Ball.Radius
local ball = Instance.new("Part")
ball.Name = "StreetBall"
ball.Shape = Enum.PartType.Ball
ball.Size = Vector3.new(r * 2, r * 2, r * 2)
ball.Position = Vector3.new(0, r + 0.02, 0)
ball.Anchored = false
ball.CanCollide = true
ball.Material = Enum.Material.SmoothPlastic
ball.Color = Color3.fromRGB(245, 245, 240)
ball.CustomPhysicalProperties = PhysicalProperties.new(
	Config.Ball.Density,
	Config.Ball.Friction,
	Config.Ball.Elasticity,
	1,
	1
)
ball.Parent = court

-- spawn
local spawn = Instance.new("SpawnLocation")
spawn.Name = "StreetSpawn"
spawn.Anchored = true
spawn.Size = Vector3.new(10, 1, 10)
spawn.Position = Vector3.new(-HALF_L + 10, 0.5, 0)
spawn.CFrame = CFrame.lookAt(spawn.Position, Vector3.new(0, 0.5, 0))
spawn.Neutral = true
spawn.Duration = 0
spawn.Color = Color3.fromRGB(232, 196, 72)
spawn.Material = Enum.Material.DiamondPlate
spawn.TopSurface = Enum.SurfaceType.Smooth
spawn.Parent = court
