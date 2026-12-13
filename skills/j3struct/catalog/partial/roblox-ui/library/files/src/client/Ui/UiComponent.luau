--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Destructor = require(ReplicatedStorage.Shared.Core.Destructor)
local Signal = require(ReplicatedStorage.Shared.Core.Signal)
local Spring = require(ReplicatedStorage.Shared.Core.Spring)
local StateMachine = require(ReplicatedStorage.Shared.Core.StateMachine)
local Value = require(ReplicatedStorage.Shared.Core.Value)
local UiDevices = require(script.Parent.UiDevices)
local UiFade = require(script.Parent.UiFade)
local UiTheme = require(script.Parent.UiTheme)
local UiTransition = require(script.Parent.UiTransition)
local UiVariants = require(script.Parent.UiVariants)

export type Props = { [string]: any }

export type Template = string | Instance | (props: Props) -> Instance

export type Context = {
	templates: Instance?,
	theme: UiTheme.Theme,
	services: any,
	device: Value.Value<string>?,
}

export type Options = {
	context: Context,
	props: Props?,
	gui: Instance?,
	ownsGui: boolean?,
	parent: Instance?,
	owner: UiComponent?,
	startShown: boolean?,
	events: { [string]: Signal.Signal }?,
	fields: { [string]: any }?,
}

type PresetBinding = {
	key: string,
	fn: (value: any) -> (),
	value: any,
}

type PropBinding = {
	kind: "Value" | "Signal",
	fn: (...any) -> (),
	disconnect: (() -> ())?,
}

export type UiComponent = {
	name: string,
	gui: Instance,
	props: Props,
	context: Context,
	theme: UiTheme.Theme,
	services: any,
	owner: UiComponent?,
	children: { UiComponent },
	events: { [string]: Signal.Signal },
	machine: StateMachine.StateMachine,
	visibility: Spring.Spring<number>,
	transition: UiTransition.Transition,
	transitionState: any,
	alpha: number,
	parentAlpha: number,
	fadingGuis: { [Instance]: boolean },
	propBindings: { [string]: { PropBinding } },
	ownsGui: boolean,
	templateSource: Instance?,
	deviceGuis: { [GuiObject]: UiDevices.DeviceSet },
	presetBindings: { PresetBinding },
	variants: UiVariants.Variants?,
	fades: { UiFade.Fade },
	breakpoint: string?,
	removing: boolean,
	destroyed: boolean,
	destructor: Destructor.Destructor,

	template: Template?,
	showTime: number?,
	hideTime: number?,
	startShown: boolean?,
	emits: { string }?,
	presets: UiDevices.Presets?,

	uiFind: (self: UiComponent, path: string) -> Instance,
	uiFindOptional: (self: UiComponent, path: string) -> Instance?,
	uiSetProps: (self: UiComponent, partial: Props) -> (),
	uiRead: (self: UiComponent, key: string) -> any,
	uiBindProp: (self: UiComponent, key: string, fn: (value: any) -> ()) -> (),
	uiConnectProp: (self: UiComponent, key: string, fn: (...any) -> ()) -> (),
	uiObserve: (self: UiComponent, value: Value.Value<any>, fn: (any) -> ()) -> (),
	uiConnect: (self: UiComponent, signal: Signal.Signal | RBXScriptSignal, fn: (...any) -> ()) -> (),
	uiAdd: (self: UiComponent, item: any) -> any,
	uiEmit: (self: UiComponent, event: string, ...any) -> (),
	uiMount: (self: UiComponent, class: any, slot: (string | Instance)?, props: Props?, startShown: boolean?) -> any,
	uiMountOptional: (self: UiComponent, class: any, path: string, props: Props?) -> any?,
	uiShow: (self: UiComponent) -> (),
	uiHide: (self: UiComponent) -> (),
	uiSetShown: (self: UiComponent, shown: boolean) -> (),
	uiIsShown: (self: UiComponent) -> boolean,
	uiIsHidden: (self: UiComponent) -> boolean,
	uiIsOnScreen: (self: UiComponent) -> boolean,
	uiRemove: (self: UiComponent) -> (),
	uiGetDevice: (self: UiComponent) -> string?,
	uiGetPreset: (self: UiComponent, key: string) -> any,
	uiBindPreset: (self: UiComponent, key: string, fn: (value: any) -> ()) -> (),
	uiApplyDevice: (self: UiComponent, device: string, previous: string) -> (),
	uiGetBreakpoint: (self: UiComponent) -> string?,
	uiApplyBreakpoint: (self: UiComponent, breakpoint: string, previous: string?) -> (),
	uiSetBase: (self: UiComponent, instance: Instance, property: string, value: any) -> (),
	uiSetVisible: (self: UiComponent, instance: Instance, visible: boolean) -> (),
	uiSetAdjust: (self: UiComponent, instance: Instance, property: string, adjust: UiVariants.Adjust?, key: string?) -> (),
	uiSetVariantStates: (self: UiComponent, instance: Instance, states: { string }) -> (),
	uiWriteVariant: (self: UiComponent, instance: Instance, property: string, value: any) -> (),
	uiCreateFade: (self: UiComponent, root: Instance, stop: ((instance: Instance) -> boolean)?, skip: ((instance: Instance, property: string) -> boolean)?) -> UiFade.Fade,
	uiIsTemplateStale: (self: UiComponent) -> boolean,
	uiRunHidden: (self: UiComponent) -> (),
	uiStep: (self: UiComponent, dt: number, parentAlpha: number) -> (),
	uiDestroy: (self: UiComponent) -> (),

	uiOnCreate: (self: UiComponent, props: Props) -> (),
	uiOnUpdate: (self: UiComponent, props: Props, previous: Props) -> (),
	uiOnShow: (self: UiComponent) -> (),
	uiOnHide: (self: UiComponent) -> (),
	uiOnHidden: (self: UiComponent) -> (),
	uiOnStep: (self: UiComponent, dt: number, alpha: number) -> (),
	uiOnDevice: (self: UiComponent, device: string, previous: string) -> (),
	uiOnBreakpoint: (self: UiComponent, breakpoint: string, previous: string?) -> (),
	uiOnFit: (self: UiComponent, room: Vector2?, element: GuiObject) -> Vector2?,
	uiOnDestroy: (self: UiComponent) -> (),
}

