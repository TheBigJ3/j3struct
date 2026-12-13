--!strict
export type Align = "Left" | "Right"

export type Placement = {
	position: Vector2,
	above: boolean,
}

local UiPopup = {}

function UiPopup.uiPopupPlace(anchorMin: Vector2, anchorSize: Vector2, size: Vector2, boundsMin: Vector2, boundsSize: Vector2, gap: number, align: Align): Placement
	local boundsMax = boundsMin + boundsSize
	local below = anchorMin.Y + anchorSize.Y + gap
	local above = anchorMin.Y - gap - size.Y
	local fitsBelow = below + size.Y <= boundsMax.Y
	local fitsAbove = above >= boundsMin.Y
	local roomBelow = boundsMax.Y - below
	local roomAbove = anchorMin.Y - gap - boundsMin.Y
	local flip = not fitsBelow and (fitsAbove or roomAbove > roomBelow)
	local x = if align == "Right" then anchorMin.X + anchorSize.X - size.X else anchorMin.X
	local maxX = boundsMax.X - size.X
	x = if maxX < boundsMin.X then boundsMin.X else math.clamp(x, boundsMin.X, maxX)
	return { position = Vector2.new(x, if flip then above else below), above = flip }
end

return UiPopup
