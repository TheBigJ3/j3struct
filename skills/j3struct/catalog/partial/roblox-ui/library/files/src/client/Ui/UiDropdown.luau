--!strict
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Value = require(ReplicatedStorage.Shared.Core.Value)
local UiComponent = require(script.Parent.UiComponent)
local UiList = require(script.Parent.UiList)
local UiPopup = require(script.Parent.UiPopup)
local UiTransition = require(script.Parent.UiTransition)

export type Option = { value: any, label: string }

export type UiDropdownOption = UiComponent.UiComponent & {
	button: GuiButton?,
	label: TextLabel?,

	uiDropdownOptionGetLook: (self: UiDropdownOption) -> Instance,
}

export type UiDropdown = UiComponent.UiComponent & {
	button: GuiButton,
	label: TextLabel?,
	list: GuiObject,
	rows: GuiObject,
	options: UiList.UiList,
	blocker: ImageButton,
	listBlocker: ImageButton,
	current: Value.Value<any>,
	open: boolean,
	restZIndex: number,
	placed: string,

	uiDropdownOpen: (self: UiDropdown) -> (),
	uiDropdownClose: (self: UiDropdown) -> (),
	uiDropdownToggle: (self: UiDropdown) -> (),
	uiDropdownIsOpen: (self: UiDropdown) -> boolean,
}

local BUTTON = "Button"
local LIST = "List"
local OPTION = "Option"
local LABEL = "Label"
local BLOCKER = "Blocker"
local LIST_BLOCKER = "ListBlocker"
local GAP_ATTRIBUTE = "UiDropdownGap"
local ALIGN_ATTRIBUTE = "UiDropdownAlign"
local GAP = 4
local OPEN = { "Open" }
local SELECTED = { "Selected" }
local NONE = {}

local function uiDropdownFindLabel(root: Instance): TextLabel?
	if root:IsA("TextLabel") and root.Name == LABEL then
		return root
	end
	local found = root:FindFirstChild(LABEL, true)
	return if found and found:IsA("TextLabel") then found else nil
end

local function uiDropdownFindButton(root: Instance): GuiButton?
	if root:IsA("GuiButton") then
		return root
	end
	return root:FindFirstChildWhichIsA("GuiButton", true)
end

local UiDropdownOption = setmetatable({}, { __index = UiComponent })
UiDropdownOption.__index = UiDropdownOption
UiDropdownOption.name = "DropdownOption"
UiDropdownOption.transition = UiTransition.NONE
UiDropdownOption.template = function(props: UiComponent.Props): Instance
	return props.master:Clone()
end

local function uiDropdownOptionRender(self: UiDropdownOption)
	local item: Option = self.props.item
	local label = self.label
	if label then
		label.Text = item.label
	end
	local current: Value.Value<any> = self.props.current
	self:uiSetVariantStates(self:uiDropdownOptionGetLook(), if current.current == item.value then SELECTED else NONE)
end

function UiDropdownOption.uiDropdownOptionGetLook(self: UiDropdownOption): Instance
	return self.gui
end

function UiDropdownOption.uiOnCreate(self: UiDropdownOption)
	self.label = uiDropdownFindLabel(self.gui)
	self.button = uiDropdownFindButton(self.gui)
	local button = self.button
	if button then
		self:uiConnect(button.Activated, function()
			local item: Option = self.props.item
			self.props.pick(item.value)
		end)
	end
	self:uiObserve(self.props.current, function()
		uiDropdownOptionRender(self)
	end)
end

function UiDropdownOption.uiOnUpdate(self: UiDropdownOption)
	uiDropdownOptionRender(self)
end

local UiDropdown = setmetatable({}, { __index = UiComponent })
UiDropdown.__index = UiDropdown
UiDropdown.name = "Dropdown"
UiDropdown.emits = { "Select", "Toggle" }
UiDropdown.Option = UiDropdownOption

