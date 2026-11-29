# Copyright (c) Jupyter Development Team.
# Distributed under the terms of the Modified BSD License.

# Consolidated image: a single Dockerfile that flattens the
#   docker-stacks-foundation -> base-notebook -> minimal-notebook
# inheritance chain into one build.
#
# All layers, packages, scripts, and configs from the three source images are
# preserved in build order. The two pinned build stages (root OS and Micromamba)
# carry the digest pinning forward from docker-stacks-foundation.
#
# Lock-readiness notes (for a future "locked" variant of this image):
#   * Both root inputs are digest-pinned (Ubuntu and the Micromamba image), so
#     the solver and the base OS are byte-reproducible.
#   * Every conda package is listed in `requirements.mamba` and installed in a
#     single `micromamba install` transaction targeting ${CONDA_DIR}. To
#     produce a locked variant, generate a lockfile (e.g. conda-lock) from that
#     package list and swap the install for an offline install against a
#     directory of pre-downloaded, hash-pinned packages; nothing else about the
#     layer order needs to change.
#   * The apt package sets were already collapsed into a single apt RUN driven
#     by `requirements.apt`, so the unlocked source is one apt transaction and
#     one conda transaction.

# This build arg allows building the image based on a different root image
ARG ROOT_IMAGE=default_root_image

ARG NBW_ROOT="/opt/nbw-live"
ENV NBW_ROOT="${NBW_ROOT}"

ARG NBW_PANTRY="/teams/admin/nbw-pantry"
ENV NBW_PANTRY="${NBW_PANTRY}"

ARG TZ='America/New_York'
ARG PIP_SWITCHES=""
ARG CONDA_VER=mamba
ARG MAMBA_ROOT_PREFIX=/opt/conda
ARG USER_CACHE_DIRS=""
ARG PYTHON_VERSION=3.13


# Ubuntu 26.04 (resolute)
# https://hub.docker.com/_/ubuntu/tags?page=1&name=resolute
# Referenced as a build stage, so dependabot is able to keep the version and digest up to date
FROM ubuntu:26.04@sha256:065aa8626841f16057b78b027b464cd59c4fac36c204c72dcbf48d66f5fa8a96 AS default_root_image

# Micromamba is taken from the official image, pinned by digest for integrity
# Dependabot keeps this version and digest up to date (`docker` ecosystem covers this directory)
# The binary is bind-mounted into the install RUN below, so it is not added to any image layer
FROM mambaorg/micromamba:2.10.0@sha256:e1476182cd40eb1f7c0cfae4adec9bfd78f3d7f05c61368306abfdc8939c1198 AS micromamba

FROM $ROOT_IMAGE

LABEL maintainer="Science Platforms <dmd_octarine@stsci.edu>"

# Fix: https://github.com/hadolint/hadolint/wiki/DL4006
# Fix: https://github.com/koalaman/shellcheck/wiki/SC3014
SHELL ["/bin/bash", "-o", "pipefail", "-c"]

USER root

# Configure environment
ENV CONDA_DIR=/opt/conda \
    SHELL=/bin/bash \
    NB_USER="jovyan" \
    NB_UID=1000 \
    NB_GID=100 \
    LC_ALL=C.UTF-8 \
    LANG=C.UTF-8 \
    LANGUAGE=C.UTF-8 \
    PATH="${CONDA_DIR}/bin:${PATH}" \
    HOME="/home/${NB_USER}" \
    DEBIAN_FRONTEND=noninteractive \
    JUPYTER_PORT=8888 \
    MKL_THREADING_LAYER="GNU" \
    CONDA_DIR=/opt/conda \
    CFLAGS="-fcommon -fpic" \
    PIP_TOOLS_CACHE_DIR=$HOME/.cache/pip \
    PIP_SWITCHES=$PIP_SWITCHES \
    CONDA_VER=${CONDA_VER} \
    MAMBA_ROOT_PREFIX=${MAMBA_ROOT_PREFIX} \
    USER_CACHE_DIRS="${USER_CACHE_DIRS}" \
    BASH_ENV=/etc/bash.env

