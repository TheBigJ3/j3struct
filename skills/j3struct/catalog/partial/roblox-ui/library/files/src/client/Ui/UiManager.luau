--!strict
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Destructor = require(ReplicatedStorage.Shared.Core.Destructor)
local Signal = require(ReplicatedStorage.Shared.Core.Signal)
local Value = require(ReplicatedStorage.Shared.Core.Value)
local UiComponent = require(script.Parent.UiComponent)
local UiLayers = require(script.Parent.UiLayers)
local UiReasons = require(script.Parent.UiReasons)
local UiScreen = require(script.Parent.UiScreen)
local UiTheme = require(script.Parent.UiTheme)

type Screen = UiScreen.UiScreen
type OnClosed = (result: any?) -> ()

export type Input = {
	bind: (action: string, fn: () -> ()) -> () -> (),
	setBlocking: ((blocking: boolean) -> ())?,
}

export type Options = {
	parent: Instance,
	templates: Instance?,
	theme: UiTheme.Theme?,
	layers: { [string]: UiLayers.Definition }?,
	input: Input?,
	services: any,
	device: Value.Value<string>?,
	renderName: string?,
	renderPriority: number?,
}

export type Manager = {
	parent: Instance,
	context: UiComponent.Context,
	input: Input?,
	layers: { [string]: UiLayers.Layer },
	screens: { [string]: Screen },
	classes: { [string]: any },
	order: { Screen },
	states: { [string]: { string } },
	state: string?,
	reasons: UiReasons.Reasons,
	blocking: boolean,
	actions: { [string]: boolean },
	toggles: { [string]: string },
	pending: { [string]: { OnClosed } },
	renderName: string,
	renderPriority: number,
	started: boolean,
	destructor: Destructor.Destructor,
	opened: Signal.Signal,
	closed: Signal.Signal,
	stateChanged: Signal.Signal,
	blockingChanged: Signal.Signal,

	uiRegister: (self: Manager, class: any, props: UiComponent.Props?) -> any,
	uiStart: (self: Manager) -> (),
	uiOpen: (self: Manager, name: string, props: UiComponent.Props?, onClosed: OnClosed?) -> any?,
	uiClose: (self: Manager, name: string, result: any?) -> boolean,
	uiToggle: (self: Manager, name: string, props: UiComponent.Props?) -> boolean,
	uiBack: (self: Manager) -> boolean,
	uiIsOpen: (self: Manager, name: string) -> boolean,
	uiIsShown: (self: Manager, name: string) -> boolean,
	uiGetScreen: (self: Manager, name: string) -> any?,
	uiDefineState: (self: Manager, name: string, screens: { string }) -> (),
	uiSetState: (self: Manager, name: string) -> (),
	uiGetState: (self: Manager) -> string?,
	uiHideGroup: (self: Manager, group: string, reason: string) -> (),
	uiShowGroup: (self: Manager, group: string, reason: string) -> (),
	uiIsGroupHidden: (self: Manager, group: string) -> boolean,
	uiOn: (self: Manager, name: string, event: string, fn: (...any) -> ()) -> () -> (),
	uiBindToggle: (self: Manager, action: string, name: string) -> (),
	uiIsBlocking: (self: Manager) -> boolean,
	uiDestroyManager: (self: Manager) -> (),
}

local DEFAULT_RENDER_NAME = "Ui"

local UiManager = {}
UiManager.__index = UiManager

local function uiIsScreenBlocking(screen: Screen, layer: UiLayers.Layer): boolean
	if screen.blocking ~= nil then
		return screen.blocking
	end
	return layer.definition.blocking == true
end

local function uiIsGroupSuppressed(self: Manager, screenReasons: UiReasons.Reasons, group: string, screen: Screen): boolean
	return UiReasons.uiReasonsHas(self.reasons, group) or UiReasons.uiReasonsHas(screenReasons, group, screen.name)
end

local function uiIsSuppressed(self: Manager, screenReasons: UiReasons.Reasons, screen: Screen): boolean
	if uiIsGroupSuppressed(self, screenReasons, screen.name, screen) then
		return true
	end
	local groups: { string } = screen.groups or {}
	for _, group in groups do
		if uiIsGroupSuppressed(self, screenReasons, group, screen) then
			return true
		end
	end
	return false
