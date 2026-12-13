--!strict
local UiFade = require(script.Parent.UiFade)

export type Transition = {
	fades: boolean,
	damping: number,
	capture: (gui: Instance, stop: (instance: Instance) -> boolean) -> any,
	apply: (captured: any, alpha: number, raw: number) -> (),
	refresh: ((captured: any) -> ())?,
	release: ((captured: any) -> ())?,
}

type Placed = { instance: GuiObject, base: UDim2 }
type Scaled = { instance: UIScale, base: number }

local UiTransition = {}

local function uiTransitionGetScale(target: GuiObject): UIScale
	local existing = target:FindFirstChildOfClass("UIScale")
	if existing then
		return existing
	end
	local created = Instance.new("UIScale")
	created.Parent = target
	return created
end

local function uiTransitionGetTargets(gui: Instance): { GuiObject }
	if gui:IsA("GuiObject") then
		return { gui }
	end
	local targets = {}
	for _, child in gui:GetChildren() do
		if child:IsA("GuiObject") then
			table.insert(targets, child)
		end
	end
	return targets
end

UiTransition.NONE = {
	fades = false,
	damping = 1,
	capture = function()
		return nil
	end,
	apply = function() end,
} :: Transition

UiTransition.FADE = {
	fades = true,
	damping = 1,
	capture = function(gui: Instance, stop: (instance: Instance) -> boolean): any
		return UiFade.uiFadeCreate(gui, stop)
	end,
	apply = function(fade: UiFade.Fade, alpha: number)
		UiFade.uiFadeApply(fade, alpha)
	end,
	refresh = UiFade.uiFadeRefresh,
	release = UiFade.uiFadeDestroy,
} :: Transition

function UiTransition.uiTransitionSlide(offset: UDim2, damping: number?): Transition
	return {
		fades = false,
		damping = damping or 1,
		capture = function(gui: Instance): any
			local placed: { Placed } = {}
			for _, target in uiTransitionGetTargets(gui) do
				table.insert(placed, { instance = target, base = target.Position })
			end
			return placed
		end,
		apply = function(placed: { Placed }, _alpha: number, raw: number)
			local away = 1 - raw
			for _, entry in placed do
				local base = entry.base
				entry.instance.Position = UDim2.new(
					base.X.Scale + offset.X.Scale * away,
					base.X.Offset + offset.X.Offset * away,
					base.Y.Scale + offset.Y.Scale * away,
					base.Y.Offset + offset.Y.Offset * away
				)
			end
		end,
	}
end

function UiTransition.uiTransitionScale(from: number, damping: number?): Transition
	return {
		fades = false,
		damping = damping or 1,
		capture = function(gui: Instance): any
			local scaled: { Scaled } = {}
			for _, target in uiTransitionGetTargets(gui) do
				local scale = uiTransitionGetScale(target)
				table.insert(scaled, { instance = scale, base = scale.Scale })
			end
			return scaled
		end,
		apply = function(scaled: { Scaled }, _alpha: number, raw: number)
			local factor = math.max(from + (1 - from) * raw, 0)
			for _, entry in scaled do
				entry.instance.Scale = entry.base * factor
			end
		end,
	}
end

function UiTransition.uiTransitionCombine(transitions: { Transition }): Transition
	local fades, damping = false, 1
	for _, transition in transitions do
		fades = fades or transition.fades
		damping = math.min(damping, transition.damping)
	end
	return {
		fades = fades,
		damping = damping,
		capture = function(gui: Instance, stop: (instance: Instance) -> boolean): any
			local captured = {}
			for index, transition in transitions do
				captured[index] = transition.capture(gui, stop)
			end
			return captured
		end,
		apply = function(captured: { any }, alpha: number, raw: number)
			for index, transition in transitions do
				transition.apply(captured[index], alpha, raw)
			end
		end,
		refresh = function(captured: { any })
			for index, transition in transitions do
				if transition.refresh then
					transition.refresh(captured[index])
				end
			end
		end,
		release = function(captured: { any })
			for index, transition in transitions do
				if transition.release then
					transition.release(captured[index])
				end
			end
		end,
	}
end

UiTransition.POP = UiTransition.uiTransitionCombine({ UiTransition.FADE, UiTransition.uiTransitionScale(0.85, 0.6) })
UiTransition.RISE = UiTransition.uiTransitionCombine({ UiTransition.FADE, UiTransition.uiTransitionSlide(UDim2.fromOffset(0, 16)) })

return UiTransition
