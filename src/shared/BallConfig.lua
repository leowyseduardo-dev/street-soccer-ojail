--!strict
-- Street soccer: shared tuning. One file, one source of truth.

local Config = {}

Config.Court = {
	Length = 120,      -- goal line to goal line, studs
	Width = 70,
	GoalWidth = 16,
	GoalHeight = 7,
	GoalDepth = 6,
	CageHeight = 14,
}

Config.Ball = {
	Radius = 0.55,
	Density = 0.7,
	Friction = 0.6,
	Elasticity = 0.62,
}

Config.Shoot = {
	MinSpeed = 45,
	MaxSpeed = 118,
	ChargeTime = 0.85,
	Cooldown = 0.55,
	Reach = 5,
	MaxPitchUp = 0.55,
	MaxPitchDown = -0.30,
	MaxSpin = 55,
	Backspin = 8,
}

Config.Dribble = {
	Radius = 3.2,
	MaxBallSpeed = 30,
	TouchInterval = 0.11,
	MinTouchSpeed = 8,
	SprintScale = 1.35,
	FacingDot = 0.15,
}

Config.Physics = {
	DragK = 0.0007,
	MagnusK = 0.0045,
	MagnusAccelCap = 40,
	SpinDecayPerSecond = 0.9,
	SleepSpeed = 0.18,
}

Config.Match = {
	ScoreLimit = 5,
	KickoffFreeze = 1.2,
	GoalHold = 2.5,
	OutOfBoundsY = -40,
	OutOfBoundsMargin = 10,
}

Config.Movement = {
	BaseSpeed = 16,
	SprintSpeed = 23,
	MaxStamina = 100,
	SprintDrain = 16,
	StaminaRegen = 11,
	SprintFloor = 4,
	SprintReady = 22,
}

Config.AntiCheat = {
	Enabled = true,
	ExemptUserIds = {
		-- Agrega tu UserId para que el anti-cheat no te marque (staff / pruebas).
		-- 123456789,
	},
	Action = "kick",             -- "kick" | "log"
	SnapshotInterval = 0.4,      -- seconds between movement snapshots
	SpeedTolerance = 1.5,        -- multiple of legit sprint speed allowed
	SpeedMargin = 3,             -- extra studs/s of slack for lag spikes
	TeleportDistance = 40,       -- single-snapshot displacement that flags
	MaxAirTime = 8,              -- seconds airborne before it counts as fly
	MaxVerticalVelocity = 90,    -- legit jump is ~50 studs/s
	MaxFlags = 3,                -- flags inside the window before action
	FlagWindow = 10,             -- seconds the flag window lasts
	RemoteLimits = {
		Shoot = 5,               -- calls per second
		Sprint = 12,
	},
}

return Config
