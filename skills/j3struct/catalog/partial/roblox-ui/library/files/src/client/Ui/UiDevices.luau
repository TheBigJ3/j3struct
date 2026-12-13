--!strict
export type DeviceSet = { [string]: true }

export type Presets = { [string]: { [string]: any } }

local DEFAULT_PRESET = "Default"

local UiDevices = {}

function UiDevices.uiDevicesParse(text: string): DeviceSet
	local set: DeviceSet = {}
	for name in string.gmatch(text, "[^,%s]+") do
		set[name] = true
	end
	return set
end

function UiDevices.uiDevicesAllows(set: DeviceSet, device: string?): boolean
	return device == nil or set[device] == true
end

function UiDevices.uiDevicesGetTemplatePaths(template: string, device: string?): { string }
	if not device then
		return { template }
	end
	return { `{device}.{template}`, template }
end

function UiDevices.uiDevicesGetPreset(presets: Presets, device: string?, key: string): any
	local own = if device then presets[device] else nil
	if own and own[key] ~= nil then
		return own[key]
	end
	local shared = presets[DEFAULT_PRESET]
	return if shared then shared[key] else nil
end

return UiDevices
