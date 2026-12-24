#!/usr/bin/env python3
"""Merge matugen-generated color customizations into Antigravity IDE settings."""

import json
import os
import re
import tempfile
from pathlib import Path

COLORS_PATH = Path.home() / ".config/matugen/generated/antigravity-colors.json"
SETTINGS_PATH = Path.home() / ".config/Antigravity IDE/User/settings.json"
DEFAULT_THEMES = {"Default Dark Modern", "Default Light Modern"}


def is_light_hex(hex_color: str) -> bool:
    """Return True if a #RRGGBB color has relative luminance > 0.5."""
    value = hex_color.lstrip("#")
    if len(value) < 6:
        return False
    r, g, b = (int(value[i : i + 2], 16) / 255.0 for i in (0, 2, 4))
    luminance = 0.2126 * r + 0.7152 * g + 0.0722 * b
    return luminance > 0.5


def load_json_lenient(path: Path) -> dict:
    """Load JSON (tolerating trailing commas) from path, returning {} if missing."""
    if not path.exists():
        return {}
    raw = path.read_text(encoding="utf-8").strip()
    if not raw:
        return {}
    try:
        return json.loads(raw)
    except json.JSONDecodeError:
        cleaned = re.sub(r",(\s*[}\]])", r"\1", raw)
        return json.loads(cleaned)


def main() -> None:
    if not COLORS_PATH.exists():
        return

    colors = json.loads(COLORS_PATH.read_text(encoding="utf-8"))
    settings = load_json_lenient(SETTINGS_PATH)

    existing_custom = settings.get("workbench.colorCustomizations")
    if not isinstance(existing_custom, dict):
        existing_custom = {}
    existing_custom.update(colors)
    settings["workbench.colorCustomizations"] = existing_custom

    bg = colors.get("editor.background", "")
    current_theme = settings.get("workbench.colorTheme")
    if bg and (current_theme is None or current_theme in DEFAULT_THEMES):
        settings["workbench.colorTheme"] = (
            "Default Light Modern" if is_light_hex(bg) else "Default Dark Modern"
        )

    SETTINGS_PATH.parent.mkdir(parents=True, exist_ok=True)
    fd, tmp_path = tempfile.mkstemp(
        dir=SETTINGS_PATH.parent, prefix=".settings.", suffix=".tmp"
    )
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as f:
            json.dump(settings, f, indent=4)
            f.write("\n")
        os.replace(tmp_path, SETTINGS_PATH)
    except Exception:
        if os.path.exists(tmp_path):
            os.unlink(tmp_path)
        raise


if __name__ == "__main__":
    main()
