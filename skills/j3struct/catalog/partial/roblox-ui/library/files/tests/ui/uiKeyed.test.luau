local Test = require("../loader")

local UiKeyed = Test.load("src/client/Ui/UiKeyed")
local check = Test.check

do
	local existing = { a = true, b = true, c = true }
	local diff = UiKeyed.uiKeyedDiff(existing, { "c", "d", "a" })
	table.sort(diff.removed)
	print(`(1) added {table.concat(diff.added, ", ")}; removed {table.concat(diff.removed, ", ")}`)
	check(#diff.added == 1 and diff.added[1] == "d", "(1) only the new key is added")
	check(#diff.removed == 1 and diff.removed[1] == "b", "(1) only the missing key is removed")
end

do
	local diff = UiKeyed.uiKeyedDiff({}, { "x", "y", "z" })
	check(table.concat(diff.added, "") == "xyz", "(2) added keys keep the list order")
end

do
	local ok = pcall(UiKeyed.uiKeyedDiff, {}, { "x", "x" })
	check(not ok, "(3) a duplicate key is an error, not two rows fighting over one slot")
end

do
	check(UiKeyed.uiKeyedGetDefault({ key = "k" }, 1) == "k", "(4) key field")
	check(UiKeyed.uiKeyedGetDefault({ id = 7 }, 1) == 7, "(4) id field")
	check(UiKeyed.uiKeyedGetDefault("Ak47", 3) == "Ak47", "(4) a plain value is its own key")
	check(UiKeyed.uiKeyedGetDefault({ name = "x" }, 3) == 3, "(4) otherwise the index")
end

Test.finish()
