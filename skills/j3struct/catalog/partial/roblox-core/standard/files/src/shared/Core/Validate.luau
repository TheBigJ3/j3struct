--!strict
local Validate = {}

local function validateIsFinite(value: number): boolean
	return value == value and value ~= math.huge and value ~= -math.huge
end

function Validate.validateNumber(value: any, min: number, max: number): boolean
	return type(value) == "number" and validateIsFinite(value) and value >= min and value <= max
end

function Validate.validateWhole(value: any, min: number, max: number): boolean
	return Validate.validateNumber(value, min, max) and value == math.floor(value)
end

function Validate.validateText(value: any, maxBytes: number): boolean
	return type(value) == "string" and #value <= maxBytes and utf8.len(value) ~= nil
end

function Validate.validateVector3(value: any, maxCoordinate: number): boolean
	if typeof(value) ~= "Vector3" then
		return false
	end
	local vector = value :: Vector3
	for _, coordinate in { vector.X, vector.Y, vector.Z } do
		if not validateIsFinite(coordinate) or math.abs(coordinate) > maxCoordinate then
			return false
		end
	end
	return true
end

function Validate.validateOneOf(value: any, allowed: { [any]: any }): boolean
	return value ~= nil and allowed[value] ~= nil
end

return Validate
