local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local REPO = string.gsub(process.cwd, "/$", "")

local load

local loaderNode

local function loaderModuleFile(path: string): string?
	if fs.isFile(path .. ".luau") then
		return path .. ".luau"
	end
	return if fs.isFile(path .. "/init.luau") then path .. "/init.luau" else nil
end

local function loaderChildren(path: string)
	local children = {}
	if not fs.isDir(path) then
		return children
	end
	for _, entry in fs.readDir(path) do
		local name = string.match(entry, "^(.*)%.luau$") or entry
		if entry ~= "init.luau" and (name ~= entry or fs.isDir(path .. "/" .. entry)) then
			table.insert(children, loaderNode(path .. "/" .. name))
		end
	end
	return children
end

function loaderNode(path: string)
	return setmetatable({ __path = path }, {
		__index = function(_, key)
			if key == "Parent" then
				return loaderNode((string.match(path, "^(.*)/[^/]+$")))
			elseif key == "Name" then
				return string.match(path, "([^/]+)$")
			elseif key == "GetChildren" then
				return function()
					return loaderChildren(path)
				end
			elseif key == "IsA" then
				return function(_, className: string)
					return className == "ModuleScript" and loaderModuleFile(path) ~= nil
				end
			elseif key == "FindFirstChild" then
				return function(_, name: string)
					local child = path .. "/" .. name
					return if loaderModuleFile(child) or fs.isDir(child) then loaderNode(child) else nil
				end
			end
			return loaderNode(path .. "/" .. key)
		end,
	})
end

local services = {
	ReplicatedStorage = { Shared = loaderNode(REPO .. "/src/shared") },
	Players = {
		GetPlayerByUserId = function()
			return nil
		end,
		GetPlayers = function()
			return {}
		end,
	},
}

local function loaderFull(path: string): string
	return if string.sub(path, 1, 1) == "/" then path else REPO .. "/" .. path
end

local function loaderEnvironment(directory: string, scopeLoad: (string) -> any)
	return {
		CFrame = roblox.CFrame,
		Vector3 = roblox.Vector3,
		Vector2 = roblox.Vector2,
		Color3 = roblox.Color3,
		NumberRange = roblox.NumberRange,
		Font = roblox.Font,
		UDim = roblox.UDim,
		UDim2 = roblox.UDim2,
		Enum = roblox.Enum,
		game = {
			GetService = function(_, name)
				return services[name] or {}
			end,
		},
		script = { Parent = loaderNode(directory) },
		require = function(node)
			return scopeLoad(node.__path)
		end,
	}
end

local function loaderScope(provided: { [string]: any }?): (string) -> any
	local cache = {}
	for path, module in provided or {} do
		cache[loaderFull(path)] = module
	end
	local function scopeLoad(path: string)
		local full = loaderFull(path)
		if cache[full] == nil then
			local directory = string.match(full, "^(.*)/[^/]+$")
			local file = loaderModuleFile(full) or full .. ".luau"
			local chunk = luau.load(fs.readFile(file), { debugName = full, environment = loaderEnvironment(directory, scopeLoad), injectGlobals = true })
			cache[full] = chunk()
		end
		return cache[full]
	end
	return scopeLoad
end

load = loaderScope()

local failures = 0

local function random(seed: number): () -> number
	local state = math.floor(seed) % 2147483647
	if state == 0 then
		state = 1
	end
	return function()
		state = (state * 48271) % 2147483647
		return state / 2147483647
	end
end

return {
	load = load,
	scope = loaderScope,
	random = random,
	check = function(ok: boolean, label: string)
		if ok then
			return
		end
		failures += 1
		print("FAIL", label)
	end,
	finish = function()
		if failures > 0 then
			print("FAILURES: " .. failures)
			process.exit(1)
		end
		print("ALL PASS")
	end,
}
