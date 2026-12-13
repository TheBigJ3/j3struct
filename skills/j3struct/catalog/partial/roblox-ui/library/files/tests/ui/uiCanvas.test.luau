local Test = require("../loader")
local roblox = require("@lune/roblox")
local Vector2 = roblox.Vector2

local UiCanvas = Test.load("src/client/Ui/UiCanvas")
local check = Test.check

local CANVAS = {
	size = Vector2.new(1920, 1080),
	minWidth = 1440,
	compact = { below = 600, height = 600, minWidth = 1100 },
}

local function near(a: number, b: number): boolean
	return math.abs(a - b) < 1e-4
end

do
	local cases = {
		{ 1920, 1080, 1, "1080p" },
		{ 1366, 768, 768 / 1080, "laptop" },
		{ 1280, 720, 720 / 1080, "720p" },
		{ 3840, 2160, 2, "4K" },
		{ 2560, 1080, 1, "21:9 keeps the height scale" },
		{ 1440, 1080, 1, "4:3 exactly at the minimum width" },
		{ 1200, 1080, 1200 / 1440, "narrower than 4:3 scales by width" },
	}
	for _, case in cases do
		local scale, breakpoint = UiCanvas.uiCanvasCompute(Vector2.new(case[1], case[2]), CANVAS)
		print(`(1) {case[1]}x{case[2]} -> {string.format("%.4f", scale)} {breakpoint}`)
		check(near(scale, case[3]) and breakpoint == "Regular", `(1) {case[4]}`)
	end
end

do
	local cases = {
		{ 749, 389, math.min(389 / 600, 749 / 1100), "iPhone 13 safe area" },
		{ 705, 338, math.min(338 / 600, 705 / 1100), "small Android safe area" },
		{ 1100, 599, 599 / 600, "one pixel under the breakpoint" },
	}
	for _, case in cases do
		local scale, breakpoint = UiCanvas.uiCanvasCompute(Vector2.new(case[1], case[2]), CANVAS)
		print(`(2) {case[1]}x{case[2]} -> {string.format("%.4f", scale)} {breakpoint}`)
		check(near(scale, case[3]) and breakpoint == "Compact", `(2) {case[4]}`)
	end
	local _, atBreakpoint = UiCanvas.uiCanvasCompute(Vector2.new(1100, 600), CANVAS)
	check(atBreakpoint == "Regular", "(2) exactly the breakpoint height is Regular")
	local design = UiCanvas.uiCanvasGetDesignSize(Vector2.new(749, 389), 389 / 600)
	print(`(2) iPhone 13 canvas in design units {math.round(design.X)}x{math.round(design.Y)}`)
	check(near(design.Y, 600), "(2) the compact canvas is 600 units tall")
end

do
	local plain = { size = Vector2.new(1920, 1080), minWidth = 1440 }
	local scale, breakpoint = UiCanvas.uiCanvasCompute(Vector2.new(844, 390), plain)
	check(breakpoint == "Regular" and near(scale, 390 / 1080), "(3) no compact rules")
	local zeroScale, zeroBreakpoint = UiCanvas.uiCanvasCompute(Vector2.new(0, 0), CANVAS)
	check(zeroScale == 1 and zeroBreakpoint == "Regular", "(3) zero viewport")
end

do
	local canvas = { size = CANVAS.size, minWidth = CANVAS.minWidth, maxScale = 1 }
	local largeScale = UiCanvas.uiCanvasCompute(Vector2.new(3840, 2160), canvas)
	local smallScale = UiCanvas.uiCanvasCompute(Vector2.new(1440, 720), canvas)
	print(`(3) capped canvas scales to {largeScale} at 4K and {smallScale} at 720p`)
	check(largeScale == 1, "(3) maxScale caps upscaling")
	check(near(smallScale, 720 / 1080), "(3) maxScale permits shrinking to fit")
end

