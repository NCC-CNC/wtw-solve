# check=skip=UndefinedVar
# naturecons/wtw-solve: wtw_solve.R with R 4.4.1, the renv.lock packages and
# Gurobi 12.0.0 (as wheretowork's base stage, without Shiny).
#
#   bash:
#     GITHUB_PAT=$(gh auth token) \
#       docker build --secret id=GITHUB_PAT,env=GITHUB_PAT -t naturecons/wtw-solve .
#   PowerShell:
#     $env:GITHUB_PAT = gh auth token
#     docker build --secret id=GITHUB_PAT,env=GITHUB_PAT -t naturecons/wtw-solve .
#   docker run --rm naturecons/wtw-solve --help
#
# Gurobi is included by default. Optionally, --build-arg GUROBI=false builds
# without Gurobi (and its R package): runs then need --solver=cbc.
FROM rocker/r-ver:4.4.1

ARG GUROBI=true

## install system libraries
RUN apt-get update && apt-get install -y \
      software-properties-common \
      wget \
    && rm -rf /var/lib/apt/lists/*

## install R package dependencies
RUN add-apt-repository ppa:ubuntugis/ubuntugis-unstable && \
    apt-get update && apt-get install -y \
      libcurl4-gnutls-dev \
      libssl-dev \
      libxml2-dev \
      libudunits2-dev \
      libgdal-dev \
      libgeos-dev \
      libproj-dev \
      libglpk-dev \
      libgmp3-dev \
      libpng-dev \
      zlib1g-dev \
      coinor-libcbc-dev \
      coinor-libclp-dev \
      coinor-libsymphony-dev \
      coinor-libcgl-dev \
      libharfbuzz-dev \
      libfribidi-dev \
      libfontconfig1-dev \
    && rm -rf /var/lib/apt/lists/*

## install gurobi (GUROBI=true only)
ENV GRB_VERSION=12.0.0
ENV GRB_SHORT_VERSION=12.0
ENV GRB_R_VERSION=12.0-0
ENV GRB_R_RVERSION=4.4.0
ENV GUROBI_HOME=/opt/gurobi/linux64
RUN if [ "$GUROBI" = "true" ]; then \
      wget -q --tries=5 --retry-connrefused --waitretry=10 https://packages.gurobi.com/${GRB_SHORT_VERSION}/gurobi${GRB_VERSION}_linux64.tar.gz \
      && tar -xf gurobi${GRB_VERSION}_linux64.tar.gz \
      && rm -f gurobi${GRB_VERSION}_linux64.tar.gz \
      && mv -f gurobi* /opt/gurobi \
      && rm -rf /opt/gurobi/linux64/docs; \
    fi

ENV LD_LIBRARY_PATH="${LD_LIBRARY_PATH:-}:${GUROBI_HOME}/lib"

## install R packages: renv.lock into the site library (no renv project, so
## the script runs without renv), then the gurobi R package (GUROBI=true
## only). renv's cache is a build cache mount, kept between builds (not in
## the image), so packages already downloaded or built are reused; packages
## are copied from it, not symlinked.
ENV RENV_CONFIG_CACHE_SYMLINKS=FALSE
RUN mkdir /renv
COPY renv.lock /renv/renv.lock
RUN --mount=type=cache,target=/root/.cache/R/renv \
    --mount=type=secret,id=GITHUB_PAT,env=GITHUB_PAT \
    cd /renv && \
    Rscript -e 'install.packages("renv")' && \
    Rscript -e 'options(timeout = 600); renv::restore(lockfile = "renv.lock", library = .libPaths()[1], prompt = FALSE)'
RUN if [ "$GUROBI" = "true" ]; then \
      Rscript -e 'install.packages("/opt/gurobi/linux64/R/gurobi_'"${GRB_R_VERSION}"'_R_'"${GRB_R_RVERSION}"'.tar.gz", repos = NULL)'; \
    fi

## install script
RUN mkdir /app
COPY wtw_solve.R /app/wtw_solve.R
COPY R /app/R

## run script: arguments go to wtw_solve.R
ENTRYPOINT ["Rscript", "/app/wtw_solve.R"]
CMD ["--help"]
