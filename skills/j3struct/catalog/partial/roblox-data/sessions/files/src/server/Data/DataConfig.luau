--!strict
local DataConfig = {}

DataConfig.VERSION = 1

DataConfig.TEMPLATE = {
	Public = {
		Object = {},
		Table = {},
	},
	Private = {
		Object = {},
		Table = {
			Monetization = {
				TotalSpent = 0,
				Receipts = {},
			},
			Mail = {
				Opened = {},
			},
		},
	},
}

DataConfig.RECEIPTS_PATH = "Private.Table.Monetization.Receipts"
DataConfig.ROBUX_SPENT_PATH = "Private.Table.Monetization.TotalSpent"
DataConfig.MAIL_OPENED_PATH = "Private.Table.Mail.Opened"

DataConfig.STORE_NAME = "PlayerData_V1"
-- live servers use the default "global" scope, so Studio opens every store under this one and never touches live data
DataConfig.STUDIO_SCOPE = "Studio"
DataConfig.STUDIO_MEMORY_STORE = false
DataConfig.KEY_PREFIX = "Player_"
DataConfig.MAIL_STORE_NAME = "PlayerMail_V1"
DataConfig.MAIL_KEY_PREFIX = "Mail_"
DataConfig.MAIL_TOPIC = "DataMail"
DataConfig.SHARED_STORE_NAME = "SharedData_V1"
DataConfig.PRIVATE_ROOT = "PlayerData"

export type Ordered = {
	path: string,
	name: string,
}

local ORDERED: { Ordered } = {}
DataConfig.ORDERED = ORDERED

DataConfig.AUTOSAVE_INTERVAL = 60
DataConfig.AUTOSAVE_JITTER = 15
DataConfig.LOCK_STALE = 300
DataConfig.LOAD_ATTEMPTS = 7
DataConfig.LOAD_RETRY_DELAY = 5
DataConfig.RELEASE_TOPIC = "DataRelease"
DataConfig.RELEASE_WAIT = 30
DataConfig.SHUTDOWN_WAIT = 25

DataConfig.REQUEST_ATTEMPTS = 5
DataConfig.REQUEST_BACKOFF = 1
DataConfig.WRITE_COOLDOWN = 6
DataConfig.BUDGET_WAIT = 10
DataConfig.BACKGROUND_HEADROOM = 20

DataConfig.MAX_FAILED_SAVES = 3
DataConfig.SIZE_WARN = 3_000_000
DataConfig.SIZE_LIMIT = 3_900_000
DataConfig.RECEIPT_HISTORY = 100
DataConfig.MAIL_LIMIT = 100
DataConfig.MAIL_OPENED_HISTORY = 200

DataConfig.LIMITS = {
	maxDepth = 16,
	maxString = 100_000,
	maxKey = 100,
	allowArrays = true,
}

local KICK: { [string]: string } = {
	Locked = "Your data is still saving on another server. Please rejoin in a moment.",
	Outdated = "This server is running an older version of the game. Please rejoin.",
	Corrupt = "Your data could not be loaded safely. Please contact support.",
	Error = "Your data could not be loaded right now. Please rejoin.",
	LockLost = "Your data was loaded on another server.",
	Invalid = "Your data could not be saved. Please rejoin.",
	Released = "You joined another server.",
	Admin = "Your data is being restored by a moderator. Please rejoin in a minute.",
}
DataConfig.KICK = KICK

return DataConfig