do
	local min = 12 * 1.515
	local cases = {
		{ 21, 1, 21, "1080p keeps the authored size" },
		{ 21, 768 / 1080, 26, "1366x768 raises a 14 px caption" },
		{ 21, 720 / 1080, 28, "1280x720 raises it further" },
		{ 97, 720 / 1080, 97, "a large text is never lowered" },
		{ 21, 2, 21, "4K keeps the authored size" },
		{ 33, 389 / 600, 33, "the phone's compact captions already fit" },
	}
	for _, case in cases do
		local raised = UiCanvas.uiCanvasRaiseTextSize(case[1], case[2], min)
		print(`(4) {case[1]} at {string.format("%.3f", case[2])} -> {raised} ({string.format("%.2f", raised * case[2] / 1.515)} px)`)
		check(raised == case[3] and raised * case[2] >= min - 1e-6, `(4) {case[4]}`)
	end
	check(UiCanvas.uiCanvasRaiseTextSize(14, 0.5, nil) == 14, "(4) no minimum leaves the size alone")
	check(UiCanvas.uiCanvasRaiseTextSize(10, 0.5, 12) == 24, "(4) an exact fit (12 / 0.5) is not rounded up a whole size")
end

do
	local controls = UiCanvas.uiCanvasGetControls(Vector2.new(276, 0), Vector2.new(1280, 58))
	check(controls ~= nil and controls.max.X == 276 and controls.max.Y == 58, "(5) the controls end where the free space starts")
	check(UiCanvas.uiCanvasGetControls(Vector2.new(0, 0), Vector2.new(0, 0)) == nil, "(5) an empty inset is no controls")
	check(UiCanvas.uiCanvasGetControls(Vector2.new(0, 0), Vector2.new(1280, 58)) == nil, "(5) free space from the left edge is no controls")

	local fixed = { min = Vector2.new(0, 0), max = Vector2.new(300, 58) }
	local function box(x: number, y: number, w: number, h: number): any
		return { min = Vector2.new(x, y), max = Vector2.new(x + w, y + h) }
	end
	local scale = 720 / 1080
	local offset = UiCanvas.uiCanvasGetControlsOffset(box(64, 82 * scale, 200, 40), fixed, scale, 8)
	local top = 82 * scale + offset * scale
	print(`(5) 720p push {offset} design px, top {string.format("%.1f", top)} px (controls end 58 + gap {string.format("%.1f", 8 * scale)})`)
	check(top >= 58 + 8 * scale - 1e-6 and top < 58 + 8 * scale + scale, "(5) pushed just clear of the controls plus the gap")
	check(UiCanvas.uiCanvasGetControlsOffset(box(64, 82, 200, 40), fixed, 1, 8) == 0, "(5) 1080p already clears 58 + 8")
	check(UiCanvas.uiCanvasGetControlsOffset(box(320, 10, 200, 40), fixed, scale, 8) == 0, "(5) right of the controls is never pushed")
	check(UiCanvas.uiCanvasGetControlsOffset(box(300, 10, 200, 40), fixed, scale, 8) == 0, "(5) touching the controls' right edge is not an overlap")
	check(UiCanvas.uiCanvasGetControlsOffset(box(64, 10, 200, 40), nil, scale, 8) == 0, "(5) no controls, no push")
	local phone = 389 / 600
	local phoneOffset = UiCanvas.uiCanvasGetControlsOffset(box(48, 20 * phone, 150, 30), fixed, phone, 8)
	print(`(5) phone push {phoneOffset} design px`)
	check(20 * phone + phoneOffset * phone >= 58 + 8 * phone - 1e-6, "(5) a compact element clears the controls too")
end

