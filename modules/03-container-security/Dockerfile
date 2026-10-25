# syntax=docker/dockerfile:1
# A hardened image: a fixed, unprivileged user owns nothing it does not need.
FROM python:3.12-slim
RUN groupadd --system --gid 10001 app \
 && useradd --system --uid 10001 --gid app --no-create-home --shell /usr/sbin/nologin app
WORKDIR /app
COPY --chmod=0444 hello.py .
USER 10001:10001
CMD ["python", "hello.py"]
