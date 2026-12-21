"""Build the three WebGPU physics archives from the actual regional decks.

Each row has seven little-endian floats. The first three are x, y and z
in display units. Next are ground station in metres, steering cue, signed
curvature and cumulative driven distance. apron marks the first timed row,
and count is the number of intervals through the finish. Never wrap.
"""
from pathlib import Path
from hashlib import sha256
from io import BytesIO
from zipfile import ZipFile,ZipInfo,ZIP_DEFLATED
import argparse,json
import numpy as np
from scipy.ndimage import gaussian_filter1d
from desert_lines import Itinerary,Desert,SCALE,REGIONS

# Pickup locations are horizontal metre marks rather than lap fractions.
# Leave the rim finish, shear cuts, viewpoint gates and apexes unobstructed.
ROWS={
 'AMBO':[84,226,403,526,663,814,945,1080,1225,1382,1501,1635,1770,1932,
         2066,2200,2359,2486,2609,2750,2887,3011,3156,3312,3440,3568,3709,
         3869,4007,4143,4252],
 'KELS':[79,218,369,521,674,822,974,1125,1271,1417,1557,1712,1867,2011,2141,
         2274,2435,2556,2711,2851,2981,3115],
 'ARTD':[111,273,447,619,756,901,1081,1246,1402,1551,1725,1911,2068,2210,
         2378,2521,2690,2846,2982,3123,3306,3459,3611,3771,3935,4095,4258,
         4418,4592,4747,4894,5032,5187,5350,5501,5671,5815,5962,6129,6312,
         6493,6630,6787,6985,7147,7276,7446,7593,7738,7898,8051,8220,8383,
         8546,8691,8833,8950,9103,9271,9412,9558,9727,9901,10037,10167,
         10308,10464,10625,10787,10931,11128,11272,11430,11604,11794,11941,
         12079,12259,12432,12599,12754,12908,13053,13201,13359,13519,13696,
         13842,13991]}
# Material beyond the road. Type numbers follow verges.gd. A driver can
# recover from a loose shoulder. The breach and rim have actual drops.
EDGES={
 'AMBO':[(653,912,1,1),(1080,1270,-1,1),(1589,1710,-1,1),(2034,2210,1,1),
         (2553,2702,-1,1),(3050,3244,1,1),(3636,3792,-1,2),(3747,3781,1,4),
         (3873,4086,-1,4),(4058,4292,1,4)],
 'KELS':[(176,453,1,1),(570,686,-1,1),(841,1091,1,1),(1135,1453,-1,1),
         (1611,1938,1,1),(2071,2244,-1,1),(2439,2595,1,1),(2648,2778,-1,1),
         (2808,2957,1,1),(3071,3210,1,1),(3100,3219,-1,1)],
 'ARTD':[(780,963,1,1),(1642,1938,-1,1),(2710,2854,1,1),(3377,3599,-1,1),
         (4681,4708,1,2),(5554,5587,1,2),(6390,6580,-1,1),(7358,7478,-1,2),
         (7606,7694,-1,2),(7970,8174,-1,2),(8421,8464,1,2),(8776,8857,1,2),
         (9098,9258,1,1),(9981,10277,-1,2),(10009,10205,1,2),(10992,11060,1,2),
         (11362,11451,-1,2),(11960,12130,1,1),(12957,13091,-1,1),(13680,13808,1,1)]
}

def archive(ride,dev=None):
    s=ride.s;c=ride.course
    # Smooth headings, without replacing a tight corner by a straight
    # chord. Always place the tires on the supplied line and height.
    path=np.column_stack([c.p[:,0],c.h-s.h,c.p[:,1]])*SCALE
    d=np.r_[0.,np.cumsum(np.linalg.norm(np.diff(path,axis=0),axis=1))]
    stations=c.d-ride.start
    start,finish=np.interp([0.,ride.length],stations,d)
    distance=finish-start
    count=int(np.ceil(distance/.84))
    step=distance/count
    lead=int(np.floor(start/step))
    after=int(np.floor((d[-1]-finish)/step))
    t=np.arange(-lead,count+1+after)*step
    p=np.stack([np.interp(start+t,d,row)for row in path.T],axis=-1)
    gps=np.interp(start+t,d,stations)
    horizontal=gaussian_filter1d(p[:,[0,2]],3.9/step,axis=0,mode='nearest')
    dx,dz=np.gradient(horizontal,axis=0).T
    k=np.gradient(np.unwrap(np.arctan2(dz,dx)))/step
    turn=np.tanh(gaussian_filter1d(k,1.45/step)*21.4)
    drive=lambda a:np.interp(a,stations,d)-start
    rows=drive(ROWS[s.code])/distance
    assert rows[-1]<.998 and max(np.diff(rows))*ride.length<210
    assert max(abs(k))<.097
    assert lead*step>33 and after*step>28
    data=np.column_stack([p,gps,turn,k,t]).astype('<f4')
    meta=dict(name=c.name,origin=[s.e,s.n],datum=s.h,scale=SCALE,length_gps=ride.length,
        length=distance,count=count,apron=lead,after=after,step=step,stage=True,
        rows=rows.round(8).tolist(),sectors=[round(float(drive(d)),3)for d,_ in ride.sections],
        titles=[name for _,name in ride.sections],scope=ride.scope,
        shoulders=[[round(float(drive(a)),2),round(float(drive(b)),2),side,kind]for a,b,side,kind in EDGES[s.code]])
    files={'line.dat':data.tobytes(),'profile.dat':json.dumps(meta,separators=(',',':'),ensure_ascii=False).encode()}
    stream=BytesIO()
    with ZipFile(stream,'w')as bundle:
        for name,data in files.items():
            tag='atlas/'+s.code+'/'+name
            bundle.writestr(ZipInfo(tag,(2020,1,1,0,0,0)),data,compress_type=ZIP_DEFLATED,compresslevel=5)
            if dev:
                dst=dev/tag
                dst.parent.mkdir(parents=True,exist_ok=True)
                dst.write_bytes(data)
    return stream.getvalue()

def install(game,dev):
    manifest=game/'packs.js'
    catalog=json.loads(manifest.read_text().split('=',1)[1].strip().rstrip(';')) if manifest.exists()else {}
    for key in REGIONS:
        ride=Itinerary(Desert(key))
        data=archive(ride,dev)
        digest=sha256(data).hexdigest()
        assert len(data)<=4194304
        name=key+'play'
        path='data/'+name+'-'+digest[:16]+'.bin'
        (game/'data').mkdir(parents=True,exist_ok=True)
        (game/path).write_bytes(data)
        catalog[name]=[path,len(data),digest]
        print(key,'%.1f m, %d items rows, %d bytes'%(ride.length,len(ROWS[key]),len(data)))
    manifest.write_text('window.PACKS='+json.dumps(catalog,separators=(',',':'))+';')

if __name__=='__main__':
    parser=argparse.ArgumentParser()
    parser.add_argument('game',type=Path)
    parser.add_argument('--dev',type=Path)
    args=parser.parse_args()
    install(args.game,args.dev)
