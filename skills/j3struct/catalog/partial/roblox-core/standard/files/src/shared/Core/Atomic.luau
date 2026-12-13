--!strict
local Signal = require(script.Parent.Signal)

export type Change = {
	kind: "Create" | "Destroy",
	asset: any,
	amount: number,
	reason: string,
}

export type Transaction = {
	name: string,
	async: boolean,
	ops: { number },
	targets: { any },
	keys: { any },
	values: { any },
	count: number,
	moves: { [any]: number },
	created: { [any]: number },
	destroyed: { [any]: number },
	changes: { Change },
	touched: { [any]: boolean },
	touchedList: { any },
	deferred: { () -> () },
}

export type Registry = {
	capacity: number,
	seen: { [any]: boolean },
	order: { any },
}

export type MethodStats = {
	name: string,
	calls: number,
	failures: number,
}

local OP_SET = 1
local OP_INSERT = 2
local OP_REMOVE = 3
local OP_UNDO = 4

local AbortMeta = {}

local Atomic = {
	committed = Signal.signalCreate(),
}

local actives: { [thread]: Transaction } = {}
local pool: { Transaction } = {}
local methods: { [string]: MethodStats } = {}

local atomicWarn: (...any) -> () = (warn :: any) or print

local function atomicAcquire(name: string, async: boolean): Transaction
	local tx = table.remove(pool)
	if tx then
		tx.name = name
		tx.async = async
		return tx
	end
	return {
		name = name,
		async = async,
		ops = {},
		targets = {},
		keys = {},
		values = {},
		count = 0,
		moves = {},
		created = {},
		destroyed = {},
		changes = {},
		touched = {},
		touchedList = {},
		deferred = {},
	}
end

local function atomicRelease(tx: Transaction)
	table.clear(tx.ops)
	table.clear(tx.targets)
	table.clear(tx.keys)
	table.clear(tx.values)
	tx.count = 0
	table.clear(tx.moves)
	table.clear(tx.created)
	table.clear(tx.destroyed)
	table.clear(tx.changes)
	table.clear(tx.touched)
	table.clear(tx.touchedList)
	table.clear(tx.deferred)
	table.insert(pool, tx)
end

local function atomicLog(tx: Transaction, op: number, target: any, key: any, value: any)
	local index = tx.count + 1
	tx.count = index
	tx.ops[index] = op
	tx.targets[index] = target
	tx.keys[index] = key
	tx.values[index] = value
end

local function atomicRollback(tx: Transaction, savepoint: number)
	local ops, targets, keys, values = tx.ops, tx.targets, tx.keys, tx.values
	for index = tx.count, savepoint + 1, -1 do
		local op = ops[index]
		if op == OP_SET then
			targets[index][keys[index]] = values[index]
		elseif op == OP_INSERT then
			table.remove(targets[index], keys[index])
		elseif op == OP_REMOVE then
			table.insert(targets[index], keys[index], values[index])
		else
			local ok, err = pcall(values[index])
			if not ok then
				atomicWarn(`[Atomic] {tx.name}: an undo failed: {err}`)
			end
		end
		ops[index], targets[index], keys[index], values[index] = nil, nil, nil, nil
	end
	tx.count = savepoint
end

local function atomicIsAbort(err: any): boolean
	return type(err) == "table" and getmetatable(err) == AbortMeta
end

local function atomicAddTo(tx: Transaction, map: { [any]: number }, key: any, amount: number)
	local old = map[key]
	atomicLog(tx, OP_SET, map, key, old)
	local new = (old or 0) + amount
	local entries: any = map
	entries[key] = if new == 0 then nil else new
end

local function atomicCheckAsset(tx: Transaction, asset: any): string?
	local expected = (tx.created[asset] or 0) - (tx.destroyed[asset] or 0)
	local moved = tx.moves[asset] or 0
	if moved ~= expected then
		return `Unbalanced: {tostring(asset)} moved {moved}, declared {expected}`
	end
	return nil
end

local function atomicCheckLedger(tx: Transaction): string?
	for asset in tx.moves do
		local problem = atomicCheckAsset(tx, asset)
		if problem then
			return problem
		end
	end
	for asset in tx.created do
		local problem = atomicCheckAsset(tx, asset)
		if problem then
			return problem
		end
	end
	for asset in tx.destroyed do
		local problem = atomicCheckAsset(tx, asset)
		if problem then
			return problem
		end
	end
	return nil
end

