--!strict
local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local MessagingService = game:GetService("MessagingService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local Core = ReplicatedStorage.Shared.Core
local Destructor = require(Core.Destructor)
local Signal = require(Core.Signal)
local StateMachine = require(Core.StateMachine)
local DataCodec = require(ReplicatedStorage.Shared.Data.DataCodec)
local DataValidate = require(ReplicatedStorage.Shared.Data.DataValidate)
local Data = script.Parent.Parent.Data
local DataConfig = require(Data.DataConfig)
local DataMail = require(Data.DataMail)
local DataMemoryStore = require(Data.DataMemoryStore)
local DataMigrate = require(Data.DataMigrate)
local DataObject = require(Data.DataObject)
local DataQueue = require(Data.DataQueue)
local DataSession = require(Data.DataSession)

type DataObject = DataObject.DataObject
export type Letter = DataMail.Letter

export type StoredPlayer = {
	userId: number,
	version: number,
	data: any,
	meta: any,
}

export type StoredVersion = {
	version: string,
	time: number,
	deleted: boolean,
}

export type OrderedEntry = {
	userId: number,
	value: number,
}

local State = DataObject.State

local DataService = {
	loaded = Signal.signalCreate(),
	released = Signal.signalCreate(),
	mailed = Signal.signalCreate(),
	opened = Signal.signalCreate(),
}

local net: any
local store: any
local open = false
local mailStore: any
local sharedStore: any
local orderedStores: { [string]: { store: any, name: string } } = {}
local orderedLive: { [string]: { store: any, name: string } } = {}
local mirrored: { [DataObject]: { [string]: number } } = {}
local migrations: { [number]: DataMigrate.Migration } = {}
local privateRoot: Folder
local objects: { [Player]: DataObject } = {}
local inflight: { [DataObject]: boolean } = {}
local shuttingDown = false
local collecting: { [string]: boolean } = {}

local function dataKey(userId: number): string
	return DataConfig.KEY_PREFIX .. userId
end

local function dataActive(player: Player): DataObject?
	local object = objects[player]
	if not object or StateMachine.stateGet(object.state) ~= State.Active then
		return nil
	end
	return object
end

local function dataIsBusy(userId: number): boolean
	for object in inflight do
		if object.userId == userId then
			return true
		end
	end
	return false
end

local function dataMailKey(userId: number): string
	return DataConfig.MAIL_KEY_PREFIX .. userId
end

local function dataStoreScope(): string?
	return if RunService:IsStudio() then DataConfig.STUDIO_SCOPE else nil
end

local function dataOpenStore(name: string): any
	if not RunService:IsStudio() then
		return DataStoreService:GetDataStore(name)
	end
	if DataConfig.STUDIO_MEMORY_STORE then
		return DataMemoryStore.dataMemoryCreate()
	end
	local ok, result = pcall(function()
		local studioStore = DataStoreService:GetDataStore(name, DataConfig.STUDIO_SCOPE)
		studioStore:GetAsync("Probe")
		return studioStore
	end)
	if ok then
		return result
	end
	warn(`[DataService] DataStores are unavailable in Studio ({result}); using an in-memory store, so nothing persists`)
	return DataMemoryStore.dataMemoryCreate()
end

-- the in-memory stand-in has no ordered stores and can't list keys
local function dataIsStoreReal(): boolean
	return typeof(store) == "Instance"
end

local function dataOpenOrdered()
	if not dataIsStoreReal() then
		return
	end
	for _, entry in DataConfig.ORDERED do
		orderedStores[entry.path] = { store = DataStoreService:GetOrderedDataStore(entry.name, dataStoreScope()), name = entry.name }
		orderedLive[entry.path] = if RunService:IsStudio() then { store = DataStoreService:GetOrderedDataStore(entry.name), name = entry.name } else orderedStores[entry.path]
	end
end

-- an ordered store holds whole numbers only
local function dataOrderedScore(value: any): number?
	if type(value) ~= "number" or value ~= value or value == math.huge or value == -math.huge then
		return nil
	end
	return math.max(0, math.floor(value))
end

local function dataWaitHeadroom(requestType: Enum.DataStoreRequestType, need: number)
	while true do
		local ok, budget = pcall(DataStoreService.GetRequestBudgetForRequestType, DataStoreService, requestType)
		if not ok or budget >= need then
			return
		end
		task.wait(1)
	end
end

local function dataReadOrdered(player: Player, object: DataObject): { [string]: number }
	local values: { [string]: number } = {}
	if object.folders.Public.Parent ~= player then
		return values
	end
	for path in orderedStores do
		local score = dataOrderedScore(DataObject.dataGetValue(object, path))
		if score then
			values[path] = score
		end
	end
	return values
end

local function dataMirrorOrdered(object: DataObject, values: { [string]: number })
	local written = mirrored[object]
	if not written then
		return
	end
	local key = tostring(object.userId)
	for path, value in values do
		local ordered = orderedStores[path]
		if not ordered or written[path] == value then
			continue
		end
		local ok, problem = DataQueue.dataQueueRun(`{ordered.name}/{key}`, Enum.DataStoreRequestType.SetIncrementSortedAsync, function()
			return ordered.store:SetAsync(key, value)
		end)
		if not ok then
			warn(`[DataService] could not write {object.key}'s {path} to {ordered.name}: {problem}`)
			continue
		end
		written[path] = value
	end
end

local function dataReleaseSession(session: any)
	if type(session) ~= "string" then
		return
	end
	for player, object in objects do
		if object.session == session and StateMachine.stateGet(object.state) == State.Active then
			player:Kick(DataConfig.KICK.Released)
			return
		end
	end
end

local function dataRequestRelease(holder: DataSession.Lock)
	if holder.job == game.JobId then
		dataReleaseSession(holder.session)
		return
	end
	local ok, problem = pcall(MessagingService.PublishAsync, MessagingService, DataConfig.RELEASE_TOPIC, { session = holder.session })
	if not ok then
		warn(`[DataService] could not ask server {holder.job} to release a lock: {problem}`)
	end
end

local function dataSubscribeRelease()
	local ok, problem = pcall(MessagingService.SubscribeAsync, MessagingService, DataConfig.RELEASE_TOPIC, function(message: any)
		if type(message.Data) ~= "table" then
			return
		end
		dataReleaseSession(message.Data.session)
	end)
	if not ok then
		warn(`[DataService] release requests from other servers are off: {problem}`)
	end
end

local function dataNotifyMail(userId: number)
	local player = Players:GetPlayerByUserId(userId)
	if not player or not dataActive(player) then
		return
	end
	task.spawn(Signal.signalFire, DataService.mailed, player)
end

local function dataSubscribeMail()
	local ok, problem = pcall(MessagingService.SubscribeAsync, MessagingService, DataConfig.MAIL_TOPIC, function(message: any)
		if type(message.Data) ~= "table" or type(message.Data.userId) ~= "number" then
			return
		end
		dataNotifyMail(message.Data.userId)
	end)
	if not ok then
		warn(`[DataService] mail from other servers waits for the next join: {problem}`)
	end
end

local function dataSendSnapshot(player: Player, object: DataObject)
	net.DataTable.Fire(player, { Path = "", Value = DataCodec.dataCodecCopy(object.tables.Public) })
end

local function dataSendChange(player: Player, segments: { string }, value: any, inserted: boolean, index: number?)
	local path = table.concat(segments, ".", 3)
	if inserted then
		net.DataTable.Fire(player, { Path = path, Value = value, Insert = true, Index = index })
		return
	end
	net.DataTable.Fire(player, { Path = path, Value = value })
end

local function dataHandleSave(player: Player, object: DataObject, result: DataObject.SaveResult)
	if result == "LockLost" then
		warn(`[DataService] {player.Name} lost the lock on their data; another server owns it now`)
		DataObject.dataFailObject(object)
		player:Kick(DataConfig.KICK.LockLost)
		return
	end
	if result == "Invalid" and object.failedSaves >= DataConfig.MAX_FAILED_SAVES then
		player:Kick(DataConfig.KICK.Invalid)
	end
end

local function dataAutosave(player: Player, object: DataObject)
	while true do
		task.wait(DataConfig.AUTOSAVE_INTERVAL + math.random() * DataConfig.AUTOSAVE_JITTER)
		if StateMachine.stateGet(object.state) ~= State.Active then
			return
		end
		local values = dataReadOrdered(player, object)
		local result = DataObject.dataSaveObject(object, false)
		dataHandleSave(player, object, result)
		if result == "Saved" then
			dataMirrorOrdered(object, values)
		end
	end
end

local function dataFinish(player: Player, object: DataObject)
	DataObject.dataDestroyObject(object)
	inflight[object] = nil
	mirrored[object] = nil
	Signal.signalFire(DataService.released, player)
end

local function dataRelease(player: Player, object: DataObject)
	local values = dataReadOrdered(player, object)
	local result = DataObject.dataReleaseObject(object)
	if result and result ~= "Released" then
		warn(`[DataService] releasing {player.Name}'s data ended with {result}`)
	end
	if result == "Released" then
		dataMirrorOrdered(object, values)
	end
	dataFinish(player, object)
end

local function dataAdd(player: Player)
	if objects[player] or shuttingDown then
		return
	end
	local object = DataObject.dataCreateObject(player, store, HttpService:GenerateGUID(false))
	objects[player] = object
	inflight[object] = true
	Signal.signalConnect(object.tableChanged, function(section: string, segments: { string }, value: any, inserted: boolean, index: number?)
		if section == "Public" then
			dataSendChange(player, segments, value, inserted, index)
		end
	end)

	local result = DataObject.dataLoadObject(object, migrations, dataRequestRelease)
	if objects[player] ~= object then
		if result == "Loaded" then
			dataRelease(player, object)
		else
			dataFinish(player, object)
		end
		return
	end
	if result ~= "Loaded" then
		objects[player] = nil
		dataFinish(player, object)
		warn(`[DataService] could not load {player.Name}'s data: {result}`)
		player:Kick(DataConfig.KICK[result] or DataConfig.KICK.Error)
		return
	end

	DataObject.dataAttachObject(object, privateRoot)
	mirrored[object] = {}
	Destructor.destructorAdd(object.destructor, task.spawn(dataAutosave, player, object))
	dataSendSnapshot(player, object)
	Signal.signalFire(DataService.loaded, player, object)
end

local function dataRemove(player: Player)
	local object = objects[player]
	objects[player] = nil
	for key in collecting do
		if string.match(key, "^(%d+):") == tostring(player.UserId) then
			collecting[key] = nil
		end
	end
	if not object or StateMachine.stateGet(object.state) == State.Loading then
		return
	end
	dataRelease(player, object)
end

local function dataClose()
	shuttingDown = true
	for player in objects do
		task.spawn(dataRemove, player)
	end
	local deadline = os.clock() + DataConfig.SHUTDOWN_WAIT
	while next(inflight) and os.clock() < deadline do
		task.wait(0.1)
	end
end

local function dataKickAndWait(userId: number)
	local player = Players:GetPlayerByUserId(userId)
	if player then
		player:Kick(DataConfig.KICK.Admin)
	end
	local deadline = os.clock() + DataConfig.RELEASE_WAIT
	while dataIsBusy(userId) and os.clock() < deadline do
		task.wait(0.2)
	end
end

local function dataReadStore(userId: number): (boolean, any)
	local key = dataKey(userId)
	return DataQueue.dataQueueRun(key, Enum.DataStoreRequestType.GetAsync, function()
		return store:GetAsync(key)
	end)
end

local function dataRefuseLocked(userId: number): string?
	local ok, stored = dataReadStore(userId)
	if not ok then
		return `could not read the current data: {stored}`
	end
	if not DataSession.dataSessionIsLocked(stored) then
		return nil
	end
	dataRequestRelease(stored.lock)
	return `the player is online on server {stored.lock.job}; it was asked to release them, run the command again in a few seconds`
end

function DataService.dataGetObject(player: Player): DataObject?
	return dataActive(player)
end

function DataService.dataIsLoaded(player: Player): boolean
	return dataActive(player) ~= nil
end

function DataService.dataWaitObject(player: Player, timeout: number?): DataObject?
	local deadline = os.clock() + (timeout or 60)
	while player.Parent and os.clock() < deadline do
		local object = dataActive(player)
		if object then
			return object
		end
		task.wait(0.1)
	end
	return dataActive(player)
end

function DataService.dataGet(player: Player, path: string): any
	local object = dataActive(player)
	return if object then DataObject.dataGetValue(object, path) else nil
end

function DataService.dataSet(player: Player, path: string, value: any): boolean
	local object = dataActive(player)
	return object ~= nil and DataObject.dataSetValue(object, path, value)
end

function DataService.dataIncrement(player: Player, path: string, delta: number): number?
	local object = dataActive(player)
	return if object then DataObject.dataIncrementValue(object, path, delta) else nil
end

function DataService.dataUpdate(player: Player, path: string, fn: (any) -> any): boolean
	local object = dataActive(player)
	return object ~= nil and DataObject.dataUpdateValue(object, path, fn)
end

function DataService.dataInsert(player: Player, path: string, value: any, index: number?): boolean
	local object = dataActive(player)
	return object ~= nil and DataObject.dataInsertValue(object, path, value, index)
end

function DataService.dataObserve(player: Player, path: string, fn: (any) -> ()): (() -> ())?
	local object = dataActive(player)
	return if object then DataObject.dataObserveValue(object, path, fn) else nil
end

function DataService.dataSaveNow(player: Player): (boolean, string)
	local object = dataActive(player)
	if not object then
		return false, "NotLoaded"
	end
	local result = DataObject.dataSaveObject(object, false)
	dataHandleSave(player, object, result)
	return result == "Saved", result
end

local function dataReceiptIsRecorded(object: DataObject, purchaseId: string): boolean
	local receipts = DataObject.dataGetValue(object, DataConfig.RECEIPTS_PATH)
	return type(receipts) == "table" and table.find(receipts, purchaseId) ~= nil
end

function DataService.dataReceiptGetRobux(receiptInfo: { [string]: any }): number
	if receiptInfo.ProductPurchaseChannel == Enum.ProductPurchaseChannel.AdReward or receiptInfo.CurrencyType ~= Enum.CurrencyType.Robux then
		return 0
	end
	return tonumber(receiptInfo.CurrencySpent) or 0
end

function DataService.dataProcessReceipt(receiptInfo: { [string]: any }, grant: (Player) -> boolean): Enum.ProductPurchaseDecision
	local player = Players:GetPlayerByUserId(receiptInfo.PlayerId)
	local object = if player then dataActive(player) else nil
	if not player or not object then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local purchaseId = tostring(receiptInfo.PurchaseId)
	if not dataReceiptIsRecorded(object, purchaseId) then
		if not grant(player) then
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end
		-- read again: a grant that yields may have let other receipts in
		local receipts = DataObject.dataGetValue(object, DataConfig.RECEIPTS_PATH)
		if type(receipts) ~= "table" then
			receipts = {}
		end
		table.insert(receipts, purchaseId)
		while #receipts > DataConfig.RECEIPT_HISTORY do
			table.remove(receipts, 1)
		end
		DataObject.dataSetValue(object, DataConfig.RECEIPTS_PATH, receipts)
		local spent = DataObject.dataGetValue(object, DataConfig.ROBUX_SPENT_PATH)
		local robux = DataService.dataReceiptGetRobux(receiptInfo)
		DataObject.dataSetValue(object, DataConfig.ROBUX_SPENT_PATH, (if type(spent) == "number" then spent else 0) + robux)
	end
	return if (DataService.dataSaveNow(player)) then Enum.ProductPurchaseDecision.PurchaseGranted else Enum.ProductPurchaseDecision.NotProcessedYet
end

local function dataMailIsOpened(object: DataObject, id: string): boolean
	local opened = DataObject.dataGetValue(object, DataConfig.MAIL_OPENED_PATH)
	return type(opened) == "table" and table.find(opened, id) ~= nil
end

local function dataMailMarkOpened(object: DataObject, id: string)
	DataObject.dataUpdateValue(object, DataConfig.MAIL_OPENED_PATH, function(opened: any): any
		local list = if type(opened) == "table" then opened else {}
		table.insert(list, id)
		while #list > DataConfig.MAIL_OPENED_HISTORY do
			table.remove(list, 1)
		end
		return list
	end)
end

local function dataMailCollectOnce(player: Player, kind: string, open: (Letter) -> boolean): boolean
	local userId = player.UserId
	local key = dataMailKey(userId)
	local read, stored = DataQueue.dataQueueRun(key, Enum.DataStoreRequestType.GetAsync, function()
		-- a letter written a moment ago on another server must not be hidden by this server's read cache
		local options = Instance.new("DataStoreGetOptions")
		options.UseCache = false
		return mailStore:GetAsync(key, options)
	end)
	if not read then
		return false
	end
	local done: { string } = {}
	for _, letter in DataMail.dataMailRead(stored).letters do
		if letter.Kind ~= kind then
			continue
		end
		local object = dataActive(player)
		if not object then
			return false
		end
		if dataMailIsOpened(object, letter.Id) then
			table.insert(done, letter.Id)
			continue
		end
		local ok, given = pcall(open, letter)
		if not ok then
			warn(`[DataService] opening {kind} letter {letter.Id} for {player.Name} failed: {given}`)
			continue
		end
		if not given then
			continue
		end
		dataMailMarkOpened(object, letter.Id)
		table.insert(done, letter.Id)
	end
	if #done == 0 then
		return true
	end
	if not (DataService.dataSaveNow(player)) then
		return false
	end
	local removed = DataQueue.dataQueueRun(key, Enum.DataStoreRequestType.UpdateAsync, function(): any
		DataMail.dataMailRemove(mailStore, key, done, { userId })
		return nil
	end)
	return removed
end

function DataService.dataMailSend(userId: number, letter: Letter): (boolean, DataMail.SendOutcome?)
	if not mailStore then
		return false, nil
	end
	local problem = DataValidate.dataValidateValue(letter, "letter", DataConfig.LIMITS, 1)
	if problem then
		error(`[DataService] refused {problem}`, 2)
	end
	local key = dataMailKey(userId)
	local ok, outcome = DataQueue.dataQueueRun(key, Enum.DataStoreRequestType.UpdateAsync, function()
		return DataMail.dataMailSend(mailStore, key, letter, { userId })
	end)
	if not ok then
		warn(`[DataService] could not send letter {letter.Id} to {userId}: {outcome}`)
		return false, nil
	end
	if outcome ~= "Sent" then
		return outcome == "Duplicate", outcome
	end
	if Players:GetPlayerByUserId(userId) then
		dataNotifyMail(userId)
		return true, outcome
	end
	local published, failure = pcall(MessagingService.PublishAsync, MessagingService, DataConfig.MAIL_TOPIC, { userId = userId })
	if not published then
		warn(`[DataService] letter {letter.Id} waits for {userId}'s next join: {failure}`)
	end
	return true, outcome
end

function DataService.dataMailCollect(player: Player, kind: string, open: (Letter) -> boolean): boolean
	if not dataActive(player) or not mailStore then
		return false
	end
	local key = `{player.UserId}:{kind}`
	if collecting[key] ~= nil then
		collecting[key] = true
		return true
	end
	local ok = true
	repeat
		collecting[key] = false
		ok = dataMailCollectOnce(player, kind, open)
	until not ok or not collecting[key]
	collecting[key] = nil
	return ok
end

function DataService.dataCompile(player: Player): any
	local object = dataActive(player)
	if not object then
		return nil
	end
	return (DataObject.dataCompileObject(object))
end

function DataService.dataReadStored(userId: number): (boolean, any)
	return dataReadStore(userId)
end

function DataService.dataListVersions(userId: number, count: number): (boolean, any)
	local key = dataKey(userId)
	return DataQueue.dataQueueRun(key, Enum.DataStoreRequestType.ListAsync, function()
		local pages = store:ListVersionsAsync(key, Enum.SortDirection.Descending, nil, nil, count)
		local versions: { StoredVersion } = {}
		for _, info in pages:GetCurrentPage() do
			table.insert(versions, { version = info.Version, time = info.CreatedTime, deleted = info.IsDeleted })
		end
		return versions
	end)
end

function DataService.dataRollback(userId: number, version: string): (boolean, string)
	dataKickAndWait(userId)
	local key = dataKey(userId)
	local read, document = DataQueue.dataQueueRun(key, Enum.DataStoreRequestType.GetVersionAsync, function()
		return (store:GetVersionAsync(key, version))
	end)
	if not read then
		return false, `could not read version {version}: {document}`
	end
	if type(document) ~= "table" or type(document.data) ~= "table" or type(document.version) ~= "number" then
		return false, `version {version} holds no player data`
	end
	local written, outcome = DataQueue.dataQueueRun(key, Enum.DataStoreRequestType.UpdateAsync, function()
		return DataSession.dataSessionOverwrite(store, key, document.data, document.version, { userId })
	end)
	if not written then
		return false, `could not write: {outcome}`
	end
	if outcome == "Locked" then
		return false, dataRefuseLocked(userId) or "the data is locked by a live session"
	end
	return true, `restored version {version} (data version {document.version}); it loads on their next join`
end

function DataService.dataWipe(userId: number): (boolean, string)
	dataKickAndWait(userId)
	local refused = dataRefuseLocked(userId)
	if refused then
		return false, refused
	end
	local key = dataKey(userId)
	local ok, problem = DataQueue.dataQueueRun(key, Enum.DataStoreRequestType.SetIncrementAsync, function()
		return store:RemoveAsync(key)
	end)
	if not ok then
		return false, `could not remove: {problem}`
	end
	local orderedKey = tostring(userId)
	for _, ordered in orderedStores do
		local removed, failure = DataQueue.dataQueueRun(`{ordered.name}/{orderedKey}`, Enum.DataStoreRequestType.SetIncrementSortedAsync, function()
			return ordered.store:RemoveAsync(orderedKey)
		end)
		if not removed then
			return false, `wiped {key} but not their {ordered.name} entry: {failure}`
		end
	end
	return true, `wiped {key} and its leaderboard entries; older versions stay listed for 30 days`
end

function DataService.dataSharedGet(key: string): (boolean, any)
	if not sharedStore then
		return false, nil
	end
	return DataQueue.dataQueueRun(key, Enum.DataStoreRequestType.GetAsync, function()
		return sharedStore:GetAsync(key)
	end)
end

function DataService.dataSharedUpdate(key: string, transform: (any) -> any): (boolean, any)
	if not sharedStore then
		return false, nil
	end
	return DataQueue.dataQueueRun(key, Enum.DataStoreRequestType.UpdateAsync, function()
		local written: any = nil
		sharedStore:UpdateAsync(key, function(stored: any): any
			written = transform(stored)
			return written
		end)
		return written
	end)
end

function DataService.dataScanStored(cursor: string?, count: number): (boolean, { StoredPlayer }, string, boolean)
	if not dataIsStoreReal() then
		return false, {}, "", false
	end
	dataWaitHeadroom(Enum.DataStoreRequestType.ListAsync, 1)
	local listed, page = DataQueue.dataQueueRun("Scan", Enum.DataStoreRequestType.ListAsync, function()
		local pages = store:ListKeysAsync(DataConfig.KEY_PREFIX, count, cursor, true)
		local names: { string } = {}
		for _, entry in pages:GetCurrentPage() do
			table.insert(names, entry.KeyName)
		end
		return { names = names, cursor = pages.Cursor, finished = pages.IsFinished }
	end)
	if not listed then
		return false, {}, "", false
	end
	local players: { StoredPlayer } = {}
	for _, name in page.names do
		local userId = tonumber((string.match(name, `^{DataConfig.KEY_PREFIX}(%d+)$`)))
		if not userId then
			continue
		end
		dataWaitHeadroom(Enum.DataStoreRequestType.GetAsync, DataConfig.BACKGROUND_HEADROOM)
		local read, document = DataQueue.dataQueueRun(name, Enum.DataStoreRequestType.GetAsync, function()
			return store:GetAsync(name)
		end)
		if not read then
			return false, {}, "", false
		end
		if type(document) ~= "table" or type(document.data) ~= "table" or type(document.version) ~= "number" then
			continue
		end
		table.insert(players, { userId = userId, version = document.version, data = DataCodec.dataCodecDecode(document.data), meta = document.meta })
	end
	return true, players, page.cursor, page.finished
end

function DataService.dataOrderedRaise(path: string, userId: number, value: number): boolean
	local ordered = orderedStores[path]
	local score = dataOrderedScore(value)
	if not ordered or not score then
		return false
	end
	dataWaitHeadroom(Enum.DataStoreRequestType.SetIncrementSortedAsync, DataConfig.BACKGROUND_HEADROOM)
	local key = tostring(userId)
	local ok, problem = DataQueue.dataQueueRun(`{ordered.name}/{key}`, Enum.DataStoreRequestType.SetIncrementSortedAsync, function()
		return ordered.store:UpdateAsync(key, function(stored: any): any
			if type(stored) == "number" and stored >= score then
				return nil
			end
			return score
		end)
	end)
	if not ok then
		warn(`[DataService] could not raise {userId}'s {path} in {ordered.name}: {problem}`)
	end
	return ok
end

function DataService.dataOrderedTop(path: string, count: number): (boolean, { OrderedEntry })
	local ordered = orderedLive[path]
	if not ordered then
		return false, {}
	end
	local read, page = DataQueue.dataQueueRun(`{ordered.name}/Top`, Enum.DataStoreRequestType.GetSortedAsync, function()
		return ordered.store:GetSortedAsync(false, math.clamp(count, 1, 100)):GetCurrentPage()
	end)
	if not read then
		warn(`[DataService] could not read the top of {ordered.name}: {page}`)
		return false, {}
	end
	local entries: { OrderedEntry } = {}
	for _, entry in page do
		local userId = tonumber(entry.key)
		local value = dataOrderedScore(entry.value)
		if not userId or not value then
			continue
		end
		table.insert(entries, { userId = userId, value = value })
	end
	return true, entries
end

function DataService.dataIsOpen(): boolean
	return open
end

function DataService.dataStartService(netServer: any)
	net = netServer
	migrations = DataMigrate.dataMigrateCollect(Data:FindFirstChild("Migrations"))
	for version = 2, DataConfig.VERSION do
		assert(migrations[version], `[DataService] DataConfig.VERSION is {DataConfig.VERSION} but Migrations/V{version} is missing`)
	end

	privateRoot = Instance.new("Folder")
	privateRoot.Name = DataConfig.PRIVATE_ROOT
	privateRoot.Parent = ServerStorage

	game:BindToClose(dataClose)

	task.spawn(function()
		store = dataOpenStore(DataConfig.STORE_NAME)
		mailStore = dataOpenStore(DataConfig.MAIL_STORE_NAME)
		sharedStore = dataOpenStore(DataConfig.SHARED_STORE_NAME)
		dataOpenOrdered()
		open = true
		Signal.signalFire(DataService.opened)
		task.spawn(dataSubscribeRelease)
		task.spawn(dataSubscribeMail)
		Players.PlayerAdded:Connect(dataAdd)
		Players.PlayerRemoving:Connect(dataRemove)
		for _, player in Players:GetPlayers() do
			task.spawn(dataAdd, player)
		end
	end)
end

return DataService
