--!strict
local CharacterConfig = {
	SEND_RATE = 30,
	SNAPSHOT_RATE = 30,
	MAX_SLOTS = 255,

	-- positions travel as 24 bits per axis, so (2 × WORLD_HALF_EXTENT) / POSITION_STEP must stay under 2^24
	WORLD_HALF_EXTENT = 16384,
	POSITION_STEP = 1 / 16,

	WALK_SPEED = 16,
	MAX_HORIZONTAL_SPEED = 32,
	MAX_RISE_SPEED = 60,
	SPEED_SLACK = 1.35,
	DISTANCE_SLACK = 2,
	TIME_TOLERANCE = 1,
	-- caps the seconds one update may claim, so a client that holds its sends can't bank a teleport
	MAX_MOVE_GAP = 0.5,
	JUMP_SPEED = 55,
	AIR_HEIGHT_SLACK = 2,
	AIR_TIME_SLACK = 0.25,
	-- must cover the deepest rewind a hit check makes (a late hit claim plus the interpolation delay)
	HISTORY_SECONDS = 2.5,
	FALL_MARGIN = 5,
	FOCUS_STEP = 8,
	RESET_COOLDOWN = 1,
	FALLBACK_SPAWN = CFrame.new(0, 5, 0),

	INTERP_DELAY_MIN = 0.05,
	INTERP_DELAY_MAX = 1 / 3,
	INTERP_DELAY_SLEW = 0.1,
	EXTRAPOLATION_LIMIT = 0.15,
	TELEPORT_DISTANCE = 20,

	Flag = {
		Airborne = 1,
		Climbing = 2,
		Swimming = 4,
	},
}

return CharacterConfig
