"""Merge the keys of one TOML file into another, keeping everything else."""

import os
import sys
import tempfile
import tomllib
from collections.abc import MutableMapping
from pathlib import Path
from typing import Any

import tomlkit


def merge(target: MutableMapping[str, Any], source: dict[str, Any]) -> None:
    for key, value in source.items():
        current = target.get(key)
        if isinstance(value, dict) and isinstance(current, MutableMapping):
            merge(current, value)
        elif key not in target or current != value:
            target[key] = value


def write_atomically(path: Path, text: str) -> None:
    mode = path.stat().st_mode & 0o777 if path.exists() else 0o600
    path.parent.mkdir(parents=True, exist_ok=True)
    fd, temporary = tempfile.mkstemp(dir=path.parent, prefix=f".{path.name}.")
    try:
        with os.fdopen(fd, "w", encoding="utf-8", newline="") as file:
            file.write(text)
        os.chmod(temporary, mode)
        os.replace(temporary, path)
    except BaseException:
        os.unlink(temporary)
        raise


def main() -> None:
    source_path, target_path = Path(sys.argv[1]), Path(sys.argv[2]).resolve()
    source = tomllib.loads(source_path.read_text(encoding="utf-8"))
    original = ""
    if target_path.exists():
        original = target_path.read_bytes().decode("utf-8")
    try:
        document = tomlkit.parse(original)
    except tomlkit.exceptions.ParseError as error:
        sys.exit(f"{target_path} is not valid TOML, left unchanged: {error}")

    merge(document, source)
    merged = tomlkit.dumps(document)
    if merged != original:
        write_atomically(target_path, merged)


if __name__ == "__main__":
    main()
