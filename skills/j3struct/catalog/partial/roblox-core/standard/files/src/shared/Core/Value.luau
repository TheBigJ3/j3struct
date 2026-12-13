--!strict
local Signal = require(script.Parent.Signal)

export type Value<T> = {
	current: T,
	changed: Signal.Signal,
}

local Value = {}

function Value.valueCreate<T>(initial: T): Value<T>
	return { current = initial, changed = Signal.signalCreate() }
end

function Value.valueGet<T>(value: Value<T>): T
	return value.current
end

function Value.valueSet<T>(value: Value<T>, new: T)
	local old = value.current
	if old == new then
		return
	end
	value.current = new
	Signal.signalFire(value.changed, new, old)
end

function Value.valueObserve<T>(value: Value<T>, fn: (T) -> ()): () -> ()
	fn(value.current)
	return Signal.signalConnect(value.changed, fn)
end

function Value.valueCompute<T>(sources: { Value<any> }, compute: () -> T): (Value<T>, () -> ())
	local computed = Value.valueCreate(compute())
	local disconnects = {}
	for _, source in sources do
		table.insert(
			disconnects,
			Signal.signalConnect(source.changed, function()
				Value.valueSet(computed, compute())
			end)
		)
	end
	return computed, function()
		for _, disconnect in disconnects do
			disconnect()
		end
	end
end

return Value
