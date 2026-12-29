"""Pavement, road furniture and race-only direction boards."""
import sys
import numpy as np
from country import ROOT,GRAVEL,TRAILS,GRADES,unit,smooth
from roads import band
from geometry import rgb,grid
from places import Frame
from signs import arch
sys.path.append(str(ROOT/'web/gpu/parks/island_time'))
from furniture import on_course,turn_board,pennants,park_sign

TONE={'neck':'746860','south261':'76685f','return':'756861','east':'756861','mexican':'756861',
      'ascent':'83766a','high':'746962','bear':'776f69','gate':'78726a','visitor':'81796f'}
LIFT={'south':-.037,'nature':-.042,'neck':.008,'high':.014,'bear':.022,'gate':.031,'visitor':.039,
      'driveIn':.018,'driveOut':.018,'circle':.025,'lot':.063,'lotEast':.087,'camp':.068,
      'muley':-.016,'return':-.024,'mexican':.019,'east':-.014,'valley':.007,'south261':-.005}
def edge(g,p,r,a,b,side,tint,step,lift,unpaved):
    """Close both edges against the real triangles, even at a stacked turn."""
    n=max(1,round((b-a)/step))
    s=np.linspace(a,b,n+1)
    half=np.interp(s,r.axis,r.width)
    reach=1.08 if r.material!=2 else .48
    d=np.array([0.,.47,1.])
    size=half[:,None]+d*reach
    points=r.pos(np.broadcast_to(s[:,None],size.shape).ravel(),side*size.ravel()).reshape(n+1,3,3)
    base=p.field(points[:,:,0],points[:,:,2])-points[:,:,1]
    # Do not pass a long sloping face through the lower step of a trail.
    drop=np.minimum(-.63,np.minimum.reduce(base,axis=1)-.43)
    points[:,0,1]+=lift
    points[:,1,1]+=lift-.073+.047*np.minimum(-.1,drop)
    points[:,2,1]+=drop
    normal=unit(np.cross(np.gradient(points,axis=1),np.gradient(points,axis=0)))*side
    uv=np.stack([side*size,np.broadcast_to(s[:,None],size.shape)],axis=-1)
    # Material 6. Paved edges keep alpha 255. Gravel stores distance
    # from the ribbon on 0...0.5 so it works on variable-width bays too.
    if unpaved:
        tint=np.column_stack((np.broadcast_to(rgb(tint),(len(d),3)),.5*d))
    for k in range(0,n,80):
        part=slice(k,k+81)
        g.static(grid(points[part],tint,6,uv[part],normal[part]),end=1780)

def paving(g,p):
    for r in p.area.roads:
        k=r.name
        walk=k in TRAILS
        lift=LIFT.get(k,.049 if walk else .0)
        step=.56 if walk else .68 if r.loop or k in ('ascent','valley','neck','camp','drive') else 1.65
        def width(s):return np.interp(s,r.axis,r.width)
        boundaries=[0.,*GRADES.get(k,()),r.axis[-1]]
        for a,b in zip(boundaries,boundaries[1:]):
            gravel=r.kind[np.searchsorted(r.axis,(a+b)/2)]==4
            dirt={'ascent':'d6a377','valley':'dd8e5e','neck':'d5b884','muley':'d7ab79',
                  'point':'dfbf88','ledge':'e5c897','riverbend':'deb178','under':'d49666'}.get(k,'d7ac78')
            if gravel or walk:kind,color=3,dirt
            elif k in TONE:kind,color=41,[*rgb(TONE[k]),np.clip(round(100*(r.half-3)),0,254)/255]
            else:kind,color=2,'726865' if k=='drive' else '81756b'
            # Match the actual edge of the graded ribbon through the
            # extra width at parking bays and around the tightest turns.
            band(g,r,a,b,[lambda s:-width(s),0,width],[lift]*3,color,kind,step,
                 uv=[-r.half,0,r.half],limit=6520 if k in ('ascent','valley','south261') else 3540 if r.through else 1830)
            for side in (-1,1):edge(g,p,r,a,b,side,dirt if gravel or walk else 'bf8a64',step,lift,gravel or walk)

def flag_finish(g,r,end):
    # Keep the east gate and folded ridges visible past the painted finish.
    for sign in [-1,1]:
        f=Frame(g,r.pos(end,sign*4.065),r.bearing(end))
        f.box(0,.78,0,.24,3.18,.26,'8c4d34',mode=1)
        f.box(0,2.38,0,.28,.16,.28,'f4be46',15,mode=1)
        f.box(0,.174,0,.54,.8,.57,'563627',mode=1)
        for i in range(4):
            for j in range(7):
                f.box(sign*.153*i,1.26+j*.142,.17,.156,.146,.082,
                      'ffe4a3' if (i+j)%2 else '192f35',9,mode=1)
        g.pads.append((*f.o[[0,2]],2.15))
    x=np.linspace(-3.48,3.48,25)
    for j in range(24):
        for i in range(2):
            band(g,r,end+(i-1)*.33,end+i*.33,x[j:j+2],[.067]*2,
                 'f9e9ba' if (i+j)%2 else '1b3334',16,mode=1,limit=239)

