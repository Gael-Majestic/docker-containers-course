# syntax=docker/dockerfile:1
# One image, two entrypoints: the build argument picks the broken or the fixed script.
FROM python:3.12-slim
ARG ENTRYPOINT_SCRIPT=entrypoint-fixed.sh
COPY --chmod=0555 server.py ${ENTRYPOINT_SCRIPT} /app/
RUN ln -s /app/${ENTRYPOINT_SCRIPT} /app/entrypoint.sh
USER 10001
EXPOSE 8000
HEALTHCHECK --interval=2s --timeout=2s --start-period=5s --retries=3 \
  CMD ["python", "-c", "import urllib.request, sys; sys.exit(urllib.request.urlopen('http://127.0.0.1:8000/', timeout=1).status != 200)"]
# Exec form: Docker runs the script directly, without wrapping it in another shell.
ENTRYPOINT ["/app/entrypoint.sh"]
