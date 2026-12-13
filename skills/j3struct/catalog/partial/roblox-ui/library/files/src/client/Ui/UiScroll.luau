--!strict
export type Thumb = {
	visible: boolean,
	size: number,
	offset: number,
}

local PAGE = 0.9
local OVERFLOW_EPSILON = 0.5

local UiScroll = {
	PAGE = PAGE,
}

function UiScroll.uiScrollGetThumb(window: number, canvas: number, position: number, track: number, minSize: number): Thumb
	if track <= 0 or window <= 0 or canvas <= window + OVERFLOW_EPSILON then
		return { visible = false, size = track, offset = 0 }
	end
	local size = math.clamp(track * window / canvas, math.min(minSize, track), track)
	local range = canvas - window
	local fraction = math.clamp(position / range, 0, 1)
	return { visible = true, size = size, offset = fraction * (track - size) }
end

function UiScroll.uiScrollFromThumb(offset: number, window: number, canvas: number, track: number, size: number): number
	local travel = track - size
	local range = canvas - window
	if travel <= 0 or range <= 0 then
		return 0
	end
	return math.clamp(offset / travel, 0, 1) * range
end

function UiScroll.uiScrollGetMore(window: number, canvas: number, position: number, slack: number): (boolean, boolean)
	local range = canvas - window
	if range <= slack then
		return false, false
	end
	return position > slack, position < range - slack
end

function UiScroll.uiScrollPage(position: number, window: number, canvas: number, direction: number): number
	local range = math.max(canvas - window, 0)
	return math.clamp(position + direction * window * PAGE, 0, range)
end

return UiScroll
