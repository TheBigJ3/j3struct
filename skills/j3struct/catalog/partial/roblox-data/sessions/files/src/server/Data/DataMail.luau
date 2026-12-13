--!strict
local DataConfig = require(script.Parent.DataConfig)

export type Letter = {
	Id: string,
	Kind: string,
	From: number?,
	Time: number,
	Body: { [string]: any },
}

export type Mailbox = {
	letters: { Letter },
	opened: { string },
}

export type SendOutcome = string

local DataMail = {}

local function dataMailIsLetter(letter: any): boolean
	return type(letter) == "table"
		and type(letter.Id) == "string"
		and type(letter.Kind) == "string"
		and type(letter.Time) == "number"
		and type(letter.Body) == "table"
end

function DataMail.dataMailRead(stored: any): Mailbox
	local mailbox: Mailbox = { letters = {}, opened = {} }
	if type(stored) ~= "table" then
		return mailbox
	end
	if type(stored.letters) == "table" then
		for _, letter in stored.letters do
			if dataMailIsLetter(letter) then
				table.insert(mailbox.letters, letter)
			end
		end
	end
	if type(stored.opened) == "table" then
		for _, id in stored.opened do
			if type(id) == "string" then
				table.insert(mailbox.opened, id)
			end
		end
	end
	return mailbox
end

function DataMail.dataMailHolds(mailbox: Mailbox, id: string): boolean
	if table.find(mailbox.opened, id) then
		return true
	end
	for _, letter in mailbox.letters do
		if letter.Id == id then
			return true
		end
	end
	return false
end

function DataMail.dataMailSend(store: any, key: string, letter: Letter, userIds: { number }): SendOutcome
	local outcome: SendOutcome = "Sent"
	store:UpdateAsync(key, function(stored: any): (any, { number }?)
		local mailbox = DataMail.dataMailRead(stored)
		if DataMail.dataMailHolds(mailbox, letter.Id) then
			outcome = "Duplicate"
			return nil
		end
		if #mailbox.letters >= DataConfig.MAIL_LIMIT then
			outcome = "Full"
			return nil
		end
		outcome = "Sent"
		table.insert(mailbox.letters, letter)
		return mailbox, userIds
	end)
	return outcome
end

function DataMail.dataMailRemove(store: any, key: string, ids: { string }, userIds: { number })
	store:UpdateAsync(key, function(stored: any): (any, { number }?)
		local mailbox = DataMail.dataMailRead(stored)
		local kept: { Letter } = {}
		for _, letter in mailbox.letters do
			if not table.find(ids, letter.Id) then
				table.insert(kept, letter)
			end
		end
		mailbox.letters = kept
		for _, id in ids do
			if not table.find(mailbox.opened, id) then
				table.insert(mailbox.opened, id)
			end
		end
		while #mailbox.opened > DataConfig.MAIL_OPENED_HISTORY do
			table.remove(mailbox.opened, 1)
		end
		return mailbox, userIds
	end)
end

return DataMail