local SETTLE = 4.74
local DEVICES_ATTRIBUTE = "UiDevices"

local UiComponent = {}
UiComponent.__index = UiComponent
UiComponent.name = "Component"
UiComponent.transition = UiTransition.NONE

local function uiIsSignal(value: any): boolean
	return type(value) == "table" and type(value.listeners) == "table"
end

local function uiIsValue(value: any): boolean
	return type(value) == "table" and uiIsSignal(value.changed)
end

local function uiSetGuiVisible(gui: Instance, visible: boolean)
	if gui:IsA("LayerCollector") then
		gui.Enabled = visible
	elseif gui:IsA("GuiObject") then
		gui.Visible = visible
	end
end

local function uiCollectDeviceGuis(gui: Instance): { [GuiObject]: UiDevices.DeviceSet }
	local found: { [GuiObject]: UiDevices.DeviceSet } = {}
	for _, descendant in gui:GetDescendants() do
		local devices = descendant:GetAttribute(DEVICES_ATTRIBUTE)
		if type(devices) == "string" and descendant:IsA("GuiObject") then
			found[descendant] = UiDevices.uiDevicesParse(devices)
		end
	end
	return found
end

local function uiApplyDeviceGuis(self: UiComponent, device: string?)
	for gui, devices in self.deviceGuis do
		gui.Visible = UiDevices.uiDevicesAllows(devices, device)
	end
end

local function uiFadeVariantWrite(self: UiComponent, instance: Instance, property: string, value: any)
	for _, fade in self.fades do
		if UiFade.uiFadeTracks(fade, instance, property) then
			UiFade.uiFadeSetBase(fade, instance, property, value)
		end
	end
	for _, child in self.children do
		uiFadeVariantWrite(child, instance, property, value)
	end
