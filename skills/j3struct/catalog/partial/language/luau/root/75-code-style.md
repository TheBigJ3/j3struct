## Comments

No comments, by default. Naming and structure carry the meaning.

The one exception: a single line, and only when something genuinely isn't obvious from reading the code: a hidden constraint, a workaround for a specific engine quirk, the reason a check exists that isn't inferable from the check itself. Never a function header, never a description of what the function does, never more than one line. Design explanations go in `Docs/`.{{IF platform/roblox}} Generated files (`src/*/Net/*.luau`) are exempt.{{END}}

## Control flow: guard clauses, not nesting

**Major rule.** Exit early instead of wrapping code in a conditional. When the rest of a loop body or function only runs if something holds, check the opposite and leave: `if not enemy then continue end`, `if not config then return end`, then write the main path flat underneath.

```lua
for _, enemy in enemies do
	if enemy.alive then
		if zoneCanTarget(enemy.zone) then
			enemyApplyHit(enemy)
		end
	end
end
```

becomes

```lua
for _, enemy in enemies do
	if not enemy.alive or not zoneCanTarget(enemy.zone) then
		continue
	end
	enemyApplyHit(enemy)
end
```

- Never nest `if` inside `if` to stack preconditions; combine them into one guard or write a row of guards.
- A guard that returns a value returns it right there (`if not config then return nil end`).
- Keep `if … else` only when both branches are real work of similar weight, not a precondition plus the main path.
- In hot loops (per body, per frame) a guard costs the same as the nested form; there's no performance reason to nest.

## Naming

- `PascalCase` for modules, classes and types{{IF platform/roblox}}, and Blink events and structs{{END}} (`DevService`, `PerformanceTier`).
- `camelCase` for locals and table fields (`shotCount`, `renderTime`).
- Function names are `{system}{Action}{Context}` in camelCase: the system it belongs to, then what kind of action it is, then whatever narrows it down (`devIsAuthorized`, `performanceSelect`, `inventoryMoveStack`). The name stays recognizable on its own, in a stack trace, a require list or a log line, without the module path beside it. This applies to module functions and local helpers alike.
- `SCREAMING_SNAKE_CASE` for constants and tuning values (`STACK_LIMIT`, `MAX_SHOT_CARRY`).
- One concern per module; a module is named for what it owns.

## Types

Types follow the Luau convention: they live with the code that owns them.

- Every hand-written file starts with `--!strict`.
- A module's or class's own types are declared at the top of that module and exported (`export type Tier = ...`); other code refers to them through the `require`. Never move a type out of its owner just to group types together.
- A type used only inside one module stays local (`type Rect = ...`, no `export`).
{{IF platform/roblox}}- Only a shape that several systems need and that no single module owns goes in `src/shared/Types/<System>.luau`: one file per system, the primary type named after the system.
- Network payload shapes are defined once in `network/net.blink`. A Luau type that mirrors a payload must match it field for field; change both together.
- Generated Blink modules and the module tables passed between entry points are typed `any` at the boundary (`start(net: any)`) instead of re-declaring their shapes.
{{END}}- Fix type errors at the owner: tighten the exported type or narrow with a typed local (`local config: WeaponConfig.Config? = ...`), never `:: any` casts sprinkled at call sites.{{IF platform/roblox}} `./scripts/check.sh` lists every one.{{END}}

## Native code

- `--!native`, on line 2 after `--!strict`, compiles a module to machine code where Roblox supports it, and is ignored elsewhere. It speeds tight number, vector and buffer loops; it does nothing for engine calls (Instance properties, raycasts, services) and little for code that allocates tables or yields.
- It costs memory against a per-experience cap, so it is never a default: it goes only on a module measured to gain in Studio (best of 5, fresh clones, with and without), and only when the gain matters in absolute time. A 1.8× gain on a 6 µs call stays plain (Slash's `CharacterCodec`).
- Generated Blink modules carry `--!native` and `--!optimize 2` on their own; leave them.
