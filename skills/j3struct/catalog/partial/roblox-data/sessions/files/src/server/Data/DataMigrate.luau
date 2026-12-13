--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DataCodec = require(ReplicatedStorage.Shared.Data.DataCodec)

export type Migration = (data: any, meta: any) -> any

local DataMigrate = {}

function DataMigrate.dataMigrateCollect(folder: Instance?): { [number]: Migration }
	local migrations = {}
	if not folder then
		return migrations
	end
	for _, module in folder:GetChildren() do
		local version = tonumber(string.match(module.Name, "^V(%d+)$"))
		if not version or not module:IsA("ModuleScript") then
			continue
		end
		local migration = (require(module) :: any).dataMigrate
		assert(type(migration) == "function", `{module.Name} must export dataMigrate(data, meta)`)
		migrations[version] = migration
	end
	return migrations
end

function DataMigrate.dataMigrateRun(data: any, from: number, to: number, migrations: { [number]: Migration }, meta: any?): (any, string?)
	if from > to then
		return nil, `saved version {from} is newer than {to}`
	end
	for version = from + 1, to do
		local migration = migrations[version]
		if not migration then
			return nil, `missing migration V{version}`
		end
		local ok, result = pcall(migration, data, meta)
		if not ok then
			return nil, `migration V{version} failed: {result}`
		end
		if type(result) ~= "table" then
			return nil, `migration V{version} returned a {typeof(result)}`
		end
		data = result
	end
	return data
end

function DataMigrate.dataMigrateReconcile(data: any, template: { [string]: any }): any
	if type(data) ~= "table" then
		return data
	end
	for key, default in template do
		local current = data[key]
		if current == nil then
			data[key] = DataCodec.dataCodecCopy(default)
		elseif type(current) == "table" and type(default) == "table" and next(default) ~= nil and default[1] == nil then
			DataMigrate.dataMigrateReconcile(current, default)
		end
	end
	return data
end

return DataMigrate