COPY spi-scripts/* /usr/local/bin/
COPY docker-stacks-aux-1.sh /tmp/docker-stacks-aux-1.sh
# Copy a script that we will use to correct permissions after running certain commands
COPY docker-stacks-scripts/fix-permissions /usr/local/bin/fix-permissions
COPY --chown="${NB_UID}:${NB_GID}" initial-condarc "${CONDA_DIR}/.condarc"
COPY requirements.apt /tmp/requirements.apt
COPY requirements.mamba /tmp/requirements.mamba
COPY docker-stacks-scripts/_docker_stacks_log.sh docker-stacks-scripts/run-hooks.sh docker-stacks-scripts/start.sh /usr/local/bin/
COPY docker-stacks-scripts/start-notebook.py docker-stacks-scripts/start-notebook.sh docker-stacks-scripts/start-singleuser.py docker-stacks-scripts/start-singleuser.sh /usr/local/bin/
COPY docker-stacks-scripts/jupyter_server_config.py docker-stacks-scripts/docker_healthcheck.py /etc/jupyter/
COPY docker-stacks-scripts/10activate-conda-env.sh /usr/local/bin/before-notebook.d/
COPY bash.env /etc/bash.env


COPY bash.bashrc /tmp
RUN cat /tmp/bash.bashrc >> /etc/bash.bashrc

# For ENV_BASH definition for non-login shells
COPY bash.env /etc/bash.env
ENV BASH_ENV=/etc/bash.env

COPY nb-wrangler.rc  /etc/nb-wrangler.rc

RUN apt-install /tmp/requirements.apt

RUN /tmp/docker-stacks-aux-1.sh

USER ${NB_UID}

# Run wrangler from base environment creating/installing spec'ed environment
# If the spec says python3 ("base") it will add to the base environment instead of creating a second
COPY environments/nbw-wrangler-spec.yaml /opt/environments/nbw-wrangler-spec.yaml
RUN source /opt/common-scripts/env-activate base && \
    export NBW_SPEC=/opt/environments/nbw-wrangler-spec.yaml && \
    nbw --reinstall && \
    nbw --data-print --data-env-vars-mode pantry --data-no-symlinks  >/opt/environments/nbw-exports.sh && \
    nbw --env-compact --delete-repos && \
    /opt/common-scripts/env-clean && \
    fix-permissions /opt/conda

USER root
RUN source /etc/nb-wrangler.rc && mkdir -p ${NBW_PANTRY} && chown -R ${NB_UID}:${NB_GID} ${NBW_PANTRY}

RUN chown ${NB_UID}:${NB_GID} /opt/conda/conda-meta  && \
    rm -f /opt/conda/conda-meta/conda-meta.lock

RUN mkdir -p ${NBW_ROOT} && chown -R ${NB_UID}:${NB_GID} ${NBW_ROOT} && \
    mkdir -p ${NBW_PANTRY} && chown -R ${NB_UID}:${NB_GID} ${NBW_PANTRY}

# Add an R mimetype option to specify how the plot returns from R to the browser# Configure container entrypoint and startup
ENTRYPOINT ["tini", "-g", "--", "start.sh"]
CMD ["start-notebook.py"]

EXPOSE $JUPYTER_PORT

# HEALTHCHECK documentation: https://docs.docker.com/engine/reference/builder/#healthcheck
# This healtcheck works well for `lab`, `notebook`, `nbclassic`, `server`, and `retro` jupyter commands
# https://github.com/jupyter/docker-stacks/issues/915#issuecomment-1068528799
HEALTHCHECK --interval=3s --timeout=1s --start-period=3s --retries=3 \
    CMD ["/etc/jupyter/docker_healthcheck.py"]

# Switch back to jovyan to avoid accidental container runs as root
USER ${NB_UID}
WORKDIR "${HOME}"
