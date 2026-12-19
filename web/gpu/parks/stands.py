"""Extract the strength and texture of canopy and outcrop signatures.

These are approximate habitat guides. The masks describe cover at sample
locations, not individual tree surveys. Preserve surveyed water and grades.
"""
from pathlib import Path
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter, uniform_filter, maximum_filter, minimum_filter, map_coordinates
import sys
from orthos import coords,kiosks,ROOT,coverage
from basin import parks,layout,source,local,polygons
sys.path.insert(0,str(Path(__file__).resolve().parent.parent/'build'))
from blocks import store,save

def read(k,level):
    files=coverage(k,level)
    x0=min(i for i,j in files);y0=min(j for i,j in files)
    w=max(i for i,j in files)-x0+1;h=max(j for i,j in files)-y0+1
    if level==16:return files
    mosaic=np.zeros((h*256,w*256,3),'u1')
    for i,j in files:
        data=pixels(level,i,j)
        u=(i-x0)*256;v=(j-y0)*256
        mosaic[v:v+256,u:u+256]=data
    return mosaic,x0,y0

def pixels(level,i,j):
    p=ROOT/str(level)/f'{i}-{j}.jpg'
    with Image.open(p) as m:
        mat=np.asarray(m)
        a=mat[:,:,:3]
        if mat.shape[2]>3:a=np.where(mat[:,:,3:]>127,a,0)
    return a

def detail(k,stop):
    # Two-metre numeric working grid. Adjacent measurements keep each
    # side of a valley opening or point of rock in its original position.
    x,z=round(stop['x']),round(stop['z'])
    a=np.arange(-336,338,2,dtype='d')
    u,v=coords(k,*np.meshgrid(x+a,z+a),16)
    i,j=int(u[168,168]),int(v[168,168])
    data=np.vstack([np.hstack([pixels(16,o,p)for o in range(i-1,i+2)])for p in range(j-1,j+2)])
    ij=((v-j+1)*256-.5,(u-i+1)*256-.5)
    r,g,b=[map_coordinates(t.astype('f'),ij,order=1,mode='nearest') for t in data.transpose(2,0,1)]
    y=.25*r+.55*g+.20*b
    bright=uniform_filter(y,13)
    dev=np.sqrt(np.maximum(.0,uniform_filter(y*y,9)-uniform_filter(y,9)**2))
    if k=='JOTR':
        # Compact dark signatures identify brush, light patches with strong
        # relief identify jointed granite. Shadow alone is inconclusive.
        seats=gaussian_filter((bright-y),.66)
        tops=(seats==maximum_filter(seats,3))&(seats>8)&(y>12)
        rock=np.clip(.5*(dev-19)/23+.5*(bright-115)/76,0,1)
        marks=np.clip(.63+(bright-y)/60-(bright-127)*.0025-1.03*rock,0,1)
        strength=np.clip(.25+(bright-y)/105,0,1)
        cover=np.clip(.37+(dev-14)/31,.0,1.)
    else:
        # Sunlit peaks inside the forest class, with openings withheld.
        leaf=np.clip((2*g-r-b+6)*.041,0.,1.)
        shade=np.clip((150.-bright)/94.,0.,1.)
        cover=gaussian_filter(leaf*.61+shade*.52,1.63)
        marks=np.clip(cover,.0,1.)
        rock=np.clip((bright-128.)/65.+.18*dev/34.,.0,1.)
        interest=gaussian_filter(g-r*.19-b*.14+leaf*21.,.92)
        tops=(interest==maximum_filter(interest,5))&(marks>.48)&(g>b*1.01)&(y>27)
        strength=np.clip(.34+(y-bright)/95+leaf*.26,.0,1.)
    zc,xc=np.nonzero(tops & (marks>.315))
    centers=np.column_stack([xc,zc,np.rint(strength[zc,xc]*255)]).astype('<u2')
    mask=np.rint(np.stack([marks,rock],axis=2).clip(0,1)*255).astype('u1')
    return dict(x=x,z=z,name=stop['name'],samples=store(mask.reshape(-1,2)),centers=store(centers))

def waterlines(key):
    """Short integer delta streams for each closed NHD water polygon.

    Use full precision near shore. Keep disconnected islands and interior
    holes. The book of banks is lazy like the tree and stone kit.
    """
    if key=='JOTR':return None
    edges=[]
    for layer in ('layer12','layer9'):
        for item in source(key,layer):
            if item['properties']['FTYPE'] not in (460,390):continue
            for poly in polygons(item['geometry']):
                for j,r in enumerate(poly):
                    p=np.rint(local(key,r)*10.).astype('i')
                    if len(p)<3:continue
                    if np.any(p[0]!=p[-1]):p=np.vstack([p,p[0]])
                    t=np.diff(p,axis=0,prepend=np.zeros((1,2),'i'))
                    edges.append(np.vstack([[[int(j>0),len(t)],[0,0]],t]).astype('<i4'))
    return store(np.vstack(edges))

def regional(k):
    src,x0,y0=read(k,13)
    x,z,w,h=layout(k)
    shape=(h//16+1,w//16+1)
    output=np.lib.format.open_memmap(Path('bake',f'stands-{k}.npy'),'w+','u1',shape=shape)
    for j in range(0,shape[0],128):
        # A shared 16 m grid matches across tile seams. Do not interpolate
        # between water and bare soil when estimating likely coast cover.
        l=max(0,j-3);m=min(shape[0],j+128+3)
        u,v=coords(k,*np.meshgrid(x+16.*np.arange(shape[1]),z+16.*np.arange(l,m)),13)
        q=[(v-y0)*256-.5,(u-x0)*256-.5]
        r,g,b=[map_coordinates(chan,q,order=1,mode='nearest').astype('f') for chan in src.transpose(2,0,1)]
        brightness=r*.308+g*.519+b*.173
        if k=='JOTR':
            # Range of values within a small window reads as shadowed
            # joints, open scrub or an unbroken sandy expanse.
            spread=maximum_filter(brightness,3)-minimum_filter(brightness,3)
            vegetation=np.clip(.8-(brightness-77)/111.,0,1)
            rock=np.clip((spread-28)*.011+.0063*(brightness-115.),0,1)
        else:
            vegetation=np.clip(.0163*(2*g-r-b)+.66*(149.-brightness)/121.,0,1)
            rock=np.clip((brightness-118.)/91.,0,1)
        result=np.where(brightness>0,np.rint(vegetation*15)+np.rint(rock*15)*16,8)
        output[j:j+128]=result[j-l:min(j+128,shape[0])-l]
    output.flush()
    print(k,'density lattice',output.shape,flush=True)
if __name__=='__main__':
    for code in sys.argv[1:] or parks:
        points=[detail(code,stop)for stop in kiosks(code) if stop['i'] and stop.get('mode')!='skull']
        save(code+'-stands',dict(version=1,code=code,sites=points,banks=waterlines(code)))
        print(code,'stops',len(points),sum(p['centers']['size']//6 for p in points),'canopy and shrub signatures',flush=True)
        regional(code)