end

local function uiRefresh(self: Manager)
	local screenReasons = UiReasons.uiReasonsCreate()
	for _, screen in self.order do
		if not UiLayers.uiLayerIsDisplayed(self.layers[screen.layer], screen.name) then
			continue
		end
		local hides: { string } = screen.hides or {}
		for _, group in hides do
			UiReasons.uiReasonsAdd(screenReasons, group, screen.name)
		end
	end

	local blocking = false
	for _, screen in self.order do
		local layer = self.layers[screen.layer]
		local shown = UiLayers.uiLayerIsDisplayed(layer, screen.name) and not uiIsSuppressed(self, screenReasons, screen)
		local rank = if layer.definition.mode == "Overlay" then UiLayers.uiLayerGetRank(layer, screen.name) else 0
		screen.screenGui.DisplayOrder = layer.definition.order + (screen.displayOrder or 0) + rank
		screen:uiSetShown(shown)
		if shown and uiIsScreenBlocking(screen, layer) then
			blocking = true
		end
	end

	if blocking == self.blocking then
		return
	end
	self.blocking = blocking
	local input = self.input
	local setBlocking = input and input.setBlocking
	if setBlocking then
		setBlocking(blocking)
	end
	Signal.signalFire(self.blockingChanged, blocking)
end

local function uiFinishClose(self: Manager, name: string, result: any?)
	local screen = self.screens[name]
	local callbacks: { OnClosed } = self.pending[name] or {}
	self.pending[name] = nil
	Signal.signalFire(screen.closed, result)
	for _, callback in callbacks do
		callback(result)
	end
	Signal.signalFire(self.closed, name, result)
end

local function uiGetBlockingFloor(self: Manager): number
	local floor = -math.huge
	for _, screen in self.order do
		local layer = self.layers[screen.layer]
		if screen:uiIsShown() and uiIsScreenBlocking(screen, layer) then
			floor = math.max(floor, layer.definition.order)
		end
	end
	return floor
end

local function uiGetKeybindTarget(self: Manager, action: string): (Screen?, UiScreen.Keybind?)
	local floor = uiGetBlockingFloor(self)
	local best: Screen? = nil
	local bestHandler: UiScreen.Keybind? = nil
	local bestOrder, bestRank = -math.huge, -1
	for _, screen in self.order do
		local keybinds = screen.keybinds
		local handler = keybinds and keybinds[action]
		if not handler or not screen:uiIsShown() then
			continue
		end
		local layer = self.layers[screen.layer]
		local order = layer.definition.order
		if order < floor or not UiLayers.uiLayerHasFocus(layer, screen.name) then
			continue
		end
		local rank = UiLayers.uiLayerGetRank(layer, screen.name)
		if order < bestOrder or (order == bestOrder and rank <= bestRank) then
			continue
		end
		best, bestHandler, bestOrder, bestRank = screen, handler, order, rank
	end
	return best, bestHandler
end

local function uiDispatch(self: Manager, action: string)
	local screen, handler = uiGetKeybindTarget(self, action)
	if screen and handler then
		if type(handler) == "string" then
			local method = (screen :: any)[handler]
			assert(type(method) == "function", `ui screen {screen.name}: keybind {action} names no method {handler}`)
			method(screen)
		else
			handler(screen)
		end
		return
	end
	local toggle = self.toggles[action]
	local target = toggle and self.screens[toggle]
	if not toggle or not target then
		return
	end
	if self.layers[target.layer].definition.order < uiGetBlockingFloor(self) then
		return
	end
	self:uiToggle(toggle)
end

local function uiEnsureAction(self: Manager, action: string)
	local input = self.input
	if self.actions[action] or not input then
		return
	end
	self.actions[action] = true
	Destructor.destructorAdd(
		self.destructor,
		input.bind(action, function()
			uiDispatch(self, action)
		end)
	)
end

local function uiRebuildScreen(self: Manager, old: Screen): Screen
	if not old:uiIsHidden() then
		-- the replaced screen settles what it owes (payouts, pending animations) as if it had hidden
		old:uiRunHidden()
	end
	local screen: Screen = UiScreen.uiCreateScreen(self.classes[old.name], self, self.context, self.parent, old.props, old)
	self.screens[old.name] = screen
	old:uiDestroy()
	return screen
