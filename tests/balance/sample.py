"""Bake offline balance trials in isolated, renderer-free Godot projects."""
import argparse
from concurrent.futures import ThreadPoolExecutor
import hashlib
import itertools
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import time

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
GODOT = os.getenv("GODOT", "godot")
PARKS = "JOTR OLYM YOSE BRCA ROMO WHSA GRSM YELL ACAD REDW MORA LAVO SUCR".split()
SEEDS = [2026, 18, 733, 4171, 9538, 97631]
STYLES = ["casual", "line", "coast"]
# Keys are stable UI ids. Each experiment has exactly one changed gate,
# number or decision, applied only in the newly created temporary project.
SCENARIOS = {
    "stock": (1, "standard", []),
    "gate": (1, "standard", [("items.gd","pedal>=.999 and r.air_height", "pedal>=.90 and r.air_height")]),
    "pace": (1, "standard", [("pilots.gd","var pace:=.89 if i in", "var pace:=.92 if i in")]),
    "wait": (1, "standard", [("pilots.gd","var refill:=wait*.82", "wait*=.75\n\t\tvar refill:=wait*.82")]),
    "burst": (1, "standard", [("items.gd","const BOOST_TIME:=1.38","const BOOST_TIME:=1.10")]),
    "refill": (1, "standard", [("items.gd","ROAD_SECONDS:=[5.5,8.,12.]","ROAD_SECONDS:=[7.,8.,12.]")]),
    "friendly": (0, "standard", []),
    "expert": (2, "standard", []),
    "boosts": (1, "boosts", []),
    "driving": (1, "driving", []),
}
CODE = """race.gd pilots.gd items.gd drivetrain.gd collisions.gd verges.gd trip.gd
route.gd bryce/route.gd atlas/route.gd atlas/regions.gd tests/race_runs.gd
tests/duels.gd tests/supply_log.gd tests/handling.gd project.godot""".split()
DATA = ["elevation.dat", "trace.dat", "sand.dat", "jump.dat",
        "bryce/elevation.dat","bryce/trace.dat"] + [
           f"atlas/{p}/{n}.dat" for p in PARKS[1:] if p!="BRCA" for n in ("profile","line","edge","grove")]
def digest(paths):
    h=hashlib.sha256()
    for p in paths:
        h.update(p.read_bytes())
    return h.hexdigest()

def fingerprint():
    return digest([ROOT/p for p in CODE+DATA] + [HERE/"observe.gd.in",HERE/"sample.py"])

def change(project, name, old, new):
    path=project/name
    s=path.read_text()
    if s.count(old)!=1:
        raise RuntimeError(f"Review the fixture for {name}: expected one occurrence of {old!r}")
    path.write_text(s.replace(old,new))

def setup(target,scenario):
    target.mkdir(exist_ok=False)
    for name in CODE+DATA:
        (target/name).parent.mkdir(parents=True,exist_ok=True)
        if name in CODE:
            shutil.copyfile(ROOT/name,target/name)
        else:
            (target/name).symlink_to(ROOT/name)
    if scenario is None:
        return
    for op in SCENARIOS[scenario][2]:
        change(target,*op)
    # Count the real, clipped credit accepted by charge(), including partial
    # Sunbursts near capacity. These seven call sites are the complete ledger.
    change(target,"items.gd","n:float,refill:=false)->void:\n\tif not boosts_enabled",
           "n:float,refill:=false,origin:=-1)->void:\n\tvar before:=bank[i]\n\tif not boosts_enabled")
    change(target,"items.gd","\tif floori(bank[i])>prev:",
           "\tassert(origin>=0 and origin<6)\n\tlab_credits[i*6+origin]+=bank[i]-before\n\tif floori(bank[i])>prev:")
    change(target,"items.gd","var enabled:=true","var enabled:=true\nvar lab_credits:=PackedFloat64Array()")
    change(target,"items.gd","stations=fractions","stations=fractions\n\tlab_credits.resize(COUNT*6)")
    for i,(file,expression) in enumerate([
        ("items.gd","charge(r,i,STEP*rolling/ROAD_SECONDS[floori(bank[i])])"),
        ("items.gd","charge(r,i,STEP*.263)"),
        ("items.gd","charge(r,i,pending[i])"),
        ("items.gd","charge(r,i,STEP*(.095+.096*pursuit))"),
        ("items.gd","charge(r,i,2.,true)"),
        ("collisions.gd","r.items.charge(r,a,PASS_CREDIT)"),
        ("race.gd","items.charge(self,i,.65)"),
    ]):
        # The last category groups two discrete rewards, pass and jump.
        change(target,file,expression,expression[:-1]+("," if i==4 else ",false,")+str(min(5,i))+")")
    bench="tests/race_runs.gd"
    change(target,bench,"\t\tsupply.observe(r)","\t\t_record(r)\n\t\tsupply.observe(r)")
    change(target,bench,'\tprint("RUN ",JSON.stringify(row))',
           '\trow["lab"]=record\n\tprint("RUN ",JSON.stringify(row))')
    with (target/bench).open("a") as f:f.write("\n"+(HERE/"observe.gd.in").read_text())

