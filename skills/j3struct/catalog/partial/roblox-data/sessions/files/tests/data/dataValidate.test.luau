--!strict
local roblox = require("@lune/roblox")
local Test = require("../loader")

local DataValidate = Test.load("src/shared/Data/DataValidate")
local check = Test.check

local function refused(value: any, label: string, limits: any?)
	local problem = DataValidate.dataValidateValue(value, "v", limits)
	print(`{label}: {problem}`)
	check(problem ~= nil, `refuses {label}`)
end

local function accepted(value: any, label: string, limits: any?)
	local problem = DataValidate.dataValidateValue(value, "v", limits)
	check(problem == nil, `accepts {label} ({problem})`)
end

refused(roblox.Instance.new("Part"), "an Instance")
refused(function() end, "a function")
refused("\xff\xfe", "malformed UTF-8")
refused(string.rep("a", DataValidate.DEFAULT_LIMITS.maxString + 1), "an oversized string")
refused(0 / 0, "NaN")
refused(math.huge, "infinity")
refused({ inner = { 1, 2, -math.huge } }, "a nested infinity")
refused(roblox.Vector3.new(0 / 0, 0, 0), "a NaN Vector3")
refused({ 1, 2, x = 3 }, "a mixed table")
refused({ [1] = 1, [3] = 3 }, "a sparse array")
refused({ [1.5] = true }, "a fractional key")
refused({ [-1] = true }, "a negative key")
refused({ ["$t"] = "Vector3" }, "a key starting with $")
refused({ ["a.b"] = 1 }, "a key with a dot")
refused({ [""] = 1 }, "an empty key")
refused({ ["bad\0key"] = 1 }, "a key with a control character")
refused({ [string.rep("k", DataValidate.DEFAULT_LIMITS.maxKey + 1)] = 1 }, "an overlong key")
accepted({ [string.rep("k", DataValidate.DEFAULT_LIMITS.maxKey)] = 1 }, "a key at the length limit")
refused(setmetatable({}, {}), "a table with a metatable")

local cycle = {}
cycle.self = cycle
refused(cycle, "a table that contains itself")

local deep = {}
local node = deep
for _ = 1, DataValidate.DEFAULT_LIMITS.maxDepth + 4 do
	node.next = {}
	node = node.next
end
refused(deep, "nesting past the depth limit")

local shared = { 1 }
accepted({ a = shared, b = shared }, "the same table under two keys")
accepted({ level = 3, name = "Ünïcode ✓", alive = true, spot = roblox.Vector3.new(1, 2, 3), tint = roblox.Color3.new(1, 0, 0), at = roblox.CFrame.new(1, 2, 3) }, "ordinary values")
accepted({ { id = "a" }, { id = "b" } }, "an array of dictionaries")
accepted({}, "an empty table")

local noArrays = table.clone(DataValidate.DEFAULT_LIMITS)
noArrays.allowArrays = false
refused({ list = { 1, 2 } }, "an array where only dictionaries are allowed", noArrays)

local function sections(publicObject: any, publicTable: any): any
	return { Public = { Object = publicObject, Table = publicTable }, Private = { Object = {}, Table = {} } }
end

check(DataValidate.dataValidateSections(sections({ Level = 1 }, { Settings = { 1, 2 } })) == nil, "valid sections pass")
local objectArray = DataValidate.dataValidateSections(sections({ List = { 1, 2 } }, {}))
print(`Object array: {objectArray}`)
check(objectArray ~= nil, "Object sections refuse arrays")
check(DataValidate.dataValidateSections(sections({}, { 1, 2 })) ~= nil, "a section root must be a dictionary")
check(DataValidate.dataValidateSections({ Public = { Object = {}, Table = {} } }) ~= nil, "a missing section is refused")
check(DataValidate.dataValidateSections({ Public = { Object = {}, Table = {} }, Private = { Object = {}, Table = {} }, Extra = {} }) ~= nil, "an unknown section is refused")
local nested = DataValidate.dataValidateSections(sections({ Stats = { Kills = 0 / 0 } }, {}))
print(`nested path: {nested}`)
check(nested ~= nil and string.find(nested, "Public.Object.Stats.Kills", 1, true) ~= nil, "the problem names the full path")

do
	local problems = {}
	local data = {
		good = 1,
		bad = 0 / 0,
		["a.b"] = 2,
		list = { 1, function() end, 3, 0 / 0, 5 },
		mixed = { 1, 2, name = "x" },
		nested = { deep = { ok = true, gone = roblox.Instance.new("Part") } },
	}
	local kept = DataValidate.dataValidateSanitize(data, "v", nil, 1, problems)
	print(`sanitize removed {#problems}: {table.concat(problems, " | ")}`)
	check(kept and data.good == 1 and data.bad == nil and data["a.b"] == nil, "sanitize drops bad entries and keeps good ones")
	check(#data.list == 3 and data.list[1] == 1 and data.list[2] == 3 and data.list[3] == 5, "sanitize compacts an array after dropping elements")
	check(data.mixed.name == "x" and data.mixed[1] == nil, "sanitize keeps the dictionary part of a mixed table")
	check(data.nested.deep.ok == true and data.nested.deep.gone == nil, "sanitize works at depth")
	check(DataValidate.dataValidateValue(data) == nil, "what's left is saveable")
	check(not DataValidate.dataValidateSanitize(function() end, "v", nil, 1, {}), "a value that can't be kept at all reports false")
end

Test.finish()
