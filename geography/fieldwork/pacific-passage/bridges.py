"""At the bridge, the travelled surface and the terrain have independent heights.

Set the two steel structures from HAER WA-104/103. Use USGS class 17 only
for the photographed deck, never a smooth ramp down to the channel. The 2016
footprint ends in mid-span on the longer bridge. Keep its southern extrapolation
explicit. The 3DEP survey also treats some lower truss members as class 17.
"""
import numpy as np
from scipy.spatial import cKDTree
from paths import DATA,read,routes,write,sh
from heights import sample,units
from laser import xyz
FT=.3048
# In travel order, north to south. The 15 and 23 foot approach beams are
# outside the 450/900 foot steel sections. See the linked sheets in data/spans.json.
DEF={
 'arm':('dia21','cascade',5500,5750,(372.5,373.7),[],None,None),
 'canoe':('pas43','strait',3860,4090,(54.5,58.6),[23,50,350,50,23,15],'wa0460','HAER WA-104'),
 'pass':('pas43','strait',4110,4350,(54.5,58.6),[15,23,175,175,200,175,175,23,15],'wa0458','HAER WA-103'),
}

def percent(a):
    return np.percentile(a,[50,95,99,100]).round(3).tolist()

def solve(label,source,source_key,lo,hi,window,spans,library,identifier):
    data=xyz(source)
    g=routes()[source_key]
    s,p,d=sample(g,.25)
    offset,index=cKDTree(p).query(data[:,:2])
    use=(offset<10)&(s[index]>lo)&(s[index]<hi)&(data[:,2]>window[0])&(data[:,2]<window[1])
    pt=data[use,:2];z=data[use,2]
    centre=pt.mean(0)
    # A straight frame derived from the middle of both edges. Weight
    # stations equally, independent of return density on either sidewalk.
    fwd=np.linalg.svd(pt-centre,full_matrices=False)[2][0]
    fwd*=np.sign(fwd@d[index[use]].mean(0))
    for iteration in range(3):
        right=fwd[::-1]*[1,-1]
        a,b=((pt-centre)@np.array([fwd,right]).T).T
        left,end=np.percentile(a,[.05,99.95])
        x=np.arange(left+8,end-6,3.)
        sides=np.asarray([np.percentile(b[np.abs(a-i)<3],[2,98]) for i in x])
        mid=sides.mean(1)
        keep=np.abs(mid-np.median(mid))<.4
        m,c=np.polyfit(x[keep],mid[keep],1)
        centre+=c*right;fwd=units(fwd+right*m)
    length=np.sum(spans)*FT if spans else end-left
    start=(left+end-length)/2 if label=='canoe' else left
    h=a-start
    top=(abs(b)<2.9)&(h>3)&(h<length-3)
    # The fitted crown is for wheel contact. Reject low steel, cars and
    # roadside posts. Test one part in five independently of the regression.
    val=np.arange(len(h))%5==1
    use=top&~val
    for _ in range(4):
        fn=np.polynomial.Polynomial.fit(h[use],z[use],2)
        use=top&~val&(abs(fn(h)-z)<.24)
    err=abs(z-fn(h))
    tests=val&top
    samples=np.linspace(0,length,round(length/1.5)+1)
    plan=centre+(start+samples[:,None])*fwd
    bridge=np.column_stack((plan,fn(samples),np.zeros(len(samples))))
    line=sh.LineString(plan)
    gap=sh.distance(sh.points(plan),g)
    description=dict(key=source_key,survey=source,footprint_m=[round(max(0,left-start),3),round(min(length,end-start),3)],
        sourceCount=int(len(data)),filteredDeckCount=len(z),regressionCount=int(use.sum()),
        validationCount=int(tests.sum()),verticalHoldout_m=percent(err[tests]),
        residualUnder25cm=float((err[tests]<.25).mean().round(5)),
        edgeSeparation_m=round(float(np.median(np.diff(sides,axis=1))),3),
        lateralResidual_m=percent(abs(mid[keep])),centreToInventory_m=percent(gap),
        spanFeet=spans,length_m=round(float(length),4),observedLength_m=round(float(end-left),3),
        angle_deg=round(np.degrees(np.arctan2(*fwd))%360,4),
        bounds=[round(g.project(sh.Point(point)),2) for point in plan[[0,-1]]],
        estimatedTail_m=round(float(max(0,length-(end-start))),2),
        samples=bridge.round(4).tolist())
    if library:
        description.update(engineering=identifier,document='https://tile.loc.gov/storage-services/master/pnp/habshaer/wa/wa0400/'+library+'/data/'+library+'data.pdf')
    print(label,description['bounds'],description['footprint_m'],description['verticalHoldout_m'],
          description['estimatedTail_m'],description['edgeSeparation_m'],bridge[[0,-1],:3].round(3))
    return description

