--!strict
return function(registry: any)
	local Util = registry.Cmdr.Util
	registry:RegisterType("switch", Util.MakeEnumType("switch", { "on", "off" }))
	local duration = registry:GetType("duration")
	local function devIsPermanent(text: string): boolean
		local lowered = string.lower(text)
		return lowered == "perm" or lowered == "permanent"
	end
	registry:RegisterType("banLength", {
		DisplayName = "ban length",
		Transform = function(text: string): ...any
			if devIsPermanent(text) then
				return text, -1
			end
			return duration.Transform(text)
		end,
		Validate = function(text: string, seconds: number?, ...: any): (boolean, string?)
			if seconds == -1 then
				return true
			end
			if seconds and seconds < 0 then
				return false, "A ban length can't be negative; use perm for a permanent ban."
			end
			return duration.Validate(text, seconds, ...)
		end,
		Autocomplete = function(text: string, seconds: number?, ...: any): { string }
			if string.sub("perm", 1, #text) == string.lower(text) then
				return { "perm" }
			end
			return duration.Autocomplete(text, seconds, ...)
		end,
		Parse = function(_: string, seconds: number): number
			return seconds
		end,
	})
end
