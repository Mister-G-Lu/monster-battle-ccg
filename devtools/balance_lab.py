#!/usr/bin/env python3
"""Parallel balance-test lab for the card monsters campaign sim.

Run armfuls of balance variants at the same time, without touching game data.

Layout: every run lives in devtools/runs/<run-id>/
  data/<job>/        patched copy of godot/data/*.json for one job
  logs/<job>__<seed>.log   raw sim output for one (job, seed) task
  userdata/<task>/   private user:// folder for one task
  summary.txt        one line per task + PASS/FAIL
  results.json       machine-readable results

Usage (from the repo root):
  python devtools/balance_lab.py run devtools/jobs.example.json [--workers N] [--run-id ID]
  python devtools/balance_lab.py list
  python devtools/balance_lab.py clean            # delete all runs
  python devtools/balance_lab.py clean <run-id>   # delete one run
  python devtools/balance_lab.py clean --keep <run-id>   # delete all but this one

Jobs file:
  {
    "workers": 4,
    "args": "--mode full --opening starter --faction all --runs 20 --camp cycle --stats 1",
    "seeds": ["20261221"],
    "jobs": [
      {"name": "baseline"},
      {"name": "red_budget500", "patches": [
        {"file": "campaign.json", "op": "merge",
         "path": "regions[].nodes[id=e4].bossChoices[enemyName=Red Dragon].bossDeck",
         "value": {"supportValueBudget": 500, "maxMonsters": 7}}
      ], "seeds": ["20261221", "20261222"], "args": "--mode full --runs 10"}
    ]
  }

Path syntax: keys with dots, [N] index, [] or [*] every element,
[field=value] elements whose field equals value (spaces allowed in value).
Ops: set (default), merge (deep merge dicts), delete.
A job may have several patches; they apply in order. A patch without "file"
uses campaign.json.

The real godot/data/ files are never written. Each task gets MB_DATA_DIR
(patched data copy) and MB_USERDATA (own user:// folder), so workers do not
share files.
"""

import argparse
import concurrent.futures
import ctypes
import json
import os
import re
import shlex
import shutil
import subprocess
import sys
import time
from datetime import datetime
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
GODOT = ROOT / "godot"
DATA_SRC = GODOT / "data"
RUNS_ROOT = Path(__file__).resolve().parent / "runs"
SIM_SCRIPT = "res://tests/simulations/campaign_sim.gd"
DEFAULT_ARGS = "--mode full --opening starter --faction all --runs 20 --camp cycle --stats 1"
MAX_AUTO_WORKERS = 8
GB_PER_WORKER = 0.7  # rough Godot headless headroom; override with --workers

SUMMARY_RE = re.compile(
    r"^Summary(?:\s*\[[^\]]+\])?: (\d+)/(\d+) campaigns cleared, "
    r"(\d+)/(\d+) battles won, (\d+) losses, (\d+) rounds, ([\d.]+)s total",
    re.M,
)
E4_RE = re.compile(r"^\s+(e\d+)\t(.+?)\t(\d+)/(\d+)\t([\d.]+)%", re.M)


# ---------- patch engine ----------

def _tokens(path):
    toks, buf, i = [], "", 0
    while i < len(path):
        c = path[i]
        if c == ".":
            if buf:
                toks.append(("key", buf))
                buf = ""
            i += 1
        elif c == "[":
            if buf:
                toks.append(("key", buf))
                buf = ""
            j = path.find("]", i)
            if j < 0:
                raise ValueError(f"unclosed '[' in path: {path}")
            toks.append(("sel", path[i + 1:j]))
            i = j + 1
        else:
            buf += c
            i += 1
    if buf:
        toks.append(("key", buf))
    return toks


def _locate(doc, toks, path):
    def walk(node, idx):
        if idx == len(toks):
            return []
        kind, val = toks[idx]
        last = idx == len(toks) - 1
        if kind == "key":
            if isinstance(node, dict) and val in node:
                if last:
                    return [(node, val)]
                return walk(node[val], idx + 1)
            return []
        if not isinstance(node, list):
            return []
        if val in ("", "*"):
            hits = range(len(node))
        elif val.lstrip("-").isdigit():
            hits = [int(val)] if -len(node) <= int(val) < len(node) else []
        elif "=" in val:
            field, want = val.split("=", 1)
            hits = [i for i, item in enumerate(node)
                    if isinstance(item, dict) and str(item.get(field, "")) == want]
        else:
            raise ValueError(f"bad selector [{val}] in path: {path}")
        out = []
        for i in hits:
            if last:
                out.append((node, i))
            else:
                out.extend(walk(node[i], idx + 1))
        return out

    targets = walk(doc, 0)
    if not targets:
        raise ValueError(f"path matched nothing: {path}")
    return targets


