--!strict
local Test = require("../loader")

local Destructor = Test.load("src/shared/Core/Destructor")
local Follower = Test.load("src/shared/Core/Follower")
local Signal = Test.load("src/shared/Core/Signal")
local Spring = Test.load("src/shared/Core/Spring")
local StateMachine = Test.load("src/shared/Core/StateMachine")
local Value = Test.load("src/shared/Core/Value")

local order = {}
local signal = Signal.signalCreate()
Signal.signalConnect(signal, function()
	table.insert(order, 1)
end)
local disconnectSecond = Signal.signalConnect(signal, function()
	table.insert(order, 2)
end)
Signal.signalFire(signal)
Test.check(order[1] == 1 and order[2] == 2, "signal listeners run in connection order")

disconnectSecond()
table.clear(order)
Signal.signalFire(signal)
Test.check(#order == 1, "a disconnected listener no longer runs")

local fired = 0
local value = Value.valueCreate(1)
Signal.signalConnect(value.changed, function()
	fired += 1
end)
Value.valueSet(value, 1)
Test.check(fired == 0, "value doesn't fire when set to the same value")
Value.valueSet(value, 2)
Test.check(fired == 1 and Value.valueGet(value) == 2, "value fires once on a change")

local released = {}
local destructor = Destructor.destructorCreate()
Destructor.destructorAdd(destructor, function()
	table.insert(released, "first")
end)
Destructor.destructorAdd(destructor, function()
	table.insert(released, "second")
end)
Destructor.destructorDestroy(destructor)
Test.check(released[1] == "second" and released[2] == "first", "a destructor releases newest first")
Destructor.destructorAdd(destructor, function()
	table.insert(released, "late")
end)
Test.check(released[3] == "late", "an item added after destroy is released at once")
Destructor.destructorDestroy(destructor)
Test.check(#released == 3, "destroying twice releases nothing again")

local now = 0
local function clock(): number
	return now
end

local machine = StateMachine.stateCreate({
	initial = "Idle",
	states = {
		Idle = {},
		Busy = { timeout = 2, timeoutTo = "Idle" },
	},
	transitions = {
		Start = { from = { "Idle" }, to = "Busy" },
	},
}, clock)
Test.check(not StateMachine.stateFireInput(machine, "Missing"), "an unknown input does nothing")
Test.check(StateMachine.stateFireInput(machine, "Start") and StateMachine.stateGet(machine) == "Busy", "a declared transition moves the state")
Test.check(not StateMachine.stateFireInput(machine, "Start"), "a transition from the wrong state is refused")
now = 1.5
StateMachine.stateStep(machine)
Test.check(StateMachine.stateGet(machine) == "Busy", "no timeout before its time")
now = 2
StateMachine.stateStep(machine)
Test.check(StateMachine.stateGet(machine) == "Idle", "a timeout moves to its timeoutTo")
Test.check(not pcall(StateMachine.stateCreate, { initial = "Nowhere", states = {}, transitions = {} }), "an unknown initial state is refused at creation")

now = 0
local spring = Spring.springCreate(0, 10, 1, clock)
Spring.springSetTarget(spring, 1)
now = 5
Test.check(math.abs(Spring.springGetPosition(spring) - 1) < 1e-6, "a critically damped spring settles on its target")
local bouncy = Spring.springCreate(0, 10, 0.3, clock, 5)
Spring.springImpulse(bouncy, 1)
local peak = Spring.springGetPeakPerImpulse(10, 0.3)
local highest = 0
for step = 1, 400 do
	now = 5 + step / 1000
	highest = math.max(highest, Spring.springGetPosition(bouncy))
end
Test.check(math.abs(highest - peak) < 1e-3, `an impulse peaks where springGetPeakPerImpulse says ({highest} vs {peak})`)

now = 0
local follower = Follower.followerCreate(0, 8, clock)
Follower.followerSetTarget(follower, 10)
now = 0.001
Test.check(Follower.followerGetPosition(follower) < 0.01, "a follower starts moving smoothly, without a jump")
now = 10
Test.check(math.abs(Follower.followerGetPosition(follower) - 10) < 1e-6, "a follower settles on its target")

Test.finish()
