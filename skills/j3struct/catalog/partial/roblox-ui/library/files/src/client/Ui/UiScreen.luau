--!strict
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Signal = require(ReplicatedStorage.Shared.Core.Signal)
local UiCanvas = require(script.Parent.UiCanvas)
local UiComponent = require(script.Parent.UiComponent)
local UiTransition = require(script.Parent.UiTransition)
local UiVariants = require(script.Parent.UiVariants)

export type Keybind = string | (screen: any) -> ()

export type UiScreen = UiComponent.UiComponent & {
	screenGui: ScreenGui,
	manager: any,
	closed: Signal.Signal,

	layer: string,
	displayOrder: number?,
	groups: { string }?,
	hides: { string }?,
	keybinds: { [string]: Keybind }?,
	blocking: boolean?,
	canvas: UiCanvas.Canvas?,
	canvasScale: number,
	canvasTextSizes: { [Instance]: number },
	canvasFrame: GuiObject?,
	canvasControls: UiCanvas.Box?,
	canvasFits: { [Instance]: number },
	canvasGrowths: { [Instance]: number },
	canvasOffsets: { [Instance]: number },
	canvasShrinks: { [Instance]: number },

	uiUpdateCanvas: (self: UiScreen) -> (),
	uiClose: (self: UiScreen, result: any?) -> (),
	uiIsOpen: (self: UiScreen) -> boolean,
}

local UiScreen = setmetatable({}, { __index = UiComponent })
UiScreen.__index = UiScreen
UiScreen.name = "Screen"
UiScreen.layer = "Hud"
UiScreen.transition = UiTransition.FADE

local CANVAS = "Canvas"
local AVOID_ATTRIBUTE = "UiAvoidControls"
local AVOID_GAP_ATTRIBUTE = "UiAvoidControlsGap"
local AVOID_GAP = 8
local AVOID_SHRINK_ATTRIBUTE = "UiAvoidControlsShrink"
local AVOID_SPAN_ATTRIBUTE = "UiAvoidControlsSpan"
local FIT_ATTRIBUTE = "UiFit"
local FIT_MARGIN_ATTRIBUTE = "UiFitMargin"
local FIT_MARGIN_X_ATTRIBUTE = "UiFitMarginX"
local FIT_MARGIN_Y_ATTRIBUTE = "UiFitMarginY"
local FIT_MAX_ATTRIBUTE = "UiFitMax"
local RAISE_GROW_ATTRIBUTE = "UiRaiseGrow"
local MIN_TEXT_SCALE_ATTRIBUTE = "UiMinTextScale"
local FIT_MARGIN = 96
local FIT_RIGHT = "Right"
local FIT_DOWN = "Down"

local function uiScreenFindVariants(component: UiComponent.UiComponent, instance: Instance): UiVariants.Variants?
	for _, child in component.children do
		if instance == child.gui or instance:IsDescendantOf(child.gui) then
			return uiScreenFindVariants(child, instance) or component.variants
		end
	end
	return component.variants
end

local function uiScreenGetTextSize(screen: UiScreen, text: Instance, current: number): number
	local variants = uiScreenFindVariants(screen, text)
	local target = if variants then variants.byInstance[text] else nil
	if target and target.resolved.TextSize ~= nil then
		return target.resolved.TextSize
	end
	local authored = screen.canvasTextSizes[text]
	if authored then
		return authored
	end
	screen.canvasTextSizes[text] = current
	return current
end

local function uiScreenGrowText(screen: UiScreen, text: Instance, wanted: number, size: number)
	if text:GetAttribute(RAISE_GROW_ATTRIBUTE) ~= true then
		return
	end
	local variants = uiScreenFindVariants(screen, text)
	if not variants then
		return
	end
	UiVariants.uiVariantsSetAdjust(variants, text, "Size", if size == wanted
		then nil
		else function(base: UDim2): UDim2
			return UDim2.new(base.X.Scale, base.X.Offset, base.Y.Scale, UiCanvas.uiCanvasGrowTextHeight(base.Y.Offset, wanted, size))
		end, RAISE_GROW_ATTRIBUTE)
end