local function atomicFinish(tx: Transaction)
	local name, deferred = tx.name, tx.deferred
	local announce = Signal.signalHasListeners(Atomic.committed)
	local hooks: { () -> () }? = if #deferred > 0 then table.clone(deferred) else nil
	local touched = if announce then table.clone(tx.touchedList) else nil
	local changes = if announce then table.clone(tx.changes) else nil
	atomicRelease(tx)
	if announce then
		Signal.signalFire(Atomic.committed, name, touched, changes)
	end
	if not hooks then
		return
	end
	for _, hook in hooks do
		local ok, err = pcall(hook :: any)
		if not ok then
			atomicWarn(`[Atomic] {name}: a deferred hook failed after commit: {err}`)
		end
	end
end

local function atomicTrace(err: any): any
	if atomicIsAbort(err) then
		return err
	end
	return debug.traceback(tostring(err), 2)
end

-- caught inside the coroutine: Lune turns an error table into a string when it crosses coroutine.resume
local function atomicBody(tx: Transaction, body: (Transaction) -> any): (string, any)
	local ok, result = xpcall(body, atomicTrace, tx)
	if ok then
		return "Ok", result
	end
	if atomicIsAbort(result) then
		return "Abort", result.reason
	end
	return "Error", result
end

local WORKER_DONE = {}
local idleWorker: thread? = nil

local function atomicWorkerLoop(tx: Transaction, body: (Transaction) -> any)
	while true do
		local status, result = atomicBody(tx, body)
		tx, body = coroutine.yield(WORKER_DONE, status, result)
	end
end

function Atomic.atomicCurrent(): Transaction?
	return actives[coroutine.running()]
end

function Atomic.atomicMethod<A...>(name: string, body: (Transaction, A...) -> ...any): (A...) -> (boolean, any)
	if methods[name] then
		error(`Atomic: a method named {name} already exists`, 2)
	end
	local stats: MethodStats = { name = name, calls = 0, failures = 0 }
	methods[name] = stats
	return function(...: A...): (boolean, any)
		stats.calls += 1
		local tx = actives[coroutine.running()]
		if tx then
			return true, body(tx, ...)
		end
		local args = table.pack(...)
		local ok, result = Atomic.atomicRun(name, function(inner: Transaction): any
			return (body :: any)(inner, table.unpack(args, 1, args.n))
		end)
		if not ok then
			stats.failures += 1
		end
		return ok, result
	end
end

function Atomic.atomicGetMethods(): { [string]: MethodStats }
	return methods
end

local MAX_WHOLE = 9007199254740991
Atomic.MAX_WHOLE = MAX_WHOLE

function Atomic.atomicRequireWhole(tx: Transaction, value: any, reason: string, min: number?)
	if type(value) ~= "number" or value ~= math.floor(value) or value < (min or 1) or value > MAX_WHOLE then
		Atomic.atomicAbort(tx, reason)
	end
end

function Atomic.atomicRun(name: string, body: (Transaction) -> any): (boolean, any)
	local outer = actives[coroutine.running()]
	if outer then
		return true, body(outer)
	end
	local tx = atomicAcquire(name, false)
	local thread = idleWorker or coroutine.create(atomicWorkerLoop)
	idleWorker = nil
	actives[thread] = tx
	local resumed, marker, status, result = coroutine.resume(thread, tx, body)
	actives[thread] = nil
	if not resumed then
		status, result = "Error", marker
	elseif marker ~= WORKER_DONE then
		coroutine.close(thread)
		atomicRollback(tx, 0)
		atomicRelease(tx)
		atomicWarn(`[Atomic] {name} yielded inside a transaction; rolled back. Use atomicRunAsync for work that must wait`)
		return false, "Yielded"
	else
		idleWorker = thread
	end
	if status ~= "Ok" then
		atomicRollback(tx, 0)
		atomicRelease(tx)
		if status == "Abort" then
			return false, result
		end
		atomicWarn(`[Atomic] {name} errored; rolled back: {result}`)
		return false, "Error"
	end
	local unbalanced = atomicCheckLedger(tx)
	if unbalanced then
		atomicRollback(tx, 0)
		atomicRelease(tx)
		atomicWarn(`[Atomic] {name}: {unbalanced}; rolled back`)
		return false, "Unbalanced"
	end
	atomicFinish(tx)
	return true, result
end

