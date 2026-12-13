# Using J3Struct

[Back to README](../README.md)

## Starting a project

In an empty folder, ask your agent to "start a new project with J3Struct" and describe the project: what it is, who uses it, what the plan is.

1. The agent interviews you. Your description answers most questions; it asks only what's left, a few at a time. Some questions are always asked because they can't be guessed, such as your Figma link or how many Roblox Studio instances your machine can run.
2. It proposes the folder tree, marks each file by tier ([How it works](how-it-works.md)), lists the choice it made for each decision and the setup commands it will run, and names what's still unknown.
3. After your go, it writes the files, fills in the project-specific parts from your answers, and runs setup.
4. It reports what it built, the choices it made on its own (marked "Claude's pick, not confirmed" in the docs), and the open questions it wrote down.

It never commits, creates a remote or deploys unless you ask.

## Refreshing a project

In a project J3Struct built, ask it to refresh. It compares the project with the current catalog and shows each newer convention as a diff to accept or skip. Text written for that project is never touched. The project's `.j3struct.json` records which packs it used.

## Teaching it something new

Ask it to learn a new platform, language or rule. It decides which tier the rule belongs to and adds it to your J3Struct checkout, never to the installed copy. See [Contributing](../CONTRIBUTING.md).

## Updates

Installs follow `main`. Ask your agent to "update J3Struct": the `j3struct-update` skill lists the commits since your install and reinstalls. Then refresh the projects you want to bring up to date.

## Install options

The installer puts two skills in `~/.agents/skills`, and in `~/.claude/skills` too when `~/.claude` exists.

| Option | Does |
|---|---|
| `--agent claude\|agents\|all` | Picks the skills folders |
| `--dir PATH` | Installs into any other folder; repeatable |
| `--ref REF` | Installs a branch, tag or commit instead of `main` |
| `--from PATH --link` | Links the skills to a local checkout, so edits apply at once |
| `--uninstall` | Removes both skills |

A private fork is read with `GITHUB_TOKEN` or your `gh` login.
