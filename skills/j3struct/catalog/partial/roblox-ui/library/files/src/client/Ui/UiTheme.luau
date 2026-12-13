--!strict
export type Theme = {
	colors: { [string]: Color3 },
	fonts: { [string]: Font },
	times: { [string]: number },
}

export type Overrides = {
	colors: { [string]: Color3 }?,
	fonts: { [string]: Font }?,
	times: { [string]: number }?,
}

local UiTheme = {}

UiTheme.DEFAULT_THEME = {
	colors = {
		text = Color3.fromRGB(240, 240, 240),
		muted = Color3.fromRGB(150, 150, 158),
		background = Color3.fromRGB(16, 16, 20),
		surface = Color3.fromRGB(32, 32, 38),
		accent = Color3.fromRGB(255, 196, 64),
		danger = Color3.fromRGB(235, 72, 72),
		success = Color3.fromRGB(96, 214, 120),
	},
	fonts = {
		body = Font.fromEnum(Enum.Font.GothamMedium),
		heading = Font.fromEnum(Enum.Font.GothamBold),
	},
	times = {
		fast = 0.12,
		normal = 0.2,
		slow = 0.35,
	},
} :: Theme

local function uiThemeMerge<T>(base: { [string]: T }, overrides: { [string]: T }?): { [string]: T }
	local merged = table.clone(base)
	if not overrides then
		return merged
	end
	for key, value in overrides do
		merged[key] = value
	end
	return merged
end

function UiTheme.uiThemeCreate(overrides: Overrides?): Theme
	local base = UiTheme.DEFAULT_THEME
	local given: Overrides = overrides or {}
	return {
		colors = uiThemeMerge(base.colors, given.colors),
		fonts = uiThemeMerge(base.fonts, given.fonts),
		times = uiThemeMerge(base.times, given.times),
	}
end

function UiTheme.uiThemeGetTime(theme: Theme, name: string): number
	return theme.times[name] or UiTheme.DEFAULT_THEME.times.normal
end

local function uiThemeGetColorProperty(instance: Instance): string?
	if instance:IsA("TextLabel") or instance:IsA("TextButton") or instance:IsA("TextBox") then
		return "TextColor3"
	elseif instance:IsA("ImageLabel") or instance:IsA("ImageButton") then
		return "ImageColor3"
	elseif instance:IsA("UIStroke") then
		return "Color"
	elseif instance:IsA("GuiObject") then
		return "BackgroundColor3"
	end
	return nil
end

local function uiThemeApplyOne(instance: Instance, theme: Theme)
	local colorToken = instance:GetAttribute("UiColor")
	local colorProperty = uiThemeGetColorProperty(instance)
	if type(colorToken) == "string" and colorProperty then
		local color = theme.colors[colorToken]
		if color then
			(instance :: any)[colorProperty] = color
		else
			warn(`ui theme: no colour {colorToken} for {instance:GetFullName()}`)
		end
	end
	local backgroundToken = instance:GetAttribute("UiBackground")
	if type(backgroundToken) == "string" and instance:IsA("GuiObject") then
		local color = theme.colors[backgroundToken]
		if color then
			instance.BackgroundColor3 = color
		else
			warn(`ui theme: no colour {backgroundToken} for {instance:GetFullName()}`)
		end
	end
	local fontToken = instance:GetAttribute("UiFont")
	if type(fontToken) == "string" and (instance:IsA("TextLabel") or instance:IsA("TextButton") or instance:IsA("TextBox")) then
		local font = theme.fonts[fontToken]
		local text: any = instance
		if font then
			text.FontFace = font
		else
			warn(`ui theme: no font {fontToken} for {instance:GetFullName()}`)
		end
	end
end

function UiTheme.uiThemeApply(root: Instance, theme: Theme)
	uiThemeApplyOne(root, theme)
	for _, descendant in root:GetDescendants() do
		uiThemeApplyOne(descendant, theme)
	end
end

return UiTheme