local function uiScreenRaiseText(screen: UiScreen, instance: Instance)
	if not (instance:IsA("TextLabel") or instance:IsA("TextButton") or instance:IsA("TextBox")) then
		return
	end
	local canvas = screen.canvas
	local minTextSize = if canvas then canvas.minTextSize else nil
	if not minTextSize then
		return
	end
	local minScale = instance:GetAttribute(MIN_TEXT_SCALE_ATTRIBUTE)
	if type(minScale) == "number" then
		minTextSize *= minScale
	end
	-- a fitted ancestor's UIScale draws the text bigger or smaller on screen, so the minimum is checked at the scale it really shows at
	local scale = screen.canvasScale
	local ancestor = instance.Parent
	while ancestor and ancestor ~= screen.canvasFrame do
		scale *= screen.canvasFits[ancestor] or 1
		ancestor = ancestor.Parent
	end
	local text: any = instance
	local wanted = uiScreenGetTextSize(screen, instance, text.TextSize)
	local size = UiCanvas.uiCanvasRaiseTextSize(wanted, scale, minTextSize)
	if text.TextSize == size then
		return
	end
	text.TextSize = size
	uiScreenGrowText(screen, instance, wanted, size)
	if text.AutomaticSize == Enum.AutomaticSize.None then
		return
	end
	-- engine quirk: AutomaticSize keeps the old text's size when TextSize changes in the same frame as an ancestor UIScale; re-setting it remeasures
	task.defer(function()
		local automatic = text.AutomaticSize
		text.AutomaticSize = Enum.AutomaticSize.None
		text.AutomaticSize = automatic
	end)
end

local function uiScreenRaiseTexts(screen: UiScreen)
	local canvas = screen.canvas
	if not canvas or not canvas.minTextSize then
		return
	end
	local frame = screen.screenGui:FindFirstChild(CANVAS)
	if not frame then
		return
	end
	for _, descendant in frame:GetDescendants() do
		uiScreenRaiseText(screen, descendant)
	end
end

local function uiScreenGetNumber(instance: Instance, attribute: string, default: number): number
	local value = instance:GetAttribute(attribute)
	return if type(value) == "number" then value else default
end

local function uiScreenGetFitMargin(element: GuiObject): Vector2
	local margin = uiScreenGetNumber(element, FIT_MARGIN_ATTRIBUTE, FIT_MARGIN)
	return Vector2.new(uiScreenGetNumber(element, FIT_MARGIN_X_ATTRIBUTE, margin), uiScreenGetNumber(element, FIT_MARGIN_Y_ATTRIBUTE, margin))
end

local function uiScreenFindRoot(component: UiComponent.UiComponent, element: Instance): UiComponent.UiComponent?
	for _, child in component.children do
		if child.gui == element then
			return child
		end
		if element:IsDescendantOf(child.gui) then
			return uiScreenFindRoot(child, element) or child
		end
	end
	return nil
end

local function uiScreenReflow(screen: UiScreen, element: GuiObject, room: Vector2?): Vector2?
	local component = uiScreenFindRoot(screen, element)
	if not component then
		return nil
	end
	return component:uiOnFit(room, element)
end

local function uiScreenFit(screen: UiScreen, frame: GuiObject, element: GuiObject)
	local wanted = element:GetAttribute(FIT_ATTRIBUTE) == FIT_RIGHT
	local applied = screen.canvasFits[element]
	if not wanted and not applied then
		return
	end
	local variants = uiScreenFindVariants(screen, element)
	if not variants then
		return
	end
	local scaler = element:FindFirstChildOfClass("UIScale")
	if not wanted then
		screen.canvasFits[element] = nil
		uiScreenReflow(screen, element, nil)
		if scaler then
			UiVariants.uiVariantsSetAdjust(variants, scaler, "Scale", nil, FIT_ATTRIBUTE)
		end
		return
	end
	if not scaler then
		local created = Instance.new("UIScale")
		created.Parent = element
		scaler = created
	end
	assert(scaler)
	local scale = screen.canvasScale
	local current = scaler.Scale
	if scale <= 0 or current <= 0 then
		return
	end
	local size = element.AbsoluteSize
	local pivot = (element.AbsolutePosition + element.AnchorPoint * size - frame.AbsolutePosition) / scale
	local canvasSize = frame.AbsoluteSize / scale
	local margin = uiScreenGetFitMargin(element)
	local reference = uiScreenReflow(screen, element, UiCanvas.uiCanvasGetFitRoom(pivot, canvasSize, margin)) or size / (scale * current)
	local fit = math.min(UiCanvas.uiCanvasGetFitScale(pivot, element.AnchorPoint, reference, canvasSize, margin), uiScreenGetNumber(element, FIT_MAX_ATTRIBUTE, math.huge))
	if fit == applied then
		return
	end
	screen.canvasFits[element] = fit
	UiVariants.uiVariantsSetAdjust(variants, scaler, "Scale", function()
		return fit
	end, FIT_ATTRIBUTE)
end

