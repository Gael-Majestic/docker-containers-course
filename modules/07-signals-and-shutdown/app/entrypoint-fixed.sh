#!/bin/sh
# The fix is one word: `exec` replaces the shell with Python, so Python becomes PID 1 and receives
# SIGTERM directly.
echo "preparing configuration"
exec python /app/server.py
