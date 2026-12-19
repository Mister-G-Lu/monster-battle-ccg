#!/usr/bin/env python3
"""Fast Godot project sanity checks that do not need the Godot binary.

Checks:
  * project.godot main scene, autoloads, and editor plugins exist
  * core data files exist; scene ext_resources and literal load()/preload()/
    change_scene paths exist, and ExtResource ids are declared once
  * every JSON data file parses with no duplicate keys
  * card ids are unique across both pools and every art_key has one unique,
    well-formed SVG
  * faction starter card ids exist; .gutcheck.json source dirs exist
  * tracked Python files parse; GDScript files have no duplicate top-level funcs,
    no mixed tab/space indentation, and no merge conflict markers
"""

import ast
import hashlib
import json
import re
import subprocess
import sys
import xml.etree.ElementTree as ET
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
GODOT = ROOT / "godot"
GD_FUNC_RE = re.compile(r"^(?:static\s+)?func\s+([A-Za-z_]\w*)\s*\(")
RES_PATH_RE = re.compile(r'"(res://[^"]+)"')
LOAD_RE = re.compile(r'\b(?:preload|load)\(\s*"(res://[^"]+)"\s*\)')
CHANGE_SCENE_RE = re.compile(r'change_scene_to_file\(\s*"(res://[^"]+)"\s*\)')
CONFLICT_RE = re.compile(r"^(?:<<<<<<< |>>>>>>> |=======$)")
EXCLUDED_DIRS = {".git", ".godot", ".userdata", "addons", "archive", "build", "dist", "editor_data", "_sc_"}
REQUIRED_DATA = (
    "cards_player.json", "cards_enemy.json", "battle_setup.json",
    "campaign.json", "factions.json",
)


def read_text(path):
    return path.read_text(encoding="utf-8", errors="ignore")


def rel(path):
    return path.relative_to(ROOT).as_posix()


def resolve_res(res_path):
    return GODOT / res_path[len("res://"):]


def check_project(errors):
    path = GODOT / "project.godot"
    if not path.is_file():
        errors.append("godot/project.godot is missing")
        return
    text = read_text(path)
    main_match = re.search(r'^run/main_scene="(res://[^"]+)"', text, re.MULTILINE)
    if not main_match:
        errors.append("project.godot has no run/main_scene")
    elif not resolve_res(main_match.group(1)).is_file():
        errors.append(f"main_scene does not exist: {main_match.group(1)}")

    section = ""
    for line in text.splitlines():
        stripped = line.strip()
        if stripped.startswith("[") and stripped.endswith("]"):
            section = stripped[1:-1]
            continue
        if section == "autoload":
            match = re.match(r'^([A-Za-z_]\w*)="\*?(res://[^"]+)"', stripped)
            if match and not resolve_res(match.group(2)).is_file():
                errors.append(f"autoload {match.group(1)} path is missing: {match.group(2)}")
        elif section == "editor_plugins" and stripped.startswith("enabled="):
            for res_path in RES_PATH_RE.findall(stripped):
                if not resolve_res(res_path).is_file():
                    errors.append(f"editor plugin is missing: {res_path}")


def iter_files(base, suffixes):
    for path in sorted(base.rglob("*")):
        if not path.is_file() or path.suffix.lower() not in suffixes:
            continue
        try:
            parts = set(path.relative_to(ROOT).parts)
        except ValueError:
            continue
        if parts & EXCLUDED_DIRS:
            continue
        yield path


def check_scenes(errors):
    for path in iter_files(GODOT / "scenes", {".tscn"}):
        text = read_text(path)
        if not text.startswith("[gd_scene"):
            errors.append(f"{rel(path)}: missing [gd_scene] header")
        ids = set()
        for tag in re.findall(r"\[ext_resource\b([^\]]*)\]", text):
            attrs = dict(re.findall(r'(\w+)="([^"]*)"', tag))
            ext_id = attrs.get("id", "")
            res_path = attrs.get("path", "")
            if not ext_id or not res_path.startswith("res://"):
                errors.append(f"{rel(path)}: ext_resource needs id and res:// path")
                continue
            if ext_id in ids:
                errors.append(f"{rel(path)}: duplicate ext_resource id {ext_id}")
            ids.add(ext_id)
            if not resolve_res(res_path).is_file():
                errors.append(f"{rel(path)}: ext_resource missing: {res_path}")
        for ext_id in re.findall(r'ExtResource\("([^"]+)"\)', text):
            if ext_id not in ids:
                errors.append(f"{rel(path)}: ExtResource id {ext_id} is not declared")


def check_script_references(errors):
    scripts = list(iter_files(GODOT / "scripts", {".gd"})) + list(iter_files(GODOT / "tests", {".gd"}))
    for path in scripts:
        text = read_text(path)
        for regex in (LOAD_RE, CHANGE_SCENE_RE):
            for res_path in regex.findall(text):
                if not resolve_res(res_path).exists():
                    errors.append(f"{rel(path)}: missing resource path {res_path}")


def load_json_no_duplicates(path, errors):
    def reject_duplicates(pairs):
        result = {}
        for key, value in pairs:
            if key in result:
                raise ValueError(f"duplicate JSON key: {key}")
            result[key] = value
        return result

    try:
        return json.loads(read_text(path), object_pairs_hook=reject_duplicates)
    except ValueError as exc:
        errors.append(f"{rel(path)}: {exc}")
        return None


