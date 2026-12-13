---
name: j3struct-update
description: Updates the installed J3Struct skills to the latest commit on GitHub, after showing what changed since the installed one. Use when the user asks to update J3Struct, pull their latest conventions, or check whether J3Struct is up to date.
compatibility: Requires a shell with curl, tar and bash, and network access to GitHub.
metadata:
  j3struct-repo: "TheBigJ3/j3struct"
---

# j3struct-update

Updates every installed J3Struct skill. It changes only the installed skills, never a project: to bring a project up to date afterwards, use `j3struct` in that project ("refresh").

## Step 1: Read the install record

Read `~/.j3struct/install` (or `$J3STRUCT_HOME/install`). Its lines are `key=value`: `repo`, `ref`, `sha`, and `from` and `link` for a local install. Without the file, use `j3struct-repo` from this skill's frontmatter as the repo and treat the installed sha as unknown.

If `link=1`, the skills are symlinked to a local checkout and are always current with it. Tell the owner that, offer to `git pull` in the `from` folder, and stop.

## Step 2: Find the latest commit

```bash
curl -fsSL "https://api.github.com/repos/<repo>/commits/<ref>"
```

Read `sha`. A private repo needs `-H "Authorization: Bearer $(gh auth token)"`. If this fails, stop and say why. If it equals the installed sha, tell the owner J3Struct is up to date and stop.

## Step 3: Show what changed

```bash
curl -fsSL "https://api.github.com/repos/<repo>/compare/<installed sha>...<latest sha>"
```

List each commit's message (first line) and the files changed under `skills/`, grouped by catalog pack (`catalog/base`, `catalog/partial/<factor>/<choice>`, `catalog/full`, `references`). With an unknown installed sha, list the last ten commits instead.

## Step 4: Install

Ask the owner to confirm, then run:

```bash
curl -fsSL "https://raw.githubusercontent.com/<repo>/<latest sha>/install.sh" | bash -s -- --ref <ref>
```

With a private repo, download `install.sh` with the token header first, then run it with `bash`. Report the new sha and, when packs changed, offer to refresh the current project.