def _merge(dst, src):
    for k, v in src.items():
        if isinstance(v, dict) and isinstance(dst.get(k), dict):
            _merge(dst[k], v)
        else:
            dst[k] = v


def apply_patch(doc, patch):
    path = patch["path"]
    op = patch.get("op", "set")
    for parent, key in _locate(doc, _tokens(path), path):
        if op == "set":
            parent[key] = patch.get("value")
        elif op == "merge":
            if not isinstance(parent[key], dict) or not isinstance(patch.get("value"), dict):
                raise ValueError(f"merge needs two objects at {path}")
            _merge(parent[key], patch["value"])
        elif op == "delete":
            del parent[key]
        else:
            raise ValueError(f"unknown op '{op}' in {path}")


# ---------- helpers ----------

def free_ram_gb():
    try:
        class MEMSTAT(ctypes.Structure):
            _fields_ = [("dwLength", ctypes.c_ulong),
                        ("dwMemoryLoad", ctypes.c_ulong),
                        ("ullTotalPhys", ctypes.c_ulonglong),
                        ("ullAvailPhys", ctypes.c_ulonglong),
                        ("ullTotalPageFile", ctypes.c_ulonglong),
                        ("ullAvailPageFile", ctypes.c_ulonglong),
                        ("ullTotalVirtual", ctypes.c_ulonglong),
                        ("ullAvailVirtual", ctypes.c_ulonglong),
                        ("ullAvailExtendedVirtual", ctypes.c_ulonglong)]
        stat = MEMSTAT()
        stat.dwLength = ctypes.sizeof(MEMSTAT)
        if ctypes.windll.kernel32.GlobalMemoryStatusEx(ctypes.byref(stat)):
            return stat.ullAvailPhys / (1024 ** 3)
    except Exception:
        pass
    try:
        with open("/proc/meminfo", encoding="utf-8") as fh:
            for line in fh:
                if line.startswith("MemAvailable:"):
                    return int(line.split()[1]) / (1024 ** 2)
    except Exception:
        pass
    return 4.0


def auto_workers():
    cpu = os.cpu_count() or 4
    by_ram = max(1, int(free_ram_gb() / GB_PER_WORKER))
    return max(1, min(cpu - 1 or 1, by_ram, MAX_AUTO_WORKERS))


def load_jobs(path):
    raw = json.loads(Path(path).read_text(encoding="utf-8"))
    jobs = raw.get("jobs") or []
    if not isinstance(jobs, list) or not jobs:
        raise SystemExit("jobs file needs a non-empty 'jobs' list")
    base_args = str(raw.get("args", DEFAULT_ARGS))
    base_seeds = [str(s) for s in raw.get("seeds", ["20261221"])]
    default_patches = raw.get("patches", [])
    names = set()
    for job in jobs:
        name = str(job.get("name", "")).strip()
        if not name:
            raise SystemExit("each job needs a 'name'")
        if any(c in name for c in '\\/:*?"<>| '):
            raise SystemExit(f"job name '{name}' has a bad character (no spaces or path chars)")
        if name in names:
            raise SystemExit(f"duplicate job name '{name}'")
        names.add(name)
        job["args"] = str(job.get("args", base_args))
        job["seeds"] = [str(s) for s in job.get("seeds", base_seeds)]
        job["patches"] = list(default_patches) + list(job.get("patches", []))
    return raw, jobs


def prepare_job_data(run_dir, job):
    """Write a patched copy of godot/data/*.json for one job."""
    out = run_dir / "data" / job["name"]
    out.mkdir(parents=True, exist_ok=True)
    docs = {}
    for src in sorted(DATA_SRC.glob("*.json")):
        shutil.copy2(src, out / src.name)
    for patch in job["patches"]:
        fname = str(patch.get("file", "campaign.json"))
        if fname not in docs:
            fpath = out / fname
            if not fpath.is_file():
                raise ValueError(f"patch file not found: {fname}")
            docs[fname] = json.loads(fpath.read_text(encoding="utf-8"))
        apply_patch(docs[fname], patch)
    for fname, doc in docs.items():
        (out / fname).write_text(json.dumps(doc, ensure_ascii=False, indent=2), encoding="utf-8")
    return out


