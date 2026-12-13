--!strict
local UiComponent = require(script.Parent.UiComponent)
local UiScroll = require(script.Parent.UiScroll)
local UiTransition = require(script.Parent.UiTransition)

export type UiScrollbar = UiComponent.UiComponent & {
	target: ScrollingFrame?,
	track: GuiObject,
	thumb: GuiObject,
	detector: UIDragDetector,
	size: number,
	grab: number,
	hovered: boolean,
	dragging: boolean,
	targetConnections: { RBXScriptConnection },

	uiScrollbarSetTarget: (self: UiScrollbar, target: ScrollingFrame?) -> (),
}

local TRACK = "Track"
local THUMB = "Thumb"
local MIN_THUMB_ATTRIBUTE = "UiScrollbarMinThumb"
local MIN_THUMB = 0.12
local HOVER = { "Hover" }
local PRESSED = { "Pressed" }
local NONE = {}

local UiScrollbar = setmetatable({}, { __index = UiComponent })
UiScrollbar.__index = UiScrollbar
UiScrollbar.name = "Scrollbar"
UiScrollbar.transition = UiTransition.NONE

local function uiScrollbarFind(self: UiScrollbar, path: string): GuiObject
	local found = self:uiFind(path)
	assert(found:IsA("GuiObject"), `ui {self.name}: {found:GetFullName()} is not a GuiObject`)
	return found
end

local function uiScrollbarGetMinThumb(self: UiScrollbar): number
	local value = self.gui:GetAttribute(MIN_THUMB_ATTRIBUTE)
	return if type(value) == "number" then value else MIN_THUMB
end

local function uiScrollbarGetThumb(self: UiScrollbar): UiScroll.Thumb?
	local target = self.target
	if not target then
		return nil
	end
	return UiScroll.uiScrollGetThumb(target.AbsoluteWindowSize.Y, target.AbsoluteCanvasSize.Y, target.CanvasPosition.Y, 1, uiScrollbarGetMinThumb(self))
end

local function uiScrollbarRenderLook(self: UiScrollbar)
	self:uiSetVariantStates(self.thumb, if self.dragging then PRESSED elseif self.hovered then HOVER else NONE)
end

local function uiScrollbarRender(self: UiScrollbar)
	local thumb = uiScrollbarGetThumb(self)
	local visible = thumb ~= nil and thumb.visible
	self:uiSetShown(visible)
	if not thumb or not visible then
		self.dragging = false
		uiScrollbarRenderLook(self)
		return
	end
	self.size = thumb.size
	self:uiSetBase(self.thumb, "Size", UDim2.new(self.thumb.Size.X, UDim.new(thumb.size, 0)))
	self:uiSetBase(self.thumb, "Position", UDim2.new(self.thumb.Position.X, UDim.new(thumb.offset, 0)))
end

local function uiScrollbarScrollTo(self: UiScrollbar, position: number)
	local target = self.target
	if not target then
		return
	end
	target.CanvasPosition = Vector2.new(target.CanvasPosition.X, position)
end

local function uiScrollbarDrag(self: UiScrollbar, pointerY: number)
	local target = self.target
	local trackHeight = self.track.AbsoluteSize.Y
	if not target or trackHeight <= 0 then
		return
	end
	local offset = (pointerY - self.grab - self.track.AbsolutePosition.Y) / trackHeight
	uiScrollbarScrollTo(self, UiScroll.uiScrollFromThumb(offset, target.AbsoluteWindowSize.Y, target.AbsoluteCanvasSize.Y, 1, self.size))
end

local function uiScrollbarPage(self: UiScrollbar, pointerY: number)
	local target = self.target
	if not target then
		return
	end
	local top = self.thumb.AbsolutePosition.Y
	local bottom = top + self.thumb.AbsoluteSize.Y
	if pointerY >= top and pointerY <= bottom then
		return
	end
	local direction = if pointerY < top then -1 else 1
	uiScrollbarScrollTo(self, UiScroll.uiScrollPage(target.CanvasPosition.Y, target.AbsoluteWindowSize.Y, target.AbsoluteCanvasSize.Y, direction))
end

local function uiScrollbarCreateDetector(self: UiScrollbar): UIDragDetector
	local detector = Instance.new("UIDragDetector")
	detector.DragStyle = Enum.UIDragDetectorDragStyle.TranslateLine
	detector.DragAxis = Vector2.new(0, 1)
	detector.ResponseStyle = Enum.UIDragDetectorResponseStyle.CustomOffset
	detector.BoundingUI = self.track
	detector.Parent = self.thumb
	self:uiAdd(detector)
	self:uiConnect(detector.DragStart, function(inputPosition: Vector2)
		self.dragging = true
		self.grab = inputPosition.Y - self.thumb.AbsolutePosition.Y
		uiScrollbarRenderLook(self)
	end)
	self:uiConnect(detector.DragContinue, function(inputPosition: Vector2)
		uiScrollbarDrag(self, inputPosition.Y)
	end)
	self:uiConnect(detector.DragEnd, function()
		self.dragging = false
		uiScrollbarRenderLook(self)
	end)
	return detector
end

function UiScrollbar.uiOnCreate(self: UiScrollbar)
	self.track = uiScrollbarFind(self, TRACK)
	self.thumb = uiScrollbarFind(self, `{TRACK}.{THUMB}`)
	self.size = 1
	self.grab = 0
	self.hovered = false
	self.dragging = false
	self.targetConnections = {}
	self.detector = uiScrollbarCreateDetector(self)
	self:uiConnect(self.thumb.MouseEnter, function()
		self.hovered = true
		uiScrollbarRenderLook(self)
	end)
	self:uiConnect(self.thumb.MouseLeave, function()
		self.hovered = false
		uiScrollbarRenderLook(self)
	end)
	local gui = self.gui
	assert(gui:IsA("GuiObject"), `ui {self.name}: {gui:GetFullName()} is not a GuiObject`)
	self:uiConnect(gui.InputBegan, function(input: InputObject)
		local kind = input.UserInputType
		if kind ~= Enum.UserInputType.MouseButton1 and kind ~= Enum.UserInputType.Touch then
			return
		end
		uiScrollbarPage(self, input.Position.Y)
	end)
	self:uiConnect(self.track:GetPropertyChangedSignal("AbsoluteSize"), function()
		uiScrollbarRender(self)
	end)
	self:uiAdd(function()
		for _, connection in self.targetConnections do
			connection:Disconnect()
		end
	end)
	local target = self.props.target
	self:uiScrollbarSetTarget(if typeof(target) == "Instance" and target:IsA("ScrollingFrame") then target else nil)
end

function UiScrollbar.uiScrollbarSetTarget(self: UiScrollbar, target: ScrollingFrame?)
	for _, connection in self.targetConnections do
		connection:Disconnect()
	end
	table.clear(self.targetConnections)
	self.target = target
	if target then
		for _, property in { "CanvasPosition", "AbsoluteCanvasSize", "AbsoluteWindowSize" } do
			table.insert(self.targetConnections, target:GetPropertyChangedSignal(property):Connect(function()
				uiScrollbarRender(self)
			end))
		end
	end
	uiScrollbarRender(self)
end

function UiScrollbar.uiOnHidden(self: UiScrollbar)
	self.hovered = false
	self.dragging = false
	uiScrollbarRenderLook(self)
end

return UiScrollbar
