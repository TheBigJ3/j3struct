--!strict
local Players = game:GetService("Players")

local NAME = "UiScreenArea"

local UiScreenArea = {}

local probe: ScreenGui? = nil

local function uiScreenAreaProbe(): ScreenGui?
	if probe and probe.Parent then
		return probe
	end
	local player = Players.LocalPlayer
	local playerGui = if player then player:FindFirstChildOfClass("PlayerGui") else nil
	if not playerGui then
		return nil
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = NAME
	gui.ScreenInsets = Enum.ScreenInsets.None
	gui.ResetOnSpawn = false
	gui.Parent = playerGui
	probe = gui
	return gui
end

-- Camera.ViewportSize leaves a phone's safe-area strips out, so anything that must reach the glass's edge measures this
function UiScreenArea.uiScreenAreaGet(): (Vector2, Vector2)
	local gui = uiScreenAreaProbe()
	if gui and gui.AbsoluteSize.X > 0 and gui.AbsoluteSize.Y > 0 then
		return gui.AbsolutePosition, gui.AbsoluteSize
	end
	local camera = workspace.CurrentCamera
	return Vector2.zero, if camera then camera.ViewportSize else Vector2.zero
end

return UiScreenArea