def run_task(job, seed, data_dir, userdata_dir, log_path, timeout):
    env = os.environ.copy()
    env["MB_DATA_DIR"] = str(data_dir)
    env["MB_USERDATA"] = str(userdata_dir)
    env["PYTHONUNBUFFERED"] = "1"
    cmd = [sys.executable, "godot/tools/run_godot.py", "--headless", "--path", "godot",
           "-s", SIM_SCRIPT, "--", *shlex.split(job["args"]), "--seed", seed]
    started = time.time()
    timed_out = False
    log_path.parent.mkdir(parents=True, exist_ok=True)
    with open(log_path, "w", encoding="utf-8", errors="replace") as log:
        log.write("$ " + " ".join(cmd) + "\n\n")
        log.flush()
        try:
            proc = subprocess.run(cmd, cwd=ROOT, env=env, stdout=log,
                                  stderr=subprocess.STDOUT, timeout=timeout)
            code = proc.returncode
        except subprocess.TimeoutExpired:
            code = -9
            timed_out = True
    elapsed = time.time() - started
    text = log_path.read_text(encoding="utf-8", errors="replace")
    return parse_result(job["name"], seed, code, elapsed, timed_out, text)


def parse_result(job, seed, code, elapsed, timed_out, text):
    summaries = SUMMARY_RE.findall(text)
    res = {"job": job, "seed": seed, "exit": code, "wall_s": round(elapsed, 2),
           "timed_out": timed_out, "ok": False, "cleared": None, "battles": None}
    if summaries:
        cleared = sum(int(s[0]) for s in summaries)
        total = sum(int(s[1]) for s in summaries)
        won = sum(int(s[2]) for s in summaries)
        fought = sum(int(s[3]) for s in summaries)
        losses = sum(int(s[4]) for s in summaries)
        rounds = sum(int(s[5]) for s in summaries)
        res.update({"cleared": f"{cleared}/{total}", "battles": f"{won}/{fought}",
                    "losses": losses, "rounds": rounds})
        res["ok"] = code == 0 and len(summaries) == (2 if "--opening both" in text else 1)
    res["nodes"] = [f"{m[0]} {m[1]} {m[2]}/{m[3]} {m[4]}%" for m in E4_RE.findall(text)]
    return res


def cmd_run(args):
    raw, jobs = load_jobs(args.jobs)
    workers = args.workers or int(raw.get("workers", 0)) or auto_workers()
    workers = max(1, workers)
    run_id = args.run_id or datetime.now().strftime("%Y%m%d-%H%M%S")
    run_dir = RUNS_ROOT / run_id
    if run_dir.exists():
        raise SystemExit(f"run id '{run_id}' already exists; pick another or clean it")
    run_dir.mkdir(parents=True)
    (run_dir / "jobs.json").write_text(json.dumps(raw, indent=2), encoding="utf-8")

    data_dirs = {}
    for job in jobs:
        data_dirs[job["name"]] = prepare_job_data(run_dir, job)

    tasks = []
    for job in jobs:
        for seed in job["seeds"]:
            tag = f"{job['name']}__{seed}"
            tasks.append((job, seed,
                          data_dirs[job["name"]],
                          run_dir / "userdata" / tag,
                          run_dir / "logs" / f"{tag}.log"))

    print(f"run {run_id}: {len(jobs)} jobs, {len(tasks)} tasks, {workers} workers "
          f"(cpu {os.cpu_count()}, free RAM {free_ram_gb():.1f} GB)", flush=True)
    results = []
    with concurrent.futures.ThreadPoolExecutor(max_workers=workers) as pool:
        futures = {pool.submit(run_task, job, seed, ddir, udir, lpath, args.timeout): (job, seed)
                   for job, seed, ddir, udir, lpath in tasks}
        for fut in concurrent.futures.as_completed(futures):
            job, seed = futures[fut]
            try:
                res = fut.result()
            except Exception as exc:  # keep the other tasks running
                res = {"job": job["name"], "seed": seed, "exit": None, "wall_s": 0,
                       "timed_out": False, "ok": False, "cleared": None, "battles": None,
                       "error": str(exc)}
            results.append(res)
            state = "OK" if res["ok"] else ("TIMEOUT" if res.get("timed_out") else "FAIL")
            print(f"  [{state}] {res['job']} seed {res['seed']} "
                  f"exit={res['exit']} {res['wall_s']}s", flush=True)

    order = {job["name"]: i for i, job in enumerate(jobs)}
    results.sort(key=lambda r: (order.get(r["job"], 0), str(r["seed"])))
    lines = ["job seed status exit seconds cleared battles losses rounds nodes"]
    for r in results:
        state = "OK" if r["ok"] else ("TIMEOUT" if r.get("timed_out") else "FAIL")
        nodes = "; ".join(r.get("nodes", []))
        lines.append(
            f"{r['job']} {r['seed']} {state} {r['exit']} {r['wall_s']} "
            f"{r.get('cleared') or '-'} {r.get('battles') or '-'} "
            f"{r.get('losses') if r.get('losses') is not None else '-'} "
            f"{r.get('rounds') if r.get('rounds') is not None else '-'} {nodes or '-'}")
    ok = all(r["ok"] for r in results)
    lines.append(f"RUN_DONE exit={0 if ok else 1} run={run_id} tasks={len(results)} failed={sum(1 for r in results if not r['ok'])}")
    summary = "\n".join(lines) + "\n"
    (run_dir / "summary.txt").write_text(summary, encoding="utf-8")
    (run_dir / "results.json").write_text(json.dumps(results, indent=2), encoding="utf-8")
    Path(args.report).parent.mkdir(parents=True, exist_ok=True) if args.report else None
    if args.report:
        Path(args.report).write_text(summary, encoding="utf-8")
    print()
    print(summary, end="")
    print(f"logs: {run_dir / 'logs'}", flush=True)
    return 0 if ok else 1


