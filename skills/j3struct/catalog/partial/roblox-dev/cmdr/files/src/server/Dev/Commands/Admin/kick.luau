--!strict
local args: { any } = {
	{
		Type = "player",
		Name = "player",
		Description = "who to kick, from this server",
	},
	{
		Type = "string",
		Name = "reason",
		Description = "shown to them; the rest of the line, no quotes needed",
	},
}

return {
	Name = "kick",
	Description = "Kicks a player from this server with a reason.",
	Args = args,
}
