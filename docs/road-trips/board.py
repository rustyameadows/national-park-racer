#!/usr/bin/env python3
"""Small Git-backed task board. Python 3.9+, no network or dependencies."""
import argparse
import datetime
import fcntl
import json
import os
from pathlib import Path
import re
import sys
import tempfile

ROOT = Path(__file__).resolve().parent
STATES = ("open", "claimed", "blocked", "review", "done")
LANES = {"stop": ("research", "route", "art", "validation"),
         "trip": ("continuity", "audio"), "area": ("survey", "terrain", "validation"),
         "lead": ("research",)}
NEXT = {"claim": (("open",), "claimed"), "block": (("claimed",), "blocked"),
        "resume": (("blocked", "review"), "claimed"),
        "submit": (("claimed",), "review"), "done": (("review",), "done"),
        "release": (("claimed", "blocked", "review"), "open")}


def check(ok, message):
    if not ok:
        raise ValueError(message)


def tasks(root):
    data = json.loads((root / "catalog.json").read_text())
    leads = json.loads((root / "leads.json").read_text())
    check(data["version"] == 1, "Unrecognized catalog")
    result = {}

    def add(kind, item, trip=""):
        name, slug = item["name"], item["id"]
        check(name.strip() and re.fullmatch(r"[a-z0-9]+(?:-[a-z0-9]+)*", slug), f"Bad destination {slug}")
        for lane in LANES[kind]:
            key = f"{kind}.{slug}.{lane}"
            check(key not in result, f"Duplicate ID {key}")
            result[key] = {"name": name, "lane": lane, "trip": trip}

    for trip in data["trips"]:
        add("trip", trip, trip["id"])
        check(len(trip["stops"]) == 4, f"{trip['id']} needs four stops")
        for stop in trip["stops"]:
            add("stop", stop, trip["id"])
    for area in data["areas"]:
        check(area["stage"] in ("park", "zone", "development", "proposal", "contender") and area["focus"].strip(),
              f"Missing area brief for {area['id']}")
        add("area", area)
    for lead in leads:
        add("lead", lead)
    return result


def records(root, known):
    result = {}
    for file in sorted((root / "tasks").glob("*.json")):
        task = file.stem
        check(task in known, f"Unknown task file {file.name}")
        rec = json.loads(file.read_text())
        check(rec["id"] == task and rec["status"] in STATES[1:], f"Invalid status or ID in {file}")
        check(rec["owner"].strip() and rec["branch"].strip(), f"Missing assignment in {file}")
        if rec["status"] in ("blocked", "review", "done"):
            check(rec["note"].strip(), f"Missing evidence in {file}")
        if rec["status"] == "done":
            check(rec["reviewer"].strip() and rec["reviewer"] != rec["owner"] and rec["evidence"].strip(),
                  f"Missing review in {file}")
        datetime.datetime.fromisoformat(rec["updated"])
        result[task] = rec
    return result


def change(root, args):
    known = tasks(root)
    check(args.id in known, "Unknown task. Use list to get an exact ID.")
    directory = root / "tasks"
    directory.mkdir(exist_ok=True)
    # Lock the directory inode. Readers see complete JSON via atomic rename.
    lock = os.open(directory, os.O_RDONLY)
    try:
        fcntl.flock(lock, fcntl.LOCK_EX)
        rec = records(root, known).get(args.id, {"id": args.id, "status": "open"})
        path = directory / (args.id + ".json")
        allowed, status = NEXT[args.command]
        check(rec["status"] in allowed, f"{args.id} is {rec['status']} {rec.get('owner','')}")
        actor = args.owner.strip()
        check(actor, "Specify a nonempty actor")
        if args.command == "claim":
            check(args.branch.strip(), "Specify your working branch")
            rec.update(owner=actor, branch=args.branch.strip())
        elif args.command == "done":
            check(actor != rec["owner"], "Use a different reviewer")
            rec.update(reviewer=actor, evidence=rec["note"])
        else:
            check(actor == rec["owner"], "Only the current owner can change this task")
        if status == "open":
            path.unlink()
        else:
            if status in ("blocked", "review", "done"):
                check(args.note.strip(), "Add the blocker, evidence path, or review result with --note")
            rec.update(status=status, updated=datetime.datetime.now(datetime.timezone.utc).isoformat(timespec="seconds"),
                       note=args.note.strip())
            with tempfile.NamedTemporaryFile("w", dir=directory, delete=False) as temp:
                json.dump(rec, temp, indent=2, ensure_ascii=False)
                temp.write("\n")
            os.replace(temp.name, path)
        print(f"{args.id}  {status}  {path.relative_to(root)}")
    finally:
        os.close(lock)


def main(argv=None, root=ROOT):
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(dest="command", required=True)
    commands.add_parser("validate")
    show = commands.add_parser("list")
    for field in ("trip", "lane", "owner", "status"):
        show.add_argument("--"+field, choices=STATES if field == "status" else None)
    show.add_argument("--json", action="store_true")
    for op in NEXT:
        sub = commands.add_parser(op)
        sub.add_argument("id")
        sub.add_argument("owner", help="reviewer for done, otherwise task owner")
        if op == "claim":
            sub.add_argument("--branch", required=True)
        sub.add_argument("--note", default="")
    args = parser.parse_args(argv)
    if args.command in NEXT:
        return change(root, args)
    known = tasks(root)
    saved = records(root, known)
    if args.command == "validate":
        print(f"{len(known)} tasks, {len(known)-len(saved)} open, {len(saved)} assigned or reviewed")
        return
    rows = []
    for key, info in known.items():
        row = dict(info, **saved.get(key, {"id": key, "status": "open"}))
        if all(not getattr(args, field) or getattr(args, field) == row.get(field)
               for field in ("trip", "lane", "owner", "status")):
            rows.append(row)
    if args.json:
        print(json.dumps(rows, ensure_ascii=False, indent=2))
    else:
        for row in rows:
            print(f"{row['id']:43} {row['status']:8} {row.get('owner','-'):15} {row['name']}  {row.get('note','')}")


if __name__ == "__main__":
    try:
        main()
    except (OSError, ValueError, KeyError, TypeError, AttributeError) as error:
        sys.exit(f"board: {error}")
