--!strict
export type Tier = "Low" | "Medium" | "High" | "Ultra"

export type PerTier<T> = { Low: T, Medium: T, High: T, Ultra: T }

local ORDER: { Tier } = { "Low", "Medium", "High", "Ultra" }

local PerformanceTier = {
	ORDER = ORDER,
}

function PerformanceTier.performanceTierRank(tier: Tier): number
	return table.find(ORDER, tier) or 1
end

function PerformanceTier.performanceTierFromRank(rank: number): Tier
	return ORDER[math.clamp(math.round(rank), 1, #ORDER)]
end

function PerformanceTier.performanceTierMin(a: Tier, b: Tier): Tier
	return if PerformanceTier.performanceTierRank(a) <= PerformanceTier.performanceTierRank(b) then a else b
end

function PerformanceTier.performanceSelect<T>(values: PerTier<T>, tier: Tier): T
	return (values :: any)[tier]
end

return PerformanceTier
