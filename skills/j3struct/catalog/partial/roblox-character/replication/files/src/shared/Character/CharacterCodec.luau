--!strict
local CharacterConfig = require(script.Parent.CharacterConfig)

export type Entry = {
	slot: number,
	-- seconds before the packet's server time; a client places the sample at its own time, not the packet's
	age: number,
	position: Vector3,
	yaw: number,
	pitch: number,
	flags: number,
}

local HEADER_BYTES = 10
local ENTRY_BYTES = 16
local AGE_STEP = 0.001
local AGE_MAX = 65535
local MAX_PACKET_BYTES = 900
local ENTRIES_PER_PACKET = (MAX_PACKET_BYTES - HEADER_BYTES) // ENTRY_BYTES
local HALF = CharacterConfig.WORLD_HALF_EXTENT
local STEP = CharacterConfig.POSITION_STEP
local TAU = 2 * math.pi
local AXIS_MAX = 16777215

local CharacterCodec = {
	ENTRY_BYTES = ENTRY_BYTES,
	ENTRIES_PER_PACKET = ENTRIES_PER_PACKET,
}

local function characterQuantizeAxis(value: number): number
	return math.clamp(math.round((value + HALF) / STEP), 0, AXIS_MAX)
end

local function characterDequantizeAxis(value: number): number
	return value * STEP - HALF
end

local function characterWriteAxis(packet: buffer, offset: number, value: number)
	local quantized = characterQuantizeAxis(value)
	buffer.writeu16(packet, offset, quantized % 65536)
	buffer.writeu8(packet, offset + 2, quantized // 65536)
end

local function characterReadAxis(packet: buffer, offset: number): number
	return characterDequantizeAxis(buffer.readu16(packet, offset) + buffer.readu8(packet, offset + 2) * 65536)
end

function CharacterCodec.characterQuantizeYaw(yaw: number): number
	return math.round((yaw % TAU) / TAU * 65536) % 65536
end

function CharacterCodec.characterDequantizeYaw(value: number): number
	return value / 65536 * TAU
end

function CharacterCodec.characterQuantizePitch16(pitch: number): number
	return math.clamp(math.round((pitch / math.pi + 0.5) * 65535), 0, 65535)
end

function CharacterCodec.characterDequantizePitch16(value: number): number
	return (value / 65535 - 0.5) * math.pi
end

local function characterQuantizePitch8(pitch: number): number
	return math.clamp(math.round((pitch / math.pi + 0.5) * 255), 0, 255)
end

local function characterDequantizePitch8(value: number): number
	return (value / 255 - 0.5) * math.pi
end

function CharacterCodec.characterIsInWorld(position: Vector3): boolean
	return math.abs(position.X) < HALF and math.abs(position.Y) < HALF and math.abs(position.Z) < HALF
end

function CharacterCodec.characterEncodeSnapshots(sequence: number, serverTime: number, entries: { Entry }): { buffer }
	local packets = {}
	local index = 1
	repeat
		local count = math.min(ENTRIES_PER_PACKET, #entries - index + 1)
		local packet = buffer.create(HEADER_BYTES + count * ENTRY_BYTES)
		buffer.writeu16(packet, 0, sequence % 65536)
		buffer.writef64(packet, 2, serverTime)
		local offset = HEADER_BYTES
		for k = index, index + count - 1 do
			local entry = entries[k]
			buffer.writeu8(packet, offset, entry.slot)
			characterWriteAxis(packet, offset + 1, entry.position.X)
			characterWriteAxis(packet, offset + 4, entry.position.Y)
			characterWriteAxis(packet, offset + 7, entry.position.Z)
			buffer.writeu16(packet, offset + 10, CharacterCodec.characterQuantizeYaw(entry.yaw))
			buffer.writeu8(packet, offset + 12, characterQuantizePitch8(entry.pitch))
			buffer.writeu8(packet, offset + 13, entry.flags)
			buffer.writeu16(packet, offset + 14, math.clamp(math.round(entry.age / AGE_STEP), 0, AGE_MAX))
			offset += ENTRY_BYTES
		end
		table.insert(packets, packet)
		index += count
	until index > #entries
	return packets
end

function CharacterCodec.characterDecodeSnapshot(packet: buffer): (number, number, { Entry })
	local length = buffer.len(packet)
	if length < HEADER_BYTES or (length - HEADER_BYTES) % ENTRY_BYTES ~= 0 then
		return -1, 0, {}
	end
	local sequence = buffer.readu16(packet, 0)
	local serverTime = buffer.readf64(packet, 2)
	local entries = {}
	for offset = HEADER_BYTES, length - ENTRY_BYTES, ENTRY_BYTES do
		table.insert(entries, {
			slot = buffer.readu8(packet, offset),
			position = Vector3.new(
				characterReadAxis(packet, offset + 1),
				characterReadAxis(packet, offset + 4),
				characterReadAxis(packet, offset + 7)
			),
			yaw = CharacterCodec.characterDequantizeYaw(buffer.readu16(packet, offset + 10)),
			pitch = characterDequantizePitch8(buffer.readu8(packet, offset + 12)),
			flags = buffer.readu8(packet, offset + 13),
			age = buffer.readu16(packet, offset + 14) * AGE_STEP,
		})
	end
	return sequence, serverTime, entries
end

function CharacterCodec.characterIsNewerSequence(candidate: number, latest: number): boolean
	local delta = (candidate - latest) % 65536
	return delta ~= 0 and delta < 32768
end

return CharacterCodec
