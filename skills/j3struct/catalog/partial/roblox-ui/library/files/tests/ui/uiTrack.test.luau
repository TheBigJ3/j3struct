local Test = require("../loader")

local UiTrack = Test.load("src/client/Ui/UiTrack")
local check = Test.check

local function near(a: number, b: number): boolean
	return math.abs(a - b) < 1e-6
end

do
	local ease = UiTrack.uiTrackEase
	print(`(1) at 0.5: cubic out {ease("CubicOut", 0.5)}, in-out {ease("CubicInOut", 0.5)}, back out {ease("BackOut", 0.5)}`)
	for _, easing in { "Linear", "CubicOut", "CubicIn", "CubicInOut", "BackOut" } do
		check(near(ease(easing, 0), 0) and near(ease(easing, 1), 1), `(1) {easing} runs 0 to 1`)
	end
	check(near(ease("CubicOut", 0.5), 0.875) and near(ease("CubicInOut", 0.5), 0.5), "(1) cubic out and in-out midpoints")
	local peak = 0
	for step = 0, 100 do
		peak = math.max(peak, ease("BackOut", step / 100))
	end
	print(`(1) back out peak {peak}`)
	check(peak > 1.09 and peak < 1.11, "(1) back out overshoots about 10 percent")
end

do
	local track = UiTrack.uiTrackCreate(1.4)
	UiTrack.uiTrackTo(track, 0.05, 0.12, 0.94, "CubicOut")
	UiTrack.uiTrackTo(track, 0.17, 0.06, 1, "CubicOut")
	local sample = UiTrack.uiTrackSample
	print(`(2) slam at 0, 0.05, 0.11, 0.17, 0.2, 0.3: {sample(track, 0)} {sample(track, 0.05)} {sample(track, 0.11)} {sample(track, 0.17)} {sample(track, 0.2)} {sample(track, 0.3)}`)
	check(near(sample(track, 0.04), 1.4) and near(sample(track, 0.17), 0.94) and near(sample(track, 0.3), 1), "(2) holds, lands on 0.94, settles on 1")
end

do
	local track = UiTrack.uiTrackCreate(0)
	UiTrack.uiTrackTo(track, 0, 1, 10)
	UiTrack.uiTrackTo(track, 0.5, 1, 0)
	local sample = UiTrack.uiTrackSample
	check(near(sample(track, 0.5), 5) and near(sample(track, 1), 2.5) and near(sample(track, 2), 0), "(3) the later segment takes over from the current value")
	UiTrack.uiTrackTo(track, 0.25, 0, 7)
	check(near(sample(track, 0.3), 7) and near(sample(track, 0.5), 5), "(3) segments stay ordered by start, a zero duration is a step, and a later segment keeps the from it was given")
end

do
	local track = UiTrack.uiTrackCreate(1)
	UiTrack.uiTrackTo(track, 1, 1, 0)
	UiTrack.uiTrackCut(track, 1.5)
	check(near(track.base, 0.5) and #track.segments == 0, "(4) a cut freezes the current value")
	UiTrack.uiTrackSet(track, 1)
	check(near(UiTrack.uiTrackSample(track, 9), 1), "(4) set snaps")
end

do
	local ease = UiTrack.uiTrackBezier(0.5, 0, 0.15, 1)
	local samples = { { 0.032, 1 }, { 0.191, 52 }, { 0.254, 78 }, { 0.381, 96 }, { 0.477, 100 } }
	local worst = 0
	for _, sample in samples do
		worst = math.max(worst, math.abs(math.round(100 * ease(sample[1] / 0.508)) - sample[2]))
	end
	print(`(6) bezier(0.5, 0, 0.15, 1) worst count error against the sampled curve {worst}, midpoint {ease(0.5)}`)
	check(worst <= 1, "(6) a bezier easing matches the sampled count-up within one")
	check(near(ease(0), 0) and near(ease(1), 1), "(6) a bezier runs 0 to 1")
	local track = UiTrack.uiTrackCreate(0)
	UiTrack.uiTrackTo(track, 0, 1, 10, ease)
	check(near(UiTrack.uiTrackSample(track, 0.5), 10 * ease(0.5)), "(6) a track takes an easing function")
end

do
	local cues = UiTrack.uiTrackCuesCreate()
	local order = {}
	UiTrack.uiTrackCueAdd(cues, 0.2, function()
		table.insert(order, "b")
	end)
	UiTrack.uiTrackCueAdd(cues, 0.1, function()
		table.insert(order, "a")
	end)
	UiTrack.uiTrackCueAdd(cues, 0.5, function()
		table.insert(order, "c")
	end)
	UiTrack.uiTrackCueRun(cues, 0.3)
	check(table.concat(order) == "ab" and #cues.list == 1, "(5) due cues run once, in time order")
	UiTrack.uiTrackCueClear(cues)
	UiTrack.uiTrackCueRun(cues, 1)
	check(table.concat(order) == "ab", "(5) cleared cues never run")
end

Test.finish()
