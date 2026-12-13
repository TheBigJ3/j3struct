--!strict
export type Diff = {
	added: { any },
	removed: { any },
}

local UiKeyed = {}

function UiKeyed.uiKeyedDiff(existing: { [any]: any }, keys: { any }): Diff
	local wanted: { [any]: boolean } = {}
	local added = {}
	for _, key in keys do
		assert(not wanted[key], `ui list: duplicate key {tostring(key)}`)
		wanted[key] = true
		if existing[key] == nil then
			table.insert(added, key)
		end
	end
	local removed = {}
	for key in existing do
		if not wanted[key] then
			table.insert(removed, key)
		end
	end
	return { added = added, removed = removed }
end

function UiKeyed.uiKeyedGetDefault(item: any, index: number): any
	if type(item) ~= "table" then
		return item
	end
	local key = item.key or item.id
	if key ~= nil then
		return key
	end
	return index
end

return UiKeyed