end

local function uiApplyDevice(self: Manager, device: string, previous: string)
	local rebuilt = false
	for index, screen in self.order do
		if screen:uiIsTemplateStale() then
			self.order[index] = uiRebuildScreen(self, screen)
			rebuilt = true
		else
			screen:uiApplyDevice(device, previous)
		end
	end
	if rebuilt and self.started then
		uiRefresh(self)
	end
end

local function uiStepScreens(self: Manager, dt: number)
	for _, screen in self.order do
		screen:uiStep(dt, 1)
	end
end

function UiManager.uiCreateManager(options: Options): Manager
	local layers: { [string]: UiLayers.Layer } = {}
	for name, definition in options.layers or UiLayers.DEFAULT_LAYERS do
		layers[name] = UiLayers.uiLayerCreate(name, definition)
	end
	local manager = {
		parent = options.parent,
		context = {
			templates = options.templates,
			theme = options.theme or UiTheme.DEFAULT_THEME,
			services = options.services,
			device = options.device,
		},
		input = options.input,
		layers = layers,
		screens = {},
		classes = {},
		order = {},
		states = {},
		state = nil,
		reasons = UiReasons.uiReasonsCreate(),
		blocking = false,
		actions = {},
		toggles = {},
		pending = {},
		renderName = options.renderName or DEFAULT_RENDER_NAME,
		renderPriority = options.renderPriority or Enum.RenderPriority.Last.Value,
		started = false,
		destructor = Destructor.destructorCreate(),
		opened = Signal.signalCreate(),
		closed = Signal.signalCreate(),
		stateChanged = Signal.signalCreate(),
		blockingChanged = Signal.signalCreate(),
	}
	local self: Manager = setmetatable(manager, UiManager) :: any
	local device = options.device
	if device then
		Destructor.destructorAdd(
			self.destructor,
			Signal.signalConnect(device.changed, function(current: string, previous: string)
				uiApplyDevice(self, current, previous)
			end)
		)
	end
	return self
end

function UiManager.uiRegister(self: Manager, class: any, props: UiComponent.Props?): any
	local name = class.name
	assert(not self.screens[name], `ui: screen {name} registered twice`)
	assert(self.layers[class.layer], `ui screen {name}: unknown layer {class.layer}`)
	local screen: Screen = UiScreen.uiCreateScreen(class, self, self.context, self.parent, props)
	self.screens[name] = screen
	self.classes[name] = class
	table.insert(self.order, screen)
	Destructor.destructorAdd(self.destructor, function()
		self.screens[name]:uiDestroy()
	end)
	local keybinds: { [string]: UiScreen.Keybind } = screen.keybinds or {}
	for action in keybinds do
		uiEnsureAction(self, action)
	end
	if self.started then
		uiRefresh(self)
	end
	return screen
end

function UiManager.uiStart(self: Manager)
	if self.started then
		return
	end
	self.started = true
	uiRefresh(self)
	local renderName = self.renderName
	RunService:BindToRenderStep(renderName, self.renderPriority, function(dt: number)
		uiStepScreens(self, dt)
	end)
	Destructor.destructorAdd(self.destructor, function()
		RunService:UnbindFromRenderStep(renderName)
	end)
end

function UiManager.uiOpen(self: Manager, name: string, props: UiComponent.Props?, onClosed: OnClosed?): any?
	local screen = self.screens[name]
	if not screen then
		warn(`ui: no screen {name} registered`)
		return nil
	end
	if props then
		screen:uiSetProps(props)
	end
	if onClosed then
		local callbacks = self.pending[name] or {}
		table.insert(callbacks, onClosed)
		self.pending[name] = callbacks
	end
	local layer = self.layers[screen.layer]
	local wasOpen = UiLayers.uiLayerIsOpen(layer, name)
	local replaced = UiLayers.uiLayerOpen(layer, name)
	uiRefresh(self)
	for _, other in replaced do
		uiFinishClose(self, other, nil)
	end
	if not wasOpen then
		Signal.signalFire(self.opened, name)
	end
	return screen
end

