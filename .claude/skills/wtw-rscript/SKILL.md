---
name: wtw-rscript
description: Write the Rscript command line for a wtw-solve (wtw_solve.R) Where To Work solve, for the shell and system it will run on, asking about the settings the user hasn't given. Use when the user asks for an Rscript or wtw_solve.R command, or how to run a solve with R.
---

# Write a wtw-solve Rscript command

## 1. Gather the settings

Follow steps 1 to 5 of `.claude/skills/wtw-config/SKILL.md` (read the
repo's options, ask where it will run, gather the settings, check names,
check the settings). Read that file now.

If the user has a settings file (from `wtw-config` or their own), ask
whether the command should use it (`--config=FILE`, with command-line
options for what differs) or give every setting as options.

## 2. Ask about the target shell

The command may be written here and run elsewhere (e.g. on a Linux
server). Unless known from this session, ask which system and shell will
run it: bash or another POSIX shell (Linux, macOS, Git Bash), PowerShell,
or Windows cmd. Don't assume it's the shell Claude is using.

Also confirm, unless known:

- The folder it will run from: the repo root, so renv activates (`cd` to
  it first if needed).
- On Windows, that `Rscript` is on the PATH, or the full path to
  `Rscript.exe`.

## 3. Write the command

- `Rscript wtw_solve.R` and the options, using long option names, as in
  README Usage.
- Paths as on the target system: `/` on Linux; drive paths on Windows.
- Quote values with spaces, or names ending in a space, for that shell
  (e.g. `-v "NCC SDM=0.3"` or `--themes="NSC SAR ,NCC SDM"`).
- Split long commands with that shell's line continuation: `\` (bash),
  `` ` `` (PowerShell), `^` (cmd); or keep it on one line if the user
  prefers.
- A batch: `--config=a.yaml,b.yaml,...` with `--logfile` on the command
  line (README Batches).

Tell the user which tuning settings are used and where each came from
(this session, memory, default), as in `wtw-config` step 3. Show the
command; don't run it.

## 4. Remember the tuning settings

As in `wtw-config` step 7, also saving the target shell.