def check_data(errors):
    data_dir = GODOT / "data"
    data = {}
    for filename in REQUIRED_DATA:
        if not (data_dir / filename).is_file():
            errors.append(f"godot/data/{filename} is missing")
    for path in sorted(data_dir.glob("*.json")):
        parsed = load_json_no_duplicates(path, errors)
        if parsed is not None:
            data[path.name] = parsed

    merged_cards = {}
    art_keys = set()
    for filename in ("cards_player.json", "cards_enemy.json"):
        payload = data.get(filename)
        if not isinstance(payload, dict):
            continue
        cards = payload.get("cards")
        if not isinstance(cards, list):
            errors.append(f"godot/data/{filename}: cards is not a list")
            continue
        local_ids = set()
        for card in cards:
            if not isinstance(card, dict):
                errors.append(f"godot/data/{filename}: card is not an object")
                continue
            card_id = str(card.get("id", ""))
            if not card_id:
                errors.append(f"godot/data/{filename}: card without id")
                continue
            if card_id in local_ids:
                errors.append(f"godot/data/{filename}: duplicate card id {card_id}")
            local_ids.add(card_id)
            if card_id in merged_cards:
                errors.append(f"card id {card_id} appears in both pools")
            merged_cards[card_id] = card
            art_key = str(card.get("art_key", "")).strip()
            if not art_key:
                errors.append(f"godot/data/{filename}: card {card_id} has no art_key")
            else:
                art_keys.add(art_key)

    art_dir = GODOT / "art" / "cards"
    svg_digests = {}
    missing = sorted(key for key in art_keys if not (art_dir / f"{key}.svg").is_file())
    for key in missing:
        errors.append(f"art/cards/{key}.svg is missing for an art_key in card data")
    actual_svgs = sorted(art_dir.glob("*.svg"))
    actual_keys = {path.stem for path in actual_svgs}
    for key in sorted(actual_keys - art_keys):
        errors.append(f"art/cards/{key}.svg is not referenced by any card art_key")
    for path in actual_svgs:
        text = read_text(path).strip()
        if not text.startswith("<svg") or not text.endswith("</svg>"):
            errors.append(f"{rel(path)}: malformed SVG wrapper")
        else:
            try:
                root = ET.fromstring(text)
            except ET.ParseError as exc:
                errors.append(f"{rel(path)}: malformed SVG XML: {exc}")
            else:
                if root.tag.rsplit("}", 1)[-1] != "svg":
                    errors.append(f"{rel(path)}: root element is not <svg>")
        digest = hashlib.sha256(text.encode("utf-8")).hexdigest()
        if digest in svg_digests:
            errors.append(f"{rel(path)} has the same art as {svg_digests[digest]}")
        else:
            svg_digests[digest] = rel(path)

    factions = data.get("factions.json", {}).get("factions", []) if isinstance(data.get("factions.json"), dict) else []
    seen_factions = set()
    for faction in factions:
        if not isinstance(faction, dict):
            errors.append("factions.json: faction entry is not an object")
            continue
        fid = str(faction.get("id", ""))
        if not fid or fid in seen_factions:
            errors.append(f"factions.json: missing or duplicate faction id {fid!r}")
        seen_factions.add(fid)
        starter = faction.get("starter", {}) if isinstance(faction.get("starter"), dict) else {}
        for kind in ("monsters", "items"):
            for card_id in starter.get(kind, []):
                if str(card_id) not in merged_cards:
                    errors.append(f"factions.json: {fid} starter {kind} references unknown card {card_id}")

    gutcheck = load_json_no_duplicates(GODOT / ".gutcheck.json", errors)
    if isinstance(gutcheck, dict):
        for source_dir in gutcheck.get("source_dirs", []):
            if not resolve_res(str(source_dir)).is_dir():
                errors.append(f".gutcheck.json: source dir missing: {source_dir}")


def check_python_and_gdscript(errors):
    tracked = subprocess.check_output(["git", "ls-files", "-z"], cwd=ROOT).decode("utf-8", errors="ignore")
    for item in tracked.split("\0"):
        if item:
            path = ROOT / item
            if path.suffix == ".py" and path.is_file() and set(path.parts) & EXCLUDED_DIRS == set():
                try:
                    ast.parse(read_text(path), filename=item)
                except SyntaxError as exc:
                    errors.append(f"{item}: Python syntax error: {exc}")

    gd_files = list(iter_files(GODOT / "scripts", {".gd"})) + list(iter_files(GODOT / "tests", {".gd"}))
    for path in gd_files:
        text = read_text(path)
        lines = text.splitlines()
        names = {}
        tab_indented = False
        space_indented = False
        for number, line in enumerate(lines, 1):
            if CONFLICT_RE.match(line):
                errors.append(f"{rel(path)}:{number}: merge conflict marker")
            indent = line[:len(line) - len(line.lstrip(" \t"))]
            if line.strip() and indent:
                if "\t" in indent:
                    tab_indented = True
                if " " in indent:
                    space_indented = True
                if "\t" in indent and " " in indent:
                    errors.append(f"{rel(path)}:{number}: mixed tab and space indentation")
            match = GD_FUNC_RE.match(line)
            if match:
                name = match.group(1)
                if name in names:
                    errors.append(f"{rel(path)}:{number}: duplicate function {name} (first at line {names[name]})")
                names[name] = number
        if tab_indented and space_indented:
            errors.append(f"{rel(path)}: file mixes tab-indented and space-indented lines")

    for path in list(iter_files(ROOT / "web" / "scripts", {".py"})):
        for number, line in enumerate(read_text(path).splitlines(), 1):
            if CONFLICT_RE.match(line):
                errors.append(f"{rel(path)}:{number}: merge conflict marker")


def main():
    errors = []
    check_project(errors)
    check_scenes(errors)
    check_script_references(errors)
    check_data(errors)
    check_python_and_gdscript(errors)
    if errors:
        print(f"GODOT SANITY CHECKS FAILED ({len(errors)} issue(s)):", file=sys.stderr)
        for error in errors:
            print(f" - {error}", file=sys.stderr)
        return 1
    print("Godot sanity checks passed.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
