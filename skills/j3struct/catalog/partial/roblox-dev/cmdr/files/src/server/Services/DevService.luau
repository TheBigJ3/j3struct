--!strict
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DevConfig = require(ReplicatedStorage.Shared.Dev.DevConfig)
local DevAllowList = require(script.Parent.Parent.Dev.DevAllowList)

local Dev = script.Parent.Parent.Dev

local DevService = {}

local function devIsOwner(player: Player): boolean
	return game.CreatorType == Enum.CreatorType.User and player.UserId == game.CreatorId
end

function DevService.devIsAuthorized(player: Player): boolean
	return RunService:IsStudio() or devIsOwner(player) or table.find(DevAllowList.USER_IDS, player.UserId) ~= nil
end

local function devCheckCommand(context: any): string?
	if not DevService.devIsAuthorized(context.Executor) then
		return "You don't have access to commands."
	end
	return nil
end

local function devCheckName(folder: Instance, name: string)
	local isTool = string.sub(name, 1, 1) == DevConfig.TOOL_PREFIX
	if folder.Name == DevConfig.TOOL_FOLDER and not isTool then
		warn(`[DevService] {name} is a dev tool and should start with {DevConfig.TOOL_PREFIX}`)
	elseif folder.Name == DevConfig.ADMIN_FOLDER and isTool then
		warn(`[DevService] {name} is an admin command and shouldn't start with {DevConfig.TOOL_PREFIX}`)
	end
end

local function devRegisterCommands(registry: any)
	for _, folder in Dev.Commands:GetChildren() do
		if not folder:IsA("Folder") then
			continue
		end
		for _, module in folder:GetChildren() do
			if not module:IsA("ModuleScript") or string.find(module.Name, "Server") then
				continue
			end
			devCheckName(folder, (require(module) :: any).Name)
			registry:RegisterCommand(module, folder:FindFirstChild(module.Name .. "Server"))
		end
	end
end

local function devMarkPlayer(player: Player)
	player:SetAttribute(DevConfig.AUTHORIZED_ATTRIBUTE, DevService.devIsAuthorized(player))
end

function DevService.devStartService(toolStarts: { () -> () }?)
	local Cmdr = require(ServerScriptService.Packages.Cmdr) :: any
	Cmdr.Registry:RegisterTypesIn(Dev.Types)
	devRegisterCommands(Cmdr.Registry)
	Cmdr.Registry:RegisterHook("BeforeRun", devCheckCommand)
	-- set last so it replicates after CmdrClient's whole tree; requiring earlier races its modules' string requires
	ReplicatedStorage:WaitForChild("CmdrClient"):SetAttribute(DevConfig.CONSOLE_READY_ATTRIBUTE, true)

	for _, player in Players:GetPlayers() do
		devMarkPlayer(player)
	end
	Players.PlayerAdded:Connect(devMarkPlayer)

	local starts: { () -> () } = toolStarts or {}
	for _, start in starts do
		start()
	end
end

return DevService
