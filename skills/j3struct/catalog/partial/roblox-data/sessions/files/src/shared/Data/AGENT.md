# src/shared/Data

Pure data helpers both `DataService` and `DataController` use. Design: `Docs/systems/data.md`.

- Keys starting with `$` are refused by `DataValidate` because `DataCodec` tags encoded `Vector3` / `Color3` / `CFrame` with `$t`; keep that rule if either side changes.
- `.` separates path segments, so it is never allowed inside a key. A numeric segment addresses an array index.
- A new saveable Lua type needs all three: `DataCodec.VALUE_CLASSES` / `CLASS_TYPES`, an encode/decode case, and a `DataValidate` case.
- `DataTree` is the only module here that touches Instances; keep the rest runnable under Lune (`tests/data/`).
