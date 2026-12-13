local Test = require("../loader")
local roblox = require("@lune/roblox")
local Vector2 = roblox.Vector2

local UiPopup = Test.load("src/client/Ui/UiPopup")
local check = Test.check

local SCREEN_MIN = Vector2.new(0, 0)
local SCREEN = Vector2.new(749, 389)
local BUTTON = Vector2.new(120, 36)
local LIST = Vector2.new(120, 110)

do
	local placed = UiPopup.uiPopupPlace(Vector2.new(400, 40), BUTTON, LIST, SCREEN_MIN, SCREEN, 4, "Left")
	print(`(1) opens below at {placed.position.X}, {placed.position.Y}`)
	check(not placed.above and placed.position == Vector2.new(400, 80), "(1) a list with room below opens under its button, left edges aligned")
	local right = UiPopup.uiPopupPlace(Vector2.new(400, 40), BUTTON, Vector2.new(200, 110), SCREEN_MIN, SCREEN, 4, "Right")
	check(right.position.X == 320, "(1) Right aligns the right edges")
end

do
	local placed = UiPopup.uiPopupPlace(Vector2.new(400, 320), BUTTON, LIST, SCREEN_MIN, SCREEN, 4, "Left")
	print(`(2) near the bottom it opens at y {placed.position.Y}`)
	check(placed.above and placed.position.Y == 320 - 4 - 110, "(2) flips above when only the top has room")
	local cramped = UiPopup.uiPopupPlace(Vector2.new(400, 60), BUTTON, Vector2.new(120, 400), SCREEN_MIN, SCREEN, 4, "Left")
	check(not cramped.above, "(2) when neither side fits it keeps the side with more room (below)")
	local cramped2 = UiPopup.uiPopupPlace(Vector2.new(400, 300), BUTTON, Vector2.new(120, 400), SCREEN_MIN, SCREEN, 4, "Left")
	check(cramped2.above, "(2) and above when that side has more room")
end

do
	local placed = UiPopup.uiPopupPlace(Vector2.new(700, 40), BUTTON, LIST, SCREEN_MIN, SCREEN, 4, "Left")
	print(`(3) at the right edge it slides to x {placed.position.X}`)
	check(placed.position.X == 749 - 120, "(3) clamped inside the right edge")
	local left = UiPopup.uiPopupPlace(Vector2.new(-30, 40), BUTTON, LIST, SCREEN_MIN, SCREEN, 4, "Right")
	check(left.position.X == 0, "(3) and the left edge")
	local wide = UiPopup.uiPopupPlace(Vector2.new(100, 40), BUTTON, Vector2.new(900, 110), SCREEN_MIN, SCREEN, 4, "Left")
	check(wide.position.X == 0, "(3) wider than the bounds: pinned to the left edge")
end

Test.finish()
