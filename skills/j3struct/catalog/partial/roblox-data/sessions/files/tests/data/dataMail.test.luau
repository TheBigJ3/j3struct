--!strict
local Test = require("../loader")

local DataMail = Test.load("src/server/Data/DataMail")
local DataMemoryStore = Test.load("src/server/Data/DataMemoryStore")
local DataConfig = Test.load("src/server/Data/DataConfig")
local check = Test.check

local KEY = "Mail_1"
local USERS = { 1 }

local function letter(id: string)
	return { Id = id, Kind = "Gift", From = 2, Time = 1000, Body = { Gamepass = 5 } }
end

local store = DataMemoryStore.dataMemoryCreate()

do
	check(DataMail.dataMailSend(store, KEY, letter("A"), USERS) == "Sent", "(1) a letter is sent")
	local writes = store.writes
	check(DataMail.dataMailSend(store, KEY, letter("A"), USERS) == "Duplicate", "(1) the same Id again is a duplicate")
	check(store.writes == writes, "(1) and writes nothing")
	check(#DataMail.dataMailRead(store.entries[KEY]).letters == 1, "(1) one letter waits")
end

do
	DataMail.dataMailSend(store, KEY, letter("B"), USERS)
	DataMail.dataMailRemove(store, KEY, { "A" }, USERS)
	local mailbox = DataMail.dataMailRead(store.entries[KEY])
	check(#mailbox.letters == 1 and mailbox.letters[1].Id == "B", "(2) removing takes out only the opened letter")
	check(table.find(mailbox.opened, "A") ~= nil, "(2) and remembers its id")
	check(DataMail.dataMailSend(store, KEY, letter("A"), USERS) == "Duplicate", "(2) a resend of an opened letter is refused")
end

do
	local full = DataMemoryStore.dataMemoryCreate()
	for i = 1, DataConfig.MAIL_LIMIT do
		DataMail.dataMailSend(full, KEY, letter(`L{i}`), USERS)
	end
	check(DataMail.dataMailSend(full, KEY, letter("Over"), USERS) == "Full", "(3) a full mailbox refuses a new letter")
	print(`(3) refused at {#DataMail.dataMailRead(full.entries[KEY]).letters} letters (MAIL_LIMIT {DataConfig.MAIL_LIMIT})`)
end

do
	local ids = {}
	for i = 1, DataConfig.MAIL_OPENED_HISTORY + 5 do
		table.insert(ids, `O{i}`)
	end
	local history = DataMemoryStore.dataMemoryCreate()
	DataMail.dataMailRemove(history, KEY, ids, USERS)
	local opened = DataMail.dataMailRead(history.entries[KEY]).opened
	check(#opened == DataConfig.MAIL_OPENED_HISTORY, "(4) opened ids are capped at MAIL_OPENED_HISTORY")
	check(opened[#opened] == ids[#ids] and table.find(opened, "O1") == nil, "(4) the oldest are dropped first")
end

do
	local mailbox = DataMail.dataMailRead({ letters = { letter("Good"), { Id = 3 }, "junk" }, opened = { "X", 4 } })
	check(#mailbox.letters == 1 and #mailbox.opened == 1, "(5) malformed letters and ids are ignored on read")
	check(#DataMail.dataMailRead(nil).letters == 0, "(5) no mailbox reads as empty")
end

Test.finish()