def race(g,t):
    if not t.race:return
    r,start,end,sections=t.race
    arch(g,r,start,False,t.title)
    if t.code in ('VALL','MOKI'):flag_finish(g,r,end)
    else:arch(g,r,end,True,t.title)
    area=t.areas[0]
    omit=[]
    for key,ends in area.junctions.items():
        from alignment import TIES
        for join,parent in zip(ends,TIES[key]):
            if parent==r.name and start<join<end:omit.append(join)
    def clear(s):
        if any(abs(s-v)<21. for v in omit):return False
        if t.code=='MOKI' and (3195<s<3345 or 2640<s<2704):return False
        return True
    for s in np.arange(start+94,end-83,335. if t.code=='VALL' else 276.):
        if not clear(s):continue
        f=Frame(g,r.pos(s),r.bearing(s))
        on_course(f,'pennants-'+r.name,359,pennants,r.width[np.searchsorted(r.axis,s)]+.88)
    # Read the angle before entering a hairpin. A sequence of two
    # chevrons round the apex makes the way out legible at low speed.
    yaw=np.unwrap(np.arctan2(r.forward[:,0],-r.forward[:,1]))
    prev=-300.
    for s in np.arange(start+31,end-23,4.):
        j=np.searchsorted(r.axis,s)
        delta=yaw[j+34]-yaw[j-33]
        spacing=11.6 if abs(delta)>1.04 else 27
        if abs(delta)<.229 or s-prev<spacing or not clear(s):continue
        turn=np.sign(delta)
        pos=r.pos(s,-turn*(r.width[j]+.98))
        if area.gap(pos[None,[0,2]])[0]<.66:continue
        prev=s
        f=Frame(g,pos,r.bearing(s)-.23*turn)
        on_course(f,f'bend-{turn}',284,turn_board,turn)

SIGNS=[
 ('south261',1289,1,'GOOSENECKS','STATE PARK'),('neck',92,1,'UTAH 316','GOOSENECKS'),
 ('neck',5357,1,'GOOSENECKS','STATE PARK'),('neck',5596,1,'SAN JUAN','OVERLOOK'),
 ('neck',5791,1,'EAST RIM','CAMPING'),('neck',6085,-1,'GOOSENECKS','OVERLOOK'),
 ('south261',9896,1,'VALLEY OF THE GODS','EAST TURN'),('return',178,-1,'VALLEY OF THE GODS','BEARS EARS'),
 ('valley',85,1,'VALLEY OF THE GODS','BEARS EARS'),('valley',174,1,'VALLEY ROAD','LOST & FOUND'),
 ('valley',10938,1,'CASTLE BUTTE','NORTH BEND'),('valley',26021,1,'MOKI DUGWAY','UTAH 261'),
 ('valley',26112,-1,'VALLEY OF THE GODS','BEARS EARS'),('ascent',354,1,'MOKI DUGWAY','STEEP GRADE'),
 ('ascent',729,1,'UTAH 261','GRAVEL'),('ascent',4940,1,'MULEY POINT','WEST TURN'),
 ('ascent',5280,-1,'MOKI DUGWAY','STEEP GRADE'),('muley',7896,-1,'MULEY POINT','OVERLOOK'),
 ('high',183,1,'CEDAR MESA','UTAH 261'),('high',31274,1,'UTAH 95','WEST TURN'),
 ('bear',2640,1,'NATURAL BRIDGES','UTAH 275'),('gate',5570,1,'NATURAL BRIDGES','NATIONAL MONUMENT'),
 ('visitor',186,1,'NATURAL BRIDGES','NATIONAL MONUMENT'),('visitor',857,1,'VISITOR CENTER','LOST & FOUND'),
 ('visitor',1543,1,'CAMPGROUND','RIGHT TURN'),('drive',48,1,'BRIDGE VIEW DR','ONE WAY'),
 ('drive',2170,1,'SIPAPU','VIEWPOINT'),('drive',3160,1,'SIPAPU','TRAIL'),
 ('drive',6794,1,'KACHINA','VIEWPOINT'),('drive',9913,1,'OWACHOMO','VIEWPOINT'),
 ('drive',13948,1,'VISITOR CENTER','MONUMENT EXIT')]

def signs(g,p):
    area=p.area
    for key,s,side,title,note in SIGNS:
        if key not in area.by:continue
        r=area.by[key]
        pos=r.pos(s,(r.half+3.35)*side)
        if area.gap(pos[None,[0,2]])[0]<2.8:continue
        f=Frame(g,pos,r.bearing(s)+(0 if side>0 else np.pi)-.13*side)
        y=np.array([f.p(k,0,0) for k in (-1.31,1.31)])
        f.o[1]=float(p.field(y[:,0],y[:,2]).max())-.043
        if abs(f.o[1]-r.pos(s)[1])>1.46:continue
        park_sign(f,title,note)
    # Reflector posts on the outside of the harder bends.
    for r in area.roads:
        if r.name not in ('south261','high','ascent','neck','drive','gate','bear'):continue
        s=np.arange(18.,r.axis[-1]-16.,15. if r.name in ('neck','ascent') else 19.)
        yaw=np.unwrap(np.arctan2(r.forward[:,0],-r.forward[:,1]))
        change=np.interp(s+16,r.axis,yaw)-np.interp(s-16,r.axis,yaw)
        q=abs(change)>.118
        for a,b,_ in r.spans:q&=(s<a-5)|(s>b+5)
        if not q.any():continue
        side=-np.sign(change[q])*(np.interp(s[q],r.axis,r.width)+1.02)
        at=r.pos(s[q],side)
        keep=area.gap(at[:,[0,2]])>.87
        base=at[keep]
        theta=np.interp(s[q][keep],r.axis,yaw)
        g.box(base+[0,.14,0],[.133,1.68,.122],'715139',theta,end=305)
        g.box(base+[0,.85,0],[.146,.17,.133],'f9e7b4',theta,9,end=311)
        g.box(base+[0,.937,0],[.15,.064,.141],'ffae2c',theta,15,end=315)
