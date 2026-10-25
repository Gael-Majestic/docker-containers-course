#!/bin/sh
# A common entrypoint mistake. The shell stays PID 1 and starts Python as a child process.
# `docker stop` sends SIGTERM to PID 1 (the shell), which does not pass it on, so Python never
# hears it and is killed with SIGKILL when the timeout expires.
echo "preparing configuration"
python /app/server.py
echo "server exited"
