# wtw-solve 1.0.0

First release.

- `wtw_solve.R` solves Where To Work prioritizations from wtw-data-prep2
  projects, sparse or standard, with wheretowork's solver code (v1.5.0):
  minimum set, or minimum shortfall with `--budget`, and optional
  clustering (`--boundary_gap`).
- Settings from command-line options, YAML settings files, or both; several
  files run as a batch.
- Solvers: Gurobi (default) or CBC (`--solver=cbc`).
- Docker image `naturecons/wtw-solve`, pushed to Docker Hub for each
  release (`:1.0.0` and `:latest`).
- Claude Code skills to write settings files, `Rscript` commands and
  `docker run` commands.
