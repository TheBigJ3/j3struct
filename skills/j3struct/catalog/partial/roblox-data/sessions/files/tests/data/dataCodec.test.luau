--!strict
local roblox = require("@lune/roblox")
local Test = require("../loader")

local DataCodec = Test.load("src/shared/Data/DataCodec")
local DataPath = Test.load("src/shared/Data/DataPath")
local DataWatch = Test.load("src/shared/Data/DataWatch")
local check = Test.check

do
	local value = {
		spot = roblox.Vector3.new(1, 2, 3),
		tint = roblox.Color3.new(0.25, 0.5, 1),
		at = roblox.CFrame.new(4, 5, 6) * roblox.CFrame.Angles(0, math.pi / 4, 0),
		list = { roblox.Vector3.new(7, 8, 9), "text" },
	}
	local encoded = DataCodec.dataCodecEncode(value)
	check(type(encoded.spot) == "table" and encoded.spot["$t"] == "Vector3", "(1) Vector3 encodes to a tagged table")
	local decoded = DataCodec.dataCodecDecode(encoded)
	check(decoded.spot == value.spot, "(1) Vector3 round-trips")
	check(decoded.tint == value.tint, "(1) Color3 round-trips")
	local error = (decoded.at.Position - value.at.Position).Magnitude + (decoded.at.LookVector - value.at.LookVector).Magnitude
	print(`(1) CFrame round-trip error {error}`)
	check(error < 1e-6, "(1) CFrame round-trips")
	check(decoded.list[1] == value.list[1] and decoded.list[2] == "text", "(1) arrays keep order and nested types")
end

do
	local original = { a = { b = { 1, 2 } } }
	local copy = DataCodec.dataCodecCopy(original)
	copy.a.b[1] = 99
	check(original.a.b[1] == 1, "(2) copies are deep")
end

do
	local root = { Settings = { Volume = 0.5 }, Loadout = { "AK", "Karambit" } }
	check(DataPath.dataPathGet(root, DataPath.dataPathParse("Settings.Volume")) == 0.5, "(3) gets a nested key")
	check(DataPath.dataPathGet(root, DataPath.dataPathParse("Loadout.2")) == "Karambit", "(3) numeric segments index arrays")
	check(DataPath.dataPathGet(root, DataPath.dataPathParse("Settings.Volume.Deeper")) == nil, "(3) walking through a value gives nil")
	check(DataPath.dataPathSet(root, DataPath.dataPathParse("Stats.Kills"), 3), "(3) sets through missing tables")
	check(root.Stats.Kills == 3, "(3) the missing table was created")
	check(DataPath.dataPathSet(root, DataPath.dataPathParse("Loadout.3"), "Pistol"), "(3) appends to an array")
	check(not DataPath.dataPathSet(root, DataPath.dataPathParse("Loadout.9"), "Gap"), "(3) refuses to leave a gap")
	check(DataPath.dataPathSet(root, DataPath.dataPathParse("Loadout.1"), nil) and root.Loadout[1] == "Karambit" and #root.Loadout == 2, "(3) removing an index shifts the array")
	check(not DataPath.dataPathSet(root, DataPath.dataPathParse("Settings.Volume.Deeper"), 1), "(3) refuses to write through a value")
	check(not pcall(DataPath.dataPathParse, "Public..Level"), "(3) empty segments are an error")
	check(DataPath.dataPathOverlaps({ "a", "b" }, { "a", "b", "c" }) and DataPath.dataPathOverlaps({ "a", "b", "c" }, { "a" }), "(3) parents and children overlap")
	check(not DataPath.dataPathOverlaps({ "a", "b" }, { "a", "c" }), "(3) siblings don't overlap")
end

do
	local store = { Level = 1, Stats = { Kills = 0 } }
	local watch = DataWatch.dataWatchCreate()
	local levels, stats = {}, 0
	local stopLevel = DataWatch.dataWatchObserve(watch, { "Public", "Object", "Level" }, function()
		return store.Level
	end, function(value)
		table.insert(levels, value)
	end)
	DataWatch.dataWatchObserve(watch, { "Public", "Object", "Stats" }, function()
		return DataCodec.dataCodecCopy(store.Stats)
	end, function()
		stats += 1
	end)
	store.Level = 2
	DataWatch.dataWatchNotify(watch, { "Public", "Object", "Level" })
	DataWatch.dataWatchNotify(watch, { "Public", "Object", "Level" })
	store.Stats.Kills = 1
	DataWatch.dataWatchNotify(watch, { "Public", "Object", "Stats", "Kills" })
	DataWatch.dataWatchNotify(watch, { "Public", "Object" })
	stopLevel()
	store.Level = 3
	DataWatch.dataWatchNotify(watch, { "Public", "Object", "Level" })
	print(`(4) level calls {table.concat(levels, ",")}, stats calls {stats}`)
	check(#levels == 2 and levels[1] == 1 and levels[2] == 2, "(4) observers fire once now and once per real change, and stop when disconnected")
	check(stats == 3, "(4) table observers fire for changes below them and above them")
end

Test.finish()
