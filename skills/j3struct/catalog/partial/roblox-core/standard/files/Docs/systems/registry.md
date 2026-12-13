# Registry

How content that is one file per entry (items, blocks, skins, levels) becomes something code can look up by id or by name. `src/shared/Core/Registry.luau` holds what every registry shares; each kind of content has one wrapper module that owns its registry and the rules for what its files may say.

## Rules

- **A file per thing**, named after it, in the folder for its kind. The file's name is the thing's name. It returns a table of fields, with a saved `id`.
- **An id never changes and is never reused.** It is what saves and the wire carry. A removed entry's id stays retired. When several kinds share one id space (a block that is also an item), they share one registry or one range, so no two things of any kind share an id.
- **Ids are whole numbers from 1 to the registry's `maxId`**, which the save format fixes (a `u16` field allows up to 65,535). `registryGetFreeId` gives the lowest free one; every refusal message names it.
- **Loading.** The wrapper calls `registryLoad(registry, folder, build)` once, when it is first required, on the server and on each client. Files load in name order, so when two clash the same one wins everywhere. `build(name, fields)` turns a file into the entry or returns `(nil, problem)`.
- **A file that is wrong is left out**, with a warning, and the game still starts. The registry's `problems` lists every one, and the content test fails on any:
  - an id that is taken (the message names the owner and the next free id), out of range or not a whole number
  - a name that is taken
  - a missing or mistyped field, or a field the definition doesn't know (`registryFindUnknownField`), which catches typos
  - an asset that isn't `rbxassetid://<number>` (`registryIsAssetId`)
  - a file that errors or returns no table
- **Lookups**, the same on every wrapper with its own prefix: `…Get(id)`, `…Find(name)`, `…Require(name)` (an error for an unknown name, so a typo in code fails at load, through `registryRequire`), `…List()` in id order, `…GetProblems()`.
- Code refers to content by name, never by number.

## Pitfalls

| Pitfall | Cause | Fix |
|---|---|---|
| An entry exists in Studio but not for a player | Two files claimed one id; the other loaded first | Read `problems`; give one file the free id the message names |
| A content folder with no files is missing | Rojo doesn't sync an empty folder | A missing folder is an empty registry; nothing to fix |
| An enum field reads differently in Lune | Roblox and Lune print an enum's type differently | Recognise an enum by the text of the value (`Enum.Material.…`) |

## Testing

`tests/core/registry.test.luau`: ids taken, out of range or missing; names taken; the next free id in the message; files that error or return no table; loading in name order; a missing folder; what counts as an asset id. Each wrapper adds `tests/<kind>/` with a fixture folder of made-up files for every refused field, then loads the game's own content and fails on any problem, printing the counts and the next free id.
