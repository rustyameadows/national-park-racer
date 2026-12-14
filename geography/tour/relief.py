"""Terrain lighting and far fir crowns for PARKBOUND. Run after make.py.
Uses NumPy alone. Distances are survey metres in X east, Z south.
Static field includes far crown shadows and excludes the racing corridor.
"""
from pathlib import Path
import struct
import zlib
import json
import numpy as np

ROOT = Path(__file__).resolve().parents[2]
MOUNTAINS = {'YOSE': (2660, 29), 'ROMO': (3460, 18),
             'MORA': (1940, 24), 'LAVO': (2520, 24)}


def smooth(x):
    t = np.clip(x, 0, 1)
    return t*t*(3-2*t)


def lookup(field, x, z, step):
    u = np.clip(x/step + (field.shape[1]-1)*.5, 0, field.shape[1]-1.001)
    v = np.clip(z/step + (field.shape[0]-1)*.5, 0, field.shape[0]-1.001)
    i, j = u.astype('i'), v.astype('i')
    fu, fv = (u-i).astype('f'), (v-j).astype('f')
    a = field[j, i]*(1-fu) + field[j, i+1]*fu
    b = field[j+1, i]*(1-fu) + field[j+1, i+1]*fu
    return a*(1-fv)+b*fv


def field(h, step, sun):
    """Solar visibility, sky visibility, and convexity in three footprint scales."""
    # Edge extension avoids ghosts across opposite sides of the watershed.
    def sample(dx, dz):
        i = np.clip(np.arange(h.shape[1]) + dx, 0, h.shape[1]-1)
        j = np.clip(np.arange(h.shape[0]) + dz, 0, h.shape[0]-1)
        return h[j[:, None], i[None, :]]
    trend, alt, across = sun
    occlusion = np.zeros_like(h)
    for q in np.unique(np.rint(np.geomspace(3, h.shape[1]*.55, 49)).astype(int)):
        dx = round(q*trend)
        z = q*across
        dz = int(np.floor(z))
        target = sample(dx, dz)*(1-(z-dz))+sample(dx, dz+1)*(z-dz)
        # Soft visibility cones keep small depth errors from ringing.
        blocked = (target-h-q*step*alt) / (step*(.48 + .025*q))
        np.maximum(occlusion, smooth(.5+.5*blocked), out=occlusion)
    shelter = np.zeros_like(h)
    ridge = np.zeros_like(h)
    for dx, dz in [(1,0),(1,1),(0,1),(-1,1),(-1,0),(-1,-1),(0,-1),(1,-1)]:
        horizon = np.zeros_like(h)
        for q in [1, 3, 7, 13, 29, 64, 128, 270]:
            slope = (sample(dx*q,dz*q)-h) / (step*q*np.hypot(dx,dz))
            np.maximum(horizon, slope, out=horizon)
            if q in (3, 7, 29):
                ridge -= np.clip(slope,-1.65,1.65)/24
        shelter += np.arctan(horizon)/(4*np.pi)
    return np.stack([1-occlusion, 1-shelter, np.clip(.5+ridge,0,1)],axis=-1)


