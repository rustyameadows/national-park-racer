"""Detailed 3DEP survey insets, keyed to each park's local UTM coordinates.
Usage: python3 prospect.py --capture /some/scratch/directory
The landforms beyond the park are background terrain only.
"""
from pathlib import Path
import gzip
import numpy as np

HERE=Path(__file__).resolve().parent
# name, first sample, grid interval, grid dimension, vertical precision
LAYERS=[
    ('lookout',-1656.5,9559.5,1,490,490,16),
    ('garden',22258.5,9515.5,1,460,460,32),
    ('twin',13443.5,2225.5,1,1270,1270,16),
    ('skyline',-90112,-57344,128,1345,1281,1),
]

UTM={'JOTR':(26911,576500,3764100),'YOSE':(32611,271680,4180720),'OLYM':(32610,430240,5301520)}
SURVEYS={
    'JOTR':LAYERS,
    'YOSE':[('tioga',29582.5,-17799.5,1,488,488,8),
            ('glacier',1005.5,1325.5,1,890,890,8),
            ('mariposa',-2782.5,25890.5,1,1580,1580,8)],
    'OLYM':[('solduc',7328.5,-10653.5,1,1420,1420,16),
            ('mora',-51851.5,-7859.5,1,920,920,64),
            ('rialto',-53055.5,-7639.5,1,780,780,64),
            ('hillsummit',29630.5,-14099.5,1,1320,1320,8),
            ('hillrise',30255.5,-13114.5,1,1350,1350,8),
            ('hurricane',31440.5,-12619.5,1,1420,1420,8),
            ('ridgecenter',32322.5,-12057.5,1,876,876,8),
            ('strait',-48128,-102400,128,1233,1345,1)]
}

def request(x,z,step,w,h,code='JOTR'):
    from urllib.parse import urlencode
    zone,east,north=UTM[code]
    left,top=east+x-step*.5,north-z+step*.5
    extent=','.join('%.1f'%v for v in [left,top-h*step,left+w*step,top])
    base='https://elevation.nationalmap.gov/arcgis/rest/services/3DEPElevation/ImageServer/exportImage?'
    return base+urlencode(dict(bbox=extent,bboxSR=zone,imageSR=zone,size=f'{w},{h}',
                            format='tiff',pixelType='F32',renderingRule='{"rasterFunction":"None"}',
                            interpolation='RSP_BilinearInterpolation',f='image'))

def capture(scratch,code='JOTR'):
    _,east,north=UTM[code]
    from relief import Tiff
    from urllib.request import urlopen,Request
    scratch.mkdir(parents=True,exist_ok=True)
    (HERE/'keys').mkdir(exist_ok=True)
    for name,x,z,step,w,h,precision in SURVEYS[code]:
        source=scratch/(name+'.tif')
        url=request(x,z,step,w,h,code)
        if not source.exists():
            print(url,flush=True)
            with urlopen(Request(url,headers={'User-Agent':'Parkbound geographic reference'}),timeout=90) as r:
                data=r.read()
            if data[:2] not in (b'II',b'MM'):raise ValueError(data[:120])
            source.write_bytes(data)
        t=Tiff(str(source))
        print(name,t.gt,t.w,t.h)
        assert (t.w,t.h)==(w,h)
        assert abs(t.gt[0]+t.gt[1]*.5-east-x)<.05 and abs(t.gt[3]+t.gt[5]*.5-north+z)<.05
        dem=t.read(0,0,w,h)
        print(name,np.nanmin(dem),np.nanmax(dem),np.isnan(dem).sum())
        if name=='strait':
            # The national elevation service masks the ocean at this
            # resolution. Verify the coastline against WorldCover when
            # updating the inset. Reserve zero for open water.
            assert .26 < np.mean(np.isnan(dem)) < .31
            dem=np.where(np.isnan(dem),0,np.maximum(1,dem))
        assert np.isfinite(dem).all()
        assert np.max(np.abs(dem))*precision<32767
        q=np.rint(dem*precision).astype('<i2')
        q[:,1:]-=q[:,:-1]
        data=gzip.compress(q.tobytes(),compresslevel=9,mtime=0)
        (HERE/'keys'/(name+'.gz')).write_bytes(data)
        print(name,len(data))

