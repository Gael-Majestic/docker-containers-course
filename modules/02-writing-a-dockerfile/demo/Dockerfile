# syntax=docker/dockerfile:1
# ^ A parser directive, and it must be the very first line. It tells BuildKit which Dockerfile
#   syntax version to use: "1" means the latest stable 1.x, so features such as RUN --mount and
#   COPY --chmod are available whatever Docker version builds the image.

# This Dockerfile uses (almost) every instruction once; check.sh proves what each one does.
# Read it top to bottom together with ../README.md.

# ARG before FROM: a build argument that can be used in the FROM line itself.
# Override it at build time with: docker build --build-arg PYTHON_VERSION=3.13 .
ARG PYTHON_VERSION=3.12

# FROM starts a build stage from a base image. Every Dockerfile begins with one.
# "AS base" names the stage, so later stages (and --target) can refer to it.
FROM python:${PYTHON_VERSION}-slim AS base

# An ARG declared before FROM is out of scope after it; ARGs used inside the stage are declared
# inside it. Build arguments exist only while building: they are NOT environment variables of
# the running container, and they are recorded in the image history, so never pass secrets this way.
ARG BUILD_NOTE="set at build time"

# ENV sets environment variables that persist into every later instruction AND into the running
# container. PYTHONUNBUFFERED=1 makes Python print logs immediately instead of buffering them.
ENV APP_GREETING="hello from ENV" \
    PYTHONUNBUFFERED=1

# LABEL adds metadata to the image (no layer, no files). The org.opencontainers.image.* keys are
# standard: registries and scanners understand them.
LABEL org.opencontainers.image.title="dockerfile-demo" \
      org.opencontainers.image.description="Demonstrates each Dockerfile instruction" \
      org.opencontainers.image.licenses="MIT"

# WORKDIR sets the working directory for the following RUN, COPY, ADD, CMD and ENTRYPOINT, and
# creates it if it does not exist. Use it instead of "RUN cd ...", which only lasts for that one RUN.
WORKDIR /opt/demo

# RUN executes a command at BUILD time and saves the resulting filesystem changes as a new layer.
# Here the build argument is readable during the build, so we write it to a file.
RUN echo "BUILD_NOTE during the build: ${BUILD_NOTE}" > build-note.txt

# Create the unprivileged user the application will run as (see USER below).
RUN groupadd --system --gid 10001 app \
 && useradd --system --uid 10001 --gid app --no-create-home --shell /usr/sbin/nologin app

# COPY copies files from the build context into the image. --chown sets the owner, --chmod the
# permissions (0444 = read-only for everyone), so the app cannot modify its own code.
COPY --chown=10001:10001 --chmod=0444 show.py ./

# ADD is COPY with two extra powers: it extracts local tar archives, and it can download URLs.
# Because those powers can surprise, prefer COPY unless you need extraction.
ADD archive.tar.gz ./unpacked/
COPY archive.tar.gz ./copied/

# "COPY . dest" copies the whole build context: everything .dockerignore lets through. Real images
# usually copy less, but this shows exactly what the builder received.
COPY . ./context/

# USER switches to another user for the following RUN instructions and for the container's process.
# A numeric UID works even if the image has no matching /etc/passwd entry.
USER 10001:10001

# EXPOSE documents the port the application listens on. It does NOT publish it: that is the job of
# "docker run -p". Tools read it, and "docker run -P" publishes every exposed port.
EXPOSE 8000

# STOPSIGNAL sets the signal "docker stop" sends first (the default is SIGTERM).
STOPSIGNAL SIGINT

# HEALTHCHECK tells Docker how to test that the container works. Docker runs it periodically and
# reports the container as starting, healthy or unhealthy.
HEALTHCHECK --interval=2s --timeout=2s --start-period=2s --retries=3 \
  CMD ["test", "-r", "/opt/demo/show.py"]

# ENTRYPOINT is the executable that always runs. CMD supplies its default arguments. Arguments
# given to "docker run IMAGE ..." replace CMD but are appended to ENTRYPOINT. Both use the exec
# form (a JSON array), so no shell is started and the process receives signals directly.
ENTRYPOINT ["python", "show.py"]
CMD ["--default-argument"]

# A second stage that starts from the first one. "docker build --target base" stops after the first
# stage; without --target, the last stage (this one) is the result.
FROM base AS with-note
# ONBUILD registers an instruction that runs only when ANOTHER Dockerfile uses this image in its
# FROM line. It is rarely a good idea (it hides behaviour); shown here for completeness.
ONBUILD RUN echo "an image was built FROM the with-note stage"
LABEL org.opencontainers.image.title="dockerfile-demo (with-note stage)"