def horsetail():
    """Fit the two curving edges, then grade and bank in the road frame."""
    data=xyz('dia13')
    p=data[:,:2];z=data[:,2]
    held=np.arange(len(p))%5==1
    centre=p[~held].mean(0)
    forward=np.linalg.svd(p[~held]-centre,full_matrices=False)[2][0]
    forward*=np.sign(forward[0])
    right=forward[::-1]*[1,-1]
    s=(p-centre)@forward
    u=(p-centre)@right
    use=(abs(z-611.35-.03*s)<2.05)&~held
    a,b=np.percentile(s[use],[.23,99.77])
    m=np.linspace(a+2,b-2,38)
    edges=np.array([np.percentile(u[use & (np.abs(s-v)<1.83)],[.65,99.35]) for v in m])
    fit=np.polynomial.Polynomial.fit(m,edges.mean(1),3)
    t=np.linspace(a,b,128)
    q=centre+t[:,None]*forward+fit(t)[:,None]*right
    lane=sh.LineString(q)
    at,v,f=sample(lane,.092)
    gap,index=cKDTree(v).query(p)
    along=at[index]
    off=np.sum((p-v[index])*f[index,::-1]*[1,-1],axis=1)
    # Estimate the vertical plane on each section, including the
    # lateral fall towards the inside of the curve. Exclude guardrails.
    x=along/lane.length-.5
    design=np.c_[np.ones(len(x)),x,x*x,off,x*off]
    deck=(gap<4.12)&(along>.76)&(along<lane.length-.76)
    take=deck&~held&(abs(z-611.35-.03*s)<1.1)
    for _ in range(4):
        fitZ=np.linalg.lstsq(design[take],z[take],rcond=None)[0]
        err=abs(z-design@fitZ)
        take=deck&~held&(err<.23)
    allChecks=deck&held
    check=allChecks&(abs(z-611.35-.03*s)<1.1)
    deep=(z<design@fitZ-4.)&(gap<6.)
    piers=[]
    for side in [-1,1]:
        pt=along[deep&(side*x>0)]
        piers.append(round(float(np.median(pt)),3))
    g=routes()['cascade']
    axis,xy,_=sample(lane,1.5)
    v=axis/lane.length-.5
    bridge=np.c_[xy,fitZ[0]+v*(fitZ[1]+v*fitZ[2]),fitZ[3]+v*fitZ[4]]
    assert .02<fitZ[3]<.09 and err[check].mean()<.093
    print('Horsetail',len(p),len(err[check]),percent(err[check]),fitZ,piers,lane.length)
    return dict(key='cascade',survey='dia13',sourceCount=len(p),regressionCount=int(take.sum()),
        validationCount=int(check.sum()),verticalHoldout_m=percent(err[check]),
        allClass17InLane=dict(count=int(allChecks.sum()),error_m=percent(err[allChecks])),
        residualUnder25cm=round(float(np.mean(err[check]<.25)),6),
        length_m=round(lane.length,3),piers_m=piers,lowReturns=int(deep.sum()),
        bounds=[round(g.project(sh.Point(pt)),2) for pt in xy[[0,-1]]],
        note='Use the same ±1.1 m band around the initial grade for training and validation. Retain all held-out in-lane class 17 errors separately. Low returns form two distinct groups. Use their median stations for the two piers. Width and section shape are interpreted.',
        samples=bridge.round(5).tolist())

