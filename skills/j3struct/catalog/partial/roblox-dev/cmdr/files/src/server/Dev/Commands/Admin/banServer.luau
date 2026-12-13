--!strict
local Players = game:GetService("Players")

-- Roblox's limit on BanAsync's DisplayReason
local MAX_REASON = 400
local UNITS: { { suffix: string, seconds: number } } = {
	{ suffix = "w", seconds = 604800 },
	{ suffix = "d", seconds = 86400 },
	{ suffix = "h", seconds = 3600 },
	{ suffix = "m", seconds = 60 },
}

local function banFormatLength(seconds: number): string
	if seconds < 0 then
		return "permanently"
	end
	for _, unit in UNITS do
		if seconds >= unit.seconds then
			return `for {math.floor(seconds / unit.seconds)}{unit.suffix}`
		end
	end
	return `for {seconds}s`
end

return function(context: any, userId: number, seconds: number, reason: string): string
	local moderator: Player = context.Executor
	if userId == moderator.UserId then
		return "You can't ban yourself."
	end
	if #reason > MAX_REASON then
		return `The reason is {#reason} characters; Roblox allows {MAX_REASON}.`
	end
	local found, name = pcall(Players.GetNameFromUserIdAsync, Players, userId)
	local label = if found then `{name} ({userId})` else tostring(userId)
	local ok, problem = pcall(Players.BanAsync, Players, {
		UserIds = { userId },
		ApplyToUniverse = true,
		Duration = seconds,
		DisplayReason = reason,
		PrivateReason = `by {moderator.Name} ({moderator.UserId}): {reason}`,
		ExcludeAltAccounts = false,
	})
	if not ok then
		return `Couldn't ban {label}: {problem}`
	end
	return `Banned {label} {banFormatLength(seconds)}: {reason}`
end