do
	local canvas = Vector2.new(1920, 1080)
	local wide = UiCanvas.uiCanvasGetFitScale(Vector2.new(1000, 200), Vector2.new(0, 0), Vector2.new(700, 600), canvas, Vector2.new(96, 96))
	print(`(6) 1080p wide grid fit {wide}`)
	check(math.abs(1000 + 700 * wide - (1920 - 96)) < 0.1, "(6) the right edge reaches the margin")
	local tall = UiCanvas.uiCanvasGetFitScale(Vector2.new(1000, 200), Vector2.new(0, 0), Vector2.new(700, 760), canvas, Vector2.new(96, 96))
	check(math.abs(200 + 760 * tall - (1080 - 96)) < 0.1 and 1000 + 700 * tall <= 1920 - 96, "(6) the bottom limits the growth")
	local narrow = UiCanvas.uiCanvasGetFitScale(Vector2.new(1000, 200), Vector2.new(0, 0), Vector2.new(700, 600), Vector2.new(1500, 1080), Vector2.new(96, 96))
	print(`(6) narrow canvas fit {narrow}`)
	check(narrow < 1 and math.abs(1000 + 700 * narrow - (1500 - 96)) < 0.1, "(6) it shrinks when it would overflow")
	local centred = UiCanvas.uiCanvasGetFitScale(Vector2.new(1400, 500), Vector2.new(0.5, 0.5), Vector2.new(400, 200), canvas, Vector2.new(96, 96))
	check(math.abs(1400 + 200 * centred - (1920 - 96)) < 0.1, "(6) a centred anchor grows half its size to the right")
	check(UiCanvas.uiCanvasGetFitScale(Vector2.new(1800, 980), Vector2.new(1, 1), Vector2.new(400, 200), canvas, Vector2.new(96, 96)) == 1, "(6) a right-bottom anchor has nothing to fit")
	check(UiCanvas.uiCanvasGetFitScale(Vector2.new(1900, 200), Vector2.new(0, 0), Vector2.new(400, 200), canvas, Vector2.new(96, 96)) == 0.1, "(6) never collapses past the minimum")
	local flush = UiCanvas.uiCanvasGetFitScale(Vector2.new(486, 203), Vector2.new(0, 0), Vector2.new(665, 366), Vector2.new(1151, 600), Vector2.new(0, 31))
	print(`(6) the phone grid flush right with a 31 px bottom margin: fit {flush}`)
	check(flush == 1, "(6) separate right and bottom margins: the reference phone keeps scale 1")
end

do
	local growth = UiCanvas.uiCanvasGetFitGrowth(370, 238, 0, 600, 31)
	print(`(6b) a 238-tall panel at y 132 on a 600-tall canvas grows {growth} design px`)
	check(growth == 199 and 370 + growth <= 600 - 31, "(6b) the bottom reaches the margin")
	local shrink = UiCanvas.uiCanvasGetFitGrowth(569, 366, 0, 522, 30)
	print(`(6b) at 115 % the same phone panel shrinks {shrink} design px`)
	check(shrink == -77 and 569 + shrink <= 522 - 30, "(6b) it shrinks when it would overflow")
	check(UiCanvas.uiCanvasGetFitGrowth(900, 100, 0, 600, 0) == -100, "(6b) never below zero height")
	local centred = UiCanvas.uiCanvasGetFitGrowth(400, 100, 0.5, 600, 0)
	check(centred == 400 and 400 + centred * 0.5 <= 600, "(6b) a centred anchor grows twice the room, half of it downward")
	check(UiCanvas.uiCanvasGetFitGrowth(300, 100, 1, 600, 0) == 0, "(6b) a bottom anchor has nothing to grow")
	check(UiCanvas.uiCanvasGetFitGrowth(370.5, 238, 0, 600, 31) == 198, "(6b) whole px, rounded down")
end

