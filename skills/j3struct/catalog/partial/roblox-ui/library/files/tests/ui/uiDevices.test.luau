local Test = require("../loader")

local UiDevices = Test.load("src/client/Ui/UiDevices")
local check = Test.check

do
	local set = UiDevices.uiDevicesParse("KeyboardMouse, Gamepad")
	check(UiDevices.uiDevicesAllows(set, "KeyboardMouse"), "(1) first device allowed")
	check(UiDevices.uiDevicesAllows(set, "Gamepad"), "(1) second device allowed")
	check(not UiDevices.uiDevicesAllows(set, "Touch"), "(1) unlisted device hidden")
	check(UiDevices.uiDevicesAllows(UiDevices.uiDevicesParse("Touch Gamepad"), "Gamepad"), "(1) spaces alone separate")
end

do
	check(UiDevices.uiDevicesAllows(UiDevices.uiDevicesParse("Touch"), nil), "(2) nil device allows everything")
	check(not UiDevices.uiDevicesAllows(UiDevices.uiDevicesParse(""), "Touch"), "(2) an empty list shows nowhere")
end

do
	local paths = UiDevices.uiDevicesGetTemplatePaths("MainMenu", "Touch")
	print(`(3) Touch looks in {table.concat(paths, ", ")}`)
	check(paths[1] == "Touch.MainMenu" and paths[2] == "MainMenu" and #paths == 2, "(3) device folder, then shared")
	local nested = UiDevices.uiDevicesGetTemplatePaths("Menus.Settings", "Gamepad")
	check(nested[1] == "Gamepad.Menus.Settings", "(3) nested template paths keep their folders")
	local plain = UiDevices.uiDevicesGetTemplatePaths("Crosshair", nil)
	check(#plain == 1 and plain[1] == "Crosshair", "(3) no device, only the shared template")
end

do
	local presets = {
		Default = { buttonScale = 1, hintKey = true },
		Gamepad = { buttonScale = 1.5 },
		Touch = { buttonScale = 1.2, hintKey = false },
	}
	local gamepad = UiDevices.uiDevicesGetPreset(presets, "Gamepad", "buttonScale")
	print(`(4) buttonScale: Gamepad {gamepad}, Touch {UiDevices.uiDevicesGetPreset(presets, "Touch", "buttonScale")}`)
	check(gamepad == 1.5, "(4) a device's own value wins")
	check(UiDevices.uiDevicesGetPreset(presets, "KeyboardMouse", "buttonScale") == 1, "(4) a device without a table uses Default")
	check(UiDevices.uiDevicesGetPreset(presets, "Gamepad", "hintKey") == true, "(4) a key the device leaves out uses Default")
	check(UiDevices.uiDevicesGetPreset(presets, "Touch", "hintKey") == false, "(4) false is a value, not a missing key")
	check(UiDevices.uiDevicesGetPreset(presets, nil, "buttonScale") == 1, "(4) no device uses Default")
	check(UiDevices.uiDevicesGetPreset(presets, "Gamepad", "missing") == nil, "(4) a key nowhere is nil")
	check(UiDevices.uiDevicesGetPreset({ Touch = { gap = 4 } }, "Gamepad", "gap") == nil, "(4) no Default table is nil")
end

Test.finish()