end

local function uiWriteVariant(self: UiComponent, instance: Instance, property: string, value: any)
	UiVariants.uiVariantsSetProperty(instance, property, value)
	if type(value) ~= "number" then
		return
	end
	-- an ancestor's fade can track this instance too (a screen fading a whole module), so the write reaches every fade in the tree
	local root = self
	while root.owner do
		root = root.owner
	end
	uiFadeVariantWrite(root, instance, property, value)
end

local function uiApplyVariants(self: UiComponent)
	local variants = self.variants
	if not variants then
		return
	end
	local active: { string } = {}
	local device = self:uiGetDevice()
	if device then
		table.insert(active, device)
	end
	local breakpoint = self:uiGetBreakpoint()
	if breakpoint then
		table.insert(active, breakpoint)
	end
	UiVariants.uiVariantsApply(variants, active)
end

local function uiApplyTransition(self: UiComponent)
	local raw = Spring.springGetPosition(self.visibility)
	self.alpha = math.clamp(raw, 0, 1) * self.parentAlpha
	self.transition.apply(self.transitionState, self.alpha, raw)
end

local function uiRefreshTransition(self: UiComponent)
	local refresh = self.transition.refresh
	if refresh and self.transitionState ~= nil then
		refresh(self.transitionState)
	end
end

local function uiMarkFading(owner: UiComponent, gui: Instance, fading: boolean)
	local current: UiComponent? = owner
	while current do
		local guis: { [Instance]: boolean? } = current.fadingGuis
		guis[gui] = if fading then true else nil
		uiRefreshTransition(current)
		if current.transition.fades then
			return
		end
		current = current.owner
	end
end

local function uiCreateMachine(self: UiComponent, startShown: boolean): StateMachine.StateMachine
	local showTime = self.showTime or UiTheme.uiThemeGetTime(self.theme, "normal")
	local hideTime = self.hideTime or showTime
	return StateMachine.stateCreate({
		initial = if startShown then "Shown" else "Hidden",
		states = {
			Hidden = {
				onEnter = function()
					uiSetGuiVisible(self.gui, false)
					self:uiRunHidden()
				end,
			},
			Showing = {
				timeout = showTime,
				timeoutTo = "Shown",
				onEnter = function()
					Spring.springSetSpeed(self.visibility, SETTLE / math.max(showTime, 0.01))
					Spring.springSetTarget(self.visibility, 1)
					-- the first visible frame must already be faded out, or the screen flashes at full opacity
					if self.transitionState ~= nil then
						uiApplyTransition(self)
					end
					uiSetGuiVisible(self.gui, true)
					self:uiOnShow()
				end,
			},
			Shown = {},
			Hiding = {
				timeout = hideTime,
				timeoutTo = "Hidden",
				onEnter = function()
					Spring.springSetSpeed(self.visibility, SETTLE / math.max(hideTime, 0.01))
					Spring.springSetTarget(self.visibility, 0)
					self:uiOnHide()
				end,
			},
		},
		transitions = {
			show = { from = { "Hidden", "Hiding" }, to = "Showing" },
			hide = { from = { "Showing", "Shown" }, to = "Hiding" },
		},
	})
end

local function uiAttachBinding(self: UiComponent, key: string, binding: PropBinding)
	local disconnect = binding.disconnect
	if disconnect then
		disconnect()
		binding.disconnect = nil
	end
	local value = self.props[key]
	if binding.kind == "Signal" then
		if uiIsSignal(value) then
			binding.disconnect = Signal.signalConnect(value, binding.fn)
		end
		return
	end
	if uiIsValue(value) then
		binding.disconnect = Value.valueObserve(value, binding.fn)
		return
	end
	binding.fn(value)
end

