"""Cross-check browser math against real GDScript in a temporary project."""
import json
import os
import shutil
import subprocess
import tempfile
from pathlib import Path
from sample import HERE, GODOT, setup, change
from build import bench

def main():
    with tempfile.TemporaryDirectory(prefix="pb-verify-") as tmp:
        project=Path(tmp)/"engine"
        setup(project,None)
        shutil.copyfile(HERE/"verify.gd.in",project/"verify.gd")
        # Observe the exact weights fed to the random chooser. Always
        # compute them when Aurora isn't guaranteed. Never change the odds.
        change(project,"items.gd","func _draw(","var measured:=[]\nfunc _draw(")
        change(project,"items.gd","if odds<=.0 or (odds<1. and roll>=odds):",
               "measured=[.0,.0,.0,.0,.0,odds,.0]\n\tif odds<1.:")
        change(project,"items.gd","result=_random[i].rand_weighted(weights)",
               "var total:=.0\n\t\tfor w in weights:total+=w\n\t\tfor idx in 7:\n\t\t\tif idx!=AURORA:measured[idx]=(1.-odds)*weights[idx]/total\n\t\tresult=_random[i].rand_weighted(weights)")
        proc=subprocess.run([GODOT,"--headless","--path",str(project),"--script","res://verify.gd"],
                            text=True,capture_output=True,timeout=60)
        if proc.returncode or "ERROR" in proc.stderr:raise RuntimeError(proc.stderr[:2000])
        proof=proc.stdout.split("CHECK ")[1].splitlines()[0]
        js=Path(tmp)/"compare.cjs"
        js.write_text("const META="+json.dumps(bench())+"\n"+(HERE/"math.js").read_text()+"\nconst cases="+proof+"\n"+r"""
const check=require("node:assert/strict")
const report={drift:0,item:0,meter:0,pilot:0}
for(const row of cases) {
 const [tag,a,b,c,d,e]=row
 report[tag]++
 if(tag==='drift'){
  const result=driftTrial(a,b,c)
  check.equal(result.stage,d,JSON.stringify(row))
  check.ok(Math.abs(result.pending-e)<1e-6,JSON.stringify(row))
 } else if(tag==='pilot'){
  const decision=shouldBoost(a)
  check.equal(decision.ok,b,JSON.stringify([a,b,decision]))
 } else if(tag==='item'){
  const values=odds(a)
  check.ok(Math.abs(sum(values.p)-1)<1e-8)
  values.p.forEach((x,i)=>check.ok(Math.abs(x-b[i])<1e-6,JSON.stringify([row,values])))
  check.ok(Math.abs(values.run-c)<1e-6,JSON.stringify([row,values]))
 } else {
  const {times}=fillTimes({gas:a,mode:b,behind:c,gate:.999,first:5.5})
  check.deepEqual(times.map(t=>Math.round(t*60)).filter(t=>t<=2100),d,JSON.stringify(row))
 }
}
console.log('Godot parity',report)
""")
        subprocess.run([os.getenv("NODE","node"),str(js)],check=True)
if __name__=="__main__":main()
