--!strict
local args: { any } = {
	{
		Type = "playerId",
		Name = "player",
		Description = "a player in this server, any username, or #userId for someone elsewhere or offline",
	},
	{
		Type = "banLength",
		Name = "length",
		Description = "perm, or a duration like 30m, 1d, 2w",
	},
	{
		Type = "string",
		Name = "reason",
		Description = "shown to them whenever they try to join; the rest of the line, no quotes needed",
	},
}

return {
	Name = "ban",
	Description = "Bans a player from every server through Roblox's ban system, including their alt accounts; it reaches players on other servers and offline.",
	Args = args,
}
