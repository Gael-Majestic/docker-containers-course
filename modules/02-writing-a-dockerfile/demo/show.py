"""Print what the container sees, so the effect of each Dockerfile instruction can be checked."""

import json
import os
import sys
from pathlib import Path

print(
    json.dumps(
        {
            "cwd": os.getcwd(),
            "uid": os.getuid(),
            "argv": sys.argv[1:],
            "APP_GREETING": os.environ.get("APP_GREETING"),
            "BUILD_NOTE": os.environ.get("BUILD_NOTE"),
            "files": sorted(str(p) for p in Path(".").rglob("*") if p.is_file()),
        }
    )
)
