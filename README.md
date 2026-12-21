# wtw-solve
Scripted Where To Work solves using projects from wtw-data-prep2

The script reads one copy of a project's data and solves with wheretowork's
solver code, so many runs with different settings can share the same data. It
reads both of wtw-data-prep2's output formats, with the same settings and
outputs (see [Project formats](#project-formats)):

- sparse (`output_format = "sparse"`), for projects of any size, nationally
  included
- standard (`output_format = "standard"`), the web app's format

## Requirements

- R with renv: run from the repo root so renv activates, and restore the
  packages with `renv::restore()`.
- Gurobi, the default solver, with its R package (it ships with Gurobi, not
  CRAN: `<GUROBI_HOME>/R`).
- Optional: CBC instead of Gurobi, only when `--solver=cbc` is given (the
  `rcbc` package, in `renv.lock`, and the CBC libraries). Gurobi isn't
  needed then. See [Solver](#solver).

## Usage

Settings come from command-line options, a YAML file, or both:

```
Rscript wtw_solve.R --data_dir=DIR --out_dir=DIR [options]
Rscript wtw_solve.R --config=FILE[,FILE...] [options]
Rscript wtw_solve.R --help
```

Options given on the command line override the file's settings, so a file
can hold a base setup and the command line vary one thing:

```
Rscript wtw_solve.R --config=examples/config.yaml --boundary_gap=0.2
```

`--help` describes every option. In short:

| Option | Short | Setting |
|---|---|---|
| `--config` | | YAML settings file for this run, or several, comma-separated (a batch) |
| `--data_dir` | `-d` | Required: the project's `wtw/` folder, sparse or standard |
| `--out_dir` | `-o` | Required: output folder |
| `--themes` | | Themes to switch on: `default` (all, or those enabled in a standard project's YAML file), or names of theme layers, whole themes or both |
| `--goals` | `-g` | `default` (the project's goals) or one proportion for every theme layer |
| `--goal_overrides` | `-v` | Goals for named themes or layers (`NAME=value,...`); a layer beats its theme |
| `--weights` | `-w` | Weight layers to switch on, `NAME` or `NAME=factor` (-100 to 100, not 0; default 100) |
| `--includes` | `-i` | `default` (all, or those enabled in a standard project's YAML file), `none`, or layer names |
| `--excludes` | `-e` | `default` (all, or those enabled in a standard project's YAML file), `none`, or layer names |
| `--override_includes` | | Excludes win where they overlap includes |
| `--budget` | `-b` | Area budget as a proportion: maximise goal coverage within it |
| `--boundary_gap` | `-c` | Clustering: extra cost allowed, as a proportion (0 = none) |
| `--solver` | | `gurobi` (default) or `cbc` (optional: see [Solver](#solver)) |
| `--threads` | `-t` | Gurobi threads |
| `--gap_1`, `--gap_2` | | Optimality gaps for the first and clustering solves |
| `--time_limit_1`, `--time_limit_2` | | Time limits in seconds for the same |
| `--gurobi_2` | | Extra Gurobi parameters for the clustering solve |
| `--cache_dir` | | Cache the first solve between runs |
| `--logfile` | `-l` | Log file path: the script's messages (replaced if it exists; for a batch, give it on the command line: see Batches) |
| `--quiet` | `-q` | Print only errors to the console; `--logfile` is still written |

By default, all of a sparse project's themes, includes and excludes are used. A
standard project can also have some disabled (`status` in its YAML file): by
default, only the enabled ones are used. Theme layers whose goal is 0 are switched off, unless `--goals` or
`--goal_overrides` gives them a goal.

Options that would be ignored are refused: `--gap_2`, `--time_limit_2`
and `--gurobi_2` without clustering, and `--threads` and `--gurobi_2` with
`--solver=cbc`. Layer and
theme names are as in the project (for sparse, `layers.csv`'s `name` and `theme`
columns), and are checked against it by type before solving: themes and goal
overrides name theme layers or themes, and weights, includes and excludes
name layers of that type. Goal overrides for themes switched off by
`--themes`, or disabled in a standard project, are refused.
`--override_includes` is refused when the project has no include or exclude
layers, or none enabled. On the command line, quote values with names that have
spaces:

```
Rscript wtw_solve.R -d DIR -o DIR -v "NCC SDM=0.3,T_NAT_NCC_SDM_Accipiter cooperii=0.5"
```

Progress messages start with the date and time, e.g.
`2026-12-10 14:03:22  data_dir checked: sparse project, 1570 layers | 0.1 s`. The
first lines give the host, process id and every setting. The solver's log
goes to the console unless `--quiet`. Gurobi's is also written to
`gurobi.log` in `--out_dir` when the solve ends (not as it runs), even if
the solve fails; CBC's goes to the console only. `--logfile` holds the
script's messages only.

### Solver

Gurobi is the default: every run uses it unless `--solver=cbc` is given
(or `solver: cbc` in a settings file). CBC is an option for running
without Gurobi or its licence:

```
Rscript wtw_solve.R -d DIR -o DIR --solver=cbc
```

With CBC, `--threads` and `--gurobi_2` are refused, and there is no
`gurobi.log`. A Gurobi run checks that the gurobi R package loads before
reading the data; a CBC run doesn't.

### Project formats

The format is detected from the files in `--data_dir`:

| | Sparse | Standard |
|---|---|---|
| Detected by | `layers.csv` | one `.yaml` file, and no `layers.csv` |
| Layer names | `layers.csv`'s `name` | the YAML file's `variable: index` (not the display `name`, which can repeat) |
| Theme names | `layers.csv`'s `theme` | the YAML file's theme `name` |
| Goals | `layers.csv`'s `goal` | the YAML file's `goal` |
| Themes, includes and excludes used by default | all (there is no enabled setting) | those enabled in the YAML file (`status`) |

wtw-data-prep2 gives a layer the same name in both formats, so a settings
file works with either. Theme names can differ in a space at the end: it is
dropped in the standard format. Coverage files list layers in the project's
order, which can differ between formats.

A standard project's weights are off unless given to `--weights`. Its
spatial, attribute and boundary files are looked for in `--data_dir`. Its
spatial file can be a raster or a shapefile (polygon planning units); with a
shapefile, the solution is written as `solution.shp` instead of
`solution.tif`.

### Choosing themes

`--themes` takes whole themes, single theme layers, or a mix: a layer is
switched on if it, or its theme, is named. For example, every NCC SDM layer
plus one critical habitat layer:

```
Rscript wtw_solve.R -d DIR -o DIR --themes="NCC SDM,T_NAT_ECCC_CH_END_COSEWIC_1022"
```

Names must match the project's exactly, including any space at the end of a
theme name (as for `--goal_overrides`). In a settings file, quote a name that
ends in a space: `- "NSC SAR "`.

The other theme layers are switched off as in the app: they are still loaded,
but have no goal. Their coverage is still reported, and they still influence
clustering. They don't count in `n_themes`, `goals_met` or
`mean_goal_attained`.

## Outputs

Written to `--out_dir` (created if missing; files already there are
replaced):

| File | Contents |
|---|---|
| `solution.tif` | The solution on the planning units' grid (`planning_units.tif`, or a standard project's spatial file): 1 selected, 0 not, NA outside the planning units (`INT1U`) |
| `solution.shp` | Instead of `solution.tif` when a standard project's spatial file is a shapefile: the planning units' polygons, with `_index` (as in the attribute file) and `solution` (1 selected, 0 not) |
| `solution.rds` | The solution vector, one value per planning unit |
| `result.rds` | wheretowork's Result object (area and perimeter in m² and m) |
| `theme_coverage.csv` | Per theme layer: `id`, `status` (`FALSE` when switched off), `goal`, `current`, `total`, `held`, `coverage`, `met` (coverage >= goal), `attained` (coverage / goal, capped at 1); `goal`, `met` and `attained` are `NA` when switched off |
| `weight_coverage.csv` | Per weight layer: `id`, `factor`, `held`, `coverage` |
| `include_coverage.csv`, `exclude_coverage.csv` | Per layer: `id`, `coverage` |
| `gurobi.log` | Gurobi's log (`--solver=gurobi`; written when Gurobi runs, which it doesn't when the first solve comes from `--cache_dir` and there is no clustering) |
| `result.csv` | One row: the settings, then `n_pu`, `n_themes`, `selected`, `area_km2`, `perimeter_km`, `goals_met`, `mean_goal_attained` |

Coverage files have a header only when no layers of that type are in use.
`held` is in the layer's own units.

## Settings file

A YAML file with the long option names as keys, one file per run. See
[examples/config.yaml](examples/config.yaml) for every setting.

This is not a standard project's own YAML file, which the script finds in
`data_dir`. Keep settings files out of that folder: it must have only one
`.yaml` file. Where more than one gives a setting, the command line comes
first, then the settings file, then the project (its goals and, for a
standard project, which themes, includes and excludes are enabled). A setting given replaces the whole of the one
below it: `--weights=W_A` drops every weight in the settings file.

- `goal_overrides`, `weights` and `gurobi_2` can be mappings (`NAME: value`),
  and `themes`, `weights`, `includes` and `excludes` lists of names. Names
  with spaces need no quotes. The command line's comma-separated forms work
  too.
- Paths can be full, or relative to the file's folder.
- Leave a setting out to use its default.

```yaml
data_dir: /data/national/wtw
out_dir: /runs/cluster_10
goal_overrides:
  NCC SDM: 0.3
weights:
  W_NAT_KBA_Percent: 100
boundary_gap: 0.1
```

## Batches

Give `--config` several files, comma-separated, to queue runs:

```
Rscript wtw_solve.R --config=runs/a.yaml,runs/b.yaml,runs/c.yaml --threads=4 --logfile=runs/batch.log
```

It's the same as calling the script once per file, in order:

- Each file is one run, with its own settings and `out_dir`. Command-line
  options override every file's settings.
- A run that fails (bad settings, data or solve) is logged with
  `failed: <error>`, also printed with `--quiet`, and the next run starts.
  At the end, the script stops with an error listing the files that
  failed, so the exit status is non-zero.
- `--logfile` on the command line is the batch's log: it is replaced when
  the script starts, and every run appends to it, including failures to
  read a file's settings. Each run's messages start with
  `run 2 of 3: <file>`.
- Without `--logfile` on the command line, a `logfile` in a file is
  written as in a run on its own: replaced when its run starts.

## Docker

The image `naturecons/wtw-solve` has R 4.4.1, the `renv.lock` packages and
Gurobi 12.0.0. Each release is on Docker Hub, tagged with its version and
`latest`:

```
docker pull naturecons/wtw-solve:1.0.0
```

Gurobi is included by default; building without it is an
option (see below). Build it from the repo root, for example in bash:

```
GITHUB_PAT=$(gh auth token) \
  docker build --secret id=GITHUB_PAT,env=GITHUB_PAT -t naturecons/wtw-solve .
```

or in PowerShell:

```powershell
$env:GITHUB_PAT = gh auth token
docker build --secret id=GITHUB_PAT,env=GITHUB_PAT -t naturecons/wtw-solve .
```

The GitHub token is passed as a build secret, so it is not stored in the
image. renv uses it to download the GitHub packages (`constechr`,
`wheretowork`, `rcbc`, `leaflet`, `leaflet.extras2`), which often fail
without one. It needs no scopes.
The token is optional. Without it, the build still runs, unauthenticated:

```
docker build -t naturecons/wtw-solve .
```

Optionally, to build without Gurobi (no download, and no gurobi R package),
pass `--build-arg GUROBI=false`. Without it, Gurobi is always included. Runs
in that image need `--solver=cbc`, and no licence:

```
docker build --build-arg GUROBI=false -t naturecons/wtw-solve:cbc .
```

renv's package cache is kept between builds as a Docker build cache, so a
rebuild after a failed download reuses the packages that already
downloaded or built. `docker builder prune` clears it.

Arguments after the image name go to the script, as with `Rscript
wtw_solve.R` (with none, it prints `--help`). Mount the data, an output
folder and the Gurobi licence, and pass the licence's path in
`GRB_LICENSE_FILE`:

```
docker run --rm \
  -v /path/to/data:/data:ro \
  -v /path/to/runs:/out \
  -v /path/to/gurobi.lic:/licence/gurobi.lic:ro \
  -e GRB_LICENSE_FILE=/licence/gurobi.lic \
  naturecons/wtw-solve --data_dir=/data --out_dir=/out/run1 --threads=4
```

Paths in arguments and settings files are paths inside the container. A
settings file must be in a mounted folder (for example
`--config=/out/run1.yaml`).

## Examples

The same run four ways: every theme layer's goal at 30%, with clustering
(10% extra cost allowed).

With Rscript:

```
Rscript wtw_solve.R \
  --data_dir=/data/national/wtw \
  --out_dir=/runs/example \
  --goals=0.3 \
  --boundary_gap=0.1
```

With Docker (paths are inside the container: see [Docker](#docker)):

```
docker run --rm \
  -v /data/national/wtw:/data:ro \
  -v /runs:/out \
  -v /path/to/gurobi.lic:/licence/gurobi.lic:ro \
  -e GRB_LICENSE_FILE=/licence/gurobi.lic \
  naturecons/wtw-solve:1.0.0 \
  --data_dir=/data \
  --out_dir=/out/example \
  --goals=0.3 \
  --boundary_gap=0.1
```

With a settings file, `example.yaml`:

```yaml
data_dir: /data/national/wtw
out_dir: /runs/example
goals: 0.3
boundary_gap: 0.1
```

```
Rscript wtw_solve.R --config=example.yaml
```

With the settings file and command-line overrides, here a 20% goal in a new
output folder (the command line wins; `boundary_gap` still comes from the
file):

```
Rscript wtw_solve.R \
  --config=example.yaml \
  --out_dir=/runs/example_goal20 \
  --goals=0.2
```

## Claude Code skills

[.claude/skills/](.claude/skills/) has Claude Code skills that write runs'
settings and commands, asking about the settings not given:

| Skill | Writes |
|---|---|
| `/wtw-config` | A settings YAML file (or one per run, for a batch) |
| `/wtw-rscript` | An `Rscript wtw_solve.R` command |
| `/wtw-docker` | A `docker run` command, with the mounts and container paths |

Claude also uses them without the slash command when asked for one of
these. They read the options from this README, `examples/config.yaml` and
`R/args.R`, so they follow option changes. They:

- use what was said earlier in the session, and ask about the main
  settings not given (data and output folders, themes, goals, weights,
  includes, excludes, budget, clustering, solver)
- ask which system and shell will run the command (e.g. written on
  Windows, run on a Linux server), and write paths and quoting for it
- check theme and layer names against the project's `layers.csv` or YAML
  file, when `data_dir` can be read
- set the tuning settings (threads, gaps, time limits, `gurobi_2`,
  `cache_dir`, `logfile`, `quiet`) to what the user used last (kept in
  Claude's memory) or the defaults, and say which
- don't run anything

## Tests

```
Rscript tests/testthat.R
```

GitHub Actions ([R-CMD-tests.yaml](.github/workflows/R-CMD-tests.yaml)) runs
the tests and lintr on ubuntu for pushes and pull requests to main. Gurobi
isn't installed there, so the Gurobi solve and output tests are skipped: run
those locally. The CBC solve tests run there. The lint step only reports, and never fails the build.

[docker-build.yaml](.github/workflows/docker-build.yaml) builds the Docker
image and runs it with `--help`, which checks the gurobi R package loads. It
runs when `Dockerfile`, `renv.lock` or `.dockerignore` change on main or in
a pull request, and weekly (Sunday 06:00 UTC) without the layer cache;
those builds aren't pushed.

## Releases

A release is a `vX.Y.Z` tag. Before tagging, set `Version` in `DESCRIPTION`
and add the release to [NEWS.md](NEWS.md). Pushing the tag runs
docker-build.yaml, which builds the image, runs it with `--help`, and then
pushes it to Docker Hub as `naturecons/wtw-solve:X.Y.Z` and `:latest` (a
pre-release tag, such as `v1.1.0-rc.1`, gets `:1.1.0-rc.1` only). It needs
the `DOCKERHUB_USERNAME` and `DOCKERHUB_TOKEN` secrets.
