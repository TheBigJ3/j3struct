--!strict
local Test = require("../loader")

local Atomic = Test.load("src/shared/Core/Atomic")
local Signal = Test.load("src/shared/Core/Signal")

local function deepCopy(value: any): any
	if type(value) ~= "table" then
		return value
	end
	local out = {}
	for key, item in value do
		out[key] = deepCopy(item)
	end
	return out
end

local function deepEqual(a: any, b: any): boolean
	if type(a) ~= "table" or type(b) ~= "table" then
		return a == b
	end
	for key, item in a do
		if not deepEqual(item, b[key]) then
			return false
		end
	end
	for key in b do
		if a[key] == nil then
			return false
		end
	end
	return true
end

do
	local state = { money = 10, list = { "a", "b", "c" } }
	local ok, result = Atomic.atomicRun("Commit", function(tx)
		Atomic.atomicSet(tx, state, "name", "Home")
		Atomic.atomicIncrement(tx, state, "money", 5)
		Atomic.atomicInsert(tx, state.list, "d")
		Atomic.atomicInsert(tx, state.list, "first", 1)
		Atomic.atomicRemove(tx, state.list, 3)
		return "done"
	end)
	Test.check(ok and result == "done", "a run returns its body's result")
	Test.check(state.name == "Home" and state.money == 15, "set and increment stay after commit")
	Test.check(deepEqual(state.list, { "first", "a", "c", "d" }), "inserts and removes stay after commit")
end

do
	local state = { money = 10, list = { 1, 2, 3, 4 }, nested = { x = 1 } }
	local before = deepCopy(state)
	local ok, reason = Atomic.atomicRun("Abort", function(tx)
		Atomic.atomicIncrement(tx, state, "money", -3)
		Atomic.atomicRemove(tx, state.list, 2)
		Atomic.atomicInsert(tx, state.list, 99, 1)
		Atomic.atomicSet(tx, state.nested, "x", nil)
		Atomic.atomicSet(tx, state, "fresh", true)
		Atomic.atomicRemove(tx, state.list, 4)
		Atomic.atomicIncrement(tx, state, "money", 100)
		Atomic.atomicRequire(tx, false, "NotEnough")
		Atomic.atomicSet(tx, state, "never", true)
	end)
	Test.check(not ok and reason == "NotEnough", "a failed require returns its reason")
	Test.check(deepEqual(state, before), "an abort leaves the state exactly as before")
end

do
	local state = { value = 1 }
	local ok, reason = Atomic.atomicRun("Bug", function(tx)
		Atomic.atomicSet(tx, state, "value", 2)
		error("a bug")
	end)
	Test.check(not ok and reason == "Error" and state.value == 1, "an error rolls back and reports Error")

	local yieldOk, yieldReason = Atomic.atomicRun("Yield", function(tx)
		Atomic.atomicSet(tx, state, "value", 3)
		coroutine.yield()
		Atomic.atomicSet(tx, state, "value", 4)
	end)
	Test.check(not yieldOk and yieldReason == "Yielded" and state.value == 1, "a yield inside a run rolls back and reports Yielded")
	Test.check(Atomic.atomicCurrent() == nil, "no transaction is left active after a yield")
end

do
	local state = { a = 0, b = 0 }
	local function moveOne(target: { [string]: number }, key: string): (boolean, any)
		return Atomic.atomicRun("MoveOne", function(tx)
			Atomic.atomicIncrement(tx, target, key, 1)
		end)
	end
	local ok = Atomic.atomicRun("Outer", function(tx)
		moveOne(state, "a")
		moveOne(state, "b")
		Atomic.atomicRequire(tx, state.b > 5, "TooLow")
	end)
	Test.check(not ok and state.a == 0 and state.b == 0, "a nested run's changes roll back with the outer one")
	Atomic.atomicRun("Outer", function()
		moveOne(state, "a")
	end)
	Test.check(state.a == 1, "a nested run commits with the outer one")
