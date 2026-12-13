--!strict
local fs = require("@lune/fs")
local Test = require("../loader")

local DataMigrate = Test.load("src/server/Data/DataMigrate")
local DataConfig = Test.load("src/server/Data/DataConfig")
local DataValidate = Test.load("src/shared/Data/DataValidate")
local check = Test.check

local migrations = {
	[2] = function(data)
		data.Public.Object.Coins = data.Public.Object.Gold
		data.Public.Object.Gold = nil
		return data
	end,
	[3] = function(data)
		data.Private.Table.Flags = { data.Private.Table.Flag }
		data.Private.Table.Flag = nil
		return data
	end,
}

local function version1()
	return {
		Public = { Object = { Gold = 40 }, Table = {} },
		Private = { Object = {}, Table = { Flag = "early" } },
	}
end

do
	local data, problem = DataMigrate.dataMigrateRun(version1(), 1, 3, migrations)
	check(problem == nil, `(1) runs V2 and V3 in order ({problem})`)
	check(data.Public.Object.Coins == 40 and data.Public.Object.Gold == nil, "(1) V2 renamed Gold to Coins")
	check(data.Private.Table.Flags[1] == "early", "(1) V3 moved Flag into a list")
end

do
	local data = DataMigrate.dataMigrateRun(version1(), 3, 3, migrations)
	check(data.Public.Object.Gold == 40, "(2) current data is left alone")
	local _, newer = DataMigrate.dataMigrateRun(version1(), 4, 3, migrations)
	print(`(2) newer: {newer}`)
	check(newer ~= nil, "(2) data from a newer version is refused, never downgraded")
	local _, missing = DataMigrate.dataMigrateRun(version1(), 1, 4, migrations)
	print(`(2) missing: {missing}`)
	check(missing ~= nil, "(2) a gap in the chain is refused")
	local _, failed = DataMigrate.dataMigrateRun(version1(), 1, 2, {
		[2] = function()
			error("boom")
		end,
	})
	check(failed ~= nil and string.find(failed, "boom", 1, true) ~= nil, "(2) a migration that errors is refused")
	local _, empty = DataMigrate.dataMigrateRun(version1(), 1, 2, {
		[2] = function() end,
	})
	check(empty ~= nil, "(2) a migration that returns nothing is refused")
end

do
	local data = {
		Public = { Object = { Level = 7 }, Table = { Settings = { Volume = 0.2 } } },
		Private = { Table = {} },
	}
	DataMigrate.dataMigrateReconcile(data, DataConfig.TEMPLATE)
	check(data.Public.Object.Level == 7, "(3) reconcile keeps existing values")
	check(type(data.Private.Table.Mail) == "table" and type(data.Private.Table.Mail.Opened) == "table", "(3) reconcile fills a missing key from the template")
	check(type(data.Private.Object) == "table", "(3) reconcile fills a missing section kind")
	check(data.Public.Table.Settings.Volume == 0.2, "(3) reconcile leaves existing tables alone")
	data.Private.Table.Monetization.Receipts[1] = "x"
	check(#DataConfig.TEMPLATE.Private.Table.Monetization.Receipts == 0, "(3) reconciled defaults are copies, not the template itself")
	check(DataValidate.dataValidateSections(DataConfig.TEMPLATE, DataConfig.LIMITS) == nil, "(3) the template itself is valid saved data")
end

do
	local missing = {}
	for version = 2, DataConfig.VERSION do
		if not fs.isFile(`src/server/Data/Migrations/V{version}.luau`) then
			table.insert(missing, `V{version}`)
		end
	end
	print(`(4) DataConfig.VERSION {DataConfig.VERSION}, missing migrations: {if #missing > 0 then table.concat(missing, ", ") else "none"}`)
	check(#missing == 0, "(4) every version up to DataConfig.VERSION has a migration module")
end

do
	local seen: any = nil
	DataMigrate.dataMigrateRun(version1(), 1, 2, {
		[2] = function(data, meta)
			seen = meta
			return data
		end,
	}, { saves = 12 })
	check(seen ~= nil and seen.saves == 12, "(5) a migration is handed the save's meta")
end

do
	local live = DataMigrate.dataMigrateCollect(nil)
	check(next(live) == nil, "(5) no folder collects nothing")
	for version = 2, DataConfig.VERSION do
		local module = Test.load(`src/server/Data/Migrations/V{version}`)
		check(type(module.dataMigrate) == "function", `(5) Migrations/V{version} exports dataMigrate`)
	end
end

Test.finish()