local function uiAddBinding(self: UiComponent, key: string, binding: PropBinding)
	local list = self.propBindings[key]
	if not list then
		list = {}
		self.propBindings[key] = list
	end
	table.insert(list, binding)
	uiAttachBinding(self, key, binding)
end

local function uiReleaseBindings(self: UiComponent)
	for _, list in self.propBindings do
		for _, binding in list do
			local disconnect = binding.disconnect
			if disconnect then
				disconnect()
			end
		end
	end
	self.propBindings = {}
end

function UiComponent.uiFindPath(root: Instance, path: string): Instance?
	local current: Instance? = root
	for name in string.gmatch(path, "[^%.]+") do
		if not current then
			return nil
		end
		current = current:FindFirstChild(name)
	end
	return current
end

function UiComponent.uiFindTemplate(class: any, context: Context): Instance?
	local template = class.template
	if typeof(template) == "Instance" then
		return template
	end
	local templates = context.templates
	if type(template) ~= "string" or not templates then
		return nil
	end
	local device = context.device
	for _, path in UiDevices.uiDevicesGetTemplatePaths(template, if device then device.current else nil) do
		local found = UiComponent.uiFindPath(templates, path)
		if found then
			return found
		end
	end
	return nil
end

function UiComponent.uiCloneTemplate(class: any, props: Props, context: Context): Instance
	local template = class.template
	if type(template) == "function" then
		return template(props)
	end
	local found = UiComponent.uiFindTemplate(class, context)
	if found then
		return found:Clone()
	end
	if type(template) == "string" then
		local templates = context.templates
		warn(`ui: {class.name} has no template {template} in {if templates then templates:GetFullName() else "(no template folder)"}`)
	end
	local placeholder = Instance.new("Frame")
	placeholder.BackgroundTransparency = 1
	placeholder.Size = UDim2.fromScale(1, 1)
	return placeholder
end

function UiComponent.uiCreate(class: any, options: Options): any
	local context = options.context
	local owner = options.owner
	local props = table.clone(options.props or {})
	local gui = options.gui
	local ownsGui = options.ownsGui == true
	if not gui then
		gui = UiComponent.uiCloneTemplate(class, props, context)
		ownsGui = true
	end
	assert(gui, "ui: component has no gui")
	local startShown = if options.startShown ~= nil then options.startShown elseif class.startShown ~= nil then class.startShown else owner ~= nil
	local transition: UiTransition.Transition = class.transition

	local self: { [string]: any } = if options.fields then options.fields else {}
	self.name = class.name
	self.gui = gui
	self.props = props
	self.context = context
	self.theme = context.theme
	self.services = context.services
	self.owner = owner
	self.children = {}
	self.events = {}
	self.visibility = Spring.springCreate(if startShown then 1 else 0, 1, transition.damping)
	self.transition = transition
	self.transitionState = nil
	self.alpha = if startShown then 1 else 0
	self.parentAlpha = 1
	self.fadingGuis = {}
	self.propBindings = {}
	self.ownsGui = ownsGui
	self.templateSource = UiComponent.uiFindTemplate(class, context)
	self.deviceGuis = if ownsGui then uiCollectDeviceGuis(gui) else {}
	self.presetBindings = {}
	self.variants = nil
	self.fades = {}
	self.breakpoint = nil
	self.removing = false
	self.destroyed = false
	self.destructor = Destructor.destructorCreate()
	setmetatable(self, class)
	local component: UiComponent = self :: any

	component.machine = uiCreateMachine(component, startShown)
	uiSetGuiVisible(gui, startShown)
	if ownsGui then
		UiTheme.uiThemeApply(gui, context.theme)
		local variants = UiVariants.uiVariantsCreate(gui)
		variants.write = function(instance: Instance, property: string, value: any)
			uiWriteVariant(component, instance, property, value)
		end
		component.variants = variants
		Destructor.destructorAdd(component.destructor, function()
			UiVariants.uiVariantsDestroy(variants)
		end)
		Destructor.destructorAdd(component.destructor, gui)
	elseif gui:GetAttribute(DEVICES_ATTRIBUTE) ~= nil then
		warn(`ui {class.name}: {gui:GetFullName()} is a component root, so its {DEVICES_ATTRIBUTE} is ignored`)
	end
	uiApplyDeviceGuis(component, component:uiGetDevice())
	uiApplyVariants(component)
	Destructor.destructorAdd(component.destructor, function()
		uiReleaseBindings(component)
	end)
	local events = options.events
	if events then
		component.events = events
	end
	for _, event in class.emits or {} do
		if not component.events[event] then
			component.events[event] = Signal.signalCreate()
		end
	end
	if owner then
		table.insert(owner.children, component)
	end

	component:uiOnCreate(component.props)

	component.transitionState = transition.capture(gui, function(instance: Instance): boolean
		return component.fadingGuis[instance] == true
	end)
	local release = transition.release
	if release then
		Destructor.destructorAdd(component.destructor, function()
			release(component.transitionState)
		end)
	end
	if owner and transition.fades then
		uiMarkFading(owner, gui, true)
	end
	if ownsGui and options.parent then
		gui.Parent = options.parent
	end
	return component
