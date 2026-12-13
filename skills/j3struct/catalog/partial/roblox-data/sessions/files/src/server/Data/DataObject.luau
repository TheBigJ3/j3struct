--!strict
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Core = ReplicatedStorage.Shared.Core
local Destructor = require(Core.Destructor)
local Signal = require(Core.Signal)
local StateMachine = require(Core.StateMachine)
local Data = ReplicatedStorage.Shared.Data
local DataCodec = require(Data.DataCodec)
local DataLayout = require(Data.DataLayout)
local DataPath = require(Data.DataPath)
local DataTree = require(Data.DataTree)
local DataValidate = require(Data.DataValidate)
local DataWatch = require(Data.DataWatch)
local DataConfig = require(script.Parent.DataConfig)
local DataMigrate = require(script.Parent.DataMigrate)
local DataQueue = require(script.Parent.DataQueue)
local DataSession = require(script.Parent.DataSession)

export type LoadResult = string
export type SaveResult = string

export type DataObject = {
	player: Player,
	userId: number,
	key: string,
	session: string,
	store: any,
	state: StateMachine.StateMachine,
	tables: { [string]: { [string]: any } },
	folders: { [string]: Folder },
	attached: boolean,
	watch: DataWatch.DataWatch,
	tableChanged: Signal.Signal,
	failedSaves: number,
	saveRunning: boolean,
	saveQueued: boolean,
	releaseQueued: boolean,
	discardQueued: boolean,
	saveWaiters: { thread },
	closed: boolean,
	destructor: Destructor.Destructor,
}

local DataObject = {}

DataObject.State = {
	Loading = "Loading",
	Active = "Active",
	Releasing = "Releasing",
	Released = "Released",
	Failed = "Failed",
}

local State = DataObject.State

local OBJECT_LIMITS: DataValidate.Limits = table.clone(DataConfig.LIMITS)
OBJECT_LIMITS.allowArrays = false

local function dataFreshSections(): any
	return DataCodec.dataCodecEncode(DataConfig.TEMPLATE)
end

local function dataResolvePath(path: string): ({ string }, string, string)
	local segments = DataPath.dataPathParse(path)
	local section, kind = segments[1], segments[2]
	if (section ~= "Public" and section ~= "Private") or (kind ~= "Object" and kind ~= "Table") or #segments < 3 then
		error(`data path "{path}" must look like Public|Private.Object|Table.<key>`, 3)
	end
	return segments, section, kind
end

local function dataFail(object: DataObject, result: LoadResult): LoadResult
	StateMachine.stateFireInput(object.state, "Fail")
	return result
end

local function dataUnlock(object: DataObject)
	DataQueue.dataQueueRun(object.key, Enum.DataStoreRequestType.UpdateAsync, function()
		return DataSession.dataSessionSave(object.store, object.key, object.session, nil, DataConfig.VERSION, true, { object.userId })
	end)
end

function DataObject.dataCreateObject(player: Player, store: any, session: string): DataObject
	local publicFolder = Instance.new("Folder")
	publicFolder.Name = DataLayout.PUBLIC_FOLDER
	local privateFolder = Instance.new("Folder")
	privateFolder.Name = player.Name

	local object: DataObject = {
		player = player,
		userId = player.UserId,
		key = DataConfig.KEY_PREFIX .. player.UserId,
		session = session,
		store = store,
		state = StateMachine.stateCreate({
			initial = State.Loading,
			states = {
				[State.Loading] = {},
				[State.Active] = {},
				[State.Releasing] = {},
				[State.Released] = {},
				[State.Failed] = {},
			},
			transitions = {
				Loaded = { from = { State.Loading }, to = State.Active },
				Release = { from = { State.Active }, to = State.Releasing },
				Finish = { from = { State.Releasing }, to = State.Released },
				Fail = { from = { State.Loading, State.Active, State.Releasing }, to = State.Failed },
			},
		}),
		tables = { Public = {}, Private = {} },
		folders = { Public = publicFolder, Private = privateFolder },
		attached = false,
		watch = DataWatch.dataWatchCreate(),
		tableChanged = Signal.signalCreate(),
		failedSaves = 0,
		saveRunning = false,
		saveQueued = false,
		releaseQueued = false,
		discardQueued = false,
		saveWaiters = {},
		closed = false,
		destructor = Destructor.destructorCreate(),
	}
	local function dataNotify(segments: { string })
		DataWatch.dataWatchNotify(object.watch, segments)
	end
	Destructor.destructorAdd(object.destructor, publicFolder)
	Destructor.destructorAdd(object.destructor, privateFolder)
	Destructor.destructorAdd(object.destructor, DataTree.dataTreeWatch(publicFolder, { "Public", "Object" }, dataNotify))
	Destructor.destructorAdd(object.destructor, DataTree.dataTreeWatch(privateFolder, { "Private", "Object" }, dataNotify))
	return object
