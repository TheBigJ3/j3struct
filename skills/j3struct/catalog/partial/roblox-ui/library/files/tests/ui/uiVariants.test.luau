local Test = require("../loader")
local roblox = require("@lune/roblox")
local Enum = roblox.Enum
local UDim2 = roblox.UDim2

local UiVariants = Test.load("src/client/Ui/UiVariants")
local check = Test.check

do
	local overrides = UiVariants.uiVariantsParse({
		Compact_Position = "compact",
		Gamepad_TextSize = 16,
		Compact_TextSize = 22,
		FigmaId = "82:181",
		UiColor = "text",
		lower_Case = 1,
	})
	check(overrides.Position and overrides.Position.Compact == "compact", "(1) Compact_Position parsed")
	check(overrides.TextSize.Gamepad == 16 and overrides.TextSize.Compact == 22, "(1) two variants of one property")
	check(overrides.FigmaId == nil and overrides.UiColor == nil and overrides.Case == nil, "(1) plain attributes are not variants")
	local only = UiVariants.uiVariantsParse({ Hover_Scale = 1.02, Compact_Visible = false }, { Hover = true })
	check(only.Scale ~= nil and only.Visible == nil, "(1) a name filter keeps only its variants")
end

do
	local byVariant = { Gamepad = 16, Compact = 22 }
	check(UiVariants.uiVariantsResolve("TextSize", 14, byVariant, {}) == 14, "(2) nothing active is the base")
	check(UiVariants.uiVariantsResolve("TextSize", 14, byVariant, { "Gamepad" }) == 16, "(2) device variant")
	check(UiVariants.uiVariantsResolve("TextSize", 14, byVariant, { "KeyboardMouse", "Compact" }) == 22, "(2) breakpoint variant")
	check(UiVariants.uiVariantsResolve("TextSize", 14, byVariant, { "Gamepad", "Compact" }) == 22, "(2) breakpoint beats device")
	check(UiVariants.uiVariantsResolve("TextSize", 14, byVariant, { "Gamepad", "Regular" }) == 16, "(2) a variant without a value keeps the earlier one")
	check(UiVariants.uiVariantsResolve("TextSize", 14, byVariant, { "Touch", "Regular" }) == 14, "(2) turning the variants off restores the base")
end

do
	local hide = { Compact = false }
	check(UiVariants.uiVariantsResolve("Visible", true, hide, { "Compact" }) == false, "(3) a variant hides")
	check(UiVariants.uiVariantsResolve("Visible", true, hide, { "Regular" }) == true, "(3) inactive, the base shows")
	check(UiVariants.uiVariantsResolve("Visible", false, { Compact = true }, { "Compact" }) == false, "(3) a variant never shows what the code hid")
	check(UiVariants.uiVariantsResolve("Visible", false, hide, { "Regular" }) == false, "(3) the code's hide survives the variant turning off")
	check(UiVariants.uiVariantsResolve("Visible", true, { Regular = false }, { "Gamepad", "Compact" }) == true, "(3) a Regular-only hide makes a compact-only element")
end

do
	local converted = UiVariants.uiVariantsConvert(Enum.FillDirection.Horizontal, "Vertical")
	check(converted == Enum.FillDirection.Vertical, "(4) enum names become enum items")
	check(UiVariants.uiVariantsConvert(14, 22) == 22, "(4) numbers pass through")
	check(UiVariants.uiVariantsConvert(Enum.FillDirection.Horizontal, Enum.FillDirection.Vertical) == Enum.FillDirection.Vertical, "(4) typed enum attributes pass through")
end

