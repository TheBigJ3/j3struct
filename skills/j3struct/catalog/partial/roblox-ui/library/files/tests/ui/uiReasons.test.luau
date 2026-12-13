local Test = require("../loader")

local UiReasons = Test.load("src/client/Ui/UiReasons")
local check = Test.check

do
	local reasons = UiReasons.uiReasonsCreate()
	UiReasons.uiReasonsAdd(reasons, "Hud", "Cutscene")
	UiReasons.uiReasonsAdd(reasons, "Hud", "Spectate")
	print(`(1) Hud hidden by {table.concat(UiReasons.uiReasonsGet(reasons, "Hud"), ", ")}`)
	UiReasons.uiReasonsRemove(reasons, "Hud", "Cutscene")
	check(UiReasons.uiReasonsHas(reasons, "Hud"), "(1) still hidden while one reason remains")
	UiReasons.uiReasonsRemove(reasons, "Hud", "Spectate")
	check(not UiReasons.uiReasonsHas(reasons, "Hud"), "(1) shown once the last reason goes")
end

do
	local reasons = UiReasons.uiReasonsCreate()
	UiReasons.uiReasonsAdd(reasons, "Hud", "Menu")
	UiReasons.uiReasonsAdd(reasons, "Hud", "Menu")
	UiReasons.uiReasonsRemove(reasons, "Hud", "Menu")
	check(not UiReasons.uiReasonsHas(reasons, "Hud"), "(2) a repeated reason is counted once")
	UiReasons.uiReasonsRemove(reasons, "Scoreboard", "Menu")
	check(not UiReasons.uiReasonsHas(reasons, "Scoreboard"), "(2) removing from an untouched group does nothing")
end

do
	local reasons = UiReasons.uiReasonsCreate()
	UiReasons.uiReasonsAdd(reasons, "Hud", "Scoreboard")
	check(not UiReasons.uiReasonsHas(reasons, "Hud", "Scoreboard"), "(3) its own reason is ignored for itself")
	check(UiReasons.uiReasonsHas(reasons, "Hud", "Crosshair"), "(3) but still hides the rest of the group")
end

Test.finish()
