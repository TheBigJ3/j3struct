--!strict
local RunService = game:GetService("RunService")

local SLICE_SECONDS = 0.004
local SLICES = 12
local SCRATCH_BYTES = 1024
local ROUNDS_PER_CHECK = 4

local PerformanceBenchmark = {}

local function performanceRunWorkload(scratch: buffer, rounds: number): number
	local sum = 0
	for r = 1, rounds do
		for i = 0, SCRATCH_BYTES - 1 do
			local v = buffer.readu8(scratch, i)
			buffer.writeu8(scratch, i, (v + i + r) % 256)
			sum += math.sqrt(v * i + 1)
		end
		local small = { r, r + 1, r + 2 }
		sum += #small
	end
	return sum
end

function PerformanceBenchmark.performanceMeasure(): number
	local scratch = buffer.create(SCRATCH_BYTES)
	local rates = {}
	for _ = 1, SLICES do
		local started = os.clock()
		local rounds = 0
		repeat
			performanceRunWorkload(scratch, ROUNDS_PER_CHECK)
			rounds += ROUNDS_PER_CHECK
		until os.clock() - started >= SLICE_SECONDS
		table.insert(rates, rounds / ((os.clock() - started) * 1000))
		RunService.Heartbeat:Wait()
	end
	table.sort(rates)
	return rates[(#rates + 1) // 2]
end

return PerformanceBenchmark
