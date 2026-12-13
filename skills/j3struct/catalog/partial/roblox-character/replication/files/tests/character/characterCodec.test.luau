--!strict
local roblox = require("@lune/roblox")
local Test = require("../loader")
local Vector3 = roblox.Vector3

local Codec = Test.load("src/shared/Character/CharacterCodec")
local CharacterConfig = Test.load("src/shared/Character/CharacterConfig")
local check = Test.check

local STEP = CharacterConfig.POSITION_STEP
local HALF = CharacterConfig.WORLD_HALF_EXTENT
local random = Test.random(7)

local entries = {}
for slot = 0, Codec.ENTRIES_PER_PACKET + 10 do
	table.insert(entries, {
		slot = slot,
		age = random() * 0.5,
		position = Vector3.new((random() * 2 - 1) * (HALF - 1), (random() * 2 - 1) * (HALF - 1), (random() * 2 - 1) * (HALF - 1)),
		yaw = random() * 2 * math.pi,
		pitch = (random() - 0.5) * math.pi * 0.9,
		flags = math.floor(random() * 256),
	})
end

local packets = Codec.characterEncodeSnapshots(42, 1234.5, entries)
check(#packets == 2, "entries past one packet split into two")
local decoded = {}
for _, packet in packets do
	check(buffer.len(packet) <= 900, "a packet stays within Blink's 900-byte bound")
	local sequence, serverTime, list = Codec.characterDecodeSnapshot(packet)
	check(sequence == 42 and serverTime == 1234.5, "header round-trips")
	for _, entry in list do
		table.insert(decoded, entry)
	end
end
check(#decoded == #entries, "every entry comes back")

local worstPosition, worstYaw, worstPitch, worstAge = 0, 0, 0, 0
for index, entry in entries do
	local back = decoded[index]
	check(back.slot == entry.slot and back.flags == entry.flags, "slot and flags are exact")
	worstPosition = math.max(worstPosition, (back.position - entry.position).Magnitude)
	worstYaw = math.max(worstYaw, math.abs((back.yaw - entry.yaw + math.pi) % (2 * math.pi) - math.pi))
	worstPitch = math.max(worstPitch, math.abs(back.pitch - entry.pitch))
	worstAge = math.max(worstAge, math.abs(back.age - entry.age))
end
print(string.format("worst error: position %.4f studs, yaw %.4f°, pitch %.3f°, age %.4f s", worstPosition, math.deg(worstYaw), math.deg(worstPitch), worstAge))
check(worstPosition <= STEP * math.sqrt(3) / 2 + 1e-9, "positions within half a step per axis")
check(worstYaw <= math.pi / 65536 + 1e-9, "yaw within half its step")
check(worstPitch <= math.pi / 255 / 2 + 1e-9, "pitch within half its step")

check(HALF * 2 / STEP < 2 ^ 24, "the world fits 24 bits per axis")
check(not Codec.characterIsInWorld(Vector3.new(HALF + 1, 0, 0)), "outside the world is refused")
check(Codec.characterIsNewerSequence(1, 65535), "sequences wrap")
check(not Codec.characterIsNewerSequence(5, 5), "the same sequence isn't newer")
check(Codec.characterDecodeSnapshot(buffer.create(3)) == -1, "a short packet is refused")

Test.finish()
