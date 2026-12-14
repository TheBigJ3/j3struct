# Assembly

How the picked packs become a project. Read `catalog-format.md` first for the pack layout.

## Order

1. **Resolve the pack set.** `base`, plus one choice per partial factor the interview answered with something other than none. Check every pack's `requires` and `excludes`; a missing requirement is added and named to the owner, a conflict is asked about.
2. **Copy files.** For each pack, base first, then partial packs in the order of the factors in `interview.md`, copy `files/` into the project, keeping each file's mode (the scripts are executable). Binary files (images) are copied unchanged and skipped by every later step. A path two packs both write is an error in the catalog: stop and report it.
3. **Fill pack-file markers**, as `catalog-format.md` → "Fragments into pack files" defines them: every `{{RULES factor/choice}}` with that pack's `rules.md`, then every `{{APPEND section}}` with the matching `append/` fragments in pack order. A marker nothing fills is removed with its line.
4. **Build the root `AGENT.md`** from the section keys in `catalog-format.md`, in key order. For each key: its heading from the table, then the full-dynamic template's text (`catalog/full/root-*.md`) where the key is full, base's fragment where base has one, then every pack's `root/<key>.md` appended. Sections with nothing in them are left out.
5. **Build the root `CLAUDE.md`**: base's file, then every pack's `root-claude/*.md` in key order.
6. **Resolve conditionals**, in every file, code included. Keep `{{IF x}}…{{END}}` blocks whose condition names a pack in the set (`factor/choice`, or just `factor` for any choice of it, or `company` when there is a parent company), and delete the rest along with the markers. `{{IF NOT x}}` keeps its block only when `x` is absent. A file that holds nothing but whitespace afterwards is not written.
7. **Fill placeholders.** `{{PROJECT}}`, `{{COMPANY}}`, `{{SCOPE}}`, `{{MONTH}}`, `{{DATE}}`, `{{OWNER}}` from the interview.
8. **Write every `{{FULL: …}}` slot** from the interview answers, using the slot's text as the brief and its example as the voice. A slot with no answer: write the best-supported line, mark it "Claude's pick, not confirmed", and add a row to the open-questions file. Never leave a `{{` in the result.
9. **Write the full-dynamic files**: one `Docs/initial/NN-<area>.md` per area from `catalog/full/initial-decision.md`, numbered in reading order, the carried-over file (if porting) second to last and open questions last; then fill the table in `Docs/initial/README.md`. Write a folder `AGENT.md` from `catalog/full/folder-agent.md` only for a folder with rules of its own.
10. **Strip guidance.** Remove every `<!-- guidance … -->` block.
11. **Check.** `grep -rIn '{{' .` returns nothing (`-I` skips binary files). No `.md` file in the result describes a folder's contents. No code file has a comment. The cascade example in the root `AGENT.md` names a path and chain that exist.
12. **Write `.j3struct.json`** at the project root (below).
13. **Run setup.** For each pack whose `pack.md` has a `## Setup` section, in pack order, run its commands and check each one. The proposal named them, so the owner's go covers them. A command that fails stops setup: report it with its output, and leave the files as written.

## Writing the content

- The voice is the source projects': short sentences, the rule first, the reason after it in one sentence, tables for comparisons, full repo paths in backticks.
- Quote the owner when they set a rule during the interview, with the month: (the owner, {{MONTH}}: "…").
- Create a folder only when its first file is written. Don't scaffold empty folders, except the source folders the platform's layout table names.

## .j3struct.json

Records what was built, so a later run can refresh the base and packs without touching what was written for the project.

```json
{
  "j3struct": "<commit sha of the installed J3Struct, from the install record>",
  "created": "<DATE>",
  "owner": "<OWNER>",
  "placeholders": { "PROJECT": "…", "COMPANY": "…", "SCOPE": "…" },
  "packs": ["base", "language/typescript", "backend/node-ts", "…"]
}
```

It is committed with the project. It is the one file J3Struct adds that isn't a rule or a doc.

## Refreshing an existing project

When the owner asks to bring a project up to date with the current J3Struct:

1. Read `.j3struct.json`. Without it, ask which packs the project uses and write it first.
2. Rebuild, in a scratch folder, only the text that comes from base and partial packs, with the recorded placeholders.
3. For each project file, compare that text with the project's. Show the owner each change the catalog brings, grouped by pack, as a diff. Never touch text that came from a full-dynamic slot or that the project has changed on purpose; when unsure, show it and ask.
4. Apply what the owner accepts, then update the `j3struct` sha in `.j3struct.json`.

## Teaching J3Struct something new

When the owner adds a platform, language, tool or rule worth reusing (the catalog grows with their work):

1. Find the owner's J3Struct checkout (default `~/Desktop/J3Struct`). Never edit the installed copy under a skills folder; it is replaced on the next update.
2. Decide the tier with the owner's definitions:
   - **Base:** holds in every project, whatever it's built on.
   - **Partial dynamic:** a fixed set of choices, picked by one decision factor. A new choice of an existing factor is a sibling folder (`platform/expo-mobile/` beside `platform/web-monorepo/`). A new factor gets a new question in `interview.md`.
   - **Full dynamic:** many possible answers, scoped to one project. Goes in `catalog/full/` as a template, or as a `{{FULL: …}}` slot inside a pack.
3. Write the pack by `catalog-format.md`, generalized from the project it came from, and list it in `interview.md` and on its type's page in `docs/`.
4. Leave committing and pushing to the owner unless they ask; pushing is what publishes it to every install.