def farmland(path):
    """Aggregate ESA WorldCover 2021 for the distant valley below Keys View.
    The two channels store coverage of developed land and green fields. No
    city roads, buildings or other navigable surfaces are added to the game.
    """
    from relief import Projection,Tiff,bulk
    dem=Tiff(str(path/'ESA_WorldCover_10m_2021_v200_N33W117_Map.tif'))
    pr=Projection(26911)
    # 12 x 12 class samples per 128 m cell in the panorama.
    u=-45056+576500+(np.arange(6144)+.5)*128/12
    v=3764100-7168-(np.arange(6144)+.5)*128/12
    data=np.empty((512,512,2),'u1')
    for j in range(0,512,16):
        x,z=np.meshgrid(u,v[j*12:(j+16)*12])
        n=bulk(pr.ctx,-1,x.ctypes.data,8,x.size,z.ctypes.data,8,z.size,None,0,0,None,0,0)
        assert n==x.size
        i0=np.floor((x-dem.gt[0])/dem.gt[1]).astype('i')
        j0=np.floor((z-dem.gt[3])/dem.gt[5]).astype('i')
        a,b=int(i0.min()),int(j0.min())
        q=dem.read(a,b,int(i0.max())-a+1,int(j0.max())-b+1)[j0-b,i0-a]
        for i,s in enumerate((q==50,(q==40)|(q==10))):
            amount=s.reshape(16,12,512,12).mean((1,3))
            data[j:j+16,:,i]=np.rint(amount*31)*255./31
    print('WorldCover',np.count_nonzero(data[:,:,0]),np.count_nonzero(data[:,:,1]))
    (HERE/'keys'/'valley.gz').write_bytes(gzip.compress(data.tobytes(),compresslevel=9,mtime=0))

def layers(store,code='JOTR'):
    tables=[]
    for name,x,z,step,w,h,precision in SURVEYS[code]:
        buf=gzip.decompress((HERE/'keys'/(name+'.gz')).read_bytes())
        q=np.frombuffer(buf,'<i2')
        assert len(q)==h*w
        valley=name=='lookout'
        if valley:
            extra=gzip.decompress((HERE/'keys'/'valley.gz').read_bytes())
            assert len(extra)==512*512*2
            q=np.concatenate((q,np.frombuffer(extra,'<i2')))
        tables.append(dict(name=name,x=x,z=z,step=step,width=w,height=h,precision=precision,valley=valley,files=store(q)))
    return tables

if __name__=='__main__':
    import sys
    assert sys.argv[1]=='--capture'
    key=sys.argv[3] if len(sys.argv)>3 else 'JOTR'
    capture(Path(sys.argv[2]),key)
    if key=='JOTR':farmland(Path(sys.argv[2]).parent/'classes')

def parapet(index):
    """An ochre split-block wall with staggered courses and a cast cap."""
    from craft import Model,X,Y,Z,rgb
    from wawona import box
    rng=np.random.default_rng(55421+index)
    m=Model()
    box(m,-.45*Y,(1,1.96,.302),rgb('876e57'),.5)
    for j in range(8):
        h=.135*j-.431
        stops=[-.5]+([-.347,-.012,.333] if j%2 else [-.162,.165])+[.5]
        for a,b in zip(stops,stops[1:]):
            tint=rgb('bf9065')*rng.uniform(.786,1.047)
            box(m,X*(a+b)*.5+Y*h,(b-a-.006,.128+rng.uniform(-.003,.003),.386+rng.uniform(0,.016)),tint,.5)
    for j in range(2):
        p=(j-.5)*X*.50+Y*.612
        box(m,p,(.493,.073,.457),rgb('dfb186')*rng.uniform(.916,1.04),.5)
        for sign in (-1,1):
            c=p+Z*.223*sign+Y*.035
            m.beam(c-X*.245,c+X*.245,.012,.014,rgb('e3be90'),.5)
    return m.output()


