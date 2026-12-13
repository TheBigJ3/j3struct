local Test = require("../loader")

local UiScroll = Test.load("src/client/Ui/UiScroll")
local check = Test.check

local function near(a: number, b: number): boolean
	return math.abs(a - b) < 1e-6
end

do
	local fits = UiScroll.uiScrollGetThumb(610, 598, 0, 610, 24)
	check(not fits.visible, "(1) a list that fits shows no scrollbar")
	check(not UiScroll.uiScrollGetThumb(610, 610.4, 0, 610, 24).visible, "(1) half a pixel of overflow is rounding, not scrolling")
	local top = UiScroll.uiScrollGetThumb(240, 532, 0, 240, 24)
	print(`(1) phone list 240 of 532: thumb {string.format("%.1f", top.size)} at {top.offset}`)
	check(top.visible and near(top.size, 240 * 240 / 532) and top.offset == 0, "(1) the thumb is the visible share of the track, at the top")
	local bottom = UiScroll.uiScrollGetThumb(240, 532, 292, 240, 24)
	check(near(bottom.offset + bottom.size, 240), "(1) scrolled to the end, the thumb reaches the track's end")
	local middle = UiScroll.uiScrollGetThumb(240, 532, 146, 240, 24)
	check(near(middle.offset, (240 - middle.size) / 2), "(1) half way down, the thumb is half way along its travel")
	local long = UiScroll.uiScrollGetThumb(100, 10000, 0, 100, 24)
	check(long.size == 24, "(1) a very long list keeps the minimum thumb")
	check(UiScroll.uiScrollGetThumb(100, 10000, 99999, 100, 24).offset == 76, "(1) an overscrolled position is clamped")
	check(UiScroll.uiScrollGetThumb(100, 300, 0, 10, 24).size == 10, "(1) a track shorter than the minimum fills it")
	check(not UiScroll.uiScrollGetThumb(0, 300, 0, 100, 24).visible, "(1) a collapsed window shows nothing")
end

do
	local thumb = UiScroll.uiScrollGetThumb(240, 532, 100, 240, 24)
	local back = UiScroll.uiScrollFromThumb(thumb.offset, 240, 532, 240, thumb.size)
	check(near(back, 100), "(2) thumb offset and canvas position convert both ways")
	check(UiScroll.uiScrollFromThumb(-50, 240, 532, 240, thumb.size) == 0, "(2) dragging above the track stops at the top")
	check(near(UiScroll.uiScrollFromThumb(999, 240, 532, 240, thumb.size), 292), "(2) dragging below the track stops at the bottom")
	check(UiScroll.uiScrollFromThumb(10, 240, 200, 240, 240) == 0, "(2) nothing to scroll is position 0")
end

do
	check(near(UiScroll.uiScrollPage(0, 240, 532, 1), 240 * UiScroll.PAGE), "(3) a page down moves most of a window")
	check(UiScroll.uiScrollPage(250, 240, 532, 1) == 292, "(3) a page down stops at the end")
	check(UiScroll.uiScrollPage(50, 240, 532, -1) == 0, "(3) a page up stops at the top")
	check(UiScroll.uiScrollPage(0, 240, 200, 1) == 0, "(3) a list that fits never moves")
end

do
	local topAbove, topBelow = UiScroll.uiScrollGetMore(170, 356, 0, 1)
	check(not topAbove and topBelow, "(4) at the top of a long list there is more below only")
	local midAbove, midBelow = UiScroll.uiScrollGetMore(170, 356, 90, 1)
	check(midAbove and midBelow, "(4) half way down there is more both ways")
	local endAbove, endBelow = UiScroll.uiScrollGetMore(170, 356, 186, 1)
	check(endAbove and not endBelow, "(4) at the end there is more above only")
	local nearAbove, nearBelow = UiScroll.uiScrollGetMore(170, 356, 185.5, 1)
	check(nearAbove and not nearBelow, "(4) within the slack of the end counts as at it")
	local fitAbove, fitBelow = UiScroll.uiScrollGetMore(170, 170.6, 0, 1)
	check(not fitAbove and not fitBelow, "(4) a list that fits has nothing past either edge")
end

Test.finish()
