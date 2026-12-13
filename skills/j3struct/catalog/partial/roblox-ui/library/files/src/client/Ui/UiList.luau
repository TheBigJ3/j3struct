--!strict
local UiComponent = require(script.Parent.UiComponent)
local UiKeyed = require(script.Parent.UiKeyed)

export type UiList = UiComponent.UiComponent & {
	rows: { [any]: UiComponent.UiComponent },

	uiListGetRow: (self: UiList, key: any) -> any?,
	uiListGetRows: (self: UiList) -> { [any]: any },
}

local UiList = setmetatable({}, { __index = UiComponent })
UiList.__index = UiList
UiList.name = "List"

local function uiListSync(self: UiList)
	local rowClass = self.props.row
	assert(rowClass, `ui list {self.name}: props.row must be a component class`)
	local items: { any } = self:uiRead("items") or {}
	local keyOf: (item: any, index: number) -> any = self.props.key or UiKeyed.uiKeyedGetDefault
	local keys = {}
	for index, item in items do
		keys[index] = keyOf(item, index)
	end

	local diff = UiKeyed.uiKeyedDiff(self.rows, keys)
	for _, key in diff.removed do
		local row = self.rows[key]
		self.rows[key] = nil
		row:uiRemove()
	end

	local shared: UiComponent.Props = self.props.rowProps or {}
	for index, item in items do
		local key = keys[index]
		local props = table.clone(shared)
		props.item, props.index, props.key = item, index, key
		local existing = self.rows[key]
		if existing then
			existing:uiSetProps(props)
		else
			local created: UiComponent.UiComponent = self:uiMount(rowClass, self.gui, props, false)
			self.rows[key] = created
			created:uiShow()
		end
		local gui = self.rows[key].gui
		if gui:IsA("GuiObject") then
			gui.LayoutOrder = index
		end
	end
end

function UiList.uiOnCreate(self: UiList)
	self.rows = {}
	self:uiBindProp("items", function()
		uiListSync(self)
	end)
end

function UiList.uiOnUpdate(self: UiList, props: UiComponent.Props, previous: UiComponent.Props)
	if props.items ~= previous.items then
		return
	end
	if props.key ~= previous.key or props.rowProps ~= previous.rowProps then
		uiListSync(self)
	end
end

function UiList.uiListGetRow(self: UiList, key: any): any?
	return self.rows[key]
end

function UiList.uiListGetRows(self: UiList): { [any]: any }
	return self.rows
end

return UiList
