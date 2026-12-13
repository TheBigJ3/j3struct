--!strict
local DataCodec = require(script.Parent.DataCodec)

local DataTree = {}

local function dataTreeIsValue(instance: Instance): boolean
	return DataCodec.CLASS_TYPES[instance.ClassName] ~= nil
end

local function dataTreeRead(instance: Instance): any
	return (instance :: any).Value
end

local function dataTreeWrite(instance: Instance, value: any)
	(instance :: any).Value = value
end

function DataTree.dataTreeCreate(parent: Instance, key: string, value: any): Instance
	if type(value) == "table" then
		local folder = Instance.new("Folder")
		folder.Name = key
		DataTree.dataTreeBuild(folder, value)
		folder.Parent = parent
		return folder
	end
	local className = DataCodec.VALUE_CLASSES[typeof(value)]
	assert(className, `no Value class holds a {typeof(value)}`)
	local instance = Instance.new(className)
	instance.Name = key
	dataTreeWrite(instance, value)
	instance.Parent = parent
	return instance
end

function DataTree.dataTreeBuild(parent: Instance, dictionary: { [string]: any })
	for key, value in dictionary do
		DataTree.dataTreeCreate(parent, key, value)
	end
end

function DataTree.dataTreeSync(folder: Instance, dictionary: { [string]: any })
	for _, child in folder:GetChildren() do
		if dictionary[child.Name] == nil then
			child:Destroy()
		end
	end
	for key, value in dictionary do
		DataTree.dataTreeAssign(folder, key, value)
	end
end

function DataTree.dataTreeAssign(parent: Instance, key: string, value: any)
	local existing = parent:FindFirstChild(key)
	if value == nil then
		if existing then
			existing:Destroy()
		end
		return
	end
	if existing and type(value) == "table" and existing:IsA("Folder") then
		DataTree.dataTreeSync(existing, value)
		return
	end
	if existing and existing.ClassName == DataCodec.VALUE_CLASSES[typeof(value)] then
		dataTreeWrite(existing, value)
		return
	end
	if existing then
		existing:Destroy()
	end
	DataTree.dataTreeCreate(parent, key, value)
end

function DataTree.dataTreeCompile(folder: Instance, skipped: { string }?, prefix: string?): { [string]: any }
	local dictionary = {}
	for _, child in folder:GetChildren() do
		local path = if prefix then `{prefix}.{child.Name}` else child.Name
		if dictionary[child.Name] ~= nil then
			if skipped then
				table.insert(skipped, `{path} (duplicate name)`)
			end
			continue
		end
		if child:IsA("Folder") then
			dictionary[child.Name] = DataTree.dataTreeCompile(child, skipped, path)
			continue
		end
		if not dataTreeIsValue(child) then
			if skipped then
				table.insert(skipped, `{path} ({child.ClassName})`)
			end
			continue
		end
		dictionary[child.Name] = dataTreeRead(child)
	end
	return dictionary
end

function DataTree.dataTreeFind(root: Instance, segments: { string }, from: number?): Instance?
	local node: Instance? = root
	for i = from or 1, #segments do
		if not node then
			return nil
		end
		node = node:FindFirstChild(segments[i])
	end
	return node
end

function DataTree.dataTreeGet(root: Instance, segments: { string }, from: number?): any
	local instance = DataTree.dataTreeFind(root, segments, from)
	if not instance then
		return nil
	end
	if instance:IsA("Folder") then
		return DataTree.dataTreeCompile(instance)
	end
	return if dataTreeIsValue(instance) then dataTreeRead(instance) else nil
end

function DataTree.dataTreeSet(root: Instance, segments: { string }, value: any, from: number?): boolean
	local parent = root
	for i = from or 1, #segments - 1 do
		local existing = parent:FindFirstChild(segments[i])
		if not existing and value == nil then
			return true
		end
		local child: Instance
		if existing then
			child = existing
		else
			child = Instance.new("Folder")
			child.Name = segments[i]
			child.Parent = parent
		end
		if not child:IsA("Folder") then
			return false
		end
		parent = child
	end
	DataTree.dataTreeAssign(parent, segments[#segments], value)
	return true
end

function DataTree.dataTreePathOf(root: Instance, instance: Instance, prefix: { string }): { string }?
	local names = {}
	local node: Instance? = instance
	while node and node ~= root do
		table.insert(names, 1, node.Name)
		node = node.Parent
	end
	if node ~= root then
		return nil
	end
	local segments = table.clone(prefix)
	table.move(names, 1, #names, #segments + 1, segments)
	return segments
end

function DataTree.dataTreeWatch(root: Instance, prefix: { string }, notify: ({ string }) -> ()): () -> ()
	local valueConnections: { [Instance]: RBXScriptConnection } = {}
	local function dataTreeTrack(instance: Instance)
		if not dataTreeIsValue(instance) or valueConnections[instance] then
			return
		end
		valueConnections[instance] = instance.Changed:Connect(function()
			local segments = DataTree.dataTreePathOf(root, instance, prefix)
			if segments then
				notify(segments)
			end
		end)
	end
	for _, descendant in root:GetDescendants() do
		dataTreeTrack(descendant)
	end
	local added = root.DescendantAdded:Connect(function(instance)
		dataTreeTrack(instance)
		local segments = DataTree.dataTreePathOf(root, instance, prefix)
		if segments then
			notify(segments)
		end
	end)
	local removing = root.DescendantRemoving:Connect(function(instance)
		local connection = valueConnections[instance]
		if connection then
			connection:Disconnect()
			valueConnections[instance] = nil
		end
		local segments = DataTree.dataTreePathOf(root, instance, prefix)
		if segments then
			task.defer(notify, segments)
		end
	end)
	return function()
		added:Disconnect()
		removing:Disconnect()
		for _, connection in valueConnections do
			connection:Disconnect()
		end
		table.clear(valueConnections)
	end
end

return DataTree
