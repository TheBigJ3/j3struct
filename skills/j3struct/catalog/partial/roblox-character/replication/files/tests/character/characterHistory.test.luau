--!strict
local roblox = require("@lune/roblox")
local Test = require("../loader")
local Vector3 = roblox.Vector3

local History = Test.load("src/server/Character/CharacterHistory")
local check = Test.check

local history = History.characterCreateHistory(8)
check(History.characterGetLatest(history) == nil, "an empty history has no latest")
for index = 0, 9 do
	History.characterPushSample(history, { time = index, position = Vector3.new(index, 0, 0), yaw = 0, pitch = 0, flags = if index == 5 then 2 else 0 })
end
check(History.characterGetLatest(history).time == 9, "latest is the newest push")
local between = History.characterSampleAt(history, 6.25)
check(between ~= nil and math.abs(between.position.X - 6.25) < 1e-9, "a moment between samples is interpolated")
check(History.characterSampleAt(history, 0.5) == nil, "a moment older than the history is refused")
check(History.characterSampleAt(history, 20).time == 9, "a moment after the newest holds the newest")
check(History.characterHasFlagBetween(history, 2, 4, 6), "a flag seen in one sample counts")
check(not History.characterHasFlagBetween(history, 2, 5, 9), "the window starts after from")
check(#History.characterGetSamplesBetween(history, 3, 6) == 4, "raw samples in a window")

Test.finish()
