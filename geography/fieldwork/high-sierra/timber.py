"""Two Giant Forest anchors from the registered 3DEP subsets and NPS dimensions.

The skyward face of the fallen sequoia is visible to airborne lidar.
The cut below it is inferred from photographs and published dimensions.
The National Park Service talk location is the meeting point, not the tree.
Fit the upright bole inside the signed trail loop from the lower returns.
"""
import numpy as np
from scipy.optimize import least_squares
from paths import DATA,TERRAIN,read,write,LL,digest
from laser import DETAILS
from plan import survey,GIANT
from levels import wheels

NPS='https://www.nps.gov/seki/'
# Controls are on the two metre road alignment and the observed tree ring.
GATE=np.array([342359.54,4046681.85])
AXIS=np.array([-.14,np.sqrt(1-.14**2)])
STEM=np.array([343309.,4049899.5])
ACROSS=AXIS[::-1]*[1,-1]

def returns(name):
    row=read('data/laser.json')['surveys'][name]
    p=TERRAIN/'trees'/(name+'.npz')
    if digest(p)!=row['sha256']:raise ValueError(p)
    with np.load(p) as data:
        a=data['detail'].astype(np.float64)
    a[:,:4]*=.01
    a[:,:3]+=(*DETAILS[name][1:3],1950.)
    return a

def log():
    route=survey()['giants']
    import shapely as sh
    station=route.project(sh.Point(GATE))
    floor=float(np.interp(station,*wheels('giants')))
    a=returns('LA4246')
    axis=(a[:,:2]-GATE)@AXIS
    off=(a[:,:2]-GATE)@ACROSS
    z=a[:,2]-floor
    sections=[]
    for s in range(-21,9):
        # Identify the continuous upper run, rejecting overhanging boughs.
        r=np.interp(s,[-21,-13,-5,0,3,6,8],[1.04,1.18,1.31,1.43,1.68,2.02,3.19])
        u=np.interp(s,[-21,-12,0,3,7,8],[-.13,-.19,0,-.17,-.84,-.96])
        roof=np.interp(s,[-21,-14,-6,0,4,6,8],[-.63,.98,2.29,3.4,4.02,4.86,6.4])
        m=(abs(axis-s)<.6)&(abs(off-u)<.63)&(abs(z-roof)<(.81 if s<6 else 1.8))
        if m.sum()<4:raise ValueError(('Not enough surface returns',s,m.sum()))
        # Correct the narrow top strip back to the apex.
        top=np.median(z[m]+r-np.sqrt(r*r-(off[m]-u)**2))
        sections.append([s,round(float(u),2),round(float(top),2),round(float(r),2),int(m.sum())])
    return dict(name='Tunnel Log',source='LA4246',dimensions=NPS+'faqtunnel.htm',trail='https://www.nps.gov/thingstodo/tunnel-log.htm',
                images=['sq5','sq7'],origin=GATE.tolist(),lonLat=list(LL['seq'].transform(*GATE)),axis=AXIS.tolist(),
                station=round(station,3),fromStart=round(station-GIANT[0],3),roadElevation=round(floor,3),
                width=17*.3048,clearance=round(8*.3048,4),yearFallen=1937,
                method='Upper surface measured. Radius and axis offsets fitted by eye. The cut and hidden underside are reconstructed.',
                columns=['axis towards roots','offset along local right','top above road','approximate radius','supporting returns'],
                sections=sections)

def sherman():
    a=returns('LA4349')
    xy=a[:,:2]-STEM
    dist=np.linalg.norm(xy,axis=1)
    floor=float(np.median((a[:,2]-a[:,3])[(dist>4)&(dist<7)]))
    z=a[:,2]-floor
    rows=[]
    for lo,hi in [(.25,1.25),(1.25,2.5),(2.5,4),(4,6),(6,10),(10,14),(14,17),(17,19.6),(19.6,26)]:
        p=xy[(dist<5.6)&(z>=lo)&(z<hi)]
        def residual(u):
            return np.linalg.norm(p-u[:2],axis=1)-u[2]
        fit=least_squares(residual,[0,0,2.65],loss='cauchy',f_scale=.14)
        if not fit.success:raise ValueError(fit.message)
        e,n,r=fit.x
        rows.append([round(.5*(lo+hi),2),*np.round([e,n,r],3).tolist(),len(p),int(np.sum(abs(fit.fun)<.14))])
    root=STEM+np.median(np.array(rows)[4:,1:3],axis=0)
    roof=float(np.max(z[dist<12]))
    if not (80<roof<87 and abs(rows[-2][3]*2-5.3)<.29):raise ValueError((roof,rows[-2]))
    # Recover the large, asymmetrical stacks of foliage in the crown.
    # Aggregate in 2 m cells, only close to the shaft. Discard isolated hits.
    centers=[]
    indices=np.floor(np.c_[a[:,:2]-root,z]/2).astype(int)
    inside=(dist<13)&(z>=40)&(z<86)
    cells,hits=np.unique(indices[inside],return_counts=True,axis=0)
    for (x,y,k),count in zip(cells,hits):
        if count<13:continue
        centers.append([int(x*2+1),int(y*2+1),int(k*2+1),int(count)])
    return dict(name='General Sherman Tree',source='LA4349',dimensions=NPS+'learn/nature/sherman.htm',
                images=['sq29'],origin=np.round(root,3).tolist(),lonLat=list(LL['seq'].transform(*root)),
                axisReference=STEM.tolist(),soil=round(floor,2),observedTop=round(roof,2),
                published=dict(height=83.8,maximumDiameterAtBase=11.1,diameter18_3=5.3,diameter54_9=4.3,firstLargeBranch=39.6),
                method='Predominant ring under the crown enclosed by the path. Circle fits to the lower 26 m only. Boughs may include adjacent trees.',
                columns=['height','east from reference','north from reference','radius','returns','within 14 cm'],
                sections=rows,crownColumns=['east from stem','north from stem','height','returns in 2 m cell'],crown=centers)

def study():
    return dict(units='metres, NAD83 UTM 11N and NAVD88',tunnel=log(),sherman=sherman())

if __name__=='__main__':
    data=study()
    write(DATA/'timber.json',data)
    print('Tunnel',data['tunnel']['fromStart'],data['tunnel']['sections'][21])
    print('Sherman',data['sherman']['origin'],data['sherman']['observedTop'],data['sherman']['sections'][-2])
