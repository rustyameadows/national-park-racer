"""Layout notes, cross-referenced against the campground cultural landscape inventory.
A pin is the approximate location of a campsite, not the location of its table or the road edge."""
from pathlib import Path
import numpy as np
def art():
 source=Path(__file__).resolve().parent.parent/'art/camp.map'
 for line in source.read_text().splitlines():
  line=line.split('#')[0].split()
  if not line:continue
  title=line[0]
  u,v,a,*deltas=map(float,line[1:])
  p=np.array([(u-177.12)/1.2274 - 820.,(v-105.57)/1.2274 +300])
  yield title,p+np.array(deltas or [0.,0.]),a,p

def markers():
 # Small enough for the regional map. The atlas never pages in the
 # landmark mesh or its lighting to read a site number.
 return [[n,round(float(p[0])+10320,2),round(float(p[1])+1800,2)] for n,p,_,_ in art() if n.isdigit()]