end

local function dataApplyDocument(object: DataObject, document: DataSession.Document, migrations: { [number]: DataMigrate.Migration }): LoadResult
	local migrated, problem = DataMigrate.dataMigrateRun(DataCodec.dataCodecDecode(document.data), document.version, DataConfig.VERSION, migrations, document.meta)
	if migrated then
		DataMigrate.dataMigrateReconcile(migrated, DataConfig.TEMPLATE)
		problem = DataValidate.dataValidateSections(migrated, DataConfig.LIMITS)
	end
	if problem then
		warn(`[DataObject] {object.key} failed to load and was left untouched: {problem}`)
		dataUnlock(object)
		return dataFail(object, "Corrupt")
	end
	object.tables.Public = migrated.Public.Table
	object.tables.Private = migrated.Private.Table
	DataTree.dataTreeBuild(object.folders.Public, migrated.Public.Object)
	DataTree.dataTreeBuild(object.folders.Private, migrated.Private.Object)
	StateMachine.stateFireInput(object.state, "Loaded")
	return "Loaded"
end

function DataObject.dataLoadObject(object: DataObject, migrations: { [number]: DataMigrate.Migration }, requestRelease: (DataSession.Lock) -> ()): LoadResult
	local asked = false
	for attempt = 1, DataConfig.LOAD_ATTEMPTS do
		if not object.player.Parent then
			return dataFail(object, "Cancelled")
		end
		local lock: DataSession.Lock = { session = object.session, job = game.JobId, place = game.PlaceId, time = os.time() }
		local ok, result = DataQueue.dataQueueRun(object.key, Enum.DataStoreRequestType.UpdateAsync, function()
			return DataSession.dataSessionAcquire(object.store, object.key, lock, DataConfig.VERSION, dataFreshSections, { object.userId })
		end)
		if not ok then
			return dataFail(object, "Error")
		end
		local acquired: DataSession.Acquired = result
		local decision = acquired.decision
		if decision == "Outdated" or decision == "Corrupt" then
			warn(`[DataObject] {object.key} cannot load: {decision}`)
			return dataFail(object, decision)
		end
		if decision == "Locked" then
			if not asked and acquired.holder then
				asked = true
				requestRelease(acquired.holder)
			end
			if attempt < DataConfig.LOAD_ATTEMPTS then
				task.wait(DataConfig.LOAD_RETRY_DELAY)
			end
			continue
		end
		if decision == "Steal" and acquired.holder then
			warn(`[DataObject] {object.key} took over a stale lock from server {acquired.holder.job}`)
		end
		local document = acquired.document
		if not document then
			return dataFail(object, "Error")
		end
		return dataApplyDocument(object, document, migrations)
	end
	return dataFail(object, "Locked")
end

function DataObject.dataAttachObject(object: DataObject, privateRoot: Instance)
	object.attached = true
	object.folders.Public.Parent = object.player
	object.folders.Private.Parent = privateRoot
end

function DataObject.dataGetValue(object: DataObject, path: string): any
	local segments, section, kind = dataResolvePath(path)
	if kind == "Object" then
		return DataTree.dataTreeGet(object.folders[section], segments, 3)
	end
	return DataCodec.dataCodecCopy(DataPath.dataPathGet(object.tables[section], segments, 3))
end

local function dataCheckKeys(path: string, segments: { string }, limits: DataValidate.Limits)
	for i = 3, #segments do
		local problem = DataValidate.dataValidateKey(segments[i], limits)
		if problem then
			error(`[DataObject] refused {path}: {problem}`, 3)
		end
	end
end

local function dataAnnounce(object: DataObject, section: string, segments: { string }, value: any, inserted: boolean, index: number?)
	DataWatch.dataWatchNotify(object.watch, segments)
	Signal.signalFire(object.tableChanged, section, segments, DataCodec.dataCodecCopy(value), inserted, index)
end

