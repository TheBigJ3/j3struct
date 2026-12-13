--!strict
export type Overrides = { [string]: { [string]: any } }

export type Adjust = (value: any) -> any

export type Target = {
	instance: Instance,
	base: { [string]: any },
	overrides: Overrides,
	resolved: { [string]: any },
	-- several owners may offset one property (the canvas push and a screen's slide); each holds its own key
	adjusts: { [string]: { [string]: Adjust } },
	connection: RBXScriptConnection?,
}

export type Write = (instance: Instance, property: string, value: any) -> ()

export type Variants = {
	targets: { Target },
	byInstance: { [Instance]: Target },
	active: { string },
	locals: { [Instance]: { string } },
	write: Write?,
}

local SEPARATOR = "_"
local VISIBLE = "Visible"
local ATTRIBUTE_PREFIX = "Ui"

local UiVariants = {}

function UiVariants.uiVariantsIsAttribute(property: string): boolean
	return string.sub(property, 1, #ATTRIBUTE_PREFIX) == ATTRIBUTE_PREFIX
end

function UiVariants.uiVariantsGetProperty(instance: Instance, property: string): any
	if UiVariants.uiVariantsIsAttribute(property) then
		return instance:GetAttribute(property)
	end
	return (instance :: any)[property]
end

function UiVariants.uiVariantsSetProperty(instance: Instance, property: string, value: any)
	if UiVariants.uiVariantsIsAttribute(property) then
		instance:SetAttribute(property, value)
		return
	end
	local written: any = instance
	written[property] = value
end

function UiVariants.uiVariantsParseName(attribute: string): (string?, string?)
	local variant, property = string.match(attribute, "^(%u%w*)" .. SEPARATOR .. "(%u%w*)$")
	return variant, property
end

function UiVariants.uiVariantsParse(attributes: { [string]: any }, names: { [string]: true }?): Overrides
	local overrides: Overrides = {}
	for attribute, value in attributes do
		local variant, property = UiVariants.uiVariantsParseName(attribute)
		if not variant or not property or (names and not names[variant]) then
			continue
		end
		local byVariant = overrides[property]
		if not byVariant then
			byVariant = {}
			overrides[property] = byVariant
		end
		byVariant[variant] = value
	end
	return overrides
end

function UiVariants.uiVariantsResolve(property: string, base: any, byVariant: { [string]: any }, active: { string }): any
	if property == VISIBLE then
		for _, variant in active do
			if byVariant[variant] == false then
				return false
			end
		end
		return base
	end
	local value = base
	for _, variant in active do
		local override = byVariant[variant]
		if override ~= nil then
			value = override
		end
	end
	return value
end

function UiVariants.uiVariantsMergeActive(active: { string }, extra: { { string } }): { string }
	local merged = table.clone(active)
	for _, names in extra do
		table.move(names, 1, #names, #merged + 1, merged)
	end
	return merged
end

function UiVariants.uiVariantsConvert(base: any, value: any): any
	if typeof(base) == "EnumItem" and type(value) == "string" then
		local enumName = string.gsub(tostring(base.EnumType), "^Enum%.", "")
		return (Enum :: any)[enumName][value]
	end
	if typeof(base) == "Font" and type(value) == "string" then
		return Font.new(base.Family, (Enum.FontWeight :: any)[value], base.Style)
	end
	return value
end

local function uiVariantsWrite(variants: Variants, target: Target, property: string, value: any)
	if target.resolved[property] == value then
		return
	end
	target.resolved[property] = value
	local write = variants.write
	if write then
		write(target.instance, property, value)
		return
	end
	UiVariants.uiVariantsSetProperty(target.instance, property, value)
end

local function uiVariantsGetActive(variants: Variants, target: Target): { string }
	if next(variants.locals) == nil then
		return variants.active
	end
	local extra: { { string } } = {}
	for root, names in variants.locals do
		if target.instance == root or target.instance:IsDescendantOf(root) then
			table.insert(extra, names)
		end
	end
	if #extra == 0 then
		return variants.active
	end
	return UiVariants.uiVariantsMergeActive(variants.active, extra)
end

local function uiVariantsApplyProperty(variants: Variants, target: Target, property: string)
	local base = target.base[property]
	local value = UiVariants.uiVariantsConvert(base, UiVariants.uiVariantsResolve(property, base, target.overrides[property], uiVariantsGetActive(variants, target)))
	local adjusts = target.adjusts[property]
	if adjusts then
		local keys: { string } = {}
		for key in adjusts do
			table.insert(keys, key)
		end
		table.sort(keys)
		for _, key in keys do
			value = adjusts[key](value)
		end
	end
	uiVariantsWrite(variants, target, property, value)
end

local function uiVariantsApplyTarget(variants: Variants, target: Target)
	for property in target.overrides do
		uiVariantsApplyProperty(variants, target, property)
	end
end

local function uiVariantsFollowVisible(variants: Variants, target: Target)
	local instance = target.instance
	if not instance:IsA("GuiObject") then
		return
	end
	target.connection = instance:GetPropertyChangedSignal(VISIBLE):Connect(function()
		local current = instance.Visible
		if current == target.resolved[VISIBLE] then
			return
		end
		target.base[VISIBLE] = current
		target.resolved[VISIBLE] = current
		uiVariantsApplyProperty(variants, target, VISIBLE)
	end)
end

function UiVariants.uiVariantsCreate(root: Instance, names: { string }?): Variants
	local nameSet: { [string]: true }? = nil
	if names then
		local set: { [string]: true } = {}
		for _, name in names do
			set[name] = true
		end
		nameSet = set
	end
	local variants: Variants = { targets = {}, byInstance = {}, active = {}, locals = {}, write = nil }
	local instances = root:GetDescendants()
	table.insert(instances, 1, root)
	for _, instance in instances do
		local overrides = UiVariants.uiVariantsParse(instance:GetAttributes(), nameSet)
		if next(overrides) == nil then
			continue
		end
		local target: Target = { instance = instance, base = {}, overrides = overrides, resolved = {}, adjusts = {}, connection = nil }
		for property in overrides do
			local value = UiVariants.uiVariantsGetProperty(instance, property)
			target.base[property] = value
			target.resolved[property] = value
		end
		if overrides[VISIBLE] then
			uiVariantsFollowVisible(variants, target)
		end
		table.insert(variants.targets, target)
		variants.byInstance[instance] = target
	end
	return variants
end

function UiVariants.uiVariantsApply(variants: Variants, active: { string })
	variants.active = table.clone(active)
	for _, target in variants.targets do
		uiVariantsApplyTarget(variants, target)
	end
end

function UiVariants.uiVariantsSetLocal(variants: Variants, root: Instance, names: { string })
	if #names > 0 then
		variants.locals[root] = table.clone(names)
	else
		variants.locals[root] = nil
	end
	for _, target in variants.targets do
		if target.instance == root or target.instance:IsDescendantOf(root) then
			uiVariantsApplyTarget(variants, target)
		end
	end
end

function UiVariants.uiVariantsSetBase(variants: Variants, instance: Instance, property: string, value: any)
	local target = variants.byInstance[instance]
	if not target or not target.overrides[property] then
		UiVariants.uiVariantsSetProperty(instance, property, value)
		return
	end
	target.base[property] = value
	uiVariantsApplyProperty(variants, target, property)
end

function UiVariants.uiVariantsGetBase(variants: Variants, instance: Instance, property: string): any
	local target = variants.byInstance[instance]
	if target and target.base[property] ~= nil then
		return target.base[property]
	end
	return UiVariants.uiVariantsGetProperty(instance, property)
end

function UiVariants.uiVariantsGetResolved(variants: Variants, instance: Instance, property: string): any
	local target = variants.byInstance[instance]
	if not target or not target.overrides[property] then
		return UiVariants.uiVariantsGetProperty(instance, property)
	end
	local base = target.base[property]
	return UiVariants.uiVariantsConvert(base, UiVariants.uiVariantsResolve(property, base, target.overrides[property], uiVariantsGetActive(variants, target)))
end

function UiVariants.uiVariantsSetAdjust(variants: Variants, instance: Instance, property: string, adjust: Adjust?, key: string?)
	local existing = variants.byInstance[instance]
	if not adjust and not (existing and existing.overrides[property]) then
		return
	end
	local target: Target = if existing then existing else { instance = instance, base = {}, overrides = {}, resolved = {}, adjusts = {}, connection = nil }
	if not existing then
		table.insert(variants.targets, target)
		variants.byInstance[instance] = target
	end
	if not target.overrides[property] then
		local value = UiVariants.uiVariantsGetProperty(instance, property)
		target.overrides[property] = {}
		target.base[property] = value
		target.resolved[property] = value
	end
	local owner = key or ""
	local adjusts = target.adjusts[property]
	if adjust then
		if not adjusts then
			adjusts = {}
			target.adjusts[property] = adjusts
		end
		adjusts[owner] = adjust
	elseif adjusts then
		adjusts[owner] = nil
		if next(adjusts) == nil then
			target.adjusts[property] = nil
		end
	end
	uiVariantsApplyProperty(variants, target, property)
end

function UiVariants.uiVariantsDestroy(variants: Variants)
	for _, target in variants.targets do
		local connection = target.connection
		if connection then
			connection:Disconnect()
			target.connection = nil
		end
	end
end

return UiVariants
