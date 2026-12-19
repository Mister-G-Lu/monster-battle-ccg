# -*- coding: utf-8 -*-
"""Shared helpers for the legacy APK rebuild scripts.

The original APK pipeline scripts (``build_and_verify.py``,
``rebuild_apk_v2.py``, ``rebuild_offline_apk.py``, ``rebuild_from_apk.py``)
all repack the same ``assets/src.mu`` overlay and copy APK zip entries.
Keep the patched-entry table and zip helpers here so they do not drift apart.
"""
import os
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]

# zip entry name -> path parts under the decrypted src/ tree
CHANGED_FILES = {
    "src/manager/network.lua": ("manager", "network.lua"),
    "src/manager/offline_battle.lua": ("manager", "offline_battle.lua"),
    "src/manager/offline_server.lua": ("manager", "offline_server.lua"),
    "src/logic/account/mu77_account.lua": ("logic", "account", "mu77_account.lua"),
    "src/scenes/login_scene.lua": ("scenes", "login_scene.lua"),
    "src/main.lua": ("main.lua",),
    "src/manager/global.lua": ("manager", "global.lua"),
    "src/logic/login.lua": ("logic", "login.lua"),
    "src/manager/data_template.lua": ("manager", "data_template.lua"),
    "src/logic/guide.lua": ("logic", "guide.lua"),
    "src/logic/battle.lua": ("logic", "battle.lua"),
    "src/modules/battle/match_panel.lua": ("modules", "battle", "match_panel.lua"),
    "src/modules/battle/battle_ui_panel.lua": ("modules", "battle", "battle_ui_panel.lua"),
    "src/modules/battle/battle_result_panel.lua": ("modules", "battle", "battle_result_panel.lua"),
    "src/manager/text_loader.lua": ("manager", "text_loader.lua"),
    "src/utils/csv.lua": ("utils", "csv.lua"),
    "src/manager/campaign_data.lua": ("manager", "campaign_data.lua"),
    "src/manager/campaign_data_generated.lua": ("manager", "campaign_data_generated.lua"),
    "src/manager/campaign_service.lua": ("manager", "campaign_service.lua"),
    "src/manager/offline_battle_model.lua": ("manager", "offline_battle_model.lua"),
    "src/modules/world/system/campaign_panel.lua": ("modules", "world", "system", "campaign_panel.lua"),
    "src/modules/world/system/home_panel.lua": ("modules", "world", "system", "home_panel.lua"),
}


def changed_paths(decrypted_root, omit=()):
    """Map patched zip entry names to paths under decrypted_root."""
    omitted = set(omit)
    return {
        entry: os.path.join(decrypted_root, *parts)
        for entry, parts in CHANGED_FILES.items()
        if entry not in omitted
    }


def new_zip_info(name, date_time, compress_type=zipfile.ZIP_DEFLATED,
                 external_attr=0o644 << 16, create_system=None):
    info = zipfile.ZipInfo(name, date_time=date_time)
    info.compress_type = compress_type
    info.external_attr = external_attr
    if create_system is not None:
        info.create_system = create_system
    return info


def copy_zip_info(source, name=None, date_time=None, compress_type=None,
                  external_attr=None, create_system=None, extra=None):
    info = zipfile.ZipInfo(name or source.filename, date_time=date_time or source.date_time)
    info.compress_type = source.compress_type if compress_type is None else compress_type
    info.external_attr = source.external_attr if external_attr is None else external_attr
    info.create_system = source.create_system if create_system is None else create_system
    info.extra = source.extra if extra is None else extra
    return info


def write_zip_entry(zout, source_info, data, **overrides):
    """Write data using the original entry metadata (and optional overrides)."""
    zout.writestr(copy_zip_info(source_info, **overrides), data)


def write_new_zip_entry(zout, name, data, compress_type=zipfile.ZIP_DEFLATED,
                        date_time=(2026, 8, 21, 0, 0, 0), external_attr=0o644 << 16):
    zout.writestr(
        new_zip_info(name, date_time=date_time, compress_type=compress_type,
                     external_attr=external_attr),
        data,
    )


def copy_zip_entries(zin, zout, skip_prefix=None, replacements=None):
    """Copy entries, optionally skipping a prefix and replacing entry payloads."""
    replacements = replacements or {}
    for info in zin.infolist():
        if skip_prefix and info.filename.startswith(skip_prefix):
            continue
        data = replacements[info.filename] if info.filename in replacements else zin.read(info.filename)
        write_zip_entry(zout, info, data)


def lua_sources(root):
    """Map repo-relative src/**/*.lua paths to local Paths."""
    files = {}
    for path in (Path(root) / "src").rglob("*.lua"):
        files[str(path.relative_to(root)).replace("\\", "/")] = path
    return files


def build_src_mu_entries(zin, zout, source_files, encrypt_file, skip=None):
    """Copy src.mu entries, overlaying encrypted repo Lua sources."""
    seen = set()
    for info in zin.infolist():
        if skip is not None and skip(info.filename):
            continue
        data = zin.read(info.filename)
        if info.filename in source_files:
            data = encrypt_file(source_files[info.filename].read_bytes(), with_magic=True)
        write_zip_entry(zout, info, data)
        seen.add(info.filename)
    for arcname, source in source_files.items():
        if arcname not in seen:
            zout.writestr(arcname, encrypt_file(source.read_bytes(), with_magic=True),
                          zipfile.ZIP_DEFLATED)
    return seen


def rebuild_project_src_mu(work_dir, src_mu, changed, encrypt_file, decrypt_file):
    """Rebuild work_dir/build/assets/src.mu and return (path, results, added)."""
    out_mu = os.path.join(work_dir, "build", "assets", "src.mu")
    os.makedirs(os.path.dirname(out_mu), exist_ok=True)
    results, added = rebuild_src_mu(src_mu, out_mu, changed, encrypt_file, decrypt_file)
    return out_mu, results, added


def rebuild_src_mu(src_mu_path, out_mu_path, changed, encrypt_file, decrypt_file,
                   added_date_time=(2026, 8, 19, 12, 0, 0)):
    """Overlay changed plain files into src.mu.

    Returns (roundtrip_results, added_entries).  roundtrip_results is a list of
    (entry, plain_size, passed) tuples; added_entries lists new zip entries.
    """
    results = []
    for entry, plain_path in changed.items():
        with open(plain_path, "rb") as handle:
            plain = handle.read()
        encrypted = encrypt_file(plain, with_magic=True)
        results.append((entry, len(plain), decrypt_file(encrypted) == plain))

    written = set()
    added = []
    with zipfile.ZipFile(src_mu_path, "r") as src, zipfile.ZipFile(out_mu_path, "w") as zout:
        for info in src.infolist():
            data = src.read(info.filename)
            if info.filename in changed:
                with open(changed[info.filename], "rb") as handle:
                    data = encrypt_file(handle.read(), with_magic=True)
            write_zip_entry(zout, info, data)
            written.add(info.filename)
        for entry, plain_path in changed.items():
            if entry in written:
                continue
            with open(plain_path, "rb") as handle:
                plain = handle.read()
            write_new_zip_entry(
                zout, entry, encrypt_file(plain, with_magic=True),
                compress_type=zipfile.ZIP_DEFLATED, date_time=added_date_time,
                external_attr=0o644 << 16,
            )
            added.append(entry)
    return results, added