def crest():
    # The 2016 point cloud does not call the arch a bridge. Isolate
    # returns across the narrow flat shelf. The downstream face is in
    # shadow in parts of the flight, so do not infer its shape from voids.
    from paths import ORIGINS,TERRAIN
    from heights import follow
    from scipy.ndimage import gaussian_filter1d
    line=routes()['dam']
    s,p,d=sample(line,.25)
    with np.load(TERRAIN/'returns/dia44.npz') as a:
        data=a['crest']/[1000,1000,1000,1]+[*ORIGINS['dia'][:2],0.,0.]
    r,j=cKDTree(p).query(data[:,:2])
    u=s[j]
    w=np.sum((data[:,:2]-p[j])*d[j,::-1]*[1,-1],axis=1)
    use=(r<10.) & (u>379) & (u<714) & (abs(data[:,2]-373.)<.33) & (data[:,3]!=7)
    holdout=(np.arange(len(u))%7)==0
    height=float(np.median(data[use & ~holdout,2]))
    station=np.arange(363.,735.,1.)
    fits=np.arange(384.,715.,4.)
    lateral=np.array([np.mean(np.percentile(w[(use & ~holdout)&(abs(u-i)<3.5)],[5,95])) for i in fits])
    ix=np.searchsorted(s,station)
    q=follow(line,station)+d[ix,::-1]*[1,-1]*np.interp(station,fits,lateral)[:,None]
    xy=gaussian_filter1d(q,4.4,axis=0,mode='nearest')
    plan=sh.LineString(xy)
    pos=np.linspace(4.8,4.8+1170*FT,182)
    assert plan.length>pos[-1]
    axis=follow(plan,pos)
    chk=data[use & holdout]
    dist=sh.distance(sh.LineString(axis),sh.points(chk[:,:2]))
    print('Diablo',height,len(chk),percent(dist),percent(abs(chk[:,2]-height)))
    return dict(key='dam',survey='dia44',bounds=[round(line.project(sh.Point(v)),2) for v in axis[[0,-1]]],
        length_m=1170*FT,engineering='HAER WA-24, Skagit Power Development',
        document='https://tile.loc.gov/storage-services/master/pnp/habshaer/wa/wa0200/wa0267/data/wa0267data.pdf#page=46',
        note='A single arch with gravity abutments. Dimensions in feet from the historical record. The arch and gate locations along the fitted shelf are visual estimates. The offset percentiles measure points across the roadway, not centreline error.',
        dimensions=dict(crest=1170,arch=540,road=16,gates=19,gateWidth=20,gateHeight=18),
        checks=len(chk),offset_m=percent(dist),verticalHoldout_m=percent(abs(chk[:,2]-height)),
        samples=np.c_[axis,np.full(len(axis),height),np.zeros(len(axis))].round(4).tolist())

AXIS={**{k:v[1] for k,v in DEF.items()},'wall':'dam','horsetail':'cascade'}
def measured():
    return {k:np.asarray(row['samples']) for k,row in read('data/spans.json')['spans'].items()}

if __name__=='__main__':
    info={k:solve(k,*row) for k,row in DEF.items()}
    info['wall']=crest()
    info['horsetail']=horsetail()
    write(DATA/'spans.json',dict(columns=['E','N','NAVD88 m','crossfall'],percentiles=[50,95,99,100],
      limits='Canoe and Deception Pass use the lengths in HAER. Thunder Arm uses the observed class 17 extent. Last part of Deception Pass uses the same axis and fitted vertical curve beyond the measured footprint. Game deck widths and barriers are design decisions.',
      spans=info))
