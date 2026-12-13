--!strict
local Test = require("../loader")

local Registry = Test.load("src/shared/Core/Registry")

local MAX_ID = 100

local function entry(id: any, name: string)
	return { id = id, name = name }
end

local registry = Registry.registryCreate("TestRegistry", MAX_ID)
Test.check(Registry.registryGetFreeId(registry) == 1, "an empty registry's first free id is 1")
Test.check(Registry.registryAdd(registry, "Third", entry(3, "Third")), "an entry with a free id is added")
Test.check(Registry.registryAdd(registry, "First", entry(1, "First")), "ids don't have to be added in order")
Test.check(registry.byId[3].name == "Third" and registry.byName.First.id == 1, "entries are found by id and by name")
Test.check(#registry.list == 2 and registry.list[1].id == 1 and registry.list[2].id == 3, "the list is ordered by id")
Test.check(Registry.registryGetFreeId(registry) == 2, "the free id is the lowest gap")

Test.check(not Registry.registryAdd(registry, "Copy", entry(3, "Copy")), "an id already taken is refused")
local taken = registry.problems[#registry.problems]
print(`  taken id: {taken}`)
Test.check(string.find(taken, "Copy", 1, true) ~= nil and string.find(taken, "Third", 1, true) ~= nil and string.find(taken, "free id is 2", 1, true) ~= nil, "the problem names both entries and the next free id")
Test.check(registry.byId[3].name == "Third", "the first owner of an id keeps it")

Test.check(not Registry.registryAdd(registry, "First", entry(4, "First")), "a name already taken is refused")
for _, bad in { 0, -1, 1.5, MAX_ID + 1, "7", 0 / 0, math.huge } do
	Test.check(not Registry.registryAdd(registry, `Bad{tostring(bad)}`, entry(bad, "Bad")), `id {tostring(bad)} is refused`)
end
Test.check(not Registry.registryAdd(registry, "Missing", entry(nil, "Missing")), "an entry with no id is refused")
Test.check(Registry.registryAdd(registry, "Last", entry(MAX_ID, "Last")), "the highest id is allowed")
Test.check(not Registry.registryAdd(registry, "Unbuilt", nil, "color must be a Color3"), "an entry that failed to build is refused")
Test.check(string.find(registry.problems[#registry.problems], "color must be a Color3", 1, true) ~= nil, "its reason is kept")
Test.check(#registry.list == 3, "refused entries are left out")

Test.check(Registry.registryRequire(registry, "First").id == 1, "require returns a named entry")
Test.check(not pcall(Registry.registryRequire, registry, "Nope"), "require of an unknown name is an error")

Test.check(Registry.registryFindUnknownField({ id = 1, colour = 2 }, { id = true, color = true }) == "unknown field colour", "a misspelt field is named")
Test.check(Registry.registryFindUnknownField({ id = 1 }, { id = true, color = true }) == nil, "known fields pass")

Test.check(Registry.registryIsAssetId("rbxassetid://123"), "an asset id is rbxassetid:// and digits")
for _, bad in { "rbxassetid://", "rbxassetid://12a", "123", "http://example.com/a.png", " rbxassetid://1", 123, false } do
	Test.check(not Registry.registryIsAssetId(bad), `{tostring(bad)} is not an asset id`)
end

local FIXTURES = "tests/core/fixtures/registry"
local function module(name: string)
	return {
		__path = `{FIXTURES}/{name}`,
		Name = name,
		IsA = function(_: any, className: string): boolean
			return className == "ModuleScript"
		end,
	}
end
local folder = {
	GetChildren = function()
		return {
			module("NotATable"),
			module("Clash"),
			module("Beta"),
			module("Crash"),
			module("Alpha"),
			{
				Name = "Notes",
				IsA = function(): boolean
					return false
				end,
			},
		}
	end,
}
local loaded = Registry.registryCreate("Fixtures", MAX_ID)
Registry.registryLoad(loaded, folder, function(name: string, fields: any)
	return { id = fields.id, name = name, weight = fields.weight }, nil
end)
Test.check(#loaded.list == 2 and loaded.byName.Alpha.weight == 5 and loaded.byName.Beta.weight == 9, "good files load with what their builder made of them")
Test.check(loaded.byId[2].name == "Alpha", "files load in name order, so the same file wins an id on every machine")
Test.check(#loaded.problems == 3, `a clashing id, a file that errors and a file that returns no table are each a problem ({#loaded.problems})`)
for _, problem in loaded.problems do
	print(`  {problem}`)
end
local absent = Registry.registryCreate("Absent", MAX_ID)
Registry.registryLoad(absent, nil, function()
	return nil, "never called"
end)
Test.check(#absent.list == 0 and #absent.problems == 0, "a missing folder is an empty registry, not a problem")

Test.finish()
