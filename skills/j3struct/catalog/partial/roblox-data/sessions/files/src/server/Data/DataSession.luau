--!strict
local DataConfig = require(script.Parent.DataConfig)

export type Lock = {
	session: string,
	job: string,
	place: number,
	time: number,
}

export type Meta = {
	created: number,
	saves: number,
	saved: number,
}

export type Document = {
	version: number,
	data: any,
	lock: Lock?,
	meta: Meta,
}

export type Decision = string

export type Acquired = {
	decision: Decision,
	document: Document?,
	holder: Lock?,
}

export type SaveOutcome = string

export type OverwriteOutcome = string

local DataSession = {}

local function dataSessionIsDocument(stored: any): boolean
	return type(stored) == "table" and type(stored.version) == "number" and type(stored.data) == "table"
end

local function dataSessionIsLockFresh(lock: any, now: number): boolean
	return type(lock) == "table" and type(lock.time) == "number" and now - lock.time < DataConfig.LOCK_STALE
end

function DataSession.dataSessionDecide(stored: any, session: string, now: number, version: number): Decision
	if stored == nil then
		return "Create"
	end
	if not dataSessionIsDocument(stored) then
		return "Corrupt"
	end
	if stored.version > version then
		return "Outdated"
	end
	local lock = stored.lock
	if lock == nil or (type(lock) == "table" and lock.session == session) then
		return "Acquire"
	end
	return if dataSessionIsLockFresh(lock, now) then "Locked" else "Steal"
end

function DataSession.dataSessionAcquire(store: any, key: string, lock: Lock, version: number, fresh: () -> any, userIds: { number }): Acquired
	local result: Acquired = { decision = "Locked" }
	store:UpdateAsync(key, function(stored: any): (any, { number }?)
		local decision = DataSession.dataSessionDecide(stored, lock.session, lock.time, version)
		result = { decision = decision, holder = if type(stored) == "table" and type(stored.lock) == "table" then stored.lock else nil }
		if decision == "Create" then
			local document: Document = {
				version = version,
				data = fresh(),
				lock = lock,
				meta = { created = lock.time, saves = 0, saved = lock.time },
			}
			result.document = document
			return document, userIds
		end
		if decision ~= "Acquire" and decision ~= "Steal" then
			return nil
		end
		stored.lock = lock
		if type(stored.meta) ~= "table" then
			stored.meta = { created = lock.time, saves = 0, saved = lock.time }
		end
		result.document = stored
		return stored, userIds
	end)
	return result
end

function DataSession.dataSessionSave(store: any, key: string, session: string, data: any?, version: number, release: boolean, userIds: { number }, now: number?): SaveOutcome
	local outcome: SaveOutcome = "LockLost"
	store:UpdateAsync(key, function(stored: any): (any, { number }?)
		outcome = "LockLost"
		if not dataSessionIsDocument(stored) or type(stored.lock) ~= "table" or stored.lock.session ~= session then
			return nil
		end
		local time = now or os.time()
		if type(stored.meta) ~= "table" then
			stored.meta = { created = time, saves = 0, saved = time }
		end
		if data ~= nil then
			stored.data = data
			stored.version = version
			stored.meta.saves = (tonumber(stored.meta.saves) or 0) + 1
			stored.meta.saved = time
		end
		if release then
			stored.lock = nil
		else
			stored.lock.time = time
		end
		outcome = if release then "Released" else "Saved"
		return stored, userIds
	end)
	return outcome
end

function DataSession.dataSessionOverwrite(store: any, key: string, data: any, version: number, userIds: { number }, now: number?): OverwriteOutcome
	local outcome: OverwriteOutcome = "Missing"
	store:UpdateAsync(key, function(stored: any): (any, { number }?)
		local time = now or os.time()
		if dataSessionIsDocument(stored) and dataSessionIsLockFresh(stored.lock, time) then
			outcome = "Locked"
			return nil
		end
		local meta = if dataSessionIsDocument(stored) and type(stored.meta) == "table" then stored.meta else { created = time, saves = 0, saved = time }
		meta.saved = time
		outcome = "Written"
		return { version = version, data = data, lock = nil, meta = meta }, userIds
	end)
	return outcome
end

function DataSession.dataSessionIsLocked(stored: any, now: number?): boolean
	return dataSessionIsDocument(stored) and dataSessionIsLockFresh(stored.lock, now or os.time())
end

return DataSession