def cmd_list(_args):
    if not RUNS_ROOT.is_dir():
        print("no runs")
        return 0
    runs = sorted(p for p in RUNS_ROOT.iterdir() if p.is_dir())
    if not runs:
        print("no runs")
        return 0
    for p in runs:
        done = ""
        summary = p / "summary.txt"
        if summary.is_file():
            last = summary.read_text(encoding="utf-8").strip().splitlines()[-1]
            done = last
        print(f"{p.name}  {done}")
    return 0


def cmd_clean(args):
    if not RUNS_ROOT.is_dir():
        print("nothing to clean")
        return 0
    targets = []
    if args.run_id:
        target = RUNS_ROOT / args.run_id
        if not target.is_dir():
            raise SystemExit(f"no such run: {args.run_id}")
        targets = [target]
    elif args.keep:
        targets = [p for p in RUNS_ROOT.iterdir() if p.is_dir() and p.name not in args.keep]
    else:
        targets = [p for p in RUNS_ROOT.iterdir() if p.is_dir()]
    for p in targets:
        shutil.rmtree(p, ignore_errors=False)
        print(f"removed {p}")
    if not args.keep and not args.run_id:
        try:
            RUNS_ROOT.rmdir()
            print(f"removed {RUNS_ROOT}")
        except OSError:
            pass
    print(f"cleaned {len(targets)} run(s)")
    return 0


def main():
    parser = argparse.ArgumentParser(description="Parallel balance-test lab for the campaign sim.")
    sub = parser.add_subparsers(dest="cmd", required=True)

    p_run = sub.add_parser("run", help="run a jobs file")
    p_run.add_argument("jobs")
    p_run.add_argument("--workers", type=int, default=0, help="parallel tasks (default: auto from CPU and free RAM)")
    p_run.add_argument("--run-id", default="", help="folder name under devtools/runs (default: timestamp)")
    p_run.add_argument("--timeout", type=float, default=1800, help="seconds per task (default 1800)")
    p_run.add_argument("--report", default="", help="also write summary.txt to this path")
    p_run.set_defaults(func=cmd_run)

    p_list = sub.add_parser("list", help="list runs")
    p_list.set_defaults(func=cmd_list)

    p_clean = sub.add_parser("clean", help="delete runs")
    p_clean.add_argument("run_id", nargs="?", default="")
    p_clean.add_argument("--keep", nargs="+", default=[], help="keep these run ids")
    p_clean.set_defaults(func=cmd_clean)

    args = parser.parse_args()
    sys.exit(args.func(args))


if __name__ == "__main__":
    main()
