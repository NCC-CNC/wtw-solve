---
name: wtw-docker
description: Write the docker run command for a wtw-solve Where To Work solve in the naturecons/wtw-solve image, with the volume mounts, Gurobi licence and container paths, for the shell and system it will run on, asking about the settings the user hasn't given. Use when the user asks for a Docker command for wtw-solve or how to run a solve in Docker.
---

# Write a wtw-solve docker run command

Read the README's Docker section first: the image, the mounts and
`GRB_LICENSE_FILE`.

## 1. Gather the settings

Follow steps 1 to 5 of `.claude/skills/wtw-config/SKILL.md` (read the
repo's options, ask where it will run, gather the settings, check names,
check the settings). Read that file now. The target is Docker on a host:
the settings' paths are container paths (step 3 below).

## 2. Ask about the host

The command may be written here and run on another host (e.g. a Linux
server). Unless known from this session, ask:

- The host's system and shell: bash or another POSIX shell, PowerShell, or
  Windows cmd. Don't assume it's the machine Claude is running on.
- The host paths to mount: the project's `wtw/` folder (data), an output
  folder, and the Gurobi licence file (unless cbc), and the folder with a
  settings file, if one is used.

Use the image `naturecons/wtw-solve`; don't mention its CBC-only build
(built without Gurobi, e.g. `naturecons/wtw-solve:cbc`) or ask about it.
Use that build only if the user asks for it, or it is the only wtw-solve
image on the host (as the user says, or `docker images` shows when the
host is this machine). It needs `--solver=cbc` and no licence.

## 3. Map the paths

Mount as in the README:

- data: `HOST_DATA:/data:ro`, so `--data_dir=/data`
- output: `HOST_OUT:/out`, so `--out_dir=/out/RUN` (ask for the run's
  folder name), and `--logfile` and `--cache_dir` under `/out`
- licence: `HOST_LIC:/licence/gurobi.lic:ro` and `-e
  GRB_LICENSE_FILE=/licence/gurobi.lic`

Every path in the arguments and in a settings file is a container path. A
settings file must be in a mounted folder (e.g. the output folder, as
`--config=/out/run1.yaml`). If the user has a settings file with host
paths, tell them which paths to change, or offer a copy with container
paths (with `wtw-config`).

Host paths on Windows: drive paths (e.g. `C:\path` or `C:/path`) in
PowerShell or cmd. In Git Bash, the container paths (`/data`, `/out`)
get rewritten to Windows paths: put `MSYS_NO_PATHCONV=1` before
`docker run`, with host paths as `C:/path`.

## 4. Write the command

- `docker run --rm`, the mounts, `-e GRB_LICENSE_FILE=...` (unless cbc),
  the image, then the script's options (as with `Rscript wtw_solve.R`).
- Quote values with spaces, or names ending in a space, for the host's
  shell.
- Split lines with that shell's line continuation: `\` (bash), `` ` ``
  (PowerShell), `^` (cmd).

Tell the user which tuning settings are used and where each came from
(this session, memory, default), as in `wtw-config` step 3. Show the
command; don't run it.

## 5. Remember the tuning settings

As in `wtw-config` step 7, also saving the host's shell and image.
