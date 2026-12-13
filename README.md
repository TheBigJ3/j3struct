# J3Struct

An agent skill that starts new projects. Describe the project to your coding agent, answer the few questions it still has, approve the folder tree it proposes, and it writes the structure plus the rule files every later agent in that project will follow: `AGENT.md` files, `ProgrammingStyle.md`, founding decisions in `Docs/initial/`, and git and team rules.

It covers web projects and Roblox games, with conventions taken from five real projects. It works in Claude Code, Codex, Gemini CLI, Cursor, GitHub Copilot and other agents that read [Agent Skills](https://agentskills.io).

## Install

```bash
curl -fsSL https://raw.githubusercontent.com/TheBigJ3/j3struct/main/install.sh | bash
```

Then, in an empty folder, ask your agent to "start a new project with J3Struct" and describe it. To get newer conventions later, ask it to "update J3Struct".

## Pages

| Page | Covers |
|---|---|
| [Using it](docs/using.md) | The interview, refresh and teach modes, updates, install options |
| [How it works](docs/how-it-works.md) | The three tiers, packs, and the `AGENT.md` cascade |
| [Every project](docs/base.md) | The rules all projects get |
| [Web projects](docs/web.md) | Monorepo, Node backend, React frontend, tenancy, SDK packages |
| [Roblox games](docs/roblox.md) | Rojo, Luau style, Studio rules, Core modules, data, UI, dev console, performance |
| [Design and art](docs/design-and-art.md) | Figma, Blender modeling, generated images |
| [Project setup](docs/project-setup.md) | Porting from an older project, names that aren't final yet |
| [Contributing](CONTRIBUTING.md) | Forking it for your own conventions, adding packs |

MIT licensed.