-- measured at rest: the element's own UIScale (a pop) is assumed to be 1
local function uiScreenGrow(screen: UiScreen, frame: GuiObject, element: GuiObject)
	local wanted = element:GetAttribute(FIT_ATTRIBUTE) == FIT_DOWN
	local applied = screen.canvasGrowths[element] or 0
	if not wanted and applied == 0 then
		return
	end
	local variants = uiScreenFindVariants(screen, element)
	if not variants then
		return
	end
	local growth = 0
	local scale = screen.canvasScale
	if wanted and scale > 0 then
		local anchorY = element.AnchorPoint.Y
		local height = element.AbsoluteSize.Y / scale - applied
		local bottom = (element.AbsolutePosition.Y + element.AbsoluteSize.Y - frame.AbsolutePosition.Y) / scale - (1 - anchorY) * applied
		growth = UiCanvas.uiCanvasGetFitGrowth(bottom, height, anchorY, frame.AbsoluteSize.Y / scale, uiScreenGetFitMargin(element).Y)
	end
	if growth == applied then
		return
	end
	if growth == 0 then
		screen.canvasGrowths[element] = nil
		UiVariants.uiVariantsSetAdjust(variants, element, "Size", nil, FIT_DOWN)
		return
	end
	screen.canvasGrowths[element] = growth
	UiVariants.uiVariantsSetAdjust(variants, element, "Size", function(size: UDim2): UDim2
		return size + UDim2.fromOffset(0, growth)
	end, FIT_DOWN)
end

local function uiScreenShrinkControls(screen: UiScreen, variants: UiVariants.Variants, element: GuiObject, offset: number)
	local applied = screen.canvasShrinks[element] or 0
	local shrink = 0
	if element:GetAttribute(AVOID_SHRINK_ATTRIBUTE) == true and screen.canvasScale > 0 then
		shrink = UiCanvas.uiCanvasGetShrink(element.AbsoluteSize.Y / screen.canvasScale + applied, offset)
	end
	if shrink == applied then
		return
	end
	if shrink == 0 then
		screen.canvasShrinks[element] = nil
		UiVariants.uiVariantsSetAdjust(variants, element, "Size", nil, AVOID_SHRINK_ATTRIBUTE)
		return
	end
	screen.canvasShrinks[element] = shrink
	UiVariants.uiVariantsSetAdjust(variants, element, "Size", function(size: UDim2): UDim2
		return size - UDim2.fromOffset(0, shrink)
	end, AVOID_SHRINK_ATTRIBUTE)
end

local function uiScreenAvoidControls(screen: UiScreen, element: GuiObject)
	local wanted = element:GetAttribute(AVOID_ATTRIBUTE) == true
	local applied = screen.canvasOffsets[element] or 0
	if not wanted and applied == 0 then
		return
	end
	local variants = uiScreenFindVariants(screen, element)
	if not variants then
		return
	end
	local offset = 0
	if wanted then
		local scale = screen.canvasScale
		local inset = GuiService:GetGuiInset()
		local top = element.AbsolutePosition + inset - Vector2.new(0, applied * scale)
		local box = { min = top, max = top + element.AbsoluteSize }
		-- a follower beside the controls moves with the elements under them, so a row pushed down stays one row
		if element:GetAttribute(AVOID_SPAN_ATTRIBUTE) == true then
			box.min = Vector2.new(0, top.Y)
		end
		offset = UiCanvas.uiCanvasGetControlsOffset(box, screen.canvasControls, scale, uiScreenGetNumber(element, AVOID_GAP_ATTRIBUTE, AVOID_GAP))
	end
	uiScreenShrinkControls(screen, variants, element, offset)
	if offset == applied then
		return
	end
	if offset == 0 then
		screen.canvasOffsets[element] = nil
		UiVariants.uiVariantsSetAdjust(variants, element, "Position", nil, AVOID_ATTRIBUTE)
		return
	end
	screen.canvasOffsets[element] = offset
	UiVariants.uiVariantsSetAdjust(variants, element, "Position", function(position: UDim2): UDim2
		return position + UDim2.fromOffset(0, offset)
	end, AVOID_ATTRIBUTE)
end

local function uiScreenApplyLayout(screen: UiScreen, frame: GuiObject)
	local elements: { GuiObject } = {}
	for _, descendant in frame:GetDescendants() do
		if not descendant:IsA("GuiObject") then
			continue
		end
		table.insert(elements, descendant)
		uiScreenFit(screen, frame, descendant)
		uiScreenGrow(screen, frame, descendant)
	end
	for _, element in elements do
		uiScreenAvoidControls(screen, element)
	end
end

