"""Extract the game's indexed paper map and ungated Explore guides for the book.

Requires the same standard-library Python as stage_routes.py. The profile on
each race page uses its own timed centreline, separate from these guides.
"""
import json
import math
from pathlib import Path
import struct
import subprocess
import sys
import zlib

HERE = Path(__file__).resolve().parents[1]
ROOT = HERE.parent
sys.path.insert(0, str(ROOT / 'apple/Tools'))
from stage_ridge import digest, source, unpack


def png(pixels, palette, width, height):
    """PNG colour type 3 keeps the palette and each map index intact."""
    def block(kind, data):
        return struct.pack('>I', len(data))+kind+data+struct.pack('>I', zlib.crc32(kind+data))
    header=struct.pack('>2I5B', width, height, 8, 3, 0, 0, 0)
    scan=b''.join(b'\0'+pixels[i:i+width] for i in range(0,len(pixels),width))
    return (b'\x89PNG\r\n\x1a\n'+block(b'IHDR',header)+block(b'PLTE',bytes(palette))+
            block(b'IDAT',zlib.compress(scan,8))+block(b'IEND',b''))


def simplify(points):
    # Preserve distance at curves and switchbacks. The worst difference
    # at any original station is at most 35 cm before cm rounding.
    keep=[0]
    work=[(0,len(points)-1)]
    while work:
        i,j=work.pop()
        ax,az,a,_=points[i]
        bx,bz,b,_=points[j]
        error=.35**2
        split=None
        for k in range(i+1,j):
            x,z,d,_=points[k]
            f=(d-a)/(b-a)
            diff=(x-ax-f*(bx-ax))**2+(z-az-f*(bz-az))**2
            if diff>error:
                error,split=diff,k
        if split is None:
            keep.append(j)
        else:
            work.append((split,j))
            work.append((i,split))
    return [[round(v,2) for v in points[i][:3]] for i in keep]


DESERT=('JOTR','AMBO','KELS','ARTD')
APPALACHIA=('SHEN','ABBT','LINN','SMKY')


def skull_rock(root,stop):
    # A separate park walk in SkullRockGround, in coordinates local to
    # Skull Rock. ParkAtlas keeps its slot in the list of available drives.
    d=json.loads((root/'JOTR-skull.json').read_bytes())
    x,_,z=d['origin']
    path=unpack(root,d['files']['tour'])
    speeds=unpack(root,d['files']['pace'])
    assert len(path)==3*len(speeds)
    points=[(x+a,z+b,s,v) for (a,b,s),(v,) in
            zip(struct.iter_unpack('<3f',path),struct.iter_unpack('<f',speeds))]
    if (not points or points[0][2]!=0 or
        math.dist(points[0][:2],(stop['x'],stop['z']))>.05 or
        math.dist(points[0][:2],points[-1][:2])>.41 or
        any(q[2]<=p[2] for p,q in zip(points,points[1:]))):
        raise ValueError('Skull Rock tour')
    return points


