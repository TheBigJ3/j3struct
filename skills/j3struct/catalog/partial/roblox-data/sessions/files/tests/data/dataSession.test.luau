--!strict
local Test = require("../loader")

local DataSession = Test.load("src/server/Data/DataSession")
local DataMemoryStore = Test.load("src/server/Data/DataMemoryStore")
local DataConfig = Test.load("src/server/Data/DataConfig")
local check = Test.check

local KEY = "Player_1"
local USERS = { 1 }
local VERSION = 2

local function fresh()
	return { Public = { Object = { Level = 1 }, Table = {} }, Private = { Object = {}, Table = {} } }
end

local function lock(session: string, time: number)
	return { session = session, job = "job-" .. session, place = 1, time = time }
end

local store = DataMemoryStore.dataMemoryCreate()

do
	local acquired = DataSession.dataSessionAcquire(store, KEY, lock("A", 1000), VERSION, fresh, USERS)
	check(acquired.decision == "Create" and acquired.document ~= nil, "(1) a new player gets a fresh document")
	check(store.entries[KEY].lock.session == "A", "(1) and the lock is written with it")
	local again = DataSession.dataSessionAcquire(store, KEY, lock("A", 1010), VERSION, fresh, USERS)
	check(again.decision == "Acquire", "(1) the same session acquires again")
end

do
	local writes = store.writes
	local blocked = DataSession.dataSessionAcquire(store, KEY, lock("B", 1020), VERSION, fresh, USERS)
	print(`(2) second server: {blocked.decision}, holder {blocked.holder and blocked.holder.session}`)
	check(blocked.decision == "Locked", "(2) another session is refused while the lock is fresh")
	check(blocked.holder ~= nil and blocked.holder.session == "A", "(2) and is told who holds it, to ask for a release")
	check(store.writes == writes, "(2) a refused acquire writes nothing")
end

do
	local saved = DataSession.dataSessionSave(store, KEY, "A", { Public = { Object = { Level = 5 }, Table = {} }, Private = { Object = {}, Table = {} } }, VERSION, false, USERS, 1100)
	check(saved == "Saved", "(3) the owner saves")
	check(store.entries[KEY].lock.time == 1100, "(3) saving refreshes the lock")
	check(store.entries[KEY].meta.saves == 1, "(3) saves are counted")
end

do
	local stale = 1100 + DataConfig.LOCK_STALE + 1
	local stolen = DataSession.dataSessionAcquire(store, KEY, lock("B", stale), VERSION, fresh, USERS)
	check(stolen.decision == "Steal", "(4) a lock past LOCK_STALE is taken over")
	check(stolen.document.data.Public.Object.Level == 5, "(4) the new owner gets the last saved data")
	local late = DataSession.dataSessionSave(store, KEY, "A", { Public = { Object = { Level = 99 }, Table = {} }, Private = { Object = {}, Table = {} } }, VERSION, false, USERS, stale + 1)
	print(`(4) frozen server's late save: {late}`)
	check(late == "LockLost", "(4) the old owner can no longer write (no duplication across servers)")
	check(store.entries[KEY].data.Public.Object.Level == 5, "(4) its late data was not written")
end

do
	local released = DataSession.dataSessionSave(store, KEY, "B", nil, VERSION, true, USERS, 2000)
	check(released == "Released", "(5) an unlock-only release succeeds")
	check(store.entries[KEY].lock == nil, "(5) and clears the lock")
	check(store.entries[KEY].data.Public.Object.Level == 5, "(5) and keeps the last good data")
	check(DataSession.dataSessionSave(store, KEY, "B", fresh(), VERSION, false, USERS, 2001) == "LockLost", "(5) nothing writes after a release")
	local next = DataSession.dataSessionAcquire(store, KEY, lock("C", 2002), VERSION, fresh, USERS)
	check(next.decision == "Acquire", "(5) a released key is free for the next server")
end

do
	local refused = DataSession.dataSessionOverwrite(store, KEY, fresh(), 1, USERS, 2003)
	check(refused == "Locked", "(6) moderation overwrites wait for live sessions")
	DataSession.dataSessionSave(store, KEY, "C", nil, VERSION, true, USERS, 2004)
	local written = DataSession.dataSessionOverwrite(store, KEY, fresh(), 1, USERS, 2005)
	check(written == "Written" and store.entries[KEY].version == 1 and store.entries[KEY].lock == nil, "(6) and write once it is free, at the restored version")
end

do
	store.entries.Player_2 = { version = VERSION + 1, data = fresh(), meta = {} }
	local outdated = DataSession.dataSessionAcquire(store, "Player_2", lock("D", 3000), VERSION, fresh, { 2 })
	check(outdated.decision == "Outdated" and store.entries.Player_2.lock == nil, "(7) an old server refuses newer data without locking it")
	store.entries.Player_3 = "garbage"
	local corrupt = DataSession.dataSessionAcquire(store, "Player_3", lock("D", 3000), VERSION, fresh, { 3 })
	check(corrupt.decision == "Corrupt" and store.entries.Player_3 == "garbage", "(7) an unreadable document is refused and left as it is")
end

Test.finish()
