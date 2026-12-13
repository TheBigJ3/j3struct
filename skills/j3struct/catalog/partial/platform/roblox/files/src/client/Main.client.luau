--!strict
{{IF roblox-data/sessions}}local Net = require(script.Parent.Net.Client)
local DataController = require(script.Parent.Controllers.DataController)
{{END}}{{IF roblox-performance/tiers}}local PerformanceController = require(script.Parent.Controllers.PerformanceController)
{{END}}{{IF roblox-dev/cmdr}}local DevController = require(script.Parent.Controllers.DevController)
{{END}}
{{IF roblox-performance/tiers}}PerformanceController.performanceStartController()
{{END}}{{IF roblox-data/sessions}}DataController.dataStartController(Net)
{{END}}{{IF roblox-dev/cmdr}}DevController.devStartController()
{{END}}
