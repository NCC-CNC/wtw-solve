---
name: wtw-config
description: Write a wtw-solve settings YAML file (for wtw_solve.R --config) from what the user wants a Where To Work solve to do, asking about the settings they haven't given. Use when the user asks for a wtw-solve config, settings file or YAML, or for a batch of them.
---

# Write a wtw-solve settings YAML

The settings file is a YAML file with `wtw_solve.R`'s long option names as
keys, one file per run. The `wtw-rscript` and `wtw-docker` skills use the
same steps to gather settings (steps 1 to 5).

## 1. Read the options from the repo

Read these each time: they are the source of truth, and options change.

- `README.md`: the sections Usage, Choosing themes, Settings file and
  Batches (and Docker, for runs in Docker)
- `examples/config.yaml`: every setting, its form in YAML, and comments
- `R/args.R`: `wtw_parser()`'s help text, defaults and checks (what is
  refused, e.g. `threads` and `gurobi_2` with `solver: cbc`; `gap_2`,
  `time_limit_2` and `gurobi_2` without clustering)

Don't copy option lists from memory or from this skill: use what the repo
says now.

## 2. Ask where the run will happen

The file may be written on one machine and run on another (e.g. written on
Windows, run on a Linux server, or in Docker). Ask, unless already known
from this session:

- Which system will run it: this machine, another (its OS), or Docker
  (then use the `wtw-docker` skill's path mapping: paths in the file are
  container paths).
- Paths in the file must be paths on that system. Paths can be full, or
  relative to the settings file's folder there.

Don't assume the target is the machine Claude is running on.

## 3. Gather the settings

Use what the user has said in this session first: settings, paths, earlier
files or commands. Don't ask again for what is known; say what you reused.

Ask about these if not given (several per question round, with the
repo's default as the first choice):

- `data_dir` (required) and `out_dir` (required)
- `themes`, `goals`, `goal_overrides`
- `weights` (with factors)
- `includes`, `excludes`, `override_includes`
- `budget` (min shortfall) or none (min set)
- `boundary_gap` (clustering)
- `solver` (gurobi or cbc)

Don't ask about the tuning settings: `threads`, `gap_1`, `gap_2`,
`time_limit_1`, `time_limit_2`, `gurobi_2`, `cache_dir`, `logfile`,
`quiet`. For each, use in order:

1. what the user said in this session
2. what they used last: Claude's memory (`wtw-solve tuning settings`, see
   step 7)
3. the repo's default (leave the key out)

Then tell the user which tuning settings you are using and where each came
from (this session, memory, default), so they can change them. Only those
allowed by the other settings: none of `threads` or `gurobi_2` with cbc,
none of the `_2` settings without clustering.

## 4. Check names against the project

If `data_dir` can be read from here (directly, or the user gives a local
copy of the project), read the project's layers:

- Sparse (`layers.csv` in `data_dir`): columns `name`, `type` (theme,
  weight, include, exclude) and `theme`.
- Standard (one `.yaml` file in `data_dir`, no `layers.csv`): layer names
  are each layer's `variable: index` (not the display `name`), theme names
  are the themes' `name`, and `status` says which are enabled by default.

Use them to offer choices (the themes, the weight layers, the includes and
excludes) and to check every name the user gives, by type, as `R/data.R`
does: themes and goal overrides name theme layers or themes; weights,
includes and excludes name layers of that type. Names must match exactly,
including spaces at the end (e.g. a theme `"NSC SAR "`): don't trim or
correct them silently; ask. If the data can't be read from here, say the
names are unchecked; the script checks them when it runs.

## 5. Check the settings

Check them against `R/args.R`'s rules (ranges, settings refused together)
before writing. Tell the user about any problem instead of changing their
settings.

## 6. Write the file

Ask where to save it, unless the user has said. Not in `data_dir`: a
standard project's folder must have only one `.yaml` file.

- Keys and forms as in `examples/config.yaml`: mappings for
  `goal_overrides`, `weights` and `gurobi_2`; lists for `themes`,
  `weights`, `includes` and `excludes`. Quote a name ending in a space.
- Leave out settings at their defaults, unless the user wants them
  written.
- For a batch, one file per run, each with its own `out_dir`; give
  `logfile` on the command line instead (see README Batches).

Show the file's content, and how to run it (`Rscript wtw_solve.R
--config=FILE`, or the `wtw-docker` skill for Docker). Don't run it.

## 7. Remember the tuning settings

Save the tuning settings used (step 3) to Claude's memory as one memory,
`wtw-solve tuning settings`, replacing the earlier one: the values set and
the target system. Don't save project paths or names there.
