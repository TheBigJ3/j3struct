--!strict
--!native
export type Writer = { buf: buffer, size: number }
export type Reader = { buf: buffer, pos: number, size: number }

local INITIAL_CAPACITY = 64
local MAX_SAFE_INTEGER = 9007199254740991
-- 53 bits need at most 8 groups of 7
local MAX_VARINT_BYTES = 8

local DataBuffer = {}

local function dataWriterReserve(writer: Writer, bytes: number)
	local needed = writer.size + bytes
	local capacity = buffer.len(writer.buf)
	if needed <= capacity then
		return
	end
	while capacity < needed do
		capacity *= 2
	end
	local grown = buffer.create(capacity)
	buffer.copy(grown, 0, writer.buf, 0, writer.size)
	writer.buf = grown
end

local function dataReaderTake(reader: Reader, bytes: number): number
	local at = reader.pos
	if at + bytes > reader.size then
		error("DataBuffer: read past end", 0)
	end
	reader.pos = at + bytes
	return at
end

function DataBuffer.dataWriterCreate(capacity: number?): Writer
	return { buf = buffer.create(math.max(capacity or INITIAL_CAPACITY, 1)), size = 0 }
end

function DataBuffer.dataWriterFinish(writer: Writer): buffer
	local out = buffer.create(writer.size)
	buffer.copy(out, 0, writer.buf, 0, writer.size)
	return out
end

function DataBuffer.dataWriteU8(writer: Writer, value: number)
	dataWriterReserve(writer, 1)
	buffer.writeu8(writer.buf, writer.size, value)
	writer.size += 1
end

function DataBuffer.dataWriteU16(writer: Writer, value: number)
	dataWriterReserve(writer, 2)
	buffer.writeu16(writer.buf, writer.size, value)
	writer.size += 2
end

function DataBuffer.dataWriteU32(writer: Writer, value: number)
	dataWriterReserve(writer, 4)
	buffer.writeu32(writer.buf, writer.size, value)
	writer.size += 4
end

function DataBuffer.dataWriteI32(writer: Writer, value: number)
	dataWriterReserve(writer, 4)
	buffer.writei32(writer.buf, writer.size, value)
	writer.size += 4
end

function DataBuffer.dataWriteF32(writer: Writer, value: number)
	dataWriterReserve(writer, 4)
	buffer.writef32(writer.buf, writer.size, value)
	writer.size += 4
end

function DataBuffer.dataWriteF64(writer: Writer, value: number)
	dataWriterReserve(writer, 8)
	buffer.writef64(writer.buf, writer.size, value)
	writer.size += 8
end

function DataBuffer.dataWriteBool(writer: Writer, value: boolean)
	DataBuffer.dataWriteU8(writer, if value then 1 else 0)
end

function DataBuffer.dataWriteVarint(writer: Writer, value: number)
	if value < 0 or value > MAX_SAFE_INTEGER or value ~= math.floor(value) then
		error(`DataBuffer: varint out of range ({value})`, 2)
	end
	dataWriterReserve(writer, MAX_VARINT_BYTES)
	local buf, at = writer.buf, writer.size
	repeat
		local byte = value % 128
		value = (value - byte) / 128
		buffer.writeu8(buf, at, if value > 0 then byte + 128 else byte)
		at += 1
	until value == 0
	writer.size = at
end

function DataBuffer.dataWriteZigzag(writer: Writer, value: number)
	DataBuffer.dataWriteVarint(writer, if value >= 0 then value * 2 else -value * 2 - 1)
end

function DataBuffer.dataWriteString(writer: Writer, value: string)
	local length = #value
	DataBuffer.dataWriteVarint(writer, length)
	dataWriterReserve(writer, length)
	buffer.writestring(writer.buf, writer.size, value)
	writer.size += length
end

function DataBuffer.dataReaderCreate(buf: buffer): Reader
	return { buf = buf, pos = 0, size = buffer.len(buf) }
end

function DataBuffer.dataReaderRemaining(reader: Reader): number
	return reader.size - reader.pos
end

function DataBuffer.dataReadU8(reader: Reader): number
	return buffer.readu8(reader.buf, dataReaderTake(reader, 1))
end

function DataBuffer.dataReadU16(reader: Reader): number
	return buffer.readu16(reader.buf, dataReaderTake(reader, 2))
end

function DataBuffer.dataReadU32(reader: Reader): number
	return buffer.readu32(reader.buf, dataReaderTake(reader, 4))
end

function DataBuffer.dataReadI32(reader: Reader): number
	return buffer.readi32(reader.buf, dataReaderTake(reader, 4))
end

function DataBuffer.dataReadF32(reader: Reader): number
	return buffer.readf32(reader.buf, dataReaderTake(reader, 4))
end

function DataBuffer.dataReadF64(reader: Reader): number
	return buffer.readf64(reader.buf, dataReaderTake(reader, 8))
end

function DataBuffer.dataReadBool(reader: Reader): boolean
	local value = DataBuffer.dataReadU8(reader)
	if value > 1 then
		error("DataBuffer: bad bool", 0)
	end
	return value == 1
end

function DataBuffer.dataReadVarint(reader: Reader): number
	local result, scale = 0, 1
	for _ = 1, MAX_VARINT_BYTES do
		local byte = DataBuffer.dataReadU8(reader)
		result += (byte % 128) * scale
		if byte < 128 then
			if result > MAX_SAFE_INTEGER then
				error("DataBuffer: varint too large", 0)
			end
			return result
		end
		scale *= 128
	end
	error("DataBuffer: varint too long", 0)
end

function DataBuffer.dataReadZigzag(reader: Reader): number
	local encoded = DataBuffer.dataReadVarint(reader)
	return if encoded % 2 == 0 then encoded / 2 else -(encoded + 1) / 2
end

function DataBuffer.dataReadString(reader: Reader): string
	local length = DataBuffer.dataReadVarint(reader)
	return buffer.readstring(reader.buf, dataReaderTake(reader, length), length)
end

return DataBuffer
