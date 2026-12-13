--!strict
export type Breakpoint = "Regular" | "Compact"

export type Compact = {
	below: number,
	height: number,
	minWidth: number,
}

export type Canvas = {
	size: Vector2,
	minWidth: number,
	compact: Compact?,
	minTextSize: number?,
	maxScale: number?,
}

export type Box = {
	min: Vector2,
	max: Vector2,
}

local MIN_FIT = 0.1

local UiCanvas = {}

function UiCanvas.uiCanvasCompute(viewport: Vector2, canvas: Canvas): (number, Breakpoint)
	local maxScale = canvas.maxScale or math.huge
	if viewport.X <= 0 or viewport.Y <= 0 then
		return math.min(1, maxScale), "Regular"
	end
	local compact = canvas.compact
	if compact and viewport.Y < compact.below then
		return math.min(viewport.Y / compact.height, viewport.X / compact.minWidth, maxScale), "Compact"
	end
	return math.min(viewport.Y / canvas.size.Y, viewport.X / canvas.minWidth, maxScale), "Regular"
end

function UiCanvas.uiCanvasGetDesignSize(viewport: Vector2, scale: number): Vector2
	return Vector2.new(viewport.X / scale, viewport.Y / scale)
end

function UiCanvas.uiCanvasRaiseTextSize(size: number, scale: number, minTextSize: number?): number
	if not minTextSize or scale <= 0 then
		return size
	end
	-- the epsilon keeps an exact fit (12 / 0.5 = 24) from rounding up a whole size
	return math.max(size, math.ceil(minTextSize / scale - 1e-6))
end

function UiCanvas.uiCanvasGrowTextHeight(height: number, wanted: number, raised: number): number
	if wanted <= 0 or raised == wanted then
		return height
	end
	-- Roblox draws a line about TextSize tall, so every line the box was laid out for gets at least that much
	local lines = math.max(1, math.round(height / wanted))
	return math.max(math.ceil(height * raised / wanted - 1e-6), math.ceil(raised * lines - 1e-6))
end

function UiCanvas.uiCanvasGetControls(insetMin: Vector2, insetMax: Vector2): Box?
	if insetMax.Y <= 0 or insetMin.X <= 0 then
		return nil
	end
	return { min = Vector2.new(0, 0), max = Vector2.new(insetMin.X, insetMax.Y) }
end

function UiCanvas.uiCanvasGetControlsOffset(element: Box, controls: Box?, scale: number, gap: number): number
	if not controls or scale <= 0 then
		return 0
	end
	if element.max.X <= controls.min.X or element.min.X >= controls.max.X then
		return 0
	end
	local overlap = controls.max.Y + gap * scale - element.min.Y
	if overlap <= 0 then
		return 0
	end
	return math.ceil(overlap / scale - 1e-6)
end

function UiCanvas.uiCanvasGetShrink(height: number, offset: number): number
	return math.clamp(offset, 0, math.max(height, 0))
end

local function uiCanvasGetAxisFit(space: number, reach: number): number
	if reach <= 0 then
		return math.huge
	end
	return space / reach
end

function UiCanvas.uiCanvasGetFitRoom(pivot: Vector2, canvas: Vector2, margin: Vector2): Vector2
	return canvas - margin - pivot
end

function UiCanvas.uiCanvasGetFitScale(pivot: Vector2, anchorPoint: Vector2, size: Vector2, canvas: Vector2, margin: Vector2): number
	local room = UiCanvas.uiCanvasGetFitRoom(pivot, canvas, margin)
	local widthFit = uiCanvasGetAxisFit(room.X, (1 - anchorPoint.X) * size.X)
	local heightFit = uiCanvasGetAxisFit(room.Y, (1 - anchorPoint.Y) * size.Y)
	local fit = math.min(widthFit, heightFit)
	if fit == math.huge then
		return 1
	end
	-- rounded down so a fitted edge never passes its margin
	return math.max(MIN_FIT, math.floor(fit * 1e4 + 1e-6) / 1e4)
end

function UiCanvas.uiCanvasGetFitGrowth(bottom: number, height: number, anchorY: number, canvasHeight: number, margin: number): number
	if anchorY >= 1 then
		return 0
	end
	-- whole px, rounded down, so the stretched edge never passes its margin
	local growth = math.floor((canvasHeight - margin - bottom) / (1 - anchorY) + 1e-6)
	return math.max(growth, -height)
end

return UiCanvas
