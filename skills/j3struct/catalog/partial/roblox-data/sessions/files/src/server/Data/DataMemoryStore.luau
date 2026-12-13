--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DataCodec = require(ReplicatedStorage.Shared.Data.DataCodec)

export type DataMemoryStore = {
	entries: { [string]: any },
	writes: number,
	GetAsync: (self: DataMemoryStore, key: string) -> any,
	UpdateAsync: (self: DataMemoryStore, key: string, transform: (any, any) -> ...any) -> any,
	RemoveAsync: (self: DataMemoryStore, key: string) -> any,
	ListVersionsAsync: (self: DataMemoryStore, ...any) -> any,
	GetVersionAsync: (self: DataMemoryStore, ...any) -> any,
}

local DataMemoryStore = {}

local function dataMemoryGet(store: DataMemoryStore, key: string): any
	return DataCodec.dataCodecCopy(store.entries[key])
end

local function dataMemoryUpdate(store: DataMemoryStore, key: string, transform: (any, any) -> ...any): any
	local value = transform(DataCodec.dataCodecCopy(store.entries[key]), nil)
	if value == nil then
		return nil
	end
	store.entries[key] = DataCodec.dataCodecCopy(value)
	store.writes += 1
	return DataCodec.dataCodecCopy(value)
end

local function dataMemoryRemove(store: DataMemoryStore, key: string): any
	local old = store.entries[key]
	store.entries[key] = nil
	return old
end

local function dataMemoryUnsupported(): any
	error("versions are not kept by the in-memory data store")
end

function DataMemoryStore.dataMemoryCreate(): DataMemoryStore
	return {
		entries = {},
		writes = 0,
		GetAsync = dataMemoryGet,
		UpdateAsync = dataMemoryUpdate,
		RemoveAsync = dataMemoryRemove,
		ListVersionsAsync = dataMemoryUnsupported,
		GetVersionAsync = dataMemoryUnsupported,
	}
end

return DataMemoryStore
