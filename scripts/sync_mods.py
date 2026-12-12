#!/usr/bin/env python3
"""Sync local Windhawk mods into this repository.

Reads mods.json, copies each mapped .wh.cpp source (stripping any local@ prefix
from @id in the // ==WindhawkMod== header), extracts // ==WindhawkModReadme==
1:1 into <mod-id>/README.md, and refreshes the table in the root README.md.
"""

from __future__ import annotations

import argparse
import json
import os
import re
import sys
from pathlib import Path

DEFAULT_MODS_SOURCE_DIR = r"C:\ProgramData\Windhawk\ModsSource"

MOD_HEADER_RE = re.compile(
    r"(//[ \t]*==WindhawkMod==[ \t]*\r?\n)(.*?)(//[ \t]*==/WindhawkMod==)",
    re.DOTALL,
)
ID_LOCAL_PREFIX_RE = re.compile(
    r"^([ \t]*//[ \t]*@id[ \t]+)local@([^\r\n]*)",
    re.MULTILINE,
)
META_FIELD_RE = re.compile(
    r"^[ \t]*//[ \t]*@(id|name|description)[ \t]+([^\r\n]+)",
    re.MULTILINE,
)
README_SECTION_RE = re.compile(
    r"//[ \t]*==WindhawkModReadme==[ \t]*\r?\n(.*?)//[ \t]*==/WindhawkModReadme==",
    re.DOTALL,
)
BLOCK_COMMENT_RE = re.compile(r"/\*(.*?)\*/", re.DOTALL)
LEADING_BLANK_LINES_RE = re.compile(r"^(?:[ \t]*\n)+")
TRAILING_BLANK_LINES_RE = re.compile(r"(?:\n[ \t]*)+$")
MODS_LIST_RE = re.compile(
    r"(<!-- MODS_LIST_START -->).*?(<!-- MODS_LIST_END -->)",
    re.DOTALL,
)


def normalize_path_key(path_str: str) -> str:
    """Normalize a filesystem path for duplicate detection."""
    return os.path.normcase(os.path.normpath(os.path.abspath(path_str)))


def format_mods_json(mods: dict[str, str]) -> bytes:
    """Deterministically serialize mods.json with 2-space indent, sorted keys, LF."""
    lines = ["{"]
    keys = sorted(mods.keys())
    for idx, key in enumerate(keys):
        comma = "," if idx < len(keys) - 1 else ""
        key_json = json.dumps(key, ensure_ascii=False)
        val_json = json.dumps(mods[key], ensure_ascii=False)
        lines.append(f"  {key_json}: {val_json}{comma}")
    lines.append("}")
    return ("\n".join(lines) + "\n").encode("utf-8")


def load_mods_json(mods_json_path: Path) -> dict[str, str]:
    if not mods_json_path.is_file():
        raise FileNotFoundError(f"Registry file not found: {mods_json_path}")

    raw_text = mods_json_path.read_bytes().decode("utf-8-sig")
    data = json.loads(raw_text)
    if not isinstance(data, dict):
        raise ValueError(f"{mods_json_path} must contain a JSON object mapping mod IDs to paths.")

    mods: dict[str, str] = {}
    for key, value in data.items():
        if not isinstance(key, str) or not isinstance(value, str):
            raise ValueError(f"Invalid entry in {mods_json_path}: keys and values must be strings.")
        mods[key] = value
    return mods


def normalize_mod_id(raw_id: str) -> str:
    """Normalize a user-supplied mod ID (stripping optional local@ prefix and .wh.cpp suffix)."""
    mod_id = raw_id.strip()
    if mod_id.endswith(".wh.cpp"):
        mod_id = mod_id[: -len(".wh.cpp")]
    if mod_id.startswith("local@"):
        mod_id = mod_id[len("local@") :]
    if not mod_id or "/" in mod_id or "\\" in mod_id:
        raise ValueError(f"Invalid mod ID: '{raw_id}'")
    return mod_id


def resolve_mod_source(spec: str, source_dir: Path) -> tuple[str, str]:
    """Resolve a --add MOD_ID (or MOD_ID=PATH) argument to (mod_id, full_source_path)."""
    if "=" in spec:
        raw_id, raw_path = spec.split("=", 1)
        mod_id = normalize_mod_id(raw_id)
        custom_path = Path(raw_path.strip()).expanduser()
        if not custom_path.is_file():
            raise FileNotFoundError(
                f"Source file for mod '{mod_id}' not found: {custom_path}"
            )
        return mod_id, str(custom_path.resolve())

    mod_id = normalize_mod_id(spec)
    local_candidate = source_dir / f"local@{mod_id}.wh.cpp"
    if local_candidate.is_file():
        return mod_id, str(local_candidate.resolve())

    direct_candidate = source_dir / f"{mod_id}.wh.cpp"
    if direct_candidate.is_file():
        return mod_id, str(direct_candidate.resolve())

    raise FileNotFoundError(
        f"Source file for mod '{mod_id}' not found in {source_dir} "
        f"(checked local@{mod_id}.wh.cpp and {mod_id}.wh.cpp)"
    )