end

function UiComponent.uiFind(self: UiComponent, path: string): Instance
	local found = UiComponent.uiFindPath(self.gui, path)
	assert(found, `ui {self.name}: template is missing {path}`)
	return found
end

function UiComponent.uiFindOptional(self: UiComponent, path: string): Instance?
	return UiComponent.uiFindPath(self.gui, path)
end

function UiComponent.uiSetProps(self: UiComponent, partial: Props)
	local previous = self.props
	local props = table.clone(previous)
	for key, value in partial do
		props[key] = value
	end
	self.props = props
	for key, list in self.propBindings do
		if props[key] == previous[key] then
			continue
		end
		for _, binding in list do
			uiAttachBinding(self, key, binding)
		end
	end
	self:uiOnUpdate(props, previous)
end

function UiComponent.uiRead(self: UiComponent, key: string): any
	local value = self.props[key]
	if uiIsValue(value) then
		return value.current
	end
	return value
end

function UiComponent.uiBindProp(self: UiComponent, key: string, fn: (value: any) -> ())
	uiAddBinding(self, key, { kind = "Value", fn = fn, disconnect = nil })
end

function UiComponent.uiConnectProp(self: UiComponent, key: string, fn: (...any) -> ())
	uiAddBinding(self, key, { kind = "Signal", fn = fn, disconnect = nil })
end

function UiComponent.uiObserve(self: UiComponent, value: Value.Value<any>, fn: (any) -> ())
	Destructor.destructorAdd(self.destructor, Value.valueObserve(value, fn))
end

function UiComponent.uiConnect(self: UiComponent, signal: Signal.Signal | RBXScriptSignal, fn: (...any) -> ())
	if typeof(signal) == "RBXScriptSignal" then
		Destructor.destructorAdd(self.destructor, signal:Connect(fn))
		return
	end
	Destructor.destructorAdd(self.destructor, Signal.signalConnect(signal :: Signal.Signal, fn))
end

function UiComponent.uiAdd(self: UiComponent, item: any): any
	return Destructor.destructorAdd(self.destructor, item)
end

function UiComponent.uiEmit(self: UiComponent, event: string, ...: any)
	local signal = self.events[event]
	assert(signal, `ui {self.name}: emits no event {event} (add it to the class's emits)`)
	Signal.signalFire(signal, ...)
end

function UiComponent.uiMount(self: UiComponent, class: any, slot: (string | Instance)?, props: Props?, startShown: boolean?): any
	local target: Instance = self.gui
	if typeof(slot) == "Instance" then
		target = slot
	elseif type(slot) == "string" then
		target = self:uiFind(slot)
	end
	local adopt = class.template == nil
	return UiComponent.uiCreate(class, {
		context = self.context,
		props = props,
		gui = if adopt then target else nil,
		parent = if adopt then nil else target,
		owner = self,
		startShown = startShown,
	})
end

