--!strict
local DataStoreService = game:GetService("DataStoreService")

local DataConfig = require(script.Parent.DataConfig)

local DataQueue = {}

local lastWrite: { [string]: number } = {}

local function dataQueueHasBudget(requestType: Enum.DataStoreRequestType): boolean
	local ok, budget = pcall(DataStoreService.GetRequestBudgetForRequestType, DataStoreService, requestType)
	return not ok or budget >= 1
end

local function dataQueueWaitBudget(requestType: Enum.DataStoreRequestType)
	local deadline = os.clock() + DataConfig.BUDGET_WAIT
	while not dataQueueHasBudget(requestType) and os.clock() < deadline do
		task.wait(0.5)
	end
end

function DataQueue.dataQueueRun(key: string, requestType: Enum.DataStoreRequestType, body: () -> any): (boolean, any)
	local writes = requestType ~= Enum.DataStoreRequestType.GetAsync and requestType ~= Enum.DataStoreRequestType.GetSortedAsync
	local lastError: any = nil
	for attempt = 1, DataConfig.REQUEST_ATTEMPTS do
		if writes then
			local wait = (lastWrite[key] or -math.huge) + DataConfig.WRITE_COOLDOWN - os.clock()
			if wait > 0 then
				task.wait(wait)
			end
		end
		dataQueueWaitBudget(requestType)
		local ok, result = pcall(body)
		if writes then
			lastWrite[key] = os.clock()
		end
		if ok then
			return true, result
		end
		lastError = result
		warn(`[DataQueue] {key} request failed (attempt {attempt}/{DataConfig.REQUEST_ATTEMPTS}): {result}`)
		if attempt < DataConfig.REQUEST_ATTEMPTS then
			task.wait(DataConfig.REQUEST_BACKOFF * 2 ^ (attempt - 1))
		end
	end
	return false, lastError
end

return DataQueue