local function uiDropdownTakeMaster(list: Instance): (Instance, GuiObject)
	local master: Instance? = list:FindFirstChild(OPTION, true)
	local lowest = math.huge
	local drawn: { Instance } = {}
	for _, child in list:GetDescendants() do
		local number = tonumber((string.match(child.Name, `^{OPTION}(%d*)$`)))
		if child.Name ~= OPTION and not number then
			continue
		end
		table.insert(drawn, child)
		if not master and number and number < lowest then
			lowest = number
			master = child
		end
	end
	assert(master, `ui dropdown: {list:GetFullName()} has no {OPTION} to copy`)
	local rows = master.Parent
	assert(rows and rows:IsA("GuiObject"), `ui dropdown: {master:GetFullName()} is not inside a GuiObject`)
	local copy = master:Clone()
	copy.Name = OPTION
	for _, child in drawn do
		child:Destroy()
	end
	return copy, rows
end

local function uiDropdownFindOption(self: UiDropdown, value: any): Option?
	local read: { Option }? = self:uiRead("options")
	local options: { Option } = read or {}
	for _, option in options do
		if option.value == value then
			return option
		end
	end
	return nil
end

local function uiDropdownRenderButton(self: UiDropdown)
	local label = self.label
	if not label then
		return
	end
	local option = uiDropdownFindOption(self, self.current.current)
	label.Text = if option then option.label else ""
end

local function uiDropdownGetRatio(self: UiDropdown): number
	for _, part in { self.list, self.button, self.gui } :: { Instance } do
		if not part:IsA("GuiObject") or part.Size.X.Scale ~= 0 or part.Size.X.Offset <= 0 then
			continue
		end
		return part.AbsoluteSize.X / part.Size.X.Offset
	end
	return 0
end

local function uiDropdownPlace(self: UiDropdown)
	local root = self.gui
	local layer = root:FindFirstAncestorWhichIsA("LayerCollector")
	local ratio = uiDropdownGetRatio(self)
	if not root:IsA("GuiObject") or not layer or not layer:IsA("GuiBase2d") or ratio <= 0 then
		return
	end
	local list = self.list
	local gap = root:GetAttribute(GAP_ATTRIBUTE)
	local align: UiPopup.Align = if root:GetAttribute(ALIGN_ATTRIBUTE) == "Right" then "Right" else "Left"
	local placement = UiPopup.uiPopupPlace(
		self.button.AbsolutePosition,
		self.button.AbsoluteSize,
		list.AbsoluteSize,
		layer.AbsolutePosition,
		layer.AbsoluteSize,
		(if type(gap) == "number" then gap else GAP) * ratio,
		align
	)
	local topLeft = (placement.position - root.AbsolutePosition) / ratio
	local x = math.round(topLeft.X + list.AnchorPoint.X * list.AbsoluteSize.X / ratio)
	local y = math.round(topLeft.Y + list.AnchorPoint.Y * list.AbsoluteSize.Y / ratio)
	local blockerPosition = (layer.AbsolutePosition - root.AbsolutePosition) / ratio
	local blocker = self.blocker
	blocker.Position = UDim2.fromOffset(math.floor(blockerPosition.X), math.floor(blockerPosition.Y))
	blocker.Size = UDim2.fromOffset(math.ceil(layer.AbsoluteSize.X / ratio) + 1, math.ceil(layer.AbsoluteSize.Y / ratio) + 1)
	local listSize = list.AbsoluteSize / ratio
	self.listBlocker.Position = UDim2.fromOffset(math.floor(topLeft.X), math.floor(topLeft.Y))
	self.listBlocker.Size = UDim2.fromOffset(math.ceil(listSize.X) + 1, math.ceil(listSize.Y) + 1)
	local key = `{x},{y}`
	if key == self.placed then
		return
	end
	self.placed = key
	self:uiSetAdjust(list, "Position", function(): UDim2
		return UDim2.fromOffset(x, y)
	end)
end

-- drawn above the dropdown's siblings while open; ZIndex only orders siblings, so the root sits where it should cover them
local function uiDropdownRaise(self: UiDropdown, raised: boolean)
	local root = self.gui
	local parent = root.Parent
	if not root:IsA("GuiObject") or not parent then
		return
	end
	if not raised then
		root.ZIndex = self.restZIndex
		return
	end
	self.restZIndex = root.ZIndex
	local top = root.ZIndex
	for _, sibling in parent:GetChildren() do
		if sibling ~= root and sibling:IsA("GuiObject") then
			top = math.max(top, sibling.ZIndex + 1)
		end
	end
	root.ZIndex = top
end

local function uiDropdownSelectOption(self: UiDropdown)
	local selected: UiDropdownOption? = self.options:uiListGetRow(self.current.current)
	local button = if selected then selected.button else nil
	if button then
		GuiService.SelectedObject = button
	end
