--!strict
export type Reasons = { [string]: { [string]: true } }

local UiReasons = {}

function UiReasons.uiReasonsCreate(): Reasons
	return {}
end

function UiReasons.uiReasonsAdd(reasons: Reasons, group: string, reason: string)
	local set = reasons[group]
	if not set then
		set = {}
		reasons[group] = set
	end
	set[reason] = true
end

function UiReasons.uiReasonsRemove(reasons: Reasons, group: string, reason: string)
	local set = reasons[group]
	if not set then
		return
	end
	set[reason] = nil
	if next(set) == nil then
		reasons[group] = nil
	end
end

function UiReasons.uiReasonsHas(reasons: Reasons, group: string, except: string?): boolean
	local set = reasons[group]
	if not set then
		return false
	end
	for reason in set do
		if reason ~= except then
			return true
		end
	end
	return false
end

function UiReasons.uiReasonsGet(reasons: Reasons, group: string): { string }
	local list = {}
	local set: { [string]: true } = reasons[group] or {}
	for reason in set do
		table.insert(list, reason)
	end
	table.sort(list)
	return list
end

return UiReasons