local function uiScreenReadControls(screen: UiScreen)
	local inset = GuiService.TopbarInset
	screen.canvasControls = UiCanvas.uiCanvasGetControls(inset.Min, inset.Max)
end

local function uiScreenStartCanvas(screen: UiScreen)
	local canvas = screen.canvas
	if not canvas then
		return
	end
	local frame = screen.screenGui:FindFirstChild(CANVAS)
	if not frame or not frame:IsA("GuiObject") then
		warn(`ui {screen.name}: has a canvas but its template has no {CANVAS} frame`)
		return
	end
	if not frame:FindFirstChildOfClass("UIScale") then
		local created = Instance.new("UIScale")
		created.Parent = frame
	end
	screen.canvasFrame = frame
	uiScreenReadControls(screen)
	screen:uiConnect(screen.screenGui:GetPropertyChangedSignal("AbsoluteSize"), function()
		screen:uiUpdateCanvas()
	end)
	screen:uiConnect(GuiService:GetPropertyChangedSignal("TopbarInset"), function()
		uiScreenReadControls(screen)
		screen:uiUpdateCanvas()
	end)
	if canvas.minTextSize then
		screen:uiConnect(frame.DescendantAdded, function(descendant: Instance)
			uiScreenRaiseText(screen, descendant)
		end)
		-- a weak table drops a live Instance's entry on a collection, so the sizes are held strongly and let go here
		screen:uiConnect(frame.DescendantRemoving, function(descendant: Instance)
			local authored = screen.canvasTextSizes[descendant]
			if not authored then
				return
			end
			screen.canvasTextSizes[descendant] = nil
			local text: any = descendant
			text.TextSize = authored
		end)
	end
	screen:uiUpdateCanvas()
end

function UiScreen.uiCreateScreen(class: any, manager: any, context: UiComponent.Context, parent: Instance, props: UiComponent.Props?, previous: UiScreen?): any
	assert(type(class.name) == "string" and class.name ~= UiScreen.name, "ui: every screen class needs its own name")
	local cloned = UiComponent.uiCloneTemplate(class, props or {}, context)
	local screenGui: ScreenGui
	if cloned:IsA("ScreenGui") then
		screenGui = cloned
	else
		screenGui = Instance.new("ScreenGui")
		cloned.Parent = screenGui
	end
	screenGui.Name = class.name
	-- respawning deletes every PlayerGui child that still resets on spawn
	screenGui.ResetOnSpawn = false
	local screen = UiComponent.uiCreate(class, {
		context = context,
		props = props,
		gui = screenGui,
		ownsGui = true,
		parent = parent,
		startShown = if previous then previous:uiIsShown() else false,
		events = if previous then previous.events else nil,
		fields = {
			screenGui = screenGui,
			manager = manager,
			closed = if previous then previous.closed else Signal.signalCreate(),
			canvasScale = 1,
			canvasTextSizes = {},
			canvasFrame = nil,
			canvasControls = nil,
			canvasFits = setmetatable({}, { __mode = "k" }),
			canvasGrowths = setmetatable({}, { __mode = "k" }),
			canvasOffsets = setmetatable({}, { __mode = "k" }),
			canvasShrinks = setmetatable({}, { __mode = "k" }),
		},
	})
	uiScreenStartCanvas(screen)
	return screen
end

function UiScreen.uiUpdateCanvas(self: UiScreen)
	local canvas = self.canvas
	local frame = self.canvasFrame
	if not canvas or not frame then
		return
	end
	local scaler = frame:FindFirstChildOfClass("UIScale")
	if not scaler then
		return
	end
	local scale, breakpoint = UiCanvas.uiCanvasCompute(self.screenGui.AbsoluteSize, canvas)
	self.canvasScale = scale
	scaler.Scale = scale
	frame.Size = UDim2.fromScale(1 / scale, 1 / scale)
	local previous = self.breakpoint
	if breakpoint ~= previous then
		self.breakpoint = breakpoint
		self:uiApplyBreakpoint(breakpoint, previous)
	end
	uiScreenRaiseTexts(self)
	uiScreenApplyLayout(self, frame)
	uiScreenRaiseTexts(self)
end

function UiScreen.uiApplyDevice(self: UiScreen, device: string, previous: string)
	UiComponent.uiApplyDevice(self, device, previous)
	self:uiUpdateCanvas()
end

function UiScreen.uiClose(self: UiScreen, result: any?)
	self.manager:uiClose(self.name, result)
end

function UiScreen.uiIsOpen(self: UiScreen): boolean
	return self.manager:uiIsOpen(self.name)
end

return UiScreen
