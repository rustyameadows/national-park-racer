"""Extend Hidden Valley scenery beyond the race corridor.

UTM coordinates match trees.py and rocks.py in geography. Crown candidates
come from NAIP vegetation peaks, detached stone from slope and convexity
in 3DEP. Species, silhouettes and exposed heights are interpretations.
"""

import struct
import sys
import zlib
from pathlib import Path

import numpy as np
from scipy.ndimage import gaussian_filter, maximum_filter
from scipy.spatial import cKDTree
from scipy.spatial.transform import Rotation

from footpaths import AREA, hidden_grid, root

west, north, span = AREA['JOTR']
scale = 1.62


def loop_index():
    packed = (root/'explore'/'JOTR_path.dat').read_bytes()
    data = zlib.decompress(packed[4:])
    n, _, _, _, boards = struct.unpack_from('<IfffI',data)
    path = np.frombuffer(data,'<f4',n*3,20+boards*8).reshape(-1,3)
    return cKDTree(path[::5,::2]/scale)


def growth(h, nd, rgb, slope, loop):
    rng = np.random.default_rng(74429)
    # Keep earlier hand-chosen specimens, and the same distribution
    # in the immediate foreground on the guided visit.
    old = np.fromfile(root/'forest.dat','<f4').reshape(-1,9)
    existing = cKDTree(old[:,:2]-[500.,2500.])
    green = gaussian_filter(nd,.94)
    red = rgb[:,:,0]
    contrast = np.clip((gaussian_filter(red,3.1)-red)/180.,0,.19)
    point = gaussian_filter(nd,.42)+.16*contrast
    tree = (green>.075)&(green==maximum_filter(green,5))
    bush = (point>.042)&(point==maximum_filter(point,5))
    z,x = np.nonzero((tree|bush)&(slope<.60))
    p = np.c_[x+west+.5,z+north+.5]
    keep = (loop.query(p)[0]>145.) & (existing.query(p)[0]>2.4)
    x,z,p = x[keep],z[keep],p[keep]
    coverage = gaussian_filter((nd>.063).astype('f'),2.51)
    used = np.zeros_like(tree)
    out = []
    for j in np.argsort(-(tree[z,x]+green[z,x]+.18*point[z,x])):
        a,b = z[j],x[j]
        if used[a,b]:continue
        area = coverage[a,b]
        if tree[a,b]:
            if area>.67 or slope[a,b]>.45:
                # Broad woody patches are modelled as low trees.
                tier = 9
                height = rng.uniform(1.32,2.09)+area*1.11
                width = height*rng.uniform(.89,1.32)
            else:
                tier = 2
                height = rng.uniform(.68,1.02)+.27*area
                width = height*rng.uniform(.79,1.21)
            gap = 3
        else:
            tier = 8
            height = rng.uniform(.53,1.11)+.10*area
            width = height*rng.uniform(1.2,1.94)
            gap = 2
        used[max(0,a-gap):a+gap+1,max(0,b-gap):b+gap+1] = True
        r,g,blue = rgb[a,b]
        warmth = np.clip(.38+.018*(r-blue-23.)+rng.uniform(-.30,.30),0.,1.)
        shade = np.clip(.94+(g-95.)*.0014+rng.uniform(-.087,.075),.81,1.)
        out.append([p[j,0]+500,p[j,1]+2500,h[a,b],height,width,
                    rng.uniform(0.,np.pi*2.),warmth,shade,tier])
    rows = np.array(out,'<f4')
    print('Additional roots per family', np.bincount(rows[:,8].astype(int)))
    rows.tofile(root/'explore'/'JOTR_scrub.dat')


def stone(h, nd, rgb, slope, loop):
    rng = np.random.default_rng(734225)
    previous = np.fromfile(root/'granite.dat','<f4').reshape(-1,16)
    existing = cKDTree(previous[:,[3,11]]/scale)
    dz,dx = np.gradient(gaussian_filter(h,1.))
    shoulder = h-gaussian_filter(h,5.6)
    edge = gaussian_filter(slope,1.61)
    tone = rgb[:,:,0]/255.
    score = .49*edge + .69*shoulder + .88*(tone-.53) - 2.*np.maximum(nd-.025,0.)
    face = gaussian_filter(score,.71)+rng.uniform(0.,.49,h.shape)
    pick = (maximum_filter(face,7)==face)&(edge>.15)&(edge<1.7)&(score>.23)
    z,x = np.nonzero(pick)
    p = np.c_[x+west+.5,z+north+.5]
    sel = (loop.query(p)[0]>135.) & (existing.query(p)[0]>2.9)
    z,x,p = z[sel],x[sel],p[sel]
    n = len(z)
    breadth = rng.uniform(.42,1.34,n)*np.clip(.49+shoulder[z,x],.6,1.62)
    up = breadth*rng.uniform(.71,1.19,n)
    axes = np.c_[breadth,up,breadth*rng.uniform(.65,1.1,n)]
    yaw = np.arctan2(dz[z,x],dx[z,x])+rng.normal(0.,.32,n)
    pose = np.c_[yaw,rng.uniform(-.18,.18,n),rng.uniform(-.22,.22,n)]
    transform = Rotation.from_euler('yxz',pose).as_matrix()*axes[:,None,:]
    # Ground.fit_granite seats each stone again on the displayed triangle.
    center = np.c_[p[:,0],h[z,x]-1270.-up*.52,p[:,1]]
    transform = np.concatenate([transform,center[:,:,None]],axis=2).reshape(-1,12)
    tint = np.clip(.5+.42*(tone[z,x]-.55)+rng.normal(.0,.09,n),.18,.95)
    rows = np.c_[transform*scale,tint,rng.random(n),rng.random(n),np.full(n,142.)]
    print('Extra joint faces',n)
    rows.astype('<f4').tofile(root/'explore'/'JOTR_faces.dat')


def build(ortho):
    h = hidden_grid(ortho.parent/'dem')[2048+north:2048+north+span,2048+west:2048+west+span]
    window = np.s_[2500+north:2500+north+span,500+west:500+west+span]
    rgb = np.load(ortho/'rgb.npy', mmap_mode='r')[window].astype('f')
    nd = np.load(ortho/'ndvi.npy', mmap_mode='r')[window].astype('f')
    slope = np.hypot(*np.gradient(h))
    loop = loop_index()
    growth(h,nd,rgb,slope,loop)
    stone(h,nd,rgb,slope,loop)


if __name__=='__main__':
    build(Path(sys.argv[1]))