function UiComponent.uiMountOptional(self: UiComponent, class: any, path: string, props: Props?): any?
	local slot = self:uiFindOptional(path)
	if not slot then
		return nil
	end
	return self:uiMount(class, slot, props)
end

function UiComponent.uiShow(self: UiComponent)
	StateMachine.stateFireInput(self.machine, "show")
end

function UiComponent.uiHide(self: UiComponent)
	StateMachine.stateFireInput(self.machine, "hide")
end

function UiComponent.uiSetShown(self: UiComponent, shown: boolean)
	if shown then
		self:uiShow()
	else
		self:uiHide()
	end
end

function UiComponent.uiIsShown(self: UiComponent): boolean
	local state = StateMachine.stateGet(self.machine)
	return state == "Showing" or state == "Shown"
end

function UiComponent.uiIsHidden(self: UiComponent): boolean
	return StateMachine.stateGet(self.machine) == "Hidden"
end

function UiComponent.uiIsOnScreen(self: UiComponent): boolean
	local current: UiComponent? = self
	while current do
		if current:uiIsHidden() then
			return false
		end
		current = current.owner
	end
	return true
end

function UiComponent.uiRemove(self: UiComponent)
	if self.destroyed then
		return
	end
	if not self:uiIsOnScreen() then
		self:uiDestroy()
		return
	end
	self.removing = true
	self:uiHide()
end

function UiComponent.uiGetDevice(self: UiComponent): string?
	local device = self.context.device
	return if device then device.current else nil
end

function UiComponent.uiGetPreset(self: UiComponent, key: string): any
	local presets = self.presets
	local device = self:uiGetDevice()
	local value = if presets then UiDevices.uiDevicesGetPreset(presets, device, key) else nil
	if value == nil then
		error(`ui {self.name}: no preset {key} for {device or "Default"} (add it to the class's presets, or to presets.Default)`)
	end
	return value
end

function UiComponent.uiBindPreset(self: UiComponent, key: string, fn: (value: any) -> ())
	local value = self:uiGetPreset(key)
	table.insert(self.presetBindings, { key = key, fn = fn, value = value })
	fn(value)
end

function UiComponent.uiApplyDevice(self: UiComponent, device: string, previous: string)
	uiApplyDeviceGuis(self, device)
	uiApplyVariants(self)
	for _, binding in self.presetBindings do
		local value = self:uiGetPreset(binding.key)
		if value == binding.value then
			continue
		end
		binding.value = value
		binding.fn(value)
	end
	self:uiOnDevice(device, previous)
	for _, child in table.clone(self.children) do
		child:uiApplyDevice(device, previous)
	end
end

function UiComponent.uiGetBreakpoint(self: UiComponent): string?
	local current: UiComponent? = self
	while current do
		if current.breakpoint then
			return current.breakpoint
		end
		current = current.owner
	end
	return nil
end

function UiComponent.uiApplyBreakpoint(self: UiComponent, breakpoint: string, previous: string?)
	uiApplyVariants(self)
	self:uiOnBreakpoint(breakpoint, previous)
	for _, child in table.clone(self.children) do
		child:uiApplyBreakpoint(breakpoint, previous)
	end
end

function UiComponent.uiSetBase(self: UiComponent, instance: Instance, property: string, value: any)
	local current: UiComponent? = self
	while current do
		local variants = current.variants
		if variants and variants.byInstance[instance] then
			UiVariants.uiVariantsSetBase(variants, instance, property, value)
			return
		end
		current = current.owner
	end
	UiVariants.uiVariantsSetProperty(instance, property, value)
end

function UiComponent.uiSetVisible(self: UiComponent, instance: Instance, visible: boolean)
	self:uiSetBase(instance, "Visible", visible)
end

