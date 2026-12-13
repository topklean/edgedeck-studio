"""Read-only Linux file access; preserve historical decoding policies."""
from pathlib import Path

def read_strict(path):
    try:
        return Path(path).read_text().strip()
    except OSError:
        return ''

def read_tolerant(path):
    try:
        return Path(path).read_text(errors='replace').strip()
    except (OSError, ValueError):
        return ''
