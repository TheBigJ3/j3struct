--!strict
export type Sample = {
	time: number,
	position: Vector3,
	yaw: number,
	pitch: number,
	flags: number,
}

export type History = {
	samples: { Sample },
	head: number,
	count: number,
	capacity: number,
}

local CharacterHistory = {}

function CharacterHistory.characterCreateHistory(capacity: number): History
	return { samples = table.create(capacity), head = 0, count = 0, capacity = capacity }
end

function CharacterHistory.characterPushSample(history: History, sample: Sample)
	history.head = history.head % history.capacity + 1
	history.samples[history.head] = sample
	history.count = math.min(history.count + 1, history.capacity)
end

function CharacterHistory.characterGetLatest(history: History): Sample?
	return if history.count > 0 then history.samples[history.head] else nil
end

local function characterGetNth(history: History, back: number): Sample
	return history.samples[(history.head - back - 1) % history.capacity + 1]
end

-- nil for a moment older than the oldest sample, so a rewind past the history (or from before a spawn) never stands in a later pose
function CharacterHistory.characterSampleAt(history: History, time: number): Sample?
	if history.count == 0 then
		return nil
	end
	local newer = characterGetNth(history, 0)
	if time >= newer.time then
		return newer
	end
	for back = 1, history.count - 1 do
		local older = characterGetNth(history, back)
		if older.time <= time then
			local alpha = (time - older.time) / math.max(newer.time - older.time, 1e-6)
			return {
				time = time,
				position = older.position:Lerp(newer.position, alpha),
				yaw = older.yaw + ((newer.yaw - older.yaw + math.pi) % (2 * math.pi) - math.pi) * alpha,
				pitch = older.pitch + (newer.pitch - older.pitch) * alpha,
				flags = if alpha < 0.5 then older.flags else newer.flags,
			}
		end
		newer = older
	end
	return nil
end

function CharacterHistory.characterGetSamplesBetween(history: History, from: number, to: number): { Sample }
	local found: { Sample } = {}
	for back = history.count - 1, 0, -1 do
		local sample = characterGetNth(history, back)
		if sample.time < from or sample.time > to then
			continue
		end
		table.insert(found, sample)
	end
	return found
end

function CharacterHistory.characterHasFlagBetween(history: History, flag: number, from: number, to: number): boolean
	for back = 0, history.count - 1 do
		local sample = characterGetNth(history, back)
		if sample.time <= from then
			return false
		end
		if sample.time <= to and bit32.btest(sample.flags, flag) then
			return true
		end
	end
	return false
end

return CharacterHistory