def add_mods_by_id(
    mods: dict[str, str], add_specs: list[str], source_dir: Path
) -> bool:
    """Register one or more mods in mods dict by ID. Returns True if mods changed."""
    changed = False
    print("Adding mod(s) to mods.json:")
    for spec in add_specs:
        mod_id, full_path = resolve_mod_source(spec, source_dir)
        if mod_id in mods:
            if normalize_path_key(mods[mod_id]) == normalize_path_key(full_path):
                print(f"  [exists] {mod_id} -> {mods[mod_id]}")
            else:
                mods[mod_id] = full_path
                changed = True
                print(f"  [update-mapping] {mod_id} -> {full_path}")
        else:
            mods[mod_id] = full_path
            changed = True
            print(f"  [add] {mod_id} -> {full_path}")
    return changed


def discover_local_mods(
    mods: dict[str, str], source_dir: Path
) -> list[tuple[str, str]]:
    if not source_dir.is_dir():
        raise FileNotFoundError(f"Windhawk ModsSource directory not found: {source_dir}")

    mapped_paths = {normalize_path_key(p) for p in mods.values()}
    discovered: list[tuple[str, str]] = []

    entries = sorted(
        (
            entry
            for entry in source_dir.iterdir()
            if entry.is_file()
            and entry.name.startswith("local@")
            and entry.name.endswith(".wh.cpp")
        ),
        key=lambda p: p.name,
    )

    for entry in entries:
        mod_id = entry.name[len("local@") : -len(".wh.cpp")]
        if not mod_id:
            continue
        full_path = str(entry)
        norm_key = normalize_path_key(full_path)
        if mod_id in mods or norm_key in mapped_paths:
            continue
        mods[mod_id] = full_path
        mapped_paths.add(norm_key)
        discovered.append((mod_id, full_path))

    return discovered


def strip_local_id_prefix(source_text: str) -> str:
    """Strip any local@ prefix from // @id inside // ==WindhawkMod== only."""

    def _replace_header(match: re.Match[str]) -> str:
        header_start, header_body, header_end = match.groups()
        updated_body = ID_LOCAL_PREFIX_RE.sub(r"\1\2", header_body, count=1)
        return header_start + updated_body + header_end

    return MOD_HEADER_RE.sub(_replace_header, source_text, count=1)


def parse_mod_metadata(source_text: str, fallback_id: str) -> dict[str, str]:
    header_match = MOD_HEADER_RE.search(source_text)
    meta: dict[str, str] = {}
    if header_match:
        header_body = header_match.group(2)
        for field_match in META_FIELD_RE.finditer(header_body):
            key = field_match.group(1)
            value = field_match.group(2).strip()
            if key not in meta:
                meta[key] = value

    mod_id = meta.get("id", fallback_id)
    if mod_id.startswith("local@"):
        mod_id = mod_id[len("local@") :]
    name = meta.get("name", mod_id)
    description = meta.get("description", "")
    return {
        "id": mod_id,
        "name": name,
        "description": description,
    }


def extract_mod_readme(source_text: str) -> str | None:
    """Extract the 1:1 Markdown content from // ==WindhawkModReadme==."""
    section_match = README_SECTION_RE.search(source_text)
    if not section_match:
        return None

    comment_match = BLOCK_COMMENT_RE.search(section_match.group(1))
    if not comment_match:
        return None

    content = comment_match.group(1)
    content = content.replace("\r\n", "\n").replace("\r", "\n")
    content = LEADING_BLANK_LINES_RE.sub("", content)
    content = TRAILING_BLANK_LINES_RE.sub("", content)
    if content:
        content += "\n"
    return content


def escape_markdown_cell(text: str) -> str:
    return text.replace("|", r"\|")


def build_mods_table(rows: list[dict[str, str]]) -> str:
    lines = [
        "| Mod | Windhawk Repository | Source | Readme |",
        "| --- | --- | --- | --- |",
    ]
    for row in rows:
        mod_id = row["mod_id"]
        meta_id = row["meta_id"]
        name = escape_markdown_cell(row["name"])
        desc = escape_markdown_cell(row["description"])
        mod_col = f"**{name}**<br>{desc}" if desc else f"**{name}**"
        repo_col = f"[Windhawk Mod Page](https://windhawk.net/mods/{meta_id})"
        source_col = f"[{mod_id}.wh.cpp](./{mod_id}/{mod_id}.wh.cpp)"
        readme_col = (
            f"[README.md](./{mod_id}/README.md)" if row["has_readme"] else "—"
        )
        lines.append(f"| {mod_col} | {repo_col} | {source_col} | {readme_col} |")
    return "\n".join(lines)


def write_if_changed(target_path: Path, data: bytes, repo_root: Path, dry_run: bool) -> str:
    rel_path = target_path.relative_to(repo_root).as_posix()
    existed = target_path.exists()
    if existed and target_path.read_bytes() == data:
        print(f"  [unchanged] {rel_path}")
        return "unchanged"

    action = "update" if existed else "create"
    if dry_run:
        print(f"  [dry-run:{action}] {rel_path}")
        return action

    target_path.parent.mkdir(parents=True, exist_ok=True)
    target_path.write_bytes(data)
    print(f"  [{action}] {rel_path}")
    return action


