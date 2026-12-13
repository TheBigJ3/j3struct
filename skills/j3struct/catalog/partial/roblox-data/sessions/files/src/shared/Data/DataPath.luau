--!strict
local DataPath = {}

function DataPath.dataPathParse(path: string): { string }
	local segments = string.split(path, ".")
	for _, segment in segments do
		if segment == "" then
			error(`data path "{path}" has an empty segment`, 2)
		end
	end
	return segments
end

function DataPath.dataPathJoin(segments: { string }, from: number?): string
	return table.concat(segments, ".", from or 1)
end

function DataPath.dataPathOverlaps(a: { string }, b: { string }): boolean
	for i = 1, math.min(#a, #b) do
		if a[i] ~= b[i] then
			return false
		end
	end
	return true
end

-- a numeric segment addresses an array index unless the table has that exact string key
local function dataPathKey(node: { [any]: any }, segment: string): any
	if node[segment] ~= nil then
		return segment
	end
	local index = tonumber(segment)
	if index and index >= 1 and index % 1 == 0 then
		return index
	end
	return segment
end

function DataPath.dataPathGet(root: any, segments: { string }, from: number?): any
	local node = root
	for i = from or 1, #segments do
		if type(node) ~= "table" then
			return nil
		end
		node = node[dataPathKey(node, segments[i])]
	end
	return node
end

function DataPath.dataPathSet(root: { [any]: any }, segments: { string }, value: any, from: number?): boolean
	local node = root
	for i = from or 1, #segments - 1 do
		local key = dataPathKey(node, segments[i])
		local child = node[key]
		if child == nil then
			if type(key) == "number" and key > #node + 1 then
				return false
			end
			child = {}
			node[key] = child
		end
		if type(child) ~= "table" then
			return false
		end
		node = child
	end
	local key = dataPathKey(node, segments[#segments])
	if type(key) ~= "number" then
		node[key] = value
		return true
	end
	if value == nil then
		if key <= #node then
			table.remove(node, key)
		end
		return true
	end
	if key > #node + 1 then
		return false
	end
	node[key] = value
	return true
end

return DataPath
