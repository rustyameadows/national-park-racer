"""Test the upper pace setting for the Rally front pair without changing their line."""
from pathlib import Path
import sys
import sample

def enable():
    sample.SCENARIOS["pace98"]=(1,"standard",[("pilots.gd","var pace:=.89 if i in","var pace:=.98 if i in")])

def stamp():return sample.digest([Path(__file__)])

if __name__=="__main__":
    enable()
    folder=Path(sys.argv[1])
    folder.mkdir(parents=True,exist_ok=True)
    marker=folder/"pace98.sha256"
    if marker.exists() and marker.read_text()!=stamp():
        raise RuntimeError("Pace experiment changed. Run in a new directory.")
    marker.write_text(stamp())
    sys.argv.extend(["--scenarios","pace98"])
    sample.main()