function UiComponent.uiSetAdjust(self: UiComponent, instance: Instance, property: string, adjust: UiVariants.Adjust?, key: string?)
	local current: UiComponent? = self
	local nearest: UiVariants.Variants? = nil
	while current do
		local variants = current.variants
		if variants and variants.byInstance[instance] then
			UiVariants.uiVariantsSetAdjust(variants, instance, property, adjust, key)
			return
		end
		if variants and not nearest and (instance == current.gui or instance:IsDescendantOf(current.gui)) then
			nearest = variants
		end
		current = current.owner
	end
	if nearest then
		UiVariants.uiVariantsSetAdjust(nearest, instance, property, adjust, key)
	end
end

function UiComponent.uiSetVariantStates(self: UiComponent, instance: Instance, states: { string })
	local current: UiComponent? = self
	while current do
		local variants = current.variants
		if variants and (instance == current.gui or instance:IsDescendantOf(current.gui)) then
			UiVariants.uiVariantsSetLocal(variants, instance, states)
			return
		end
		current = current.owner
	end
end

function UiComponent.uiWriteVariant(self: UiComponent, instance: Instance, property: string, value: any)
	uiWriteVariant(self, instance, property, value)
end

function UiComponent.uiCreateFade(self: UiComponent, root: Instance, stop: ((instance: Instance) -> boolean)?, skip: ((instance: Instance, property: string) -> boolean)?): UiFade.Fade
	local fade = UiFade.uiFadeCreate(root, stop, skip)
	table.insert(self.fades, fade)
	self:uiAdd(function()
		UiFade.uiFadeDestroy(fade)
		local index = table.find(self.fades, fade)
		if index then
			table.remove(self.fades, index)
		end
	end)
	return fade
end

function UiComponent.uiRunHidden(self: UiComponent)
	self:uiOnHidden()
	for _, child in table.clone(self.children) do
		if child:uiIsHidden() then
			continue
		end
		child:uiRunHidden()
	end
end

function UiComponent.uiIsTemplateStale(self: UiComponent): boolean
	if type(self.template) == "string" and UiComponent.uiFindTemplate(self, self.context) ~= self.templateSource then
		return true
	end
	for _, child in self.children do
		if child:uiIsTemplateStale() then
			return true
		end
	end
	return false
end

function UiComponent.uiStep(self: UiComponent, dt: number, parentAlpha: number)
	StateMachine.stateStep(self.machine)
	if self:uiIsHidden() then
		self.alpha = 0
		if self.removing then
			self:uiDestroy()
		end
		return
	end
	self.parentAlpha = parentAlpha
	uiApplyTransition(self)
	self:uiOnStep(dt, self.alpha)
	for _, child in table.clone(self.children) do
		child:uiStep(dt, self.alpha)
	end
end

function UiComponent.uiDestroy(self: UiComponent)
	if self.destroyed then
		return
	end
	self.destroyed = true
	self:uiOnDestroy()
	for _, child in table.clone(self.children) do
		child:uiDestroy()
	end
	local owner = self.owner
	if owner then
		local index = table.find(owner.children, self)
		if index then
			table.remove(owner.children, index)
		end
		if owner.fadingGuis[self.gui] then
			uiMarkFading(owner, self.gui, false)
		end
	end
	Destructor.destructorDestroy(self.destructor)
end

function UiComponent.uiOnCreate(_self: UiComponent, _props: Props) end

function UiComponent.uiOnUpdate(_self: UiComponent, _props: Props, _previous: Props) end

function UiComponent.uiOnShow(_self: UiComponent) end

function UiComponent.uiOnHide(_self: UiComponent) end

function UiComponent.uiOnHidden(_self: UiComponent) end

function UiComponent.uiOnStep(_self: UiComponent, _dt: number, _alpha: number) end

function UiComponent.uiOnDevice(_self: UiComponent, _device: string, _previous: string) end

function UiComponent.uiOnBreakpoint(_self: UiComponent, _breakpoint: string, _previous: string?) end

function UiComponent.uiOnFit(_self: UiComponent, _room: Vector2?, _element: GuiObject): Vector2?
	return nil
end

function UiComponent.uiOnDestroy(_self: UiComponent) end

return UiComponent
