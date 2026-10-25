# syntax=docker/dockerfile:1
# The improved version. Three changes:
#  1. dependencies are installed in their own layer, BEFORE the code is copied, so a code change
#     reuses the cached dependency layer;
#  2. a multi-stage build installs into a virtual environment in a "build" stage and copies only
#     that environment into the final image;
#  3. the final stage starts from the slim base image.

FROM python:3.12-slim AS build
ENV PIP_NO_CACHE_DIR=1 PIP_DISABLE_PIP_VERSION_CHECK=1
RUN python -m venv /venv
COPY app/requirements.txt /tmp/requirements.txt
RUN /venv/bin/pip install -r /tmp/requirements.txt

FROM python:3.12-slim
COPY --from=build /venv /venv
ENV PATH=/venv/bin:$PATH PYTHONUNBUFFERED=1
WORKDIR /app
COPY app/app.py .
EXPOSE 8000
CMD ["python", "app.py"]
