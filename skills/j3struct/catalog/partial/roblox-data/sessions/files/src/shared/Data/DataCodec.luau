--!strict
local DataCodec = {}

local TAG = "$t"

DataCodec.VALUE_CLASSES = {
	boolean = "BoolValue",
	number = "NumberValue",
	string = "StringValue",
	Vector3 = "Vector3Value",
	Color3 = "Color3Value",
	CFrame = "CFrameValue",
}

DataCodec.CLASS_TYPES = {
	BoolValue = "boolean",
	NumberValue = "number",
	StringValue = "string",
	Vector3Value = "Vector3",
	Color3Value = "Color3",
	CFrameValue = "CFrame",
}

function DataCodec.dataCodecEncode(value: any): any
	local kind = typeof(value)
	if kind == "Vector3" then
		return { [TAG] = "Vector3", v = { value.X, value.Y, value.Z } }
	end
	if kind == "Color3" then
		return { [TAG] = "Color3", v = { value.R, value.G, value.B } }
	end
	if kind == "CFrame" then
		return { [TAG] = "CFrame", v = { value:GetComponents() } }
	end
	if kind ~= "table" then
		return value
	end
	local encoded = {}
	for key, child in value do
		encoded[key] = DataCodec.dataCodecEncode(child)
	end
	return encoded
end

function DataCodec.dataCodecDecode(value: any): any
	if type(value) ~= "table" then
		return value
	end
	local tag = value[TAG]
	local parts = value.v
	if tag == "Vector3" and type(parts) == "table" then
		return Vector3.new(parts[1], parts[2], parts[3])
	end
	if tag == "Color3" and type(parts) == "table" then
		return Color3.new(parts[1], parts[2], parts[3])
	end
	if tag == "CFrame" and type(parts) == "table" then
		return CFrame.new(table.unpack(parts, 1, 12))
	end
	local decoded = {}
	for key, child in value do
		decoded[key] = DataCodec.dataCodecDecode(child)
	end
	return decoded
end

function DataCodec.dataCodecCopy<T>(value: T): T
	if type(value) ~= "table" then
		return value
	end
	local copy = {}
	for key, child in value :: any do
		copy[key] = DataCodec.dataCodecCopy(child)
	end
	return copy :: any
end

return DataCodec
