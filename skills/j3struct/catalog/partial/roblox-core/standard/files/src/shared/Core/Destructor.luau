--!strict
export type Destructor = {
	items: { any },
	destroyed: boolean,
}

local Destructor = {}

function Destructor.destructorCreate(): Destructor
	return { items = {}, destroyed = false }
end

function Destructor.destructorAdd<T>(destructor: Destructor, item: T): T
	if destructor.destroyed then
		Destructor.destructorRelease(item)
	else
		table.insert(destructor.items, item)
	end
	return item
end

function Destructor.destructorRelease(item: any)
	local kind = typeof(item)
	if kind == "RBXScriptConnection" then
		item:Disconnect()
	elseif kind == "Instance" then
		item:Destroy()
	elseif kind == "function" then
		item()
	elseif kind == "thread" then
		pcall(task.cancel, item)
	end
end

function Destructor.destructorDestroy(destructor: Destructor)
	if destructor.destroyed then
		return
	end
	destructor.destroyed = true
	local items = destructor.items
	destructor.items = {}
	for i = #items, 1, -1 do
		Destructor.destructorRelease(items[i])
	end
end

return Destructor
