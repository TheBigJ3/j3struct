local Test = require("../loader")

local UiLayers = Test.load("src/client/Ui/UiLayers")
local check = Test.check

local function layerOf(mode)
	return UiLayers.uiLayerCreate(mode, { order = 0, mode = mode })
end

do
	local layer = layerOf("Free")
	UiLayers.uiLayerOpen(layer, "Crosshair")
	UiLayers.uiLayerOpen(layer, "Ammo")
	UiLayers.uiLayerOpen(layer, "Crosshair")
	print(`(1) free: open {table.concat(layer.open, ", ")}`)
	check(#layer.open == 2, "(1) opening twice does not duplicate")
	check(UiLayers.uiLayerIsDisplayed(layer, "Crosshair") and UiLayers.uiLayerIsDisplayed(layer, "Ammo"), "(1) every open screen is displayed")
	check(not UiLayers.uiLayerHasHistory(layer), "(1) a free layer has no back history")
end

do
	local layer = layerOf("Stack")
	UiLayers.uiLayerOpen(layer, "Shop")
	UiLayers.uiLayerOpen(layer, "Inventory")
	print(`(2) stack: open {table.concat(layer.open, ", ")}`)
	check(UiLayers.uiLayerIsDisplayed(layer, "Inventory"), "(2) the newest screen is displayed")
	check(not UiLayers.uiLayerIsDisplayed(layer, "Shop"), "(2) the screen under it is not")
	check(UiLayers.uiLayerIsOpen(layer, "Shop"), "(2) but it stays open underneath")
	UiLayers.uiLayerClose(layer, "Inventory")
	check(UiLayers.uiLayerIsDisplayed(layer, "Shop"), "(2) closing the top shows the one under it again")
	UiLayers.uiLayerOpen(layer, "Inventory")
	UiLayers.uiLayerOpen(layer, "Shop")
	print(`(2) reopened Shop: open {table.concat(layer.open, ", ")}`)
	check(UiLayers.uiLayerGetTop(layer) == "Shop" and #layer.open == 2, "(2) reopening a buried screen moves it to the top")
end

do
	local layer = layerOf("Single")
	UiLayers.uiLayerOpen(layer, "Map")
	local replaced = UiLayers.uiLayerOpen(layer, "Settings")
	print(`(3) single: replaced {table.concat(replaced, ", ")}`)
	check(#replaced == 1 and replaced[1] == "Map", "(3) opening reports the screen it replaced")
	check(not UiLayers.uiLayerIsOpen(layer, "Map"), "(3) the replaced screen is closed")
end

do
	local layer = layerOf("Overlay")
	UiLayers.uiLayerOpen(layer, "Confirm")
	UiLayers.uiLayerOpen(layer, "Error")
	check(UiLayers.uiLayerIsDisplayed(layer, "Confirm") and UiLayers.uiLayerIsDisplayed(layer, "Error"), "(4) both overlays are displayed")
	check(UiLayers.uiLayerHasFocus(layer, "Error") and not UiLayers.uiLayerHasFocus(layer, "Confirm"), "(4) only the newest has focus")
	print(`(4) ranks: Confirm {UiLayers.uiLayerGetRank(layer, "Confirm")}, Error {UiLayers.uiLayerGetRank(layer, "Error")}`)
	check(UiLayers.uiLayerGetRank(layer, "Error") > UiLayers.uiLayerGetRank(layer, "Confirm"), "(4) the newest draws on top")
	local cleared = UiLayers.uiLayerClear(layer)
	check(#cleared == 2 and #layer.open == 0, "(4) clearing closes and reports everything")
end

Test.finish()
