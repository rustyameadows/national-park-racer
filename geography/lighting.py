import numpy as np
import os
os.chdir(os.path.dirname(os.path.abspath(__file__)))
# Eight rays toward the upper hemisphere, plus a longer scan toward the dawn.
H=np.load("dem/hidden.npy")
sky=np.zeros_like(H)
for x,z in [(1,0),(0,1),(-1,0),(0,-1),(1,1),(-1,-1),(1,-1),(-1,1)]:
 slope=np.zeros_like(H)
 for r in [3,7,14,26,47,82,125]:
  slope=np.maximum(slope,(np.roll(H,(-z*r,-x*r),axis=(0,1))-H)/(r*np.sqrt(x*x+z*z)))
 sky+=np.arctan(slope).astype('f')/12.566
np.save("sky.npy",np.clip(sky*1.65,0,1).astype('f'))