do
	local merged = UiVariants.uiVariantsMergeActive({ "Gamepad", "Compact" }, { { "Hover", "Selected" } })
	check(table.concat(merged, ",") == "Gamepad,Compact,Hover,Selected", "(5) states follow the shared variants")
	local outline = { Hover = 0, Selected = 0 }
	check(UiVariants.uiVariantsResolve("ImageTransparency", 1, outline, { "KeyboardMouse", "Regular" }) == 1, "(5) idle keeps the base")
	check(UiVariants.uiVariantsResolve("ImageTransparency", 1, outline, merged) == 0, "(5) a state shows its look")
	local tint = { Selected = "accent" }
	check(UiVariants.uiVariantsResolve("ImageColor3", "text", tint, UiVariants.uiVariantsMergeActive({}, { { "Hover" } })) == "text", "(5) hover alone keeps the base tint")
	check(UiVariants.uiVariantsResolve("ImageColor3", "text", tint, merged) == "accent", "(5) selected beats hover")
	local active = { "Touch" }
	UiVariants.uiVariantsMergeActive(active, { { "Hover" } })
	check(#active == 1, "(5) merging leaves the shared list alone")
end

do
	local frame = roblox.Instance.new("Frame")
	frame.Position = UDim2.fromOffset(10, 20)
	frame:SetAttribute("Compact_Position", UDim2.fromOffset(30, 40))
	frame:SetAttribute("UiFit", "Right")
	frame:SetAttribute("Compact_UiFit", "")
	local variants = UiVariants.uiVariantsCreate(frame)
	local function push(position: any): any
		return position + UDim2.fromOffset(0, 5)
	end
	UiVariants.uiVariantsSetAdjust(variants, frame, "Position", push)
	check(frame.Position == UDim2.fromOffset(10, 25), "(6) the adjust lands on the authored position")
	UiVariants.uiVariantsApply(variants, { "Compact" })
	check(frame.Position == UDim2.fromOffset(30, 45), "(6) and on the variant's position")
	check(frame:GetAttribute("UiFit") == "", "(6) Compact_UiFit switches the UiFit attribute")
	UiVariants.uiVariantsSetBase(variants, frame, "Position", UDim2.fromOffset(0, 0))
	UiVariants.uiVariantsApply(variants, {})
	check(frame.Position == UDim2.fromOffset(0, 5), "(6) and on a base the code set")
	check(frame:GetAttribute("UiFit") == "Right", "(6) the attribute comes back when the variant turns off")
	check(UiVariants.uiVariantsGetBase(variants, frame, "Position") == UDim2.fromOffset(0, 0), "(6) the base never includes the adjust")
	UiVariants.uiVariantsApply(variants, { "Compact" })
	check(UiVariants.uiVariantsGetResolved(variants, frame, "Position") == UDim2.fromOffset(30, 40), "(6) the resolved value is the variant's, without the adjust")
	UiVariants.uiVariantsApply(variants, {})
	check(UiVariants.uiVariantsGetResolved(variants, frame, "Position") == UDim2.fromOffset(0, 0), "(6) and the base when no variant is on")
	check(UiVariants.uiVariantsGetResolved(variants, frame, "Size") == frame.Size, "(6) a property without variants reads the instance")
	UiVariants.uiVariantsSetAdjust(variants, frame, "Position", nil)
	check(frame.Position == UDim2.fromOffset(0, 0), "(6) removing the adjust restores the resolved value")

	local scaler = roblox.Instance.new("UIScale")
	local plain = UiVariants.uiVariantsCreate(scaler)
	UiVariants.uiVariantsSetAdjust(plain, scaler, "Scale", function()
		return 1.25
	end)
	check(scaler.Scale == 1.25, "(6) a property without variant attributes gets a target on demand")
	UiVariants.uiVariantsSetAdjust(plain, scaler, "Scale", nil)
	check(scaler.Scale == 1, "(6) and gets its own value back")
end

do
	local frame = roblox.Instance.new("Frame")
	frame.Position = UDim2.fromOffset(10, 20)
	local variants = UiVariants.uiVariantsCreate(frame)
	UiVariants.uiVariantsSetAdjust(variants, frame, "Position", function(position: any): any
		return position + UDim2.fromOffset(0, 30)
	end, "UiAvoidControls")
	UiVariants.uiVariantsSetAdjust(variants, frame, "Position", function(position: any): any
		return position + UDim2.fromOffset(40, 0)
	end, "Slide")
	print(`(7) push + slide: {frame.Position}`)
	check(frame.Position == UDim2.fromOffset(50, 50), "(7) both owners' adjusts apply")
	UiVariants.uiVariantsSetAdjust(variants, frame, "Position", nil, "Slide")
	check(frame.Position == UDim2.fromOffset(10, 50), "(7) removing the slide keeps the push")
	UiVariants.uiVariantsSetAdjust(variants, frame, "Position", function(position: any): any
		return position + UDim2.fromOffset(0, 12)
	end, "UiAvoidControls")
	check(frame.Position == UDim2.fromOffset(10, 32), "(7) an owner replaces only its own adjust")
	UiVariants.uiVariantsSetAdjust(variants, frame, "Position", nil, "UiAvoidControls")
	check(frame.Position == UDim2.fromOffset(10, 20), "(7) with no adjusts left the resolved value is back")
end

Test.finish()
