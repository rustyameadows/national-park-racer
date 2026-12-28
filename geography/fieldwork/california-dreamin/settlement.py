"""Measured massing for Mendocino and Point Sur. The roof details are art.

Class 6 indicates a building, not its use. A long connected return may
represent more than one roof. Only infer small towers from compact high
patches. Store the justifying area, height percentiles and orientation.
At the lightstation, use the visible roof groups on the registered aerial,
then estimate heights from top returns. The lantern is offset on its roof.
"""
import numpy as np
from scipy.ndimage import label,find_objects,binary_closing
from paths import HERE,DATA,TERRAIN,read,write,digest
from heights import ground

# E, N, northward rotation of the east axis, full extents, height.
# Compare the red roofs and circular tank on sur-light.webp, and the
# elevated skyline in the independent sur98 view.
LIGHT=[
 ('tower',598612.5,4018484.8,-45.,17.7,12.,15.2),
 ('barn',598771.,4018401.,-48.,9.2,12.9,5.9),
 ('shed',598790.5,4018386.,-48.,10.1,10.5,6.6),
 ('tank',598834.,4018370.,-47.,6.,6.,11.5),
 ('store',598848.1,4018360.3,-50.,6.21,4.9,4.1),
 ('quarters',598850.5,4018347.5,-50.,15.1,11.3,12.8),
 ('house',598866.2,4018331.6,-58.,11.9,10.9,8.8),
 ('workshop',598884.,4018318.,-56.,12.,7.6,4.4)]

def frame(key):
    row=read('data/laser.json')['fields'][key]
    f=TERRAIN/row['file']
    assert digest(f)==row['sha256'] and row['spacing']==1
    with np.load(f) as data: return row,{k:v for k,v in data.items()}

def split(x):
    # Separate unusually long connected components at the sparsest line
    # near the middle. Preserve short outbuildings when they stand alone.
    u=x[:,:2]
    span=np.ptp(u,axis=0)
    d=int(span.argmax())
    if span[d]<25 or len(x)<140:
        yield x
        return
    v=u[:,d]-u[:,d].min()
    histogram=np.bincount(v.astype(int))
    bins=np.arange(round(span[d]*.32),round(span[d]*.68)+1)
    line=bins[(histogram[bins]+.15*abs(bins-len(histogram)/2)).argmin()]
    for take in (v<line,v>=line):
        if take.sum()>16:yield from split(x[take])

def village():
    row,data=frame('village')
    high=data['high']*.1
    used=(data['building']>0)&(high>1.85)
    grouped,n=label(binary_closing(used))
    result=[]
    for tag,s in enumerate(find_objects(grouped),1):
        j,i=np.nonzero((grouped[s]==tag)&used[s])
        if len(i)<19:continue
        i+=s[1].start;j+=s[0].start
        e,n=row['west']+i+.5,row['north']-j-.5
        points=np.column_stack([e,n,high[j,i]])
        # Most village eaves follow the 11.7° street grid. Outside that
        # district estimate the dominant bearing with a minimum-area box.
        center=points[:,:2].mean(0)
        theta=11.7
        if not (430455<center[0]<431324 and 4350700<center[1]<4351370):
            angles=np.deg2rad(np.arange(-44,45,2))
            u,v=(points[:,:2]-center).T
            a=np.outer(u,np.cos(angles))+np.outer(v,np.sin(angles))
            b=np.outer(v,np.cos(angles))-np.outer(u,np.sin(angles))
            theta=np.rad2deg(angles[(np.ptp(a,axis=0)*np.ptp(b,axis=0)).argmin()])
        t=np.deg2rad(theta);R=np.array([[np.cos(t),-np.sin(t)],[np.sin(t),np.cos(t)]])
        for q in split(np.c_[(points[:,:2]-center)@R,points[:,2]]):
            lo,hi=np.percentile(q[:,:2],[1,99],axis=0)
            size=hi-lo+1.
            if size.min()<2.8 or len(q)<18:continue
            where=center+(lo+hi)*.5@R.T
            z=np.percentile(q[:,2],[25,60,95])
            tower=3.25<size.min() and size.max()<9.1 and z[1]>9.2 and z[2]>11 and len(q)/size.prod()>.43
            result.append(dict(group=tag,samples=len(q),center=where.round(2).tolist(),
                size=size.round(2).tolist(),rise=z.round(2).tolist(),rotation=round(float(theta),1),
                tall=bool(tower)))
    return result

def light():
    r,data=frame('light')
    result=[]
    for tag,x,y,theta,w,d,h in LIGHT:
        j,i=np.indices(data['high'].shape)
        dx=r['west']+i+.5-x;dy=r['north']-j-.5-y
        a=np.deg2rad(theta)
        inBox=(abs(dx*np.cos(a)+dy*np.sin(a))<w*.5)&(abs(dy*np.cos(a)-dx*np.sin(a))<d*.5)
        z=data['high'][inBox]*.1
        result.append(dict(group=tag,center=[x,y],size=[w,d],rotation=theta,roofHeight=h,
          grade=round(float(ground('sur',np.array([[x,y]]))[0]),1),samples=int((z>.1).sum()),
          rise=np.percentile(z,[25,60,95]).round(2).tolist()))
    return result

def build():
    return dict(units='UTM 10N metres, angle in degrees north of east, above-ground heights at p25, p60, p95',
        note='Towers and roof forms are interpretations. No identification of individual owners or uses in town.',
        sources=['https://www.kelleyhousemuseum.org/whats-with-all-the-water-towers/',
                 'https://pointsur.org/documents/Training%20Manual.pdf',
                 'imagery/men-bluffs.webp','imagery/sur-light.webp','plates/men14.webp','plates/sur98.webp','data/laser.json'],
        village=village(),light=light())

if __name__=='__main__':
    result=build()
    write(DATA/'roofs.json',result)
    print(len(result['village']),'rectangles',sum(r['tall'] for r in result['village']),'tower candidates')
    for r in result['light']:print(r['group'],r['grade'],r['rise'])