end

do
	local state = { kept = 0, tried = 0 }
	local hookRan = false
	local ok = Atomic.atomicRun("Savepoint", function(tx)
		Atomic.atomicIncrement(tx, state, "kept", 1)
		local tryOk, tryReason = Atomic.atomicTry(tx, function(inner)
			Atomic.atomicIncrement(inner, state, "tried", 1)
			Atomic.atomicDefer(inner, function()
				hookRan = true
			end)
			Atomic.atomicAbort(inner, "PlanB")
		end)
		Test.check(not tryOk and tryReason == "PlanB" and state.tried == 0, "a failed try rolls back only its own part")
		Atomic.atomicIncrement(tx, state, "kept", 1)
	end)
	Test.check(ok and state.kept == 2 and state.tried == 0, "the transaction carries on after a failed try")
	Test.check(not hookRan, "a deferred hook inside a failed try never runs")

	local errorOk, errorReason = Atomic.atomicRun("SavepointBug", function(tx)
		Atomic.atomicIncrement(tx, state, "kept", 1)
		Atomic.atomicTry(tx, function()
			error("real bug")
		end)
	end)
	Test.check(not errorOk and errorReason == "Error" and state.kept == 2, "a real error inside a try still aborts everything")
end

do
	local inventory = { Wood = 10 }
	local chest = { Wood = 0 }
	local function containerAdd(tx: any, container: { [string]: number }, asset: string, amount: number)
		Atomic.atomicIncrement(tx, container, asset, amount)
		Atomic.atomicMove(tx, asset, amount)
	end
	local moved = Atomic.atomicRun("Deposit", function(tx)
		containerAdd(tx, inventory, "Wood", -4)
		containerAdd(tx, chest, "Wood", 4)
	end)
	Test.check(moved and inventory.Wood == 6 and chest.Wood == 4, "a balanced move commits")

	local duped, dupeReason = Atomic.atomicRun("BuggyDeposit", function(tx)
		containerAdd(tx, chest, "Wood", 4)
	end)
	Test.check(not duped and dupeReason == "Unbalanced" and chest.Wood == 4, "an item appearing from nowhere is refused as Unbalanced")

	local lost, lostReason = Atomic.atomicRun("BuggyWithdraw", function(tx)
		containerAdd(tx, chest, "Wood", -1)
	end)
	Test.check(not lost and lostReason == "Unbalanced" and chest.Wood == 4, "an item vanishing without a reason is refused as Unbalanced")

	local changes: { any }? = nil
	local disconnect = Signal.signalConnect(Atomic.committed, function(_name: string, _touched: { any }, list: { any })
		changes = list
	end)
	local crafted = Atomic.atomicRun("Craft", function(tx)
		containerAdd(tx, inventory, "Wood", -3)
		Atomic.atomicDestroy(tx, "Wood", 3, "Craft")
		containerAdd(tx, inventory, "WoodenSword", 1)
		Atomic.atomicCreate(tx, "WoodenSword", 1, "Craft")
	end)
	disconnect()
	Test.check(crafted and inventory.Wood == 3 and inventory.WoodenSword == 1, "a declared craft commits")
	local list = changes :: { any }
	Test.check(#list == 2 and list[1].kind == "Destroy" and list[2].reason == "Craft", "committed reports each creation and destruction with its reason")

	local split = Atomic.atomicRun("SplitBundle", function(tx)
		containerAdd(tx, inventory, "Bundle", 1)
		Atomic.atomicCreate(tx, "Bundle", 1, "Test setup")
		containerAdd(tx, inventory, "Bundle", -1)
		Atomic.atomicDestroy(tx, "Bundle", 1, "Split")
		containerAdd(tx, inventory, "DirtyMoney", 64)
		Atomic.atomicCreate(tx, "DirtyMoney", 64, "Split")
	end)
	Test.check(split and inventory.DirtyMoney == 64, "a conversion declares the destroy and the create")
end

do
	local order = {}
	local ok = Atomic.atomicRun("Hooks", function(tx)
		Atomic.atomicDefer(tx, function()
			table.insert(order, "first")
		end)
		Atomic.atomicDefer(tx, function()
			error("hook bug")
		end)
		Atomic.atomicDefer(tx, function()
			table.insert(order, "third")
			local nestedOk = Atomic.atomicRun("FromHook", function() end)
			table.insert(order, if nestedOk then "nested" else "nestedFailed")
		end)
		table.insert(order, "body")
	end)
	Test.check(ok and deepEqual(order, { "body", "first", "third", "nested" }), "hooks run after the body, in order; a failing hook doesn't stop the rest; a hook can start a new run")

	local undone = {}
	local external = { open = false }
	Atomic.atomicRun("Undo", function(tx)
		Atomic.atomicUndo(tx, function()
			table.insert(undone, 1)
		end)
		Atomic.atomicStep(tx, function()
			external.open = true
		end, function()
			external.open = false
			table.insert(undone, 2)
		end)
		Atomic.atomicAbort(tx, "Stop")
	end)
	Test.check(deepEqual(undone, { 2, 1 }) and external.open == false, "undos and steps revert newest first")

	local committedUndo = false
	Atomic.atomicRun("UndoCommit", function(tx)
		Atomic.atomicUndo(tx, function()
			committedUndo = true
		end)
	end)
	Test.check(not committedUndo, "an undo never runs when the transaction commits")
end

do
	local touched: { any }? = nil
	local disconnect = Signal.signalConnect(Atomic.committed, function(_name: string, list: { any })
		touched = list
	end)
	Atomic.atomicRun("Touch", function(tx)
		Atomic.atomicTouch(tx, "Player1")
		Atomic.atomicTouch(tx, "Section7")
		Atomic.atomicTouch(tx, "Player1")
	end)
	disconnect()
	local list = touched :: { any }
	Test.check(#list == 2 and list[1] == "Player1" and list[2] == "Section7", "each touched resource is listed once, in order")
	Atomic.atomicRun("Fresh", function() end)
	Test.check(#list == 2, "the committed lists are copies a later transaction can't change")
end

do
	local registry = Atomic.atomicCreateRegistry(3)
	local count = 0
	local function buy(id: string, fail: boolean?): (boolean, any)
		return Atomic.atomicRunOnce(registry, id, "Buy", function(tx)
			Atomic.atomicRequire(tx, not fail, "Declined")
			count += 1
		end)
	end
	buy("r1")
	local again, reason = buy("r1")
	Test.check(not again and reason == "Duplicate" and count == 1, "a repeated request ID is refused")
	buy("r2", true)
	buy("r2")
	Test.check(count == 2, "a request that failed can be tried again")
	buy("r3")
	buy("r4")
	buy("r5")
	buy("r1")
	Test.check(count == 6, "old request IDs are forgotten past the registry's capacity")
end

do
	local state = { value = 0 }
	local resumeWith: (() -> ())? = nil
	local result: { any } = {}
	local thread = coroutine.create(function()
		result = table.pack(Atomic.atomicRunAsync("Async", function(tx)
			Atomic.atomicSet(tx, state, "value", 1)
			Atomic.atomicRun("Inner", function(inner)
				Atomic.atomicIncrement(inner, state, "value", 1)
			end)
			coroutine.yield()
			Atomic.atomicRequire(tx, false, "SaveFailed")
		end))
	end)
	coroutine.resume(thread)
	Test.check(state.value == 2, "an async run's changes are visible while it waits")
	Test.check(Atomic.atomicCurrent() == nil, "a waiting async run isn't active on other threads")
	coroutine.resume(thread)
	local _ = resumeWith
	Test.check(result[1] == false and result[2] == "SaveFailed" and state.value == 0, "an async run that fails after waiting rolls back everything, nested runs included")
end

do
	local random = Test.random(42)
	local ASSETS = { "Wood", "Scrap", "Dirty", "Gear" }
	local containers = {}
	for index = 1, 20 do
		local container = {}
		for _, asset in ASSETS do
			container[asset] = math.floor(random() * 50)
		end
		containers[index] = container
	end
	local function totals(): { [string]: number }
		local sums = {}
		for _, container in containers do
			for asset, amount in container do
				sums[asset] = (sums[asset] or 0) + amount
			end
		end
		return sums
	end
	local expected = totals()
	local committed, aborted, caught, leaks = 0, 0, 0, 0
	for _ = 1, 20000 do
		local before = deepCopy(containers)
		local plannedCreate: { [string]: number } = {}
		local bug = random() < 0.05
		local ok, reason = Atomic.atomicRun("Random", function(tx)
			for _ = 1, 1 + math.floor(random() * 6) do
				local roll = random()
				local asset = ASSETS[math.floor(random() * #ASSETS) + 1]
				local from = containers[math.floor(random() * #containers) + 1]
				local to = containers[math.floor(random() * #containers) + 1]
				local amount = 1 + math.floor(random() * 10)
				if roll < 0.6 then
					Atomic.atomicRequire(tx, (from[asset] or 0) >= amount, "NotEnough")
					Atomic.atomicIncrement(tx, from, asset, -amount)
					Atomic.atomicMove(tx, asset, -amount)
					Atomic.atomicIncrement(tx, to, asset, amount)
					Atomic.atomicMove(tx, asset, amount)
				elseif roll < 0.8 then
					Atomic.atomicIncrement(tx, to, asset, amount)
					Atomic.atomicMove(tx, asset, amount)
					Atomic.atomicCreate(tx, asset, amount, "Drop")
					plannedCreate[asset] = (plannedCreate[asset] or 0) + amount
				elseif roll < 0.95 then
					Atomic.atomicRequire(tx, (from[asset] or 0) >= amount, "NotEnough")
					Atomic.atomicIncrement(tx, from, asset, -amount)
					Atomic.atomicMove(tx, asset, -amount)
					Atomic.atomicDestroy(tx, asset, amount, "Sold")
					plannedCreate[asset] = (plannedCreate[asset] or 0) - amount
				else
					Atomic.atomicAbort(tx, "ChangedMind")
				end
			end
			if bug then
				Atomic.atomicIncrement(tx, containers[1], "Wood", 1)
				Atomic.atomicMove(tx, "Wood", 1)
			end
		end)
		if ok then
			committed += 1
			for asset, amount in plannedCreate do
				expected[asset] += amount
			end
		else
			aborted += 1
			if reason == "Unbalanced" then
				caught += 1
			end
			if not deepEqual(containers, before) then
				leaks += 1
			end
		end
	end
	local final = totals()
	local balanced = true
	for _, asset in ASSETS do
		if final[asset] ~= expected[asset] then
			balanced = false
		end
	end
	print(`random runs: {committed} committed, {aborted} aborted ({caught} dupes caught by the ledger), {leaks} partial`)
	Test.check(leaks == 0, "no aborted run leaves a partial change")
	Test.check(balanced, "totals only ever change by what runs declared")
	Test.check(caught > 0, "the planted dupes are caught")
end

do
	local inventory = { Wood = 1e9 }
	local chest = { Wood = 0 }
	local runs = 50000
	local started = os.clock()
	for _ = 1, runs do
		Atomic.atomicRun("Bench", function(tx)
			Atomic.atomicIncrement(tx, inventory, "Wood", -1)
			Atomic.atomicMove(tx, "Wood", -1)
			Atomic.atomicIncrement(tx, chest, "Wood", 1)
			Atomic.atomicMove(tx, "Wood", 1)
		end)
	end
	local micro = (os.clock() - started) / runs * 1e6
	print(string.format("a two-container move costs %.2f µs in Lune", micro))
	Test.check(chest.Wood == runs, "every benchmark move committed")
end

Test.finish()
