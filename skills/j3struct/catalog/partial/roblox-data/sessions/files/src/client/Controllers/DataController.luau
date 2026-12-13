--!strict
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Signal = require(ReplicatedStorage.Shared.Core.Signal)
local Data = ReplicatedStorage.Shared.Data
local DataCodec = require(Data.DataCodec)
local DataLayout = require(Data.DataLayout)
local DataPath = require(Data.DataPath)
local DataTree = require(Data.DataTree)
local DataWatch = require(Data.DataWatch)

type TablePacket = { Path: string, Value: any, Insert: boolean?, Index: number? }

type Root = {
	watch: DataWatch.DataWatch,
	folder: Instance?,
	stopTree: (() -> ())?,
	connections: { RBXScriptConnection },
}

local DataController = {
	loaded = Signal.signalCreate(),
}

local publicTable: { [string]: any }? = nil
local tableWatch = DataWatch.dataWatchCreate()
local roots: { [Player]: Root } = {}

local function dataResolvePath(path: string): ({ string }, string)
	local segments = DataPath.dataPathParse(path)
	if segments[1] ~= "Public" or (segments[2] ~= "Object" and segments[2] ~= "Table") or #segments < 3 then
		error(`client data path "{path}" must look like Public.Object|Table.<key>`, 3)
	end
	return segments, segments[2]
end

local function dataDetachFolder(root: Root)
	local stopTree = root.stopTree
	if stopTree then
		stopTree()
	end
	root.stopTree = nil
	root.folder = nil
end

local function dataAttachFolder(root: Root, folder: Instance)
	dataDetachFolder(root)
	root.folder = folder
	root.stopTree = DataTree.dataTreeWatch(folder, { "Public", "Object" }, function(segments: { string })
		DataWatch.dataWatchNotify(root.watch, segments)
	end)
	DataWatch.dataWatchNotify(root.watch, { "Public", "Object" })
end

local function dataGetRoot(player: Player): Root
	local existing = roots[player]
	if existing then
		return existing
	end
	local root: Root = { watch = DataWatch.dataWatchCreate(), folder = nil, stopTree = nil, connections = {} }
	roots[player] = root
	local folder = player:FindFirstChild(DataLayout.PUBLIC_FOLDER)
	if folder and folder:IsA("Folder") then
		dataAttachFolder(root, folder)
	end
	table.insert(
		root.connections,
		player.ChildAdded:Connect(function(child)
			if child.Name ~= DataLayout.PUBLIC_FOLDER or not child:IsA("Folder") then
				return
			end
			dataAttachFolder(root, child)
		end)
	)
	table.insert(
		root.connections,
		player.ChildRemoved:Connect(function(child)
			if child ~= root.folder then
				return
			end
			dataDetachFolder(root)
			DataWatch.dataWatchNotify(root.watch, { "Public", "Object" })
		end)
	)
	return root
end

local function dataDropRoot(player: Player)
	local root = roots[player]
	roots[player] = nil
	if not root then
		return
	end
	dataDetachFolder(root)
	for _, connection in root.connections do
		connection:Disconnect()
	end
end

-- events arrive in order and Path "" (the whole table) always comes first, so every later write lands on a known table
local function dataApplyTable(packet: TablePacket)
	if packet.Path == "" then
		local first = publicTable == nil
		publicTable = if type(packet.Value) == "table" then packet.Value else {}
		DataWatch.dataWatchNotify(tableWatch, { "Public", "Table" })
		if first then
			Signal.signalFire(DataController.loaded)
		end
		return
	end
	local current = publicTable
	if not current then
		return
	end
	local segments = DataPath.dataPathParse(packet.Path)
	if packet.Insert then
		local list = DataPath.dataPathGet(current, segments)
		if type(list) ~= "table" then
			list = {}
			DataPath.dataPathSet(current, segments, list)
		end
		table.insert(list, packet.Index or #list + 1, packet.Value)
	else
		DataPath.dataPathSet(current, segments, packet.Value)
	end
	local full = { "Public", "Table" }
	table.move(segments, 1, #segments, 3, full)
	DataWatch.dataWatchNotify(tableWatch, full)
end

function DataController.dataGet(path: string, player: Player?): any
	local segments, kind = dataResolvePath(path)
	local target = player or Players.LocalPlayer
	if kind == "Table" then
		assert(target == Players.LocalPlayer, "only the local player's Public.Table reaches this client")
		return DataCodec.dataCodecCopy(DataPath.dataPathGet(publicTable, segments, 3))
	end
	local folder = target:FindFirstChild(DataLayout.PUBLIC_FOLDER)
	return if folder then DataTree.dataTreeGet(folder, segments, 3) else nil
end

function DataController.dataObserve(path: string, fn: (any) -> (), player: Player?): () -> ()
	local segments, kind = dataResolvePath(path)
	local target = player or Players.LocalPlayer
	local function dataRead(): any
		return DataController.dataGet(path, target)
	end
	if kind == "Table" then
		assert(target == Players.LocalPlayer, "only the local player's Public.Table reaches this client")
		return DataWatch.dataWatchObserve(tableWatch, segments, dataRead, fn)
	end
	return DataWatch.dataWatchObserve(dataGetRoot(target).watch, segments, dataRead, fn)
end

function DataController.dataIsLoaded(): boolean
	return publicTable ~= nil and Players.LocalPlayer:FindFirstChild(DataLayout.PUBLIC_FOLDER) ~= nil
end

function DataController.dataStartController(net: any)
	net.DataTable.On(dataApplyTable)
	Players.PlayerRemoving:Connect(dataDropRoot)
end

return DataController