def update_root_readme(
    root_readme_path: Path,
    rows: list[dict[str, str]],
    repo_root: Path,
    dry_run: bool,
) -> None:
    if not root_readme_path.is_file():
        raise FileNotFoundError(f"Root README.md not found: {root_readme_path}")

    existing_bytes = root_readme_path.read_bytes()
    text = existing_bytes.decode("utf-8-sig").replace("\r\n", "\n").replace("\r", "\n")

    if not MODS_LIST_RE.search(text):
        raise ValueError(
            f"Could not find <!-- MODS_LIST_START --> ... <!-- MODS_LIST_END --> markers in {root_readme_path}"
        )

    table_md = build_mods_table(rows)
    replacement = f"<!-- MODS_LIST_START -->\n{table_md}\n<!-- MODS_LIST_END -->"
    updated_text = MODS_LIST_RE.sub(lambda _m: replacement, text, count=1)
    updated_bytes = updated_text.encode("utf-8")

    print("Updating root README.md:")
    write_if_changed(root_readme_path, updated_bytes, repo_root, dry_run)


def parse_args(argv: list[str] | None = None) -> argparse.Namespace:
    parser = argparse.ArgumentParser(
        description="Sync local Windhawk mod sources into this Git repository."
    )
    parser.add_argument(
        "--dry-run",
        action="store_true",
        help="Preview changes without writing any files.",
    )
    parser.add_argument(
        "--add",
        action="append",
        default=[],
        metavar="MOD_ID",
        help=(
            "Add a mod ID (or MOD_ID=PATH) to mods.json and sync it. "
            "Resolves local@<id>.wh.cpp (or <id>.wh.cpp) in --source-dir. "
            "May be specified multiple times."
        ),
    )
    parser.add_argument(
        "--discover",
        action="store_true",
        help="Discover and register unmapped local@*.wh.cpp files from ModsSource.",
    )
    parser.add_argument(
        "--source-dir",
        default=DEFAULT_MODS_SOURCE_DIR,
        help=f"Windhawk ModsSource directory for --add/--discover (default: {DEFAULT_MODS_SOURCE_DIR}).",
    )
    return parser.parse_args(argv)


def main(argv: list[str] | None = None) -> int:
    args = parse_args(argv)
    repo_root = Path(__file__).resolve().parent.parent
    mods_json_path = repo_root / "mods.json"
    root_readme_path = repo_root / "README.md"

    mods = load_mods_json(mods_json_path)
    source_dir = Path(args.source_dir)
    mods_json_dirty = False

    if args.add:
        if add_mods_by_id(mods, args.add, source_dir):
            mods_json_dirty = True

    if args.discover:
        discovered = discover_local_mods(mods, source_dir)
        if discovered:
            print(f"Discovered {len(discovered)} new local mod(s):")
            for mod_id, full_path in discovered:
                print(f"  [discover] {mod_id} -> {full_path}")
            mods_json_dirty = True
        else:
            print("No new local@*.wh.cpp mods discovered.")

    if mods_json_dirty:
        write_if_changed(mods_json_path, format_mods_json(mods), repo_root, args.dry_run)

    table_rows: list[dict[str, str]] = []
    for mod_id in sorted(mods.keys()):
        source_path = Path(mods[mod_id])
        if not source_path.is_file():
            raise FileNotFoundError(
                f"Source file for mod '{mod_id}' not found: {source_path}"
            )

        print(f"Syncing mod '{mod_id}':")
        source_bytes = source_path.read_bytes()
        source_text = source_bytes.decode("utf-8")

        synced_source_text = strip_local_id_prefix(source_text)
        synced_source_bytes = synced_source_text.encode("utf-8")

        mod_dir = repo_root / mod_id
        target_cpp_path = mod_dir / f"{mod_id}.wh.cpp"
        write_if_changed(target_cpp_path, synced_source_bytes, repo_root, args.dry_run)

        readme_content = extract_mod_readme(synced_source_text)
        has_readme = readme_content is not None
        if readme_content is not None:
            target_readme_path = mod_dir / "README.md"
            write_if_changed(
                target_readme_path,
                readme_content.encode("utf-8"),
                repo_root,
                args.dry_run,
            )
        else:
            print(f"  [warn] No // ==WindhawkModReadme== block found for '{mod_id}'")

        meta = parse_mod_metadata(synced_source_text, fallback_id=mod_id)
        table_rows.append(
            {
                "mod_id": mod_id,
                "meta_id": meta["id"],
                "name": meta["name"],
                "description": meta["description"],
                "has_readme": has_readme,
            }
        )

    update_root_readme(root_readme_path, table_rows, repo_root, args.dry_run)
    if args.dry_run:
        print("Dry run complete. No files were modified.")
    else:
        print("Sync complete.")
    return 0


if __name__ == "__main__":
    try:
        raise SystemExit(main())
    except Exception as exc:  # noqa: BLE001
        print(f"Error: {exc}", file=sys.stderr)
        raise SystemExit(1)
