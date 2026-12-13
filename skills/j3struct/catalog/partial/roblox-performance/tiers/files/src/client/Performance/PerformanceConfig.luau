--!strict
local PerformanceTier = require(script.Parent.PerformanceTier)

type Tier = PerformanceTier.Tier

local SCORE_TIERS: { { score: number, tier: Tier } } = {
	{ score = 0.75, tier = "Ultra" },
	{ score = 0.4, tier = "High" },
	{ score = 0.2, tier = "Medium" },
}

local START_TIER: Tier = "High"

local PerformanceConfig = {
	-- the benchmark's median rate in a Studio Play client on an M-series Mac; re-measure there when the workload changes
	REFERENCE_RATE = 54,
	SCORE_TIERS = SCORE_TIERS,
	START_TIER = START_TIER,
	BENCHMARK_DELAY = 3,
	-- under 30, so a player's 30 fps frame cap never counts as struggling
	LOW_FPS = 28,
	GOOD_FPS = 50,
	DOWN_AFTER_SECONDS = 6,
	UP_AFTER_SECONDS = 60,
}

return PerformanceConfig
