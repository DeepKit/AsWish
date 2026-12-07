#!/usr/bin/env python
"""Minimal AsWish reader CLI for protocol/conformance/run.py."""

from __future__ import annotations

import json
import sys
from pathlib import Path

# Allow `python aswish_reader_cli.py` from this directory.
sys.path.insert(0, str(Path(__file__).resolve().parent))

from aswish_reader import AsWishReader  # noqa: E402


def main(argv: list[str]) -> int:
    if len(argv) < 2:
        print(json.dumps({"error": "usage: <cmd> <path> [args...]"}))
        return 2

    cmd = argv[0]
    root = argv[1]
    reader = AsWishReader(root)

    try:
        if cmd == "exists":
            print(json.dumps({"exists": reader.exists}))
            return 0

        if not reader.exists:
            print(json.dumps({"error": "project not found", "exists": False}))
            return 0

        if cmd == "project":
            proj = reader.project()
            out = {
                "name": proj.project.get("name"),
                "type": proj.project.get("type"),
                "total_nodes": proj.summary.get("total_nodes"),
            }
            print(json.dumps(out))
            return 0

        if cmd == "tree":
            if len(argv) < 3:
                print(json.dumps({"error": "tree requires type"}))
                return 2
            tree_type = argv[2]
            try:
                tree = reader.tree(tree_type)
                print(json.dumps({"nodes": tree.nodes}))
            except (FileNotFoundError, KeyError) as exc:
                print(json.dumps({"error": str(exc), "nodes": []}))
            return 0

        if cmd == "find":
            if len(argv) < 3:
                print(json.dumps({"error": "find requires id"}))
                return 2
            node = reader.find_node(argv[2])
            print(json.dumps({"node": node}))
            return 0

        if cmd == "decisions":
            print(json.dumps({"decisions": reader.decisions()}))
            return 0

        print(json.dumps({"error": f"unknown command: {cmd}"}))
        return 2
    except Exception as exc:  # noqa: BLE001 - CLI must always emit JSON
        print(json.dumps({"error": str(exc)}))
        return 1


if __name__ == "__main__":
    raise SystemExit(main(sys.argv[1:]))
