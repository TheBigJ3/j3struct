--!strict
return function(context: any, target: Player, reason: string): string
	local moderator: Player = context.Executor
	if target == moderator then
		return "You can't kick yourself."
	end
	target:Kick(reason)
	return `Kicked {target.Name}: {reason}`
end
