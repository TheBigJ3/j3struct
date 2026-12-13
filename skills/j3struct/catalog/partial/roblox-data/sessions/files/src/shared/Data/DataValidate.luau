--!strict
export type Limits = {
	maxDepth: number,
	maxString: number,
	maxKey: number,
	allowArrays: boolean,
}

local DEFAULT_LIMITS: Limits = {
	maxDepth = 16,
	maxString = 100_000,
	maxKey = 100,
	allowArrays = true,
}

local DataValidate = {}

DataValidate.DEFAULT_LIMITS = DEFAULT_LIMITS

local function dataValidateFinite(number: number): boolean
	return number == number and number ~= math.huge and number ~= -math.huge
end

local function dataValidateComponents(components: { number }): boolean
	for _, component in components do
		if not dataValidateFinite(component) then
			return false
		end
	end
	return true
end

local function dataValidateJoin(path: string, key: any): string
	return if path == "" then tostring(key) else `{path}.{key}`
end

function DataValidate.dataValidateKey(key: any, limits: Limits?): string?
	local maxKey = (limits or DataValidate.DEFAULT_LIMITS).maxKey
	if type(key) ~= "string" then
		return `key {tostring(key)} is a {typeof(key)}, not a string`
	end
	if key == "" then
		return "key is empty"
	end
	if #key > maxKey then
		return `key "{string.sub(key, 1, 32)}…" is longer than {maxKey} bytes`
	end
	if not utf8.len(key) then
		return "key is not valid UTF-8"
	end
	if string.find(key, ".", 1, true) then
		return `key "{key}" contains "."`
	end
	if string.sub(key, 1, 1) == "$" then
		return `key "{key}" starts with "$"`
	end
	if string.find(key, "%c") then
		return `key "{key}" contains control characters`
	end
	return nil
end

local function dataValidateNode(value: any, path: string, depth: number, limits: Limits, open: { [any]: boolean }): string?
	local kind = typeof(value)
	if kind == "boolean" then
		return nil
	end
	if kind == "number" then
		return if dataValidateFinite(value) then nil else `{path}: number is NaN or infinite`
	end
	if kind == "string" then
		if #value > limits.maxString then
			return `{path}: string is {#value} bytes, over the {limits.maxString} limit`
		end
		return if utf8.len(value) then nil else `{path}: string is not valid UTF-8`
	end
	if kind == "Vector3" then
		return if dataValidateComponents({ value.X, value.Y, value.Z }) then nil else `{path}: Vector3 has NaN or infinite parts`
	end
	if kind == "Color3" then
		return if dataValidateComponents({ value.R, value.G, value.B }) then nil else `{path}: Color3 has NaN or infinite parts`
	end
	if kind == "CFrame" then
		return if dataValidateComponents({ value:GetComponents() }) then nil else `{path}: CFrame has NaN or infinite parts`
	end
	if kind ~= "table" then
		return `{path}: a {kind} cannot be saved`
	end
	if depth > limits.maxDepth then
		return `{path}: nested deeper than {limits.maxDepth}`
	end
	if open[value] then
		return `{path}: table contains itself`
	end
	if getmetatable(value) ~= nil then
		return `{path}: table has a metatable`
	end

	open[value] = true
	local stringKeys, numberKeys, highest = 0, 0, 0
	for key, child in value do
		if type(key) == "number" then
			if not limits.allowArrays then
				open[value] = nil
				return `{path}: arrays are not allowed here (found index {key})`
			end
			if key ~= key or key < 1 or key % 1 ~= 0 then
				open[value] = nil
				return `{path}: table key {key} is not a positive integer`
			end
			numberKeys += 1
			highest = math.max(highest, key)
		else
			local problem = DataValidate.dataValidateKey(key, limits)
			if problem then
				open[value] = nil
				return `{path}: {problem}`
			end
			stringKeys += 1
		end
		local problem = dataValidateNode(child, dataValidateJoin(path, key), depth + 1, limits, open)
		if problem then
			open[value] = nil
			return problem
		end
	end
	open[value] = nil

	if stringKeys > 0 and numberKeys > 0 then
		return `{path}: table mixes array indices and string keys`
	end
	if numberKeys ~= highest then
		return `{path}: array has gaps ({numberKeys} entries, highest index {highest})`
	end
	return nil
