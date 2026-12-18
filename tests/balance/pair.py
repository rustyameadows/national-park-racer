"""Supplement the regular tests with a two-rival change in isolated copies."""
import sample
import sys
from pathlib import Path

LEAD = ("pilots.gd","_plan(r,i,level,who,STYLE[who])",
        "if not local and level==1 and i in [3,5]:level=2\n\t\t\t_plan(r,i,level,who,STYLE[who])")
# The planning level controls lines, risk, reactions, drift, gas and item timing.
# Race difficulty stays 1, retaining the Rally-wide first-boost and pacing checks.
def enable():
    sample.SCENARIOS["pair"]=(1,"standard",[LEAD])

def stamp():
    return sample.digest([Path(__file__)])

if __name__=="__main__":
    enable()
    folder=Path(sys.argv[1])
    stampfile=folder/"pair.sha256"
    if stampfile.is_file() and stampfile.read_text()!=stamp():
        raise RuntimeError("Pair test changed. Start in a clean sample directory.")
    folder.mkdir(parents=True,exist_ok=True)
    stampfile.write_text(stamp())
    sys.argv.extend(["--scenarios","pair"])
    sample.main()
