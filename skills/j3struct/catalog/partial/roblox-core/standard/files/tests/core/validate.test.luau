--!strict
local Test = require("../loader")
local roblox = require("@lune/roblox")

local Validate = Test.load("src/shared/Core/Validate")
local Atomic = Test.load("src/shared/Core/Atomic")

for label, value in {
	["NaN"] = 0 / 0,
	["infinity"] = math.huge,
	["-infinity"] = -math.huge,
	["a string"] = "5",
	["a userdata"] = newproxy(),
	["below the range"] = -1,
	["above the range"] = 101,
} do
	Test.check(not Validate.validateNumber(value, 0, 100), `validateNumber refuses {label}`)
end
Test.check(Validate.validateNumber(42.5, 0, 100), "validateNumber takes a finite number in range")
Test.check(not Validate.validateWhole(2.5, 0, 10) and Validate.validateWhole(3, 0, 10), "validateWhole takes only whole numbers")

Test.check(not Validate.validateText("\255", 10), "validateText refuses malformed UTF-8")
Test.check(not Validate.validateText(string.rep("a", 11), 10), "validateText refuses text over its limit")
Test.check(not Validate.validateText(roblox.Instance.new("Part"), 10), "validateText refuses an Instance")
Test.check(Validate.validateText("Ísland ok", 20), "validateText takes international text")

local V = roblox.Vector3.new
Test.check(not Validate.validateVector3(V(0 / 0, 0, 0), 100), "validateVector3 refuses a NaN coordinate")
Test.check(not Validate.validateVector3(V(math.huge, 0, 0), 100), "validateVector3 refuses an infinite coordinate")
Test.check(not Validate.validateVector3(V(0, 101, 0), 100), "validateVector3 refuses a coordinate out of range")
Test.check(not Validate.validateVector3({ X = 1, Y = 2, Z = 3 }, 100), "validateVector3 refuses a table pretending to be a Vector3")
Test.check(Validate.validateVector3(V(1, 2, 3), 100), "validateVector3 takes a normal position")

Test.check(Validate.validateOneOf("kick", { kick = true }) and not Validate.validateOneOf("other", { kick = true }) and not Validate.validateOneOf(nil, { kick = true }), "validateOneOf takes only allowed values")

for label, amount in {
	["NaN"] = 0 / 0,
	["infinity"] = math.huge,
	["above 2^53"] = 2 ^ 60,
	["a fraction"] = 0.5,
	["a string"] = "1",
} do
	local ok, reason = Atomic.atomicRun("Amount", function(tx)
		Atomic.atomicRequireWhole(tx, amount, "BadAmount")
	end)
	Test.check(not ok and reason == "BadAmount", `atomicRequireWhole refuses {label}`)
end

Test.finish()