do
	local hd = UiCanvas.uiCanvasCompute(Vector2.new(1366, 768), CANVAS)
	local wide, breakpoint = UiCanvas.uiCanvasCompute(Vector2.new(1200, 1080), CANVAS)
	print(`(7) 1366x768 -> {string.format("%.4f", hd)}, 1200x1080 -> {string.format("%.4f", wide)} {breakpoint}`)
	check(near(hd, 768 / 1080), "(7) a 768 px tall window scales by its height")
	check(near(wide, 1200 / 1440) and breakpoint == "Regular", "(7) a window narrower than 4:3 keeps the width rule")
	check(UiCanvas.uiCanvasCompute(Vector2.new(0, 0), CANVAS) == 1, "(7) a zero viewport is 1")

	local min = 12 * 1.515
	local small = UiCanvas.uiCanvasCompute(Vector2.new(1280, 720), CANVAS)
	local raised = UiCanvas.uiCanvasRaiseTextSize(21, small, min)
	print(`(7) 720p raises a 21 caption to {raised} ({string.format("%.2f", raised * small)} px >= {string.format("%.2f", min)})`)
	check(raised == 28 and raised * small >= min - 1e-6, "(7) a small window raises small texts to the minimum")
	check(UiCanvas.uiCanvasRaiseTextSize(21, UiCanvas.uiCanvasCompute(Vector2.new(1920, 1080), CANVAS), min) == 21, "(7) 1080p keeps the authored size")
	local fixed = { min = Vector2.new(0, 0), max = Vector2.new(300, 58) }
	local offset = UiCanvas.uiCanvasGetControlsOffset({ min = Vector2.new(64, 40 * small), max = Vector2.new(264, 80 * small) }, fixed, small, 8)
	local top = 40 * small + offset * small
	print(`(7) 720p push {offset} design px, top {string.format("%.1f", top)} px`)
	check(top >= 58 + 8 * small - 1e-6 and top < 58 + 8 * small + small, "(7) the controls push clears them")
end

do
	check(UiCanvas.uiCanvasGetShrink(610, 30) == 30, "(8) a pushed list gives the push back from its height, so its bottom stays")
	check(UiCanvas.uiCanvasGetShrink(610, 0) == 0, "(8) no push, no shrink")
	check(UiCanvas.uiCanvasGetShrink(20, 30) == 20, "(8) a short element never shrinks below zero height")
	check(UiCanvas.uiCanvasGetShrink(-5, 30) == 0, "(8) a collapsed element gives nothing back")
	local scale = 720 / 1080
	local fixed = { min = Vector2.new(0, 0), max = Vector2.new(300, 58) }
	local title = UiCanvas.uiCanvasGetControlsOffset({ min = Vector2.new(96 * scale, 84 * scale), max = Vector2.new(268 * scale, 130 * scale) }, fixed, scale, 8)
	local list = UiCanvas.uiCanvasGetControlsOffset({ min = Vector2.new(96 * scale, 234 * scale), max = Vector2.new(724 * scale, 844 * scale) }, fixed, scale, 158)
	print(`(8) 720p: title push {title}, list push {list}`)
	check(title > 0 and math.abs(title - list) <= 1, "(8) a chained gap moves the list with the title")
end

do
	local phone, breakpoint = UiCanvas.uiCanvasCompute(Vector2.new(749, 389), CANVAS)
	print(`(9) phone 749x389: {string.format("%.4f", phone)} {breakpoint}`)
	check(breakpoint == "Compact" and near(phone, math.min(389 / 600, 749 / 1100)), "(9) a phone is Compact against a 600 px tall canvas")
end

do
	check(UiCanvas.uiCanvasGrowTextHeight(17, 23, 35) == 35, "(10) a raised one-line box grows to the raised line")
	check(UiCanvas.uiCanvasGrowTextHeight(34, 23, 26) == 39, "(10) a box taller than its lines grows by the raise's share")
	check(UiCanvas.uiCanvasGrowTextHeight(42, 27, 41) == 82, "(10) a two-line box grows to two raised lines")
	check(UiCanvas.uiCanvasGrowTextHeight(17, 23, 23) == 17, "(10) an unraised text keeps its box")
	check(UiCanvas.uiCanvasGrowTextHeight(17, 0, 35) == 17, "(10) an empty wanted size leaves the box alone")
end

Test.finish()
