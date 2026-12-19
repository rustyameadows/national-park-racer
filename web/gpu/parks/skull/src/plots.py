"""Layout notes, cross-referenced against the campground cultural landscape inventory.
A pin is the approximate location of a campsite, not the location of its table or the road edge."""
from pathlib import Path
import numpy as np
def art():
 for line in Path('art/camp.map').read_text().splitlines():
  line=line.split('#')[0].split()
  if not line:continue
  title=line[0]
  u,v,a,*deltas=map(float,line[1:])
  p=np.array([(u-177.12)/1.2274 - 820.,(v-105.57)/1.2274 +300])
  yield title,p+np.array(deltas or [0.,0.]),a,p
