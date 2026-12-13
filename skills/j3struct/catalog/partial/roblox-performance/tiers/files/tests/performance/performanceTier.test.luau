--!strict
local Test = require("../loader")

local PerformanceTier = Test.load("src/client/Performance/PerformanceTier")
local PerformanceConfig = Test.load("src/client/Performance/PerformanceConfig")

local ORDER = PerformanceTier.ORDER
local lowest = ORDER[1]
local highest = ORDER[#ORDER]

Test.check(PerformanceTier.performanceTierMin(lowest, highest) == lowest, "tier min picks the lower tier")
Test.check(PerformanceTier.performanceTierMin(highest, lowest) == lowest, "tier min doesn't depend on order")
Test.check(PerformanceTier.performanceTierFromRank(0) == lowest, "tier rank clamps below")
Test.check(PerformanceTier.performanceTierFromRank(#ORDER + 5) == highest, "tier rank clamps above")
for rank, tier in ORDER do
	Test.check(PerformanceTier.performanceTierRank(tier) == rank, `{tier} ranks {rank}`)
	Test.check(PerformanceTier.performanceTierFromRank(rank) == tier, `rank {rank} is {tier}`)
end

local perTier = {}
for rank, tier in ORDER do
	perTier[tier] = rank * 10
end
for rank, tier in ORDER do
	Test.check(PerformanceTier.performanceSelect(perTier, tier) == rank * 10, `performanceSelect reads {tier}'s value`)
end

local previous = math.huge
for _, entry in PerformanceConfig.SCORE_TIERS do
	Test.check(entry.score < previous, `score thresholds fall in order ({entry.tier} at {entry.score})`)
	previous = entry.score
end
Test.check(PerformanceConfig.LOW_FPS < 30, "a 30 fps frame cap never counts as struggling")
Test.check(PerformanceConfig.LOW_FPS < PerformanceConfig.GOOD_FPS, "the drop and climb frame rates leave a band between them")

Test.finish()
