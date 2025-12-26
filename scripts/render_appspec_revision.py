#!/usr/bin/env python3
"""Render the CodeDeploy AppSpec payload with the current Lambda version injected."""

from __future__ import annotations

import argparse
import json
from pathlib import Path


def main() -> None:
    parser = argparse.ArgumentParser(description="Render AppSpec revision JSON for CodeDeploy.")
    parser.add_argument(
        "--current-version",
        required=True,
        help="Current Lambda version mapped to the prod alias.",
    )
    args = parser.parse_args()

    appspec_path = Path("appspec.yml")
    content = appspec_path.read_text().replace("<SET_WITH_CURRENT_ALIAS_VERSION>", args.current_version)
    revision = {"revisionType": "AppSpecContent", "appSpecContent": {"content": content}}
    print(json.dumps(revision))


if __name__ == "__main__":
    main()
