struct DataTablePacket {
	Path: string,
	Value: unknown,
	Insert: boolean?,
	Index: u16?,
}

event DataTable {
	From: Server,
	Type: Reliable,
	Call: SingleAsync,
	Data: DataTablePacket
}