def build():
    out=HERE/'.work/paths'
    out.mkdir(exist_ok=True,parents=True)
    root=source(ROOT)
    staged=HERE/'.work/atlas'
    subprocess.run(['node',str(ROOT/'apple/Tools/stage_atlas.mjs'),str(ROOT),str(staged)],
                   check=True,stdout=subprocess.DEVNULL)
    shared=None
    forward_guide=None
    for code in DESERT+APPALACHIA+('AKAK','HILO','HAVO','COCR','BOQU','CHIS','ROSS','ELEN','WACA','BONI','WUPA','GRCA',
                 'BALD','MEND','PSUR','LEOC','AMPH','HOGB','LCYN','BURR','GOOS','VALL','MOKI','NABR','DIAB','DECP','EBEY','SEQU','KICA','TIOG'):
        if code in DESERT:
            atlas=json.loads((staged/(code+'-atlas.json')).read_bytes())
            raw=(staged/(code+'-guides.bin')).read_bytes()
        else:
            district=json.loads((root/(code+'-ridge.json')).read_bytes())
            atlas=district['atlas']
            raw=unpack(root,district['guides'])
        if digest(raw)!=atlas['sha256']:
            raise ValueError('Guide digest '+code)
        paths=[]
        offset=0
        for g in atlas['guides']:
            stop=atlas['stops'][g['stop']]
            if code=='JOTR' and g.get('catalogue')=='JOTR-skull':
                part=skull_rock(root,stop)
                g.update(title=stop['name'],span=part[-1][2])
                paths.append(simplify(part))
                continue
            end=offset+g['count']
            part=list(struct.iter_unpack('<4f',memoryview(raw)[offset*16:end*16]))
            # At the desert stops the kart pulls out from the arrival
            # position to the centre of the road. Retain the actual path.
            tolerance=1.51 if code in DESERT else .003
            if (g['first']!=offset or len(part)<2 or part[0][2]!=0 or
                math.dist(part[0][:2],(stop['x'],stop['z']))>tolerance or
                abs(part[-1][2]-g['span'])>.01 or
                any(b[2]<=a[2] for a,b in zip(part,part[1:]))):
                raise ValueError(code+' guide '+g['title'])
            if (code,g['stop']) in [('BONI',14),('HOGB',16)]:
                # One simplification for both pages. Independent passes over
                # float distances can choose different stations at a bend.
                points=simplify(part)
                forward_guide=part,points
            elif (code,g['stop']) in [('WUPA',14),('BURR',16)]:
                if forward_guide is None:
                    raise ValueError('Missing forward drive for '+code)
                forward,line=forward_guide
                total=forward[-1][2]
                # Float32 precision at the far end of the 87 km drive is
                # 7.8125 mm in station and 1.953125 mm on the outer easting.
                xy,station=(.0021,1/128) if code=='BURR' else (.001,.005)
                if len(forward)!=len(part) or any(
                    math.dist(p[:2],q[:2])>xy or abs(p[2]+q[2]-total)>station
                    for p,q in zip(forward,reversed(part))):
                    raise ValueError('Guide stations disagree at '+code)
                # Keep the same centimetre marks as the link in the book.
                points=[[x,z,round(line[-1][2]-d,2)] for x,z,d in reversed(line)]
            else:
                points=simplify(part)
            paths.append(points)
            offset=end
        if offset*16!=len(raw):
            raise ValueError(code+' guide length')
        paper=atlas.get('paper')
        if code in DESERT+APPALACHIA:
            assert not paper
            sheet=code
        elif code in ('VALL','MOKI','NABR'):
            if (paper,atlas['bounds'])!=mesa:
                raise ValueError('All four Canyon Country stops must share their chart')
            sheet='GOOS'
        elif code in ('LCYN','BURR'):
            if (paper,atlas['bounds'])!=staircase:
                raise ValueError('The eastern Staircase stops must share their chart')
            sheet='HOGB'
        elif code in ('CHIS','ROSS','ELEN'):
            if (paper,atlas['bounds'])!=texas:
                raise ValueError('All four Big Bend stops must share their chart')
            sheet='BOQU'
        elif code=='WUPA':
            if (paper,atlas['bounds'])!=loop:
                raise ValueError('Both ends of Loop Road must share their chart')
            sheet='BONI'
        elif code=='COCR':
            if (paper,atlas['bounds'])!=shared:
                raise ValueError('The two volcano districts must share their chart')
            sheet='HAVO'
        else:
            if code=='HAVO':
                shared=paper,atlas['bounds']
            if code=='BONI':
                loop=paper,atlas['bounds']
            if code=='GOOS':
                mesa=paper,atlas['bounds']
            if code=='HOGB':
                staircase=paper,atlas['bounds']
            if code=='BOQU':
                texas=paper,atlas['bounds']
            sheet=code
            step=paper['step']
            w,h=[a//step for a in atlas['bounds'][2:]]
            pixels=unpack(root,paper['indices'])
            if len(pixels)!=w*h or len(paper['palette'])!=768:
                raise ValueError(code+' chart size')
            (out/(code+'.png')).write_bytes(png(pixels,paper['palette'],w,h))
        payload=dict(digest=atlas['sha256'],sheet=sheet,paths=paths)
        if code in DESERT:
            payload['atlas']={k:atlas[k] for k in ('utm','sha256','stops','guides','names','lines','bounds')}
        (out/(code+'.json')).write_text(json.dumps(payload,allow_nan=False,separators=(',',':')))


if __name__=='__main__':
    build()