def forest(code, base, light, datum):
    """Triangular spruces at stable barycentric points on the actual DEM mesh.
    These tiny silhouettes extend the near-forest models out to the skyline.
    """
    rng = np.random.default_rng(314159+sum(map(ord,code)))
    ceiling, maxheight = MOUNTAINS[code]
    dtype = [('step','<i4'), ('p','<f4',(35,35,3)),
             ('n','<f4',(35,35,3)), ('c','<f4',(35,35,4))]
    terrain=np.frombuffer(zlib.decompress((base/'terrain.dat').read_bytes()[4:]),dtype)
    crowns=[]
    for step in (4,8,16,32,64):
        blocks=terrain['p'][terrain['step']==step]
        # Heights of 3 corners determine an exact point within a mesh face.
        n=len(blocks)*round((step*32)**2 / (125 if step<=8 else 264 if step<=16 else 640))
        tile=rng.integers(len(blocks),size=n)
        i,j=rng.integers(1,33,size=(2,n))
        u,v=rng.random((2,n,1))
        flip=(u+v>1)[:,0]
        i[flip]+=1
        j[flip]+=1
        d=np.where(flip,-1,1)
        a=blocks[tile,i,j]
        b=blocks[tile,i,j+d]-a
        c=blocks[tile,i+d,j]-a
        pos=(a + np.where(flip[:,None],1-u,u)*b + np.where(flip[:,None],1-v,v)*c)/1.65
        x,h,z=pos.T
        radius=np.hypot(x,z)
        gradient=np.hypot(b[:,1],c[:,1])/(step*1.65)
        # Never seed crowns on the open meadow or sheer cliff faces.
        eligible=(radius>480)&(radius<4680)&(h+datum<ceiling+70)&(gradient<1.19)
        if code=='YOSE':
            eligible &= (h > 28) | (radius>1080)
        if code=='LAVO':
            eligible &= h>1.6
        if code=='MORA':
            eligible &= radius>690
        pos=pos[eligible]
        x,h,z=pos.T
        index=np.rint(pos[:,[2,0]]/10+479.5).astype(int)
        lit, sky, crest=light[index[:,0],index[:,1]].T
        # Seed irregular colonies aligned with slope breaks and ravines.
        pattern=(np.cos(.017*x+.008*z)+np.sin(.025*z+.018*x)+np.cos(.047*x-.021*z))*0.115
        density=smooth((ceiling+50-datum-h)/240)*smooth((1.19-gradient[eligible])/.56)
        density*=smooth((radius[eligible]-480)/265)*smooth((4680-radius[eligible])/790)
        density*=np.clip(.61+pattern*1.48+(.51-crest)*.68,.025,1.)
        density*=1.-.67*smooth((radius[eligible]-1400)/1830)
        ok=rng.uniform(size=len(x))<density
        pos=pos[ok]
        lightness=sky[ok]*(.52+.48*lit[ok])*rng.uniform(.60,1.15,len(pos))
        height=maxheight*rng.uniform(.47,1.14,len(pos))
        if len(pos):
            crowns.append(np.column_stack([pos,height,lightness,rng.random(len(pos))]))
    rows=np.concatenate(crowns)
    rng.shuffle(rows)
    rows=rows[:49000]
    x,h,z,y,shade,hue=rows.T
    # Distant stands don't enter the dynamic shadow pass. Approximate the
    # canopy and its west-lit ground shadow on the same 10 m survey grid.
    for f, weight in [(0.,.29),(.33,.31),(.71,.47),(1.,.75)]:
        i=np.rint((x+y*f*.87/.75)/10+479.5).astype(int)
        j=np.rint((z-y*f*.20/.75)/10+479.5).astype(int)
        np.minimum.at(light[:,:,0],(j,i),weight)
        np.minimum.at(light[:,:,1],(j,i),.55+.39*weight)
    # Sector groups can be frustum-culled. Store just one transform per tree.
    angular=((np.arctan2(x,z)+np.pi)*(12/(2*np.pi))).astype(int)%12
    out=bytearray()
    for sec in range(12):
        sel=angular==sec
        n=int(sel.sum())
        out+=struct.pack('<I',n)
        m=np.zeros((n,16),'<f4')
        m[:,[3,7,11]]=np.rint(rows[sel,:3]*1.65*4)*.25
        # Instance buffer read by Godot MultiMesh. RGB = hue, light, width.
        m[:,0]=m[:,5]=m[:,10]=np.rint(y[sel]*1.65*2)*.5
        m[:,12]=np.rint(hue[sel]*36)/36.
        m[:,13]=np.rint(shade[sel]*32)/32.
        m[:,14]=rng.integers(0,21,n)/20.
        m[:,15]=1.
        out+=m.tobytes()
    return out, len(rows)


def bake(code):
    extra=b''
    count=0
    if code=='JOTR':
        base=ROOT/'lighting'
        h=np.fromfile(ROOT/'elevation.dat','<f4').reshape(1200,1200)
        pixels=field(h,1,(-.92,.245,.18))
    elif code=='BRCA':
        base=ROOT/'bryce'
        h=np.fromfile(base/'elevation.dat','<f4').reshape(1500,1300)
        pixels=field(h,1,(1,.49,-.24))
    else:
        base=ROOT/'atlas'/code
        data=ROOT/'geography/tour/terrain'/code
        datum=json.loads((base/'profile.dat').read_text())['datum']
        dem,far=[np.load(data/f) for f in ('dem.npy','far.npy')]
        z,x=np.mgrid[-4795:4800:10,-4795:4800:10].astype('f')
        w=smooth((np.maximum(abs(x),abs(z))-1080.)/240)
        h=lookup(dem,x,z,2)*(1-w)+lookup(far,x,z,40)*w
        pixels=field(h,10,(-.87,.75,.20))
        extra,count=forest(code,base,pixels,datum)
    height,width=pixels.shape[:2]
    raw=np.rint(np.clip(pixels,0,1)*63)*4
    src=struct.pack('<II',width,height)+raw.astype('u1').tobytes()+extra
    out=struct.pack('<I',len(src))+zlib.compress(src,6)
    (base/('valley.dat' if code=='JOTR' else 'relief.dat')).write_bytes(out)
    print(code,count,'crowns',len(out),'bytes',flush=True)


if __name__=='__main__':
    import sys
    for park in sys.argv[1:] or [*MOUNTAINS,'BRCA','JOTR']:
        bake(park)