end

function DataValidate.dataValidateValue(value: any, path: string?, limits: Limits?, depth: number?): string?
	return dataValidateNode(value, path or "", depth or 1, limits or DataValidate.DEFAULT_LIMITS, {})
end

local function dataSanitizeNode(value: any, path: string, depth: number, limits: Limits, open: { [any]: boolean }, problems: { string }): boolean
	if type(value) ~= "table" then
		local problem = dataValidateNode(value, path, depth, limits, open)
		if problem then
			table.insert(problems, problem)
			return false
		end
		return true
	end
	if depth > limits.maxDepth then
		table.insert(problems, `{path}: nested deeper than {limits.maxDepth}`)
		return false
	end
	if open[value] or getmetatable(value) ~= nil then
		table.insert(problems, `{path}: table contains itself or has a metatable`)
		return false
	end

	open[value] = true
	local keys = {}
	local hasStringKeys = false
	for key in value do
		table.insert(keys, key)
		hasStringKeys = hasStringKeys or type(key) == "string"
	end
	local indices = {}
	for _, key in keys do
		local childPath = dataValidateJoin(path, key)
		local problem: string? = nil
		if type(key) == "number" then
			if not limits.allowArrays or hasStringKeys or key < 1 or key % 1 ~= 0 then
				problem = `{childPath}: index not allowed here`
			end
		else
			problem = DataValidate.dataValidateKey(key, limits)
			if problem then
				problem = `{path}: {problem}`
			end
		end
		if problem then
			table.insert(problems, problem)
			value[key] = nil
			continue
		end
		if not dataSanitizeNode(value[key], childPath, depth + 1, limits, open, problems) then
			value[key] = nil
			continue
		end
		if type(key) == "number" then
			table.insert(indices, key)
		end
	end
	open[value] = nil

	table.sort(indices)
	if #indices > 0 and indices[#indices] ~= #indices then
		local items = {}
		for _, index in indices do
			table.insert(items, value[index])
			value[index] = nil
		end
		table.move(items, 1, #items, 1, value)
		table.insert(problems, `{path}: array had gaps and was compacted`)
	end
	return true
end

function DataValidate.dataValidateSanitize(value: any, path: string, limits: Limits?, depth: number?, problems: { string }): boolean
	return dataSanitizeNode(value, path, depth or 1, limits or DataValidate.DEFAULT_LIMITS, {}, problems)
end

function DataValidate.dataValidateSections(sections: any, limits: Limits?): string?
	local base = limits or DataValidate.DEFAULT_LIMITS
	local objectLimits = table.clone(base)
	objectLimits.allowArrays = false
	if type(sections) ~= "table" then
		return `data is a {typeof(sections)}, not a table`
	end
	for name in sections do
		if name ~= "Public" and name ~= "Private" then
			return `unknown section {tostring(name)}`
		end
	end
	for _, name in { "Public", "Private" } do
		local section = sections[name]
		if type(section) ~= "table" then
			return `{name} is a {typeof(section)}, not a table`
		end
		for kind in section do
			if kind ~= "Object" and kind ~= "Table" then
				return `{name}: unknown kind {tostring(kind)}`
			end
		end
		for _, kind in { "Object", "Table" } do
			local root = section[kind]
			local path = `{name}.{kind}`
			if type(root) ~= "table" then
				return `{path} is a {typeof(root)}, not a table`
			end
			if next(root) ~= nil and root[1] ~= nil then
				return `{path} must be a dictionary`
			end
			local problem = DataValidate.dataValidateValue(root, path, if kind == "Object" then objectLimits else base, 2)
			if problem then
				return problem
			end
		end
	end
	return nil
end

return DataValidate
