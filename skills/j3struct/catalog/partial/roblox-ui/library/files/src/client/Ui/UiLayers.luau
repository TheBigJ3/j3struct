--!strict
export type Mode = "Free" | "Single" | "Stack" | "Overlay"

export type Definition = {
	order: number,
	mode: Mode,
	blocking: boolean?,
}

export type Layer = {
	name: string,
	definition: Definition,
	open: { string },
}

local UiLayers = {}

UiLayers.DEFAULT_LAYERS = {
	Hud = { order = 0, mode = "Free" },
	Menu = { order = 100, mode = "Stack", blocking = true },
	Modal = { order = 200, mode = "Overlay", blocking = true },
	Toast = { order = 300, mode = "Free" },
} :: { [string]: Definition }

function UiLayers.uiLayerCreate(name: string, definition: Definition): Layer
	return { name = name, definition = definition, open = {} }
end

function UiLayers.uiLayerOpen(layer: Layer, name: string): { string }
	local index = table.find(layer.open, name)
	if layer.definition.mode == "Free" then
		if not index then
			table.insert(layer.open, name)
		end
		return {}
	end
	if index then
		table.remove(layer.open, index)
	end
	local replaced: { string } = {}
	if layer.definition.mode == "Single" then
		replaced = layer.open
		layer.open = {}
	end
	table.insert(layer.open, name)
	return replaced
end

function UiLayers.uiLayerClose(layer: Layer, name: string): boolean
	local index = table.find(layer.open, name)
	if not index then
		return false
	end
	table.remove(layer.open, index)
	return true
end

function UiLayers.uiLayerClear(layer: Layer): { string }
	local closed = layer.open
	layer.open = {}
	return closed
end

function UiLayers.uiLayerGetTop(layer: Layer): string?
	return layer.open[#layer.open]
end

function UiLayers.uiLayerIsOpen(layer: Layer, name: string): boolean
	return table.find(layer.open, name) ~= nil
end

function UiLayers.uiLayerIsDisplayed(layer: Layer, name: string): boolean
	local mode = layer.definition.mode
	if mode == "Free" or mode == "Overlay" then
		return UiLayers.uiLayerIsOpen(layer, name)
	end
	return UiLayers.uiLayerGetTop(layer) == name
end

function UiLayers.uiLayerHasFocus(layer: Layer, name: string): boolean
	if layer.definition.mode == "Free" then
		return UiLayers.uiLayerIsOpen(layer, name)
	end
	return UiLayers.uiLayerGetTop(layer) == name
end

function UiLayers.uiLayerGetRank(layer: Layer, name: string): number
	return table.find(layer.open, name) or 0
end

function UiLayers.uiLayerHasHistory(layer: Layer): boolean
	return layer.definition.mode ~= "Free" and #layer.open > 0
end

return UiLayers