function DataObject.dataSetValue(object: DataObject, path: string, value: any): boolean
	local segments, section, kind = dataResolvePath(path)
	if StateMachine.stateGet(object.state) ~= State.Active then
		return false
	end
	local limits = if kind == "Object" then OBJECT_LIMITS else DataConfig.LIMITS
	dataCheckKeys(path, segments, limits)
	if value ~= nil then
		local problem = DataValidate.dataValidateValue(value, path, limits, #segments)
		if problem then
			error(`[DataObject] refused {problem}`, 2)
		end
	end
	if kind == "Object" then
		if not DataTree.dataTreeSet(object.folders[section], segments, value, 3) then
			error(`[DataObject] {path} is blocked by a value where a folder should be`, 2)
		end
		return true
	end
	local copy = DataCodec.dataCodecCopy(value)
	if not DataPath.dataPathSet(object.tables[section], segments, copy, 3) then
		error(`[DataObject] {path} is blocked by a non-table value or would leave a gap in an array`, 2)
	end
	dataAnnounce(object, section, segments, copy, false, nil)
	return true
end

function DataObject.dataIncrementValue(object: DataObject, path: string, delta: number): number?
	local current = DataObject.dataGetValue(object, path)
	if current ~= nil and type(current) ~= "number" then
		error(`[DataObject] {path} holds a {typeof(current)}, not a number`, 2)
	end
	local new = (current or 0) + delta
	return if DataObject.dataSetValue(object, path, new) then new else nil
end

function DataObject.dataUpdateValue(object: DataObject, path: string, fn: (any) -> any): boolean
	local segments, section, kind = dataResolvePath(path)
	if kind == "Object" then
		local current = DataObject.dataGetValue(object, path)
		local result = fn(current)
		return DataObject.dataSetValue(object, path, if result ~= nil then result else current)
	end
	if StateMachine.stateGet(object.state) ~= State.Active then
		return false
	end
	dataCheckKeys(path, segments, DataConfig.LIMITS)
	local root = object.tables[section]
	local current = DataPath.dataPathGet(root, segments, 3)
	local result = fn(current)
	local value = if result ~= nil then result else current
	local problems = {}
	if value ~= nil and not DataValidate.dataValidateSanitize(value, path, DataConfig.LIMITS, #segments, problems) then
		value = nil
	end
	if not DataPath.dataPathSet(root, segments, value, 3) then
		error(`[DataObject] {path} is blocked by a non-table value or would leave a gap in an array`, 2)
	end
	dataAnnounce(object, section, segments, value, false, nil)
	if #problems > 0 then
		error(`[DataObject] {path}: removed what could not be saved: {table.concat(problems, "; ")}`, 2)
	end
	return true
end

function DataObject.dataInsertValue(object: DataObject, path: string, value: any, index: number?): boolean
	local segments, section, kind = dataResolvePath(path)
	if kind ~= "Table" then
		error(`[DataObject] {path}: only Table sections hold arrays`, 2)
	end
	if StateMachine.stateGet(object.state) ~= State.Active then
		return false
	end
	dataCheckKeys(path, segments, DataConfig.LIMITS)
	local problem = if value == nil then `{path}: cannot insert nil` else DataValidate.dataValidateValue(value, `{path}[]`, DataConfig.LIMITS, #segments + 1)
	if problem then
		error(`[DataObject] refused {problem}`, 2)
	end
	local root = object.tables[section]
	local list = DataPath.dataPathGet(root, segments, 3)
	if list == nil then
		list = {}
		if not DataPath.dataPathSet(root, segments, list, 3) then
			error(`[DataObject] {path} is blocked by a non-table value`, 2)
		end
	end
	if type(list) ~= "table" or (next(list) ~= nil and list[1] == nil) then
		error(`[DataObject] {path} is not an array`, 2)
	end
	if index ~= nil and (index % 1 ~= 0 or index < 1 or index > #list + 1) then
		error(`[DataObject] {path}: index {index} is outside 1..{#list + 1}`, 2)
	end
	local copy = DataCodec.dataCodecCopy(value)
	if index then
		table.insert(list, index, copy)
	else
		table.insert(list, copy)
	end
	dataAnnounce(object, section, segments, copy, true, index)
	return true
end

function DataObject.dataObserveValue(object: DataObject, path: string, fn: (any) -> ()): () -> ()
	local segments = dataResolvePath(path)
	return DataWatch.dataWatchObserve(object.watch, segments, function()
		return DataObject.dataGetValue(object, path)
	end, fn)
end

function DataObject.dataCompileObject(object: DataObject): (any, string?, { string })
	local skipped = {}
	local sections = {}
	for _, section in { "Public", "Private" } do
		local objectPath = `{section}.Object`
		local compiled = DataTree.dataTreeCompile(object.folders[section], skipped, objectPath)
		DataValidate.dataValidateSanitize(compiled, objectPath, OBJECT_LIMITS, 2, skipped)
		DataValidate.dataValidateSanitize(object.tables[section], `{section}.Table`, DataConfig.LIMITS, 2, skipped)
		sections[section] = {
			Object = compiled,
			Table = object.tables[section],
		}
	end
	local problem = DataValidate.dataValidateSections(sections, DataConfig.LIMITS)
	if problem then
		return nil, problem, skipped
	end
	return DataCodec.dataCodecEncode(sections), nil, skipped
end

local function dataMeasure(encoded: any): string?
	local ok, json = pcall(HttpService.JSONEncode, HttpService, encoded)
	if not ok then
		return `could not encode: {json}`
	end
	if #json > DataConfig.SIZE_LIMIT then
		return `{#json} bytes is over the {DataConfig.SIZE_LIMIT} byte limit`
	end
	if #json > DataConfig.SIZE_WARN then
		warn(`[DataObject] data is {#json} bytes, nearing the {DataConfig.SIZE_LIMIT} byte limit`)
	end
	return nil
end

local function dataSaveOnce(object: DataObject, release: boolean, discard: boolean): SaveResult
	local encoded, problem = nil, nil
	if not discard then
		local skipped
		encoded, problem, skipped = DataObject.dataCompileObject(object)
		for _, entry in skipped do
			warn(`[DataObject] {object.key}: left out of the save: {entry}`)
		end
		if not problem then
			problem = dataMeasure(encoded)
		end
	end
	if problem then
		object.failedSaves += 1
		warn(`[DataObject] {object.key} not saved ({object.failedSaves} in a row), keeping the last good save: {problem}`)
		if not release then
			return "Invalid"
		end
		encoded = nil
	end
	local ok, result = DataQueue.dataQueueRun(object.key, Enum.DataStoreRequestType.UpdateAsync, function()
		return DataSession.dataSessionSave(object.store, object.key, object.session, encoded, DataConfig.VERSION, release, { object.userId })
	end)
	if not ok then
		return "Error"
	end
	if problem then
		return "Invalid"
	end
	if result ~= "LockLost" and encoded then
		object.failedSaves = 0
	end
	return result
end

local function dataResume(threads: { thread }, result: SaveResult)
	for _, thread in threads do
		if coroutine.status(thread) == "suspended" then
			task.spawn(thread, result)
		end
	end
end

local function dataRunSaves(object: DataObject)
	while object.saveQueued do
		object.saveQueued = false
		local release, discard = object.releaseQueued, object.discardQueued
		local waiters = object.saveWaiters
		object.saveWaiters = {}
		local result = dataSaveOnce(object, release, discard)
		dataResume(waiters, result)
		if release then
			object.closed = true
			object.saveQueued = false
			dataResume(object.saveWaiters, result)
			object.saveWaiters = {}
		end
	end
	object.saveRunning = false
end

function DataObject.dataSaveObject(object: DataObject, release: boolean, discard: boolean?): SaveResult
	if object.closed then
		return "Released"
	end
	object.saveQueued = true
	object.releaseQueued = object.releaseQueued or release
	object.discardQueued = object.discardQueued or discard == true
	table.insert(object.saveWaiters, coroutine.running())
	if not object.saveRunning then
		object.saveRunning = true
		task.defer(dataRunSaves, object)
	end
	return coroutine.yield() :: any
end

function DataObject.dataReleaseObject(object: DataObject): SaveResult?
	local publicFolder = object.folders.Public
	-- a Public folder torn down with its Player compiles empty, so fall back to the last good save instead of writing that
	local intact = not object.attached or publicFolder.Parent == object.player
	if publicFolder.Parent ~= nil then
		pcall(function()
			publicFolder.Parent = nil
		end)
	end
	if not StateMachine.stateFireInput(object.state, "Release") then
		return nil
	end
	if not intact then
		warn(`[DataObject] {object.key}: the Data folder was gone before release; keeping the last good save`)
	end
	local result = DataObject.dataSaveObject(object, true, not intact)
	StateMachine.stateFireInput(object.state, if result == "LockLost" then "Fail" else "Finish")
	return result
end

function DataObject.dataFailObject(object: DataObject)
	StateMachine.stateFireInput(object.state, "Fail")
end

function DataObject.dataDestroyObject(object: DataObject)
	Destructor.destructorDestroy(object.destructor)
end

return DataObject
