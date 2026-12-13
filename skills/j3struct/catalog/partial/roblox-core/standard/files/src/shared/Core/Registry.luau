--!strict
local Validate = require(script.Parent.Validate)

export type Entry = {
	id: number,
	name: string,
}

export type Registry<T> = {
	label: string,
	maxId: number,
	byId: { [number]: T },
	byName: { [string]: T },
	list: { T },
	problems: { string },
}

local ASSET_PATTERN = "^rbxassetid://%d+$"

local Registry = {}

local function registryReject<T>(registry: Registry<T>, name: string, problem: string)
	table.insert(registry.problems, `{name}: {problem}`)
	warn(`[{registry.label}] {name} is left out: {problem}`)
end

function Registry.registryCreate<T>(label: string, maxId: number): Registry<T>
	return { label = label, maxId = maxId, byId = {}, byName = {}, list = {}, problems = {} }
end

function Registry.registryGetFreeId<T>(registry: Registry<T>): number
	local id = 1
	while registry.byId[id] do
		id += 1
	end
	return id
end

function Registry.registryFindProblem<T>(registry: Registry<T>, name: string, id: any): string?
	if not Validate.validateWhole(id, 1, registry.maxId) then
		return `id must be a whole number from 1 to {registry.maxId}; the next free id is {Registry.registryGetFreeId(registry)}`
	end
	local taken: any = registry.byId[id]
	if taken then
		return `id {id} is already {taken.name}'s; the next free id is {Registry.registryGetFreeId(registry)}`
	end
	if registry.byName[name] then
		return "the name is already taken"
	end
	return nil
end

function Registry.registryAdd<T>(registry: Registry<T>, name: string, entry: T?, problem: string?): boolean
	if not entry then
		registryReject(registry, name, problem or "invalid")
		return false
	end
	local id = (entry :: any).id
	local refusal = Registry.registryFindProblem(registry, name, id)
	if refusal then
		registryReject(registry, name, refusal)
		return false
	end
	registry.byId[id] = entry
	registry.byName[name] = entry
	local list = registry.list
	local index = #list + 1
	while index > 1 and (list[index - 1] :: any).id > id do
		index -= 1
	end
	table.insert(list, index, entry)
	return true
end

function Registry.registryLoad<T>(registry: Registry<T>, folder: Instance?, build: (name: string, fields: { [string]: any }) -> (T?, string?))
	if not folder then
		return
	end
	local modules: { Instance } = {}
	for _, child in folder:GetChildren() do
		if child:IsA("ModuleScript") then
			table.insert(modules, child)
		end
	end
	table.sort(modules, function(a: Instance, b: Instance): boolean
		return a.Name < b.Name
	end)
	for _, module in modules do
		local ok, fields = pcall(require, module)
		if not ok then
			registryReject(registry, module.Name, `failed to load: {fields}`)
			continue
		end
		if type(fields) ~= "table" then
			registryReject(registry, module.Name, "must return a table")
			continue
		end
		local entry, problem = build(module.Name, fields)
		Registry.registryAdd(registry, module.Name, entry, problem)
	end
end

function Registry.registryRequire<T>(registry: Registry<T>, name: string): T
	local entry = registry.byName[name]
	if not entry then
		error(`{registry.label}: nothing is named {name}`, 2)
	end
	return entry
end

function Registry.registryIsAssetId(value: any): boolean
	return type(value) == "string" and string.match(value, ASSET_PATTERN) ~= nil
end

function Registry.registryFindUnknownField(fields: { [string]: any }, known: { [string]: boolean }): string?
	for key in fields do
		if not known[key] then
			return `unknown field {key}`
		end
	end
	return nil
end

return Registry
