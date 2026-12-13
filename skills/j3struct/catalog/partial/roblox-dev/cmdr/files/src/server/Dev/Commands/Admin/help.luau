--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DevConfig = require(ReplicatedStorage.Shared.Dev.DevConfig)

local TOOL_PREFIX = DevConfig.TOOL_PREFIX

-- a dynamic argument is shown as it is for an empty earlier argument
local STUB_CONTEXT = {
	GetArgument = function()
		return {
			GetValue = function()
				return nil
			end,
		}
	end,
}

local function helpGetArgs(command: any): { any }
	local found = {}
	for _, arg in command.Args or {} do
		local definition = arg
		if type(arg) == "function" then
			local ok, built = pcall(arg, STUB_CONTEXT)
			definition = if ok then built else nil
		end
		if definition then
			table.insert(found, definition)
		end
	end
	return found
end

local function helpDescribe(command: any): string
	local names = {}
	for _, arg in helpGetArgs(command) do
		table.insert(names, if arg.Optional then `[{arg.Name}]` else `<{arg.Name}>`)
	end
	return `  {command.Name}{if #names > 0 then " " .. table.concat(names, " ") else ""} - {command.Description}`
end

local function helpDetail(command: any): string
	local lines = { helpDescribe(command) }
	for _, arg in helpGetArgs(command) do
		table.insert(lines, `    {arg.Name}{if arg.Optional then " (optional)" else ""}: {arg.Description or arg.Type}`)
	end
	return table.concat(lines, "\n")
end

return {
	Name = "help",
	Description = "Lists every command, or one command's arguments.",
	Args = {
		{
			Type = "command",
			Name = "command",
			Description = "only this command, with what each argument takes",
			Optional = true,
		},
	},
	ClientRun = function(context: any, name: string?): string
		local registry = context.Cmdr.Registry
		if name then
			local command = registry:GetCommand(name)
			return if command then helpDetail(command) else `No command {name}.`
		end
		local tools, others = {}, {}
		for _, command in registry:GetCommands() do
			table.insert(if string.sub(command.Name, 1, 1) == TOOL_PREFIX then tools else others, command)
		end
		local function byName(a: any, b: any): boolean
			return a.Name < b.Name
		end
		table.sort(tools, byName)
		table.sort(others, byName)
		local lines = { `Dev tools (debugging and testing, start with {TOOL_PREFIX}):` }
		for _, command in tools do
			table.insert(lines, helpDescribe(command))
		end
		table.insert(lines, "Admin and general:")
		for _, command in others do
			table.insert(lines, helpDescribe(command))
		end
		table.insert(lines, "help <command> shows what each argument takes.")
		return table.concat(lines, "\n")
	end,
}
