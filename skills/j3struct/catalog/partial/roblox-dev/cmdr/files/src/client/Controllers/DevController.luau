--!strict
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DevConfig = require(ReplicatedStorage.Shared.Dev.DevConfig)

local DevController = {}

local toolsStarted = false
local pendingStarts: { () -> () } = {}

local function devIsAuthorized(): boolean
	return Players.LocalPlayer:GetAttribute(DevConfig.AUTHORIZED_ATTRIBUTE) == true
end

local function devStartTools()
	if toolsStarted or not devIsAuthorized() then
		return
	end
	toolsStarted = true
	for _, start in pendingStarts do
		start()
	end
end

-- commands that only run on the client never reach the server's hook, so authorization is checked here too
local function devCheckCommand(_context: any): string?
	if not devIsAuthorized() then
		return "You don't have access to commands."
	end
	return nil
end

function DevController.devStartController(toolStarts: { () -> () }?)
	pendingStarts = toolStarts or {}
	task.spawn(function()
		local cmdrClient = ReplicatedStorage:WaitForChild("CmdrClient")
		if not cmdrClient:GetAttribute(DevConfig.CONSOLE_READY_ATTRIBUTE) then
			cmdrClient:GetAttributeChangedSignal(DevConfig.CONSOLE_READY_ATTRIBUTE):Wait()
		end
		local cmdr = require(cmdrClient) :: any
		cmdr:SetActivationKeys({ DevConfig.ACTIVATION_KEY })
		cmdr.Registry:RegisterHook("BeforeRun", devCheckCommand)
		local function devApplyAccess()
			cmdr:SetEnabled(devIsAuthorized())
			devStartTools()
		end
		Players.LocalPlayer:GetAttributeChangedSignal(DevConfig.AUTHORIZED_ATTRIBUTE):Connect(devApplyAccess)
		devApplyAccess()
	end)
end

return DevController
