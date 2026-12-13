--!strict
type Listener = { fn: (...any) -> (), connected: boolean }

export type Signal = {
	listeners: { Listener },
}

local Signal = {}

function Signal.signalCreate(): Signal
	return { listeners = {} }
end

function Signal.signalConnect(signal: Signal, fn: (...any) -> ()): () -> ()
	local listener = { fn = fn, connected = true }
	table.insert(signal.listeners, listener)
	return function()
		if not listener.connected then
			return
		end
		listener.connected = false
		local index = table.find(signal.listeners, listener)
		if index then
			table.remove(signal.listeners, index)
		end
	end
end

function Signal.signalHasListeners(signal: Signal): boolean
	return #signal.listeners > 0
end

function Signal.signalFire(signal: Signal, ...: any)
	for _, listener in table.clone(signal.listeners) do
		if listener.connected then
			listener.fn(...)
		end
	end
end

return Signal
