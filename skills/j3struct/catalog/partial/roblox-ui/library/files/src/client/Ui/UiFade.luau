--!strict
type Entry = { instance: Instance, property: string }

export type Fade = {
	root: Instance,
	stop: (instance: Instance) -> boolean,
	skip: (instance: Instance, property: string) -> boolean,
	entries: { Entry },
	bases: { [Instance]: { [string]: number } },
	alpha: number,
	dirty: boolean,
	connections: { RBXScriptConnection },
}

local UiFade = {}

local function uiFadeTrack(fade: Fade, instance: Instance, property: string)
	if fade.skip(instance, property) then
		return
	end
	local bases = fade.bases[instance]
	if not bases then
		bases = {}
		fade.bases[instance] = bases
	end
	if bases[property] == nil then
		bases[property] = (instance :: any)[property]
	end
	table.insert(fade.entries, { instance = instance, property = property })
end

local function uiFadeCollect(fade: Fade, instance: Instance, isRoot: boolean)
	if not isRoot and fade.stop(instance) then
		return
	end
	-- a CanvasGroup fades everything inside it at once, so nothing below it is touched
	if instance:IsA("CanvasGroup") then
		uiFadeTrack(fade, instance, "GroupTransparency")
		return
	end
	if instance:IsA("GuiObject") then
		uiFadeTrack(fade, instance, "BackgroundTransparency")
	end
	if instance:IsA("TextLabel") or instance:IsA("TextButton") or instance:IsA("TextBox") then
		uiFadeTrack(fade, instance, "TextTransparency")
		uiFadeTrack(fade, instance, "TextStrokeTransparency")
	elseif instance:IsA("ImageLabel") or instance:IsA("ImageButton") or instance:IsA("ViewportFrame") then
		uiFadeTrack(fade, instance, "ImageTransparency")
	elseif instance:IsA("ScrollingFrame") then
		uiFadeTrack(fade, instance, "ScrollBarImageTransparency")
	elseif instance:IsA("UIStroke") or instance:IsA("UIShadow") then
		uiFadeTrack(fade, instance, "Transparency")
	end
	for _, child in instance:GetChildren() do
		uiFadeCollect(fade, child, false)
	end
end

local function uiFadeRebuild(fade: Fade)
	fade.entries = {}
	uiFadeCollect(fade, fade.root, true)
	fade.dirty = false
end

function UiFade.uiFadeCreate(root: Instance, stop: ((instance: Instance) -> boolean)?, skip: ((instance: Instance, property: string) -> boolean)?): Fade
	local fade: Fade = {
		root = root,
		stop = stop or function()
			return false
		end,
		skip = skip or function()
			return false
		end,
		entries = {},
		bases = setmetatable({}, { __mode = "k" }) :: any,
		alpha = -1,
		dirty = true,
		connections = {},
	}
	local function markDirty()
		fade.dirty = true
	end
	table.insert(fade.connections, root.DescendantAdded:Connect(markDirty))
	table.insert(fade.connections, root.DescendantRemoving:Connect(markDirty))
	return fade
end

function UiFade.uiFadeApply(fade: Fade, alpha: number)
	if not fade.dirty and alpha == fade.alpha then
		return
	end
	if fade.dirty then
		uiFadeRebuild(fade)
	end
	fade.alpha = alpha
	for _, entry in fade.entries do
		local instance: any = entry.instance
		instance[entry.property] = 1 - (1 - fade.bases[entry.instance][entry.property]) * alpha
	end
end

function UiFade.uiFadeRefresh(fade: Fade)
	fade.dirty = true
end

function UiFade.uiFadeSetBase(fade: Fade, instance: Instance, property: string, base: number)
	local bases = fade.bases[instance]
	if not bases then
		bases = {}
		fade.bases[instance] = bases
	end
	bases[property] = base
	fade.dirty = true
	if fade.alpha < 0 then
		return
	end
	local written: any = instance
	written[property] = 1 - (1 - base) * fade.alpha
end

function UiFade.uiFadeTracks(fade: Fade, instance: Instance, property: string): boolean
	local bases = fade.bases[instance]
	return bases ~= nil and bases[property] ~= nil
end

function UiFade.uiFadeDestroy(fade: Fade)
	for _, connection in fade.connections do
		connection:Disconnect()
	end
	fade.connections = {}
	fade.entries = {}
end

return UiFade
