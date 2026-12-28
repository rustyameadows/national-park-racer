"""USGS airborne point measurements in the same two frames used by the game."""
from pathlib import Path
import argparse
import numpy as np
import laspy
from pyproj import Transformer
from paths import CRS, DATA, TERRAIN, write, digest, read
from inventory import record

TILES={'red':['10TDL1472','10TDL1473'],'men':['10SDJ287502','10SDJ303502'],
       'sur':['57062029','57102016','57062002','57062007','57062034','57062025'],
       'leo':['11SLT032100376800','11SLT032000376800','11SLT032100376900']}
ZONE={k:a for a,tiles in TILES.items() for k in tiles}
def parts(cache,tile,kind=None,box=None):
    area=ZONE[tile]
    with laspy.open(cache/(tile+'.laz')) as f:
        crs=f.header.parse_crs()
        plane,up=crs.sub_crs_list if crs.is_compound else (crs,crs)
        horizontal=plane.to_epsg()
        transform=None if horizontal==CRS[area] else Transformer.from_crs(plane,CRS[area],always_xy=True)
        scale=up.axis_info[-1].unit_conversion_factor
        for p in f.chunk_iterator(1_000_000):
            c=np.asarray(p.classification)
            sel=np.isin(c,kind) if kind is not None else ~np.isin(c,(7,18))
            sel&=np.asarray(p.withheld)==0
            if not np.any(sel):continue
            x,y,z=[np.asarray(q)[sel] for q in (p.x,p.y,p.z)]
            if transform:x,y=transform.transform(x,y)
            if box:
                l,b,r,t=box
                use=(x>=l)&(x<=r)&(y>=b)&(y<=t)
                if not use.any():continue
            else:use=slice(None)
            yield x[use],y[use],z[use]*scale,c[sel][use],np.array(p.intensity)[sel][use],np.array(p.return_number)[sel][use]

# These fields are measurements of the *highest* observed surface, not a
# claim of continuous canopy. Only one project classified buildings.
WINDOWS={
 'grove':('red',TILES['red'],414000,4572000,415000,4574000,1),
 'village':('men',TILES['men'],429750,4350450,431490,4352070,1),
 'arches':('sur',['57062029','57062034','57062025'],598000,4023790,599380,4027930,2),
 'river':('sur',['57102016'],599600,4021110,600950,4022510,2),
 'light':('sur',['57062002','57062007'],598340,4018120,599100,4018720,1),
 'sycamore':('leo',TILES['leo'],320430,3768550,322000,3770000,1)}
def top(cache,key):
    from heights import fine
    zone,tiles,l,b,r,t,pitch=WINDOWS[key]
    peak=np.full(((t-b)//pitch,(r-l)//pitch),-np.inf,dtype='f')
    tally=np.zeros(peak.shape,'u2')
    regs={}
    for tile in tiles:
        src=record(cache,tile+'.laz','USGS 3DEP Lidar Point Cloud')
        with laspy.open(cache/src['file']) as f:
            head=f.header
            src.update(crs=head.parse_crs().name,count=head.point_count,
                       project=src['url'].split('/Projects/')[-1].split('/LAZ/')[0])
        regs[tile]=src
        for x,y,z,c,_,_ in parts(cache,tile,box=(l,b,r,t)):
            i,j=np.floor((x-l)/pitch).astype(int),np.floor((t-y)/pitch).astype(int)
            m=(i>=0)&(j>=0)&(i<peak.shape[1])&(j<peak.shape[0])&(z>-10)&(z<1000)&(c!=17)
            np.maximum.at(peak,(j[m],i[m]),z[m])
            u=m&(c==6)
            if u.any():np.add.at(tally,(j[u],i[u]),1)
    base=np.empty_like(peak)
    for start in range(0,len(base),120):
        slab=base[start:start+120]
        j,i=np.indices(slab.shape)
        slab[:]=fine(zone,np.stack((l+(i+.5)*pitch,t-(j+start+.5)*pitch),-1))
    valid=np.isfinite(base)&np.isfinite(peak)
    up=np.where(valid,peak-base,np.nan)
    assert np.count_nonzero(valid)>50000,key
    high=np.where(valid,np.clip(np.rint(10*up),0,1200),-1).astype('<i2')
    fields=dict(high=high)
    if tally.any():fields['building']=np.minimum(tally,255).astype('u1')
    file=TERRAIN/(key+'-top.npz')
    np.savez_compressed(file,**fields)
    row=dict(area=zone,tiles=tiles,west=l,north=t,spacing=pitch,shape=list(base.shape),
             nodata=-1,valid=int(valid.sum()),structure=int((tally>0).sum()),
             percentiles=np.percentile(high[valid]*.1,[50,90,99,99.9]).round(2).tolist(),
             file=file.name,bytes=file.stat().st_size,sha256=digest(file))
    print(key,row['valid'],row['structure'],row['percentiles'],row['bytes'],flush=True)
    return regs,row

def index(cache,selected):
    file=DATA/'laser.json'
    record=read('data/laser.json') if file.exists() else dict(register={},fields={},
           method='Maximum first or later classified surface above the archived 2 m bare-earth lattice. Exclude withheld, noise and decks. Negative one means no comparison. Heights rounded to 0.1 m. High returns can be trees or structures.',
           percentiles=[50,90,99,99.9])
    for k in selected:
        regs,row=top(cache,k)
        record['register'].update(regs)
        record['fields'][k]=row
        write(file,record)

if __name__=='__main__':
    args=argparse.ArgumentParser(description=__doc__)
    args.add_argument('cache',type=Path)
    args.add_argument('--only',nargs='+',choices=list(WINDOWS))
    a=args.parse_args()
    index(a.cache,a.only or list(WINDOWS))