def ranges():
    """Plot successive ridgelines from the very same height field as the game."""
    a=np.frombuffer(gzip.decompress((HERE/'keys'/'skyline.gz').read_bytes()),'<i2')
    heights=np.cumsum(a.reshape(1281,1345),axis=1)
    for first,last in [(30000,75000),(5000,24000),(1700,6000)]:
        t=np.linspace(3.38,5.24,97)[:,None]
        r=np.arange(first,last,128)[None,:]
        u=np.rint((-1399+np.sin(t)*r+90112)/128).astype(int)
        v=np.rint((9804-np.cos(t)*r+57344)/128).astype(int)
        h=((heights[v,u]-1581-r*r/12742000)/r).max(axis=1)
        yield (h-h.min())/max(.001,np.ptp(h))


def orientation():
    """Enamel panorama, folded steel frame, and inlaid title."""
    from craft import Model,X,Y,Z,norm,cross,rgb
    m=Model()
    center=Y*.899
    rise=norm(.88*Z+.58*Y)
    n=cross(rise,X)
    dark=rgb('493e36')
    for side in (-1.,1.):
        p=X*.487*side
        m.beam(p+Y*.65,p+Y*.91,.083,.103,dark,.5,guide=Z)
        m.beam(p+Y*.65-Z*.139,p+Y*.65+Z*.139,.144,.024,dark,.5,guide=X)
        m.beam(center+rise*.321*side-X*.83,center+rise*.321*side+X*.83,.073,.097,dark,.5,guide=rise)
        m.beam(center+X*.798*side-rise*.312,center+X*.798*side+rise*.312,.069,.097,dark,.5,guide=X)
    m.plate(center-n*.032,X*.807,rise*.327,dark,.5)
    c=center+n*.019
    m.plate(c,rise*.304,X*.782,rgb('adcadd'),.5)
    for i,(profile,tint) in enumerate(zip(ranges(),['748796','836e64','c0996e'])):
        for j in range(96):
            a=c+X*((j/96-.5)*1.53)+n*(i+1)*.0014
            b=a+X*1.53/96
            d,e=profile[::-1][j:j+2]*.115+.052-.096*i
            m.quad([a-rise*.277,a+rise*d,b+rise*e,b-rise*.277],n,rgb(tint),.5)
    # A miniature heading made from brass strokes. All original art.
    title=[
        [[0,0,0,1],[0,.4,.65,1],[.19,.58,.66,0]],
        [[.6,0,0,0],[0,0,0,1],[0,1,.6,1],[0,.5,.47,.5]],
        [[0,1,.31,.53],[.31,.53,.62,1],[.31,.53,.31,0]],
        [[.59,1,0,1],[0,1,0,.55],[0,.55,.59,.45],[.59,.45,.59,0],[.59,0,0,0]],
        [],
        [[0,1,.31,0],[.31,0,.64,1]],
        [[.29,1,.29,0]],
        [[.6,0,0,0],[0,0,0,1],[0,1,.6,1],[0,.5,.47,.5]],
        [[0,1,.15,0],[.15,0,.34,.6],[.34,.6,.51,0],[.51,0,.68,1]]]
    titleOrigin=c+X*.701+rise*.183+n*.0026
    for i,bars in enumerate(title):
        point=titleOrigin-X*.073*i
        for x,y,u,v in bars:
            a=point+(-x*X+y*rise)*.079
            b=point+(-u*X+v*rise)*.079
            m.plate((a+b)*.5,(b-a)*.567,cross(n,norm(b-a))*.005,rgb('493c38'),.5)
    for side in (-1,1):
        for end in (-1,1):
            p=center+X*.796*side+rise*.317*end+n*.053
            m.oval(p,Y*.008+X*.008+Z*.008,rgb('c8ac86'),.5)
    return m.output()


def architecture(lib):
    for i in range(3):
        lib.add('lookoutRim'+str(i),44,[parapet(i)])
    lib.add('lookoutPlate',44,[orientation()])