def command(project,case):
    park,style,kind,seed=case
    level,rule,_=SCENARIOS[kind]
    args=[park, "0", str(level), style, "5","0","dry",rule,str(seed)]
    proc=subprocess.run([GODOT,"--headless","--single-threaded-scene","--path",str(project),
                         "--script","res://tests/race_runs.gd","--",*args],
                        capture_output=True,text=True,timeout=150)
    records=[json.loads(x[4:]) for x in proc.stdout.splitlines() if x.startswith("RUN ")]
    if proc.returncode or "ERROR" in proc.stderr or len(records)!=1:
        raise RuntimeError(f"{case}\n{proc.stderr[:1500]}\n{proc.stdout[:500]}")
    return records[0]

def check(row,case):
    park,style,kind,seed=case
    rec=row["lab"]
    assert (park,style,seed)==(row["park"],row["style"],row["seed"])
    assert rec["winner"]==row["leader"] and row["finish"] in range(1,13)
    assert len(row["laps"])==3 and len(rec["seats"])==12 and rec["flag"]>0
    assert sum(x[5] for x in rec["seats"])==rec["count"]==sum(x[7] for x in rec["seats"])
    assert rec["close"]>=rec["pressure"] and rec["pressure"]<=rec["seats"][0][5]
    assert len(rec["trail"])>=2 and abs(rec["trail"][-1][0]/100-rec["flag"])<.024
    for i,x in enumerate(rec["seats"]):
        initial=0 if kind=="driving" else 100
        # Rounding at most .005 cells per source plus final bank.
        assert abs(initial+sum(x[8])-100*x[2]-x[9])<=4,(case,i,x)
        if i and kind in ["stock","friendly","wait","burst","refill","boosts"]:
            # During a tow, think() sets an unused throttle of 1.0 for
            # 153 ticks. earn() skips absent karts. Check actual credit.
            assert not x[8][0], (case,i,x)
        if kind=="driving":assert not any(x[8]) and not x[2] and not x[3]
        if kind in ["driving","boosts"]:assert x[4]==x[10]==0
    if style=="coast":assert not row["boosts"]
    if style!="line":assert not sum(row["kicks"])

def path(folder,case):
    return folder/("_".join(map(str,case))+".json")

def main():
    ap=argparse.ArgumentParser(description=__doc__)
    ap.add_argument("work", type=Path)
    ap.add_argument("--jobs", type=int, default=4)
    ap.add_argument("--seeds",type=int,default=len(SEEDS),choices=range(1,len(SEEDS)+1))
    ap.add_argument("--parks",nargs="+",default=PARKS,choices=PARKS)
    ap.add_argument("--scenarios",nargs="+",default=list(SCENARIOS),choices=list(SCENARIOS))
    ap.add_argument("--styles",nargs="+",default=STYLES,choices=STYLES)
    ap.add_argument("--verify",action="store_true",help="Cross-check each requested default trial against uninstrumented Godot")
    args=ap.parse_args()
    work=args.work.resolve()
    work.mkdir(parents=True,exist_ok=True)
    marker=work/"source.sha256"
    key=fingerprint()
    if marker.exists() and marker.read_text()!=key:raise RuntimeError("Source changed. Use a fresh directory.")
    marker.write_text(key)
    # Without pickups there is no seed-dependent input. Without boosts
    # the two non-drifting scripts also send the exact same inputs.
    cases=[c for c in itertools.product(SEEDS[:args.seeds],args.parks,args.styles,args.scenarios)
           if (c[3] not in ("driving","boosts") or c[0]==SEEDS[0])
           and not (c[3]=="driving" and c[2]=="coast")]
    started=time.monotonic()
    with tempfile.TemporaryDirectory(dir=work,prefix="bench-") as scratch:
        base=Path(scratch)
        for k in args.scenarios:setup(base/k,k)
        if args.verify:setup(base/"plain",None)
        def run_case(spec):
            seed,p,s,k=spec
            c=(p,s,k,seed)
            file=path(work,c)
            row=json.loads(file.read_text()) if file.is_file() else command(base/k,c)
            check(row,c)
            if args.verify and not SCENARIOS[k][2]:
                default=command(base/"plain",c)
                assert {a:b for a,b in row.items() if a!="lab"}==default,("Observer changed a race",c)
            if not file.is_file():
                tmp=file.with_suffix(".tmp")
                tmp.write_text(json.dumps(row,separators=(",",":")))
                tmp.replace(file)
            return c,row["finish"]
        with ThreadPoolExecutor(max_workers=args.jobs) as pool:
            for n,(c,finish) in enumerate(pool.map(run_case,cases),1):
                print(f"{n}/{len(cases)}  {time.monotonic()-started:.1f}s",*c,finish,flush=True)
    assert key==fingerprint(),"Source changed while sampling"
if __name__=="__main__":main()
