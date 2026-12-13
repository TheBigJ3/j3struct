local Test = require("../loader")
local roblox = require("@lune/roblox")

local UiComponent = Test.load("src/client/Ui/UiComponent")
local UiTheme = Test.load("src/client/Ui/UiTheme")
local check = Test.check

local hiddenCalls: { string } = {}

local function testClass(name: string): any
	local class = setmetatable({}, { __index = UiComponent })
	class.__index = class
	class.name = name
	class.showTime = 0
	class.hideTime = 0
	function class.uiOnHidden(self: any)
		table.insert(hiddenCalls, self.name)
	end
	return class
end

local function testFrame(parent: any?): any
	local frame = roblox.Instance.new("Frame")
	frame.Parent = parent
	return frame
end

local function testSettle(component: any)
	for _ = 1, 3 do
		component:uiStep(0, 1)
	end
end

do
	local Root, Child, Grandchild, Closed = testClass("Root"), testClass("Child"), testClass("Grandchild"), testClass("Closed")
	local gui = testFrame()
	local root = UiComponent.uiCreate(Root, { context = { theme = UiTheme.DEFAULT_THEME }, gui = gui, startShown = true })
	local child = root:uiMount(Child, testFrame(gui))
	child:uiMount(Grandchild, testFrame(child.gui))
	local closed = root:uiMount(Closed, testFrame(gui))
	closed:uiHide()
	testSettle(root)
	check(closed:uiIsHidden(), "(1) a child can hide on its own")
	check(table.concat(hiddenCalls, ",") == "Closed", `(1) its own hide runs its hook ({table.concat(hiddenCalls, ",")})`)
	table.clear(hiddenCalls)
	root:uiHide()
	testSettle(root)
	check(root:uiIsHidden(), "(1) the parent hides")
	check(table.concat(hiddenCalls, ",") == "Root,Child,Grandchild", `(1) hidden hooks reach the shown children, not the hidden one ({table.concat(hiddenCalls, ",")})`)
	check(not child:uiIsHidden(), "(1) a child keeps its own state, so it shows again with its parent")
	root:uiDestroy()
end

Test.finish()
