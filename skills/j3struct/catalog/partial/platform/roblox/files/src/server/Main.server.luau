--!strict
{{IF roblox-data/sessions}}local Net = require(script.Parent.Net.Server)
local DataService = require(script.Parent.Services.DataService)
{{END}}{{IF roblox-dev/cmdr}}local DevService = require(script.Parent.Services.DevService)
{{END}}
{{IF roblox-data/sessions}}DataService.dataStartService(Net)
{{END}}{{IF roblox-dev/cmdr}}DevService.devStartService()
{{END}}
