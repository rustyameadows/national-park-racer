"""Create a portable, data-only single-page lab. No web backend or gameplay changes."""
import argparse
from base64 import b64encode
import gzip
import html
import json
import re
import shutil
import subprocess
import tempfile
from pathlib import Path
import sample

HERE, ROOT=sample.HERE,sample.ROOT

def js(data):
    return json.dumps(data,ensure_ascii=False,separators=(",",":")).replace("<","\\u003c")

def encode(data):
    return b64encode(data).decode("ascii")

def uri(file,kind):
    return "data:"+kind+";base64,"+encode(file.read_bytes())

def bench():
    with tempfile.TemporaryDirectory(prefix="pb-bench-") as temp:
        project=Path(temp)/"engine"
        sample.setup(project,None)
        shutil.copyfile(HERE/"bench.gd.in",project/"bench.gd")
        shutil.copyfile(ROOT/"trail_badges.gd",project/"trail_badges.gd")
        proc=subprocess.run([sample.GODOT,"--headless","--single-threaded-scene","--path",str(project),
                             "--script","res://bench.gd"],capture_output=True,text=True,timeout=60)
        if proc.returncode or "ERROR" in proc.stderr:raise RuntimeError(proc.stderr[:1600])
        value=json.loads(proc.stdout.split("BENCH ")[1].splitlines()[0])
        assert len(value["pins"])==7 and len(value["karts"])==12
        for k in value["karts"]:
            a,b,c=k["runs"]
            assert len(a["trace"])==321 and len(a["shifts"])==5
            assert a["trace"][:201]==b["trace"][:201]==c["trace"][:201]
            assert b["trace"][220]>a["trace"][220]>c["trace"][220]
            assert a["travel"][:201]==b["travel"][:201]==c["travel"][:201]
            assert b["travel"][-1]>a["travel"][-1]>c["travel"][-1]
        for i,pin in enumerate(value["pins"]):
            value["pins"][i]="data:image/svg+xml;base64,"+encode(pin.encode())
        return value

def race_data(work,parks,seeds,scenarios):
    if (work/"source.sha256").read_text()!=sample.fingerprint():
        raise RuntimeError("Sample data belongs to different code. Re-run sample.py.")
    results,series={},{}
    for p in parks:
        for s in sample.STYLES:
            for k in scenarios:
                if k=="driving" and s=="coast":continue
                for seed in (seeds[:1] if k in ("boosts","driving") else seeds):
                    case=p,s,k,seed
                    r=json.loads(sample.path(work,case).read_text())
                    sample.check(r,case)
                    rec=r["lab"]
                    last=rec["trail"][-1]
                    token=f"{p}.{s}.{k}.{seed}"
                    results[token]={
                       "finish":r["finish"],"flag":rec["flag"],"gap":last[1]/10,"n":rec["count"],
                       "close":rec["close"],"alone":rec["long"],"pressure":rec["pressure"],
                       "winner":rec["winner"],"seats":rec["seats"],"leads":rec["leadIns"],
                    }
                    # Transpose before compression. Decode only the displayed
                    # races, so even the offline page can switch pairs quickly.
                    streams=list(zip(*rec["trail"]))
                    payload=js([streams,rec["moments"]]).encode()
                    series[token]=encode(gzip.compress(payload,compresslevel=5,mtime=0))
    return results,series

def build(work,art,dest,parks,seeds,scenarios):
    assert art.is_dir()
    meta=bench()
    meta["parks"]=sorted([x for x in meta["parks"] if x["code"] in parks],key=lambda x:parks.index(x["code"]))
    meta["seeds"]=seeds
    meta["styles"]=sample.STYLES
    meta["scenarios"]=scenarios
    meta["source"]=subprocess.check_output(["git","log","-1","--format=%h","--",*sample.CODE,*sample.DATA],cwd=ROOT,text=True).strip()
    meta["engine"]=subprocess.check_output([sample.GODOT,"--version"],text=True).split(".stable")[0].strip()
    script=(ROOT/"web/ui/play.js").read_text()
    for key in ("crew","species","handling"):
        meta[key]=re.findall("'([^']+)'",re.search(r"const "+key+r"=\[(.*?)\];",script)[1])
        assert len(meta[key])==len(meta["karts"])
    for f in ("face","kart"):
        meta[f]=[uri(art/f"{f}_{j}.webp","image/webp") for j in range(12)]
    meta["thumb"]={code:uri(art/f"{code}-thumb.webp","image/webp") for code in parks}
    meta["crest"]=uri(ROOT/"web/ui/art/crest.svg","image/svg+xml")
    totals,traces=race_data(work,parks,seeds,scenarios)
    css=(HERE/"style.css").read_text()
    for font in ("Black","HeavyItalic"):
        css=css.replace("@"+font+"@",uri(ROOT/f"Lato-{font}.ttf","font/ttf"))
    static={
        "CSS":css,
        "LICENSE":html.escape((ROOT/"Lato-licence.txt").read_text()),
        "CREST":meta["crest"],"META":js(meta),"RESULTS":js(totals),"TRACES":js(traces),
        "CODE":"\n".join((HERE/f).read_text() for f in ("math.js","app.js","gap.js","decision.js","ai.js","boost.js","items.js","kart.js","start.js")),
    }
    out=(HERE/"page.html").read_text()
    for k,v in static.items():
        tag="@@"+k+"@@"
        assert tag in out
        out=out.replace(tag,v)
    assert not re.search(r"@@[A-Z]{2,}@@",out)
    dest.parent.mkdir(parents=True,exist_ok=True)
    tmp=dest.with_suffix(".writing")
    tmp.write_text(out)
    tmp.replace(dest)
    print(f"{len(totals)} simulated races, {len(parks)} courses, {dest.stat().st_size:,} bytes in {dest}")

if __name__=="__main__":
    ap=argparse.ArgumentParser(description=__doc__)
    ap.add_argument("work",type=Path)
    ap.add_argument("art",type=Path,help="Path to an existing PARKBOUND web build's art directory")
    ap.add_argument("output",type=Path)
    ap.add_argument("--seeds",type=int,default=4,choices=range(1,len(sample.SEEDS)+1))
    ap.add_argument("--parks",nargs="+",default=sample.PARKS,choices=sample.PARKS)
    args=ap.parse_args()
    import pair,pace95,pace98,lift
    for addon in (pair,pace95,pace98,lift):
        marker=args.work/(addon.__name__+".sha256")
        if marker.is_file():
            if marker.read_text()!=addon.stamp():
                raise RuntimeError("Experimental data belongs to an older test")
            addon.enable()
    build(args.work,args.art,args.output,args.parks,sample.SEEDS[:args.seeds],list(sample.SCENARIOS))
