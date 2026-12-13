--!strict
export type EasingName = "Linear" | "CubicOut" | "CubicIn" | "CubicInOut" | "BackOut"

export type Easing = EasingName | (u: number) -> number

export type Segment = {
	start: number,
	duration: number,
	from: number,
	to: number,
	easing: Easing,
}

export type Track = {
	base: number,
	segments: { Segment },
}

export type Cue = {
	time: number,
	fn: () -> (),
}

export type Cues = {
	list: { Cue },
}

local BACK_OVERSHOOT = 1.70158
local BEZIER_NEWTON_STEPS = 8
local BEZIER_BISECT_STEPS = 24
local BEZIER_EPSILON = 1e-6

local UiTrack = {}

local function uiTrackBezierAxis(a: number, b: number, t: number): number
	local inverse = 1 - t
	return 3 * inverse * inverse * t * a + 3 * inverse * t * t * b + t * t * t
end

local function uiTrackBezierSlope(a: number, b: number, t: number): number
	local inverse = 1 - t
	return 3 * inverse * inverse * a + 6 * inverse * t * (b - a) + 3 * t * t * (1 - b)
end

function UiTrack.uiTrackBezier(x1: number, y1: number, x2: number, y2: number): (u: number) -> number
	return function(u: number): number
		if u <= 0 or u >= 1 then
			return math.clamp(u, 0, 1)
		end
		local t = u
		for _ = 1, BEZIER_NEWTON_STEPS do
			local error = uiTrackBezierAxis(x1, x2, t) - u
			if math.abs(error) < BEZIER_EPSILON then
				return uiTrackBezierAxis(y1, y2, t)
			end
			local slope = uiTrackBezierSlope(x1, x2, t)
			if math.abs(slope) < BEZIER_EPSILON then
				break
			end
			t = math.clamp(t - error / slope, 0, 1)
		end
		local low, high = 0, 1
		t = u
		for _ = 1, BEZIER_BISECT_STEPS do
			if uiTrackBezierAxis(x1, x2, t) < u then
				low = t
			else
				high = t
			end
			t = (low + high) / 2
		end
		return uiTrackBezierAxis(y1, y2, t)
	end
end

function UiTrack.uiTrackEase(easing: Easing, u: number): number
	if type(easing) == "function" then
		return easing(u)
	end
	if easing == "CubicOut" then
		local inverse = 1 - u
		return 1 - inverse * inverse * inverse
	end
	if easing == "CubicIn" then
		return u * u * u
	end
	if easing == "CubicInOut" then
		if u < 0.5 then
			return 4 * u * u * u
		end
		local inverse = -2 * u + 2
		return 1 - inverse * inverse * inverse / 2
	end
	if easing == "BackOut" then
		local shifted = u - 1
		return 1 + (BACK_OVERSHOOT + 1) * shifted * shifted * shifted + BACK_OVERSHOOT * shifted * shifted
	end
	return u
end

function UiTrack.uiTrackCreate(base: number): Track
	return { base = base, segments = {} }
end

function UiTrack.uiTrackSample(track: Track, time: number): number
	local value = track.base
	for _, segment in track.segments do
		if time < segment.start then
			break
		end
		local u = if segment.duration > 0 then math.min((time - segment.start) / segment.duration, 1) else 1
		value = segment.from + (segment.to - segment.from) * UiTrack.uiTrackEase(segment.easing, u)
	end
	return value
end

function UiTrack.uiTrackTo(track: Track, start: number, duration: number, to: number, easing: Easing?, from: number?)
	local segment: Segment = {
		start = start,
		duration = duration,
		from = if from ~= nil then from else UiTrack.uiTrackSample(track, start),
		to = to,
		easing = easing or "Linear",
	}
	local segments = track.segments
	local index = #segments + 1
	while index > 1 and segments[index - 1].start > start do
		index -= 1
	end
	table.insert(segments, index, segment)
end

function UiTrack.uiTrackSet(track: Track, value: number)
	track.base = value
	table.clear(track.segments)
end

function UiTrack.uiTrackCut(track: Track, time: number)
	UiTrack.uiTrackSet(track, UiTrack.uiTrackSample(track, time))
end

function UiTrack.uiTrackCuesCreate(): Cues
	return { list = {} }
end

function UiTrack.uiTrackCueAdd(cues: Cues, time: number, fn: () -> ())
	local list = cues.list
	local index = #list + 1
	while index > 1 and list[index - 1].time > time do
		index -= 1
	end
	table.insert(list, index, { time = time, fn = fn })
end

function UiTrack.uiTrackCueRun(cues: Cues, time: number)
	local list = cues.list
	while list[1] and list[1].time <= time do
		local cue = table.remove(list, 1) :: Cue
		cue.fn()
	end
end

function UiTrack.uiTrackCueClear(cues: Cues)
	table.clear(cues.list)
end

return UiTrack
