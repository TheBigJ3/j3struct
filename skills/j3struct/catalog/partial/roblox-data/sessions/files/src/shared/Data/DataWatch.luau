--!strict
local DataPath = require(script.Parent.DataPath)

type Observer = {
	segments: { string },
	read: () -> any,
	fn: (any) -> (),
	last: any,
	connected: boolean,
}

export type DataWatch = {
	observers: { Observer },
}

local DataWatch = {}

function DataWatch.dataWatchCreate(): DataWatch
	return { observers = {} }
end

function DataWatch.dataWatchObserve(watch: DataWatch, segments: { string }, read: () -> any, fn: (any) -> ()): () -> ()
	local observer: Observer = { segments = segments, read = read, fn = fn, last = read(), connected = true }
	table.insert(watch.observers, observer)
	fn(observer.last)
	return function()
		if not observer.connected then
			return
		end
		observer.connected = false
		local index = table.find(watch.observers, observer)
		if index then
			table.remove(watch.observers, index)
		end
	end
end

function DataWatch.dataWatchNotify(watch: DataWatch, changed: { string })
	for _, observer in table.clone(watch.observers) do
		if not observer.connected or not DataPath.dataPathOverlaps(observer.segments, changed) then
			continue
		end
		local value = observer.read()
		if value == observer.last and type(value) ~= "table" then
			continue
		end
		observer.last = value
		observer.fn(value)
	end
end

return DataWatch