end

local function uiDropdownSetOpen(self: UiDropdown, open: boolean)
	if open == self.open then
		return
	end
	self.open = open
	local navigating = GuiService.SelectedObject
	local fromKeys = navigating ~= nil and (navigating == self.button or navigating:IsDescendantOf(self.list))
	self:uiSetVariantStates(self.gui, if open then OPEN else NONE)
	uiDropdownRaise(self, open)
	self.blocker.Visible = open
	self.listBlocker.Visible = open
	if open then
		self.placed = ""
		uiDropdownPlace(self)
	end
	if self.rows ~= self.list then
		self:uiSetVisible(self.list, open)
	end
	self.options:uiSetShown(open)
	if fromKeys and open then
		uiDropdownSelectOption(self)
	elseif fromKeys then
		GuiService.SelectedObject = self.button
	end
	self:uiEmit("Toggle", open)
end

local function uiDropdownPick(self: UiDropdown, value: any)
	uiDropdownSetOpen(self, false)
	if value == self.current.current then
		return
	end
	Value.valueSet(self.current, value)
	uiDropdownRenderButton(self)
	self:uiEmit("Select", value)
end

local function uiDropdownCreateBlocker(self: UiDropdown, name: string, zIndex: number): ImageButton
	local blocker = Instance.new("ImageButton")
	blocker.Name = name
	blocker.BackgroundTransparency = 1
	blocker.Image = ""
	blocker.AutoButtonColor = false
	blocker.Selectable = false
	blocker.Active = true
	blocker.Visible = false
	blocker.ZIndex = zIndex
	blocker.Parent = self.gui
	self:uiAdd(blocker)
	return blocker
end

function UiDropdown.uiOnCreate(self: UiDropdown)
	local button = self:uiFind(BUTTON)
	assert(button:IsA("GuiButton"), `ui {self.name}: {button:GetFullName()} is not a GuiButton`)
	local list = self:uiFind(LIST)
	assert(list:IsA("GuiObject"), `ui {self.name}: {list:GetFullName()} is not a GuiObject`)
	self.button = button
	self.list = list
	self.label = uiDropdownFindLabel(button)
	self.open = false
	self.placed = ""
	self.restZIndex = if self.gui:IsA("GuiObject") then self.gui.ZIndex else 1
	self.current = Value.valueCreate(nil)
	local master, rows = uiDropdownTakeMaster(list)
	self.rows = rows
	self:uiAdd(master)
	list.ZIndex = math.max(list.ZIndex, 3)
	self.blocker = uiDropdownCreateBlocker(self, BLOCKER, list.ZIndex - 2)
	self.listBlocker = uiDropdownCreateBlocker(self, LIST_BLOCKER, list.ZIndex - 1)
	self:uiConnect(self.blocker.Activated, function()
		uiDropdownSetOpen(self, false)
	end)
	self.options = self:uiMount(UiList, rows, {
		row = self.props.optionClass or UiDropdownOption,
		items = self.props.options,
		key = function(option: Option): any
			return option.value
		end,
		rowProps = {
			master = master,
			current = self.current,
			pick = function(value: any)
				uiDropdownPick(self, value)
			end,
		},
	}, false)
	self:uiConnect(button.Activated, function()
		uiDropdownSetOpen(self, not self.open)
	end)
	self:uiBindProp("selected", function(value: any)
		Value.valueSet(self.current, value)
		uiDropdownRenderButton(self)
	end)
	self:uiBindProp("options", function()
		uiDropdownRenderButton(self)
	end)
end

function UiDropdown.uiOnStep(self: UiDropdown)
	if not self.open then
		return
	end
	uiDropdownPlace(self)
end

function UiDropdown.uiOnHide(self: UiDropdown)
	uiDropdownSetOpen(self, false)
end

function UiDropdown.uiDropdownOpen(self: UiDropdown)
	uiDropdownSetOpen(self, true)
end

function UiDropdown.uiDropdownClose(self: UiDropdown)
	uiDropdownSetOpen(self, false)
end

function UiDropdown.uiDropdownToggle(self: UiDropdown)
	uiDropdownSetOpen(self, not self.open)
end

function UiDropdown.uiDropdownIsOpen(self: UiDropdown): boolean
	return self.open
end

return UiDropdown