function UiManager.uiClose(self: Manager, name: string, result: any?): boolean
	local screen = self.screens[name]
	if not screen or not UiLayers.uiLayerClose(self.layers[screen.layer], name) then
		return false
	end
	uiRefresh(self)
	uiFinishClose(self, name, result)
	return true
end

function UiManager.uiToggle(self: Manager, name: string, props: UiComponent.Props?): boolean
	if self:uiIsOpen(name) then
		self:uiClose(name)
		return false
	end
	return self:uiOpen(name, props) ~= nil
end

function UiManager.uiBack(self: Manager): boolean
	local top: UiLayers.Layer? = nil
	for _, layer in self.layers do
		if not UiLayers.uiLayerHasHistory(layer) then
			continue
		end
		if top and top.definition.order >= layer.definition.order then
			continue
		end
		top = layer
	end
	local name = top and UiLayers.uiLayerGetTop(top)
	if not name then
		return false
	end
	return self:uiClose(name)
end

function UiManager.uiIsOpen(self: Manager, name: string): boolean
	local screen = self.screens[name]
	return screen ~= nil and UiLayers.uiLayerIsOpen(self.layers[screen.layer], name)
end

function UiManager.uiIsShown(self: Manager, name: string): boolean
	local screen = self.screens[name]
	return screen ~= nil and screen:uiIsShown()
end

function UiManager.uiGetScreen(self: Manager, name: string): any?
	return self.screens[name]
end

function UiManager.uiDefineState(self: Manager, name: string, screens: { string })
	self.states[name] = table.clone(screens)
end

function UiManager.uiSetState(self: Manager, name: string)
	local wanted = self.states[name]
	assert(wanted, `ui: unknown state {name}`)
	local previous = self.state
	self.state = name

	local keep: { [string]: boolean } = {}
	for _, screenName in wanted do
		keep[screenName] = true
	end
	local closed: { string } = {}
	for _, layer in self.layers do
		for _, screenName in table.clone(layer.open) do
			if keep[screenName] then
				continue
			end
			UiLayers.uiLayerClose(layer, screenName)
			table.insert(closed, screenName)
		end
	end
	local opened: { string } = {}
	for _, screenName in wanted do
		local screen = self.screens[screenName]
		if not screen then
			warn(`ui state {name}: no screen {screenName} registered`)
			continue
		end
		local layer = self.layers[screen.layer]
		if UiLayers.uiLayerIsOpen(layer, screenName) then
			continue
		end
		for _, other in UiLayers.uiLayerOpen(layer, screenName) do
			table.insert(closed, other)
		end
		table.insert(opened, screenName)
	end

	uiRefresh(self)
	for _, screenName in closed do
		uiFinishClose(self, screenName, nil)
	end
	for _, screenName in opened do
		Signal.signalFire(self.opened, screenName)
	end
	if previous ~= name then
		Signal.signalFire(self.stateChanged, name, previous)
	end
end

function UiManager.uiGetState(self: Manager): string?
	return self.state
end

function UiManager.uiHideGroup(self: Manager, group: string, reason: string)
	UiReasons.uiReasonsAdd(self.reasons, group, reason)
	uiRefresh(self)
end

function UiManager.uiShowGroup(self: Manager, group: string, reason: string)
	UiReasons.uiReasonsRemove(self.reasons, group, reason)
	uiRefresh(self)
end

function UiManager.uiIsGroupHidden(self: Manager, group: string): boolean
	return UiReasons.uiReasonsHas(self.reasons, group)
end

function UiManager.uiOn(self: Manager, name: string, event: string, fn: (...any) -> ()): () -> ()
	local screen = self.screens[name]
	assert(screen, `ui: no screen {name} registered`)
	local signal = screen.events[event]
	assert(signal, `ui screen {name}: emits no event {event}`)
	return Signal.signalConnect(signal, fn)
end

function UiManager.uiBindToggle(self: Manager, action: string, name: string)
	self.toggles[action] = name
	uiEnsureAction(self, action)
end

function UiManager.uiIsBlocking(self: Manager): boolean
	return self.blocking
end

function UiManager.uiDestroyManager(self: Manager)
	local input = self.input
	local setBlocking = input and input.setBlocking
	if self.blocking and setBlocking then
		setBlocking(false)
	end
	self.blocking = false
	Destructor.destructorDestroy(self.destructor)
end

return UiManager
