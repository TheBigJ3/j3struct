--!strict
local Test = require("../loader")

local DataBuffer = Test.load("src/shared/Core/DataBuffer")

local MAX_SAFE = 9007199254740991

local function roundtrip(write: (any, any) -> (), read: (any) -> any, value: any): (any, number)
	local writer = DataBuffer.dataWriterCreate(1)
	write(writer, value)
	local buf = DataBuffer.dataWriterFinish(writer)
	local reader = DataBuffer.dataReaderCreate(buf)
	local out = read(reader)
	Test.check(DataBuffer.dataReaderRemaining(reader) == 0, `nothing left over after reading {tostring(value)}`)
	return out, buffer.len(buf)
end

for _, value in { 0, 1, 255 } do
	Test.check(roundtrip(DataBuffer.dataWriteU8, DataBuffer.dataReadU8, value) == value, `u8 {value}`)
end
for _, value in { 0, 65535 } do
	Test.check(roundtrip(DataBuffer.dataWriteU16, DataBuffer.dataReadU16, value) == value, `u16 {value}`)
end
for _, value in { 0, 4294967295 } do
	Test.check(roundtrip(DataBuffer.dataWriteU32, DataBuffer.dataReadU32, value) == value, `u32 {value}`)
end
for _, value in { -2147483648, -1, 0, 2147483647 } do
	Test.check(roundtrip(DataBuffer.dataWriteI32, DataBuffer.dataReadI32, value) == value, `i32 {value}`)
end
for _, value in { 0, -1.5, 1e300, math.pi } do
	Test.check(roundtrip(DataBuffer.dataWriteF64, DataBuffer.dataReadF64, value) == value, `f64 {value}`)
end
Test.check(math.abs(roundtrip(DataBuffer.dataWriteF32, DataBuffer.dataReadF32, 1.1) - 1.1) < 1e-6, "f32 keeps single precision")
Test.check(roundtrip(DataBuffer.dataWriteBool, DataBuffer.dataReadBool, true) == true, "bool true")
Test.check(roundtrip(DataBuffer.dataWriteBool, DataBuffer.dataReadBool, false) == false, "bool false")

local varintSizes = {}
for _, value in { 0, 1, 127, 128, 16383, 16384, 2 ^ 31, 2 ^ 32 + 5, MAX_SAFE } do
	local out, size = roundtrip(DataBuffer.dataWriteVarint, DataBuffer.dataReadVarint, value)
	Test.check(out == value, `varint {value}`)
	varintSizes[value] = size
end
Test.check(varintSizes[127] == 1 and varintSizes[128] == 2, "a varint grows a byte past 127")
Test.check(varintSizes[MAX_SAFE] <= 8, "the largest varint fits in 8 bytes")
print(`varint bytes: 127 -> {varintSizes[127]}, 16384 -> {varintSizes[16384]}, 2^53-1 -> {varintSizes[MAX_SAFE]}`)

for _, value in { 0, -1, 1, -64, 63, -(2 ^ 52), 2 ^ 52 - 1 } do
	Test.check(roundtrip(DataBuffer.dataWriteZigzag, DataBuffer.dataReadZigzag, value) == value, `zigzag {value}`)
end
Test.check(not pcall(DataBuffer.dataWriteZigzag, DataBuffer.dataWriterCreate(), 2 ^ 52), "zigzag refuses 2^52, past its range")
local _, smallNegative = roundtrip(DataBuffer.dataWriteZigzag, DataBuffer.dataReadZigzag, -64)
Test.check(smallNegative == 1, "a small negative zigzag stays one byte")

for _, value in { "", "island", "\0\255\128binary", string.rep("x", 5000) } do
	Test.check(roundtrip(DataBuffer.dataWriteString, DataBuffer.dataReadString, value) == value, `string of {#value} bytes`)
end

for _, bad in { -1, 0.5, MAX_SAFE + 2 } do
	local ok = pcall(DataBuffer.dataWriteVarint, DataBuffer.dataWriterCreate(), bad)
	Test.check(not ok, `varint refuses {bad}`)
end

local short = DataBuffer.dataReaderCreate(buffer.create(3))
Test.check(not pcall(DataBuffer.dataReadU32, short), "reading past the end errors")
Test.check(not pcall(DataBuffer.dataReadBool, DataBuffer.dataReaderCreate(buffer.fromstring("\2"))), "a bool other than 0 or 1 is refused")
Test.check(not pcall(DataBuffer.dataReadVarint, DataBuffer.dataReaderCreate(buffer.fromstring(string.rep("\255", 9)))), "an endless varint is refused")

local random = Test.random(7)
local kinds = { "u8", "u16", "u32", "i32", "f64", "varint", "zigzag", "bool", "string" }
local writers = {
	u8 = DataBuffer.dataWriteU8,
	u16 = DataBuffer.dataWriteU16,
	u32 = DataBuffer.dataWriteU32,
	i32 = DataBuffer.dataWriteI32,
	f64 = DataBuffer.dataWriteF64,
	varint = DataBuffer.dataWriteVarint,
	zigzag = DataBuffer.dataWriteZigzag,
	bool = DataBuffer.dataWriteBool,
	string = DataBuffer.dataWriteString,
}
local readers = {
	u8 = DataBuffer.dataReadU8,
	u16 = DataBuffer.dataReadU16,
	u32 = DataBuffer.dataReadU32,
	i32 = DataBuffer.dataReadI32,
	f64 = DataBuffer.dataReadF64,
	varint = DataBuffer.dataReadVarint,
	zigzag = DataBuffer.dataReadZigzag,
	bool = DataBuffer.dataReadBool,
	string = DataBuffer.dataReadString,
}
local function randomValue(kind: string): any
	local r = random()
	if kind == "u8" then
		return math.floor(r * 256)
	elseif kind == "u16" then
		return math.floor(r * 65536)
	elseif kind == "u32" then
		return math.floor(r * 4294967296)
	elseif kind == "i32" then
		return math.floor(r * 4294967296) - 2147483648
	elseif kind == "f64" then
		return (r - 0.5) * 1e9
	elseif kind == "varint" then
		return math.floor(r * 2 ^ 50)
	elseif kind == "zigzag" then
		return math.floor((r - 0.5) * 2 ^ 40)
	elseif kind == "bool" then
		return r < 0.5
	end
	local length = math.floor(r * 40)
	local bytes = table.create(length)
	for index = 1, length do
		bytes[index] = string.char(math.floor(random() * 256))
	end
	return table.concat(bytes)
end

local mismatches = 0
for _ = 1, 200 do
	local plan = {}
	local writer = DataBuffer.dataWriterCreate(1)
	for _ = 1, 30 do
		local kind = kinds[math.floor(random() * #kinds) + 1]
		local value = randomValue(kind)
		table.insert(plan, { kind = kind, value = value })
		writers[kind](writer, value)
	end
	local reader = DataBuffer.dataReaderCreate(DataBuffer.dataWriterFinish(writer))
	for _, step in plan do
		if readers[step.kind](reader) ~= step.value then
			mismatches += 1
		end
	end
	if DataBuffer.dataReaderRemaining(reader) ~= 0 then
		mismatches += 1
	end
end
Test.check(mismatches == 0, `random mixed writes read back exactly ({mismatches} mismatches over 6000 values)`)

Test.finish()
