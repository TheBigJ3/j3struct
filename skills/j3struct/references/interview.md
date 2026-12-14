# The interview

Every one of the owner's projects started the same way: the owner explained what the project is, who the customers are and what the plan is, then answered questions until the structure was clear. This file is those questions, in order, each tied to what it decides.

## How to ask

- Start with an open prompt for Q1–Q4 together and let the owner talk. Most answers to later questions are already in what they say; don't re-ask what they answered.
- Then ask only what's still open, a few at a time. Use the agent's question picker where it has one (Claude Code's `AskUserQuestion`), with the recommended choice first, marked "(Recommended)".
- A partial factor is one question with fixed choices. When the answer is obvious from what the owner said, state your pick and move on instead of asking.
- Never invent an answer for a full-dynamic slot. If it's still unknown at the end, it goes in the open-questions file.

## Questions

| # | Question | Decides | Tier |
|---|---|---|---|
| Q1 | **What is it?** One or two sentences, in the customer's terms | `10-overview`, project name, `Docs/initial/01-*` | full |
| Q2 | **Who are the customers, and who else uses it?** Every kind of person: who pays, who uses it day to day, staff, end users of the customers | `20-words`, surfaces, the audiences in each app's `AGENT.md` | full |
| Q3 | **What's the plan?** What ships first, what comes later, how it makes money | `Docs/initial/01-*`, open questions | full |
| Q4 | **Names.** Product name, parent company if different, package scope | `{{PROJECT}}`, `{{COMPANY}}`, `{{SCOPE}}` | full |
| Q5 | **Words.** Which words mean what, which are banned | `20-words` | full |
| Q6 | **Platform.** What it's built on | `platform/*` | partial: `web-monorepo`, `roblox` (add more as they're built) |
| Q7 | **Surfaces.** Every site, app, game place or tool a person opens, and who opens it | `30-surfaces`, one workspace or folder each | full |
| Q8 | **Backend.** Is there one, and in what? | `backend/*`, `language/*` | partial: `node-ts`, none |
| Q9 | **Frontend.** Owner-built UI in code, and in what? | `frontend/*` | partial: `react-vite`, none |
| Q10 | **Systems.** The core systems or features of the first version | system folders, `Docs/systems/`, the cascade example | full |
| Q11 | **Tenancy.** One customer's data, or many customers sharing one system? | `tenancy/*` | partial: `single`, `multi` |
| Q12 | **Public packages.** Does it ship a package others install (SDK, CLI, MCP server)? | `public-packages/*` | partial: `npm`, none |
| Q13 | **UI design.** Is UI designed in Figma before it's built? | `ui-design/*` | partial: `figma` (its web and Roblox parts picked by platform), none |
| Q13a | Only if Q13 is yes: **the Figma link.** Ask for the Figma file or board link in a question (free text). One per file when there are several; "not created yet" is an answer | `Docs/design/organization.md` → Files | full |
| Q14 | **3D models.** Does it need models built in Blender? | `models/*` | partial: `blender-modeler`, none |
| Q15 | **Generated images.** Do you want to generate image assets with ChatGPT? | `images/*` | partial: `chatgpt`, none |
| Q15a | Only if Q15 is yes: **how?** Through the CLI (OpenAI's image API with your key, billed per image) or the Chrome extension (your logged-in ChatGPT, Claude Code only)? Either way the steps go in a local doc that never enters git | `image-tool/*` | partial: `cli`, `chrome` |
| Q16 | **Porting.** Does it take code or rules from an existing project? Which, and where is it? | `porting/*` | partial: `from-project`, none |
| Q17 | **External names.** Will it deploy or publish under names or accounts that aren't final yet? | `external/*` | partial: `not-owned-yet`, none |
| Q18 | **Project-wide hard rules.** Anything every system must follow (a performance budget, a money rule, an authority rule) | `10-overview` or the platform's systems section | full |
| Q19 | **Hosting and deploys.** Where it runs, which branch deploys where | `50-stack`, `90-git` | full |
| Q20 | Roblox only, before anything is written: **how many Roblox Studio instances can this machine run at once?** Count the owner's own live session in it | root `57-studio` | full |
| Q21 | Roblox: **the shared Core building blocks?** Destructor (the maid), Signal, Value, StateMachine, Spring, Follower, Atomic, DataBuffer, Registry, Validate, and the composition roots | `roblox-core/*` | partial: `standard`, none (recommended: `standard`) |
| Q22 | Roblox: **does the game save player data?** Slash's session-locked data layer, with RobZ's compressed layer documented as the pattern for big saves | `roblox-data/*` | partial: `sessions`, none |
| Q23 | Roblox: **screens or a HUD built from Studio templates?** | `roblox-ui/*` | partial: `library`, none |
| Q24 | Roblox: **an in-game dev and admin console?** | `roblox-dev/*` | partial: `cmdr`, none |
| Q25 | Roblox: **scale work and visuals to the device?** Performance tiers, distance tiers, frame budgets | `roblox-performance/*` | partial: `tiers`, none |
| Q26 | Roblox: **replicate characters with the game's own code?** | `roblox-character/*` | partial: `replication`, none |
| Q27 | Roblox, only if Q14 is yes: **do the models wear classic Roblox studs?** Drive To Steal's stud grid, laid out in whole repeats with big studs on the main feature | `roblox-studs/*` | partial: `classic`, none |

## Personal questions

Q13a, Q15, Q15a and Q20 are about the owner and this machine, not the project. Ask them as questions every time, even when the project description seems to answer them: a Figma link, an account or a machine's limits can't be inferred.

## Defaults the owner has always picked

Offer these as the recommended choice; the owner can override any of them.

- Web: npm workspaces + turbo monorepo, Node 24 TypeScript backend with no build step, React 19 + Vite frontends, Tailwind v4 plus per-component `.css`, react-query, zustand, zod, vitest, oxlint.
- Roblox: Rojo, Wally, Aftman, Blink for networking, luau-lsp, Lune tests, Cmdr dev console; the server is the authority.
- Every project: `AGENT.md` cascade, no comments, `{system}{Action}{Context}` function names, Figma first for UI, commits only when asked, no Claude attribution.

## After the interview

Show, before writing anything:

1. The tree of folders and files that will be created, marking each file Base, Partial (pack name) or Full.
2. One line per partial factor with the choice made.
3. The full-dynamic slots that are still unknown, which will go to open questions.

Write only once the owner says go.
