"""Compare independent street and trail records and locate the bridges in 3D."""
import numpy as np
import shapely as sh
from heights import sample,ground,follow
from paths import DATA,LINES,features,routes,write,line,read
from plan import survey
from arches import FRAME,data,world,floor

def offsets(source,reference):
    d,p,_=sample(source,2.)
    error=sh.distance(sh.points(p),reference)
    j=error.argmax()
    return dict(samples=len(d),mm=np.rint(np.percentile(error,[50,90,99,100])*1000).astype(int).tolist(),
        peakUTM=p[j].round(2).tolist(),station=round(float(d[j]),2))


def measure():
    refs=features()
    source=routes()
    checks={}
    roads=survey()
    for key,record in [('drive','bridgeCheck'),('visitor','gateCheck')]:
        control=line(refs,LINES[record])[0]
        ref=source[key];plan=roads[key]
        checks[key]=dict(secondary=record,inventory=offsets(ref,control),fit=offsets(plan,control),
                         reverse=offsets(control,plan))
    rows={}
    for k,oid in zip(FRAME,[86595,117114,239040]):
        pt=refs[oid].centroid
        rec,lines,_=data(k)
        u,a,b,h=lines[abs(lines[:,0]-rec['centre']).argmin()]
        centre=world(k,[u,(a+b)/2])
        delta=np.linalg.norm(centre-pt.coords[0])
        uncut=ground('mes',centre)
        model=floor(k,centre,uncut)
        profile=np.column_stack((np.full(49,u),np.arange(-48.,49.,2.)))
        grid=world(k,profile)
        terrain=ground('mes',grid);carved=floor(k,grid,terrain)
        rows[k]=dict(gazetteerID=oid,namePoint=np.round(pt.coords[0],3).tolist(),
            offset=round(float(delta),2),laserCentre=centre.round(3).tolist(),
            surface=round(float(uncut),3),roof=round(float(h),3),floor=round(float(model),3),
            across=np.c_[profile[:,1],terrain,carved].round(3).tolist())
    g=roads['under']
    s,p,_=sample(g,.5);h=ground('mes',p)
    new=floor('owachomo',p,h)
    d=h-new
    assert d.max()>25.
    rows['under']=dict(aperture=[round(float(s[d>10].min()),2),round(float(s[d>10].max()),2)],
            relief=round(float(d.max()),2))
    return dict(utm='EPSG:26912',percentiles=[50,90,99,100],roads=checks,bridges=rows)

if __name__=='__main__':
    doc=measure()
    write(DATA/'checks.json',doc)
    for k,v in doc['roads'].items():print(k,v['inventory']['mm'],v['fit']['mm'],v['reverse']['mm'])
    for k,v in doc['bridges'].items():print(k,{x:y for x,y in v.items() if x!='across'})