function Atomic.atomicRunAsync(name: string, body: (Transaction) -> any): (boolean, any)
	local running = coroutine.running()
	local outer = actives[running]
	if outer then
		return true, body(outer)
	end
	local tx = atomicAcquire(name, true)
	actives[running] = tx
	local ok, result = pcall(body, tx)
	actives[running] = nil
	if not ok then
		atomicRollback(tx, 0)
		atomicRelease(tx)
		if atomicIsAbort(result) then
			return false, result.reason
		end
		atomicWarn(`[Atomic] {name} errored; rolled back: {tostring(result)}`)
		return false, "Error"
	end
	local unbalanced = atomicCheckLedger(tx)
	if unbalanced then
		atomicRollback(tx, 0)
		atomicRelease(tx)
		atomicWarn(`[Atomic] {name}: {unbalanced}; rolled back`)
		return false, "Unbalanced"
	end
	atomicFinish(tx)
	return true, result
end

function Atomic.atomicTry(tx: Transaction, body: (Transaction) -> any): (boolean, any)
	local savepoint = tx.count
	local ok, result = pcall(body, tx)
	if ok then
		return true, result
	end
	if not atomicIsAbort(result) then
		error(result, 0)
	end
	atomicRollback(tx, savepoint)
	return false, result.reason
end

function Atomic.atomicAbort(_tx: Transaction, reason: string): never
	error(setmetatable({ reason = reason }, AbortMeta), 0)
end

function Atomic.atomicRequire(tx: Transaction, condition: any, reason: string)
	if not condition then
		Atomic.atomicAbort(tx, reason)
	end
end

function Atomic.atomicSet(tx: Transaction, target: any, key: any, value: any)
	atomicLog(tx, OP_SET, target, key, target[key])
	target[key] = value
end

function Atomic.atomicIncrement(tx: Transaction, target: any, key: any, delta: number): number
	local old = target[key]
	atomicLog(tx, OP_SET, target, key, old)
	local new = (old or 0) + delta
	target[key] = new
	return new
end

function Atomic.atomicInsert(tx: Transaction, list: { any }, value: any, index: number?)
	local at = index or #list + 1
	table.insert(list, at, value)
	atomicLog(tx, OP_INSERT, list, at, nil)
end

function Atomic.atomicRemove(tx: Transaction, list: { any }, index: number): any
	local value = table.remove(list, index)
	atomicLog(tx, OP_REMOVE, list, index, value)
	return value
end

function Atomic.atomicUndo(tx: Transaction, revert: () -> ())
	atomicLog(tx, OP_UNDO, nil, nil, revert)
end

function Atomic.atomicStep(tx: Transaction, apply: () -> (), revert: () -> ())
	apply()
	atomicLog(tx, OP_UNDO, nil, nil, revert)
end

function Atomic.atomicDefer(tx: Transaction, hook: () -> ())
	Atomic.atomicInsert(tx, tx.deferred, hook)
end

function Atomic.atomicTouch(tx: Transaction, resource: any)
	if tx.touched[resource] then
		return
	end
	Atomic.atomicSet(tx, tx.touched, resource, true)
	Atomic.atomicInsert(tx, tx.touchedList, resource)
end

function Atomic.atomicMove(tx: Transaction, asset: any, amount: number)
	if amount == 0 then
		return
	end
	atomicAddTo(tx, tx.moves, asset, amount)
end

function Atomic.atomicCreate(tx: Transaction, asset: any, amount: number, reason: string)
	atomicAddTo(tx, tx.created, asset, amount)
	Atomic.atomicInsert(tx, tx.changes, { kind = "Create", asset = asset, amount = amount, reason = reason })
end

function Atomic.atomicDestroy(tx: Transaction, asset: any, amount: number, reason: string)
	atomicAddTo(tx, tx.destroyed, asset, amount)
	Atomic.atomicInsert(tx, tx.changes, { kind = "Destroy", asset = asset, amount = amount, reason = reason })
end

function Atomic.atomicCreateRegistry(capacity: number): Registry
	return { capacity = capacity, seen = {}, order = {} }
end

local function atomicRemember(registry: Registry, requestId: any)
	if registry.seen[requestId] then
		return
	end
	registry.seen[requestId] = true
	table.insert(registry.order, requestId)
	while #registry.order > registry.capacity do
		registry.seen[table.remove(registry.order, 1)] = nil
	end
end

function Atomic.atomicRunOnce(registry: Registry, requestId: any, name: string, body: (Transaction) -> any): (boolean, any)
	if registry.seen[requestId] then
		return false, "Duplicate"
	end
	return Atomic.atomicRun(name, function(tx: Transaction): any
		Atomic.atomicRequire(tx, not registry.seen[requestId], "Duplicate")
		local result = body(tx)
		Atomic.atomicDefer(tx, function()
			atomicRemember(registry, requestId)
		end)
		return result
	end)
end

return Atomic
