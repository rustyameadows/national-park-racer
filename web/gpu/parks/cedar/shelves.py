"""The Moki road cut. Keep the runs of the road and the rock between
them in one continuous piece, including the hairpins and their slopes.

At distance this prevents a broad terrain triangle from filling in a road
bench. Up close the rock between two grades can actually hang over a
weathered joint. The 1 m road bed used for the tyres is preserved through
the centre of the detailed mesh. Authored strata and clefts are relief,
not a claim to have surveyed each loose slab or rock fracture.
"""
from basin_pack import *
from outcrops import (Face,PARTS,ramp,norm,blocks,exposure,vertex_normals,
                       lod,relax,fast_simplification,DATUM,SCALE,SUN)
from scipy.ndimage import map_coordinates,maximum_filter
from pathlib import Path
from blocks import bytes_on_disk
import json

# Reference sections along the drive, upper terraces to the dark foot.
# The second number is the strength of the undercut BELOW that ledge.
# Long thick beds near the cap. Thin resistant partings between the lower
# ochre and cinnamon beds. The mark for a course gradually dips south.
BEDS=[
 (1580,.24),(1597,.32),(1623,.41),(1647,.26),(1651,.2),(1662,.41),(1667,.42),
 (1673,.49),(1675,.3),(1682,.52),(1687,.17),(1692,.43),(1696,.3),(1701,.42),
 (1705,.61),(1708,.24),(1713,.39),(1715,.21),(1722,.48),(1724,.56),(1733,.61),
 (1737,.27),(1742,.74),(1747,.44),(1753,.57),(1758,.89),(1762,.78),(1763.8,.31),
 (1767,.38),(1772,.88),(1776,.27),(1780,.71),(1787,1.16),(1789,.38),(1792,.48),
 (1798,.67),(1802,.51),(1806,.28),(1810,.65),(1812,.34),(1818,.93),(1820,.51),
 (1829,.72),(1833,.68),(1836,.53),(1837.4,.17),(1843,.73),(1846,.26),(1850,.47),
 (1857,.85),(1861,.42),(1863,.27),(1867,.49),(1872,.82),(1878,.46),(1881,.52),
 (1885,.73),(1887,.34),(1895,.51),(1901,.62),(1905,.31),(1908,.31),(1910,.81),
 (1911.7,.25),(1918,.66),(1921,.21),(1925,.77),(1927.2,.22),(1931.3,.42),
 (1934.7,.71),(1936.1,.41),(1938.4,.61),(1940.2,.21),(1943.6,.78),(1944.3,.23),
 (1948.1,.36),(1950.8,.51),(1954,.44),(1959,.38),(1970,.55),(1993,.46),(2032,.28)]
MOKI=Face('dugway',0,152,552,632,1510,(),detail=799000,light=88800,pitch=1.15,skirt=73)

MULEY=Face('muley',-4636,4716,494,405,1531,(),detail=359000,light=43500,pitch=1.03,skirt=62)

def imprint(face):
    """Reproduce the ground worker's half-metre line-distance field on
    whole-metre vertices. Use the same priority at the 261 junction.
    """
    x0=face.x-face.rx
    z0=face.z-face.rz
    a=ground()[z0-Z:z0-Z+2*face.rz+1,x0-X:x0-X+2*face.rx+1]
    h=np.rint(a*14)/14
    dist=np.full(a.shape,700.,'f4')
    shoulder=np.full(a.shape,2.35,'f4')
    grade=h.copy()
    kind=np.zeros(a.shape,'u1')
    widths=allowances()
    for name,rank,path,y in routes():
        p=np.rint(path*10)*.1-[x0,z0]
        w=np.full(len(p),3.64 if rank==6 else 2.35)
        if name in widths:
            w+=np.round(24*np.interp(np.arange(len(p)),*np.array(widths[name]).T))/24
        m=np.minimum(p[1:],p[:-1]);n=np.maximum(p[1:],p[:-1])
        ok=np.all(n>=-11,axis=1)&np.all(m<=np.array(a.shape)[::-1]+10,axis=1)
        for j in np.where(ok)[0]:
            k=j+1
            x,z=p[j];u,v=p[k]
            dx,dz=u-x,v-z
            r=1/(dx*dx+dz*dz)
            i0,l0=np.clip(np.floor(m[j])-10,0,np.array(a.shape)[::-1]).astype(int)
            i1,l1=np.clip(np.ceil(n[j])+11,0,np.array(a.shape)[::-1]).astype(int)
            xx=np.arange(i0,i1)-x
            zz=np.arange(l0,l1)[:,None]-z
            t=np.clip((xx*dx+zz*dz)*r,0,1)
            d=np.hypot(xx-dx*t,zz-dz*t)
            region=np.s_[l0:l1,i0:i1]
            s=dist[region];old=kind[region];b=shoulder[region]
            extra=w[j]+(w[k]-w[j])*t
            take=(d<=10)&np.where(old==rank,d<s,
                np.where(s<b,(d<extra)&(rank>=old),(d<extra)|(d<=s)))
            s[take]=d[take];b[take]=extra[take];old[take]=rank
            grade[region][take]=y[j]+t[take]*(y[k]-y[j])
    gap=np.rint(dist*384)/384-shoulder
    height=grade+(h-grade)*ramp(.48,3.28,gap)
    return height,gap

def partition(v,tri,split):
    """Subdivide selected edges, including BOTH incident triangles."""
    chosen=tri[split]
    edges=np.concatenate([chosen[:,[0,1]],chosen[:,[1,2]],chosen[:,[2,0]]])
    if not len(edges):return v,tri
    def encode(a,b):
        return np.minimum(a,b).astype('i8')*len(v)+np.maximum(a,b)
    keys=np.unique(encode(*edges.T))
    midpoint=.5*(v[keys//len(v)]+v[keys%len(v)])
    lookup=np.r_[keys,-1]
    a,b,c=tri.T
    def query(a,b):
        k=encode(a,b)
        i=np.searchsorted(keys,k)
        return np.where(lookup[i]==k,i+len(v),-1).astype('i4')
    u,w,t=query(a,b),query(b,c),query(c,a)
    total=(u>=0).astype('i1')+(w>=0)+(t>=0)
    parts=[tri[total==0]]
    def emit(mask,*rows):
        for r in rows:parts.append(np.column_stack([p[mask]for p in r]))
    for i in range(3):
        emit((total==1)&(u>=0),(a,u,c),(u,b,c))
        emit((total==2)&(t<0),(a,u,c),(u,w,c),(u,b,w))
        a,b,c=b,c,a
        u,w,t=w,t,u
    emit(total==3,(a,u,t),(u,b,w),(t,w,c),(u,w,t))
    return np.vstack([v,midpoint]),np.vstack(parts)

def refine(height,gap,face):
    # The 1 m elevation field is very steep on a cut between opposing
    # grades. Equally spaced xz samples can be 15 m apart vertically.
    # Trace the surface every 60 cm of rise, then weld at the identical
    # edge crossings. Every terrace remains part of the same solid.
    from skimage.measure import marching_cubes
    z0=face.z-face.rz;x0=face.x-face.rx
    h=height.copy()
    edges=ramp(.33,1.58,gap)
    h+=edges*(gaussian_filter(h,.711)-h)*.41
    n,m=h.shape
    vertices=[];triangles=[]
    dy=.6
    count=0
    chunk=112
    for j in range(0,n-1,chunk):
        for i in range(0,m-1,chunk):
            area=h[j:j+chunk+1,i:i+chunk+1]
            floor=int(np.floor(area.min()/dy))-1
            values=np.arange(floor,int(np.ceil(area.max()/dy))+2,dtype='f4')*dy+.023
            a=area[None,:,:]-values[:,None,None]
            p,f,_,_=marching_cubes(a,0,method='lorensen')
            points=p[:,[2,0,1]]
            points[:,0]+=i
            points[:,1]=points[:,1]*dy+values[0]
            points[:,2]+=j
            vertices.append(points)
            triangles.append(f+count)
            count+=len(points)
    q=np.vstack(vertices)
    f=np.vstack(triangles)
    del vertices,triangles
    i,j,k=np.rint(q*1024).astype('i8').T
    key=(j<<42)+(i<<21)+k
    _,ids,recode=np.unique(key,return_index=True,return_inverse=True)
    v=q[ids]
    f=recode[f].astype('i4')
    ok=(f[:,0]!=f[:,1])&(f[:,1]!=f[:,2])&(f[:,0]!=f[:,2])
    f=f[ok]
    print('carriageway volume',len(v),len(f),flush=True)
    def read(im,p):
        return map_coordinates(im,[p[:,2],p[:,0]],order=1,mode='nearest')
    mid=v[f].mean(1)
    d=read(gap,mid)
    slope=np.hypot(*np.gradient(h))
    keep=(d>.61)&(d<22.1)&(read(slope,mid)>.53)
    v,f=partition(v,f,keep)
    d=read(gap,v)
    v[:,0]+=x0;v[:,2]+=z0
    return v,f,d

def chisel(p,size,rng):
    # Periodic lattice. Only evaluate coordinates on the surface. A dense
    # 3D volume at the finest pitch would allocate over 60 GiB of air.
    grid=rng.uniform(-1,1,(113,71,137)).astype('f4')
    return map_coordinates(grid,(p/np.array(size,dtype='f4')).T,order=1,mode='grid-wrap')

def cleave(v,f,dist,face):
    x,y,z=v.T
    n=vertex_normals(v,f)
    valid=ramp(.91,2.92,dist)
    # Relax the vertical creases without shifting the driving lane.
    steep=ramp(.108,.36,1.-n[:,1])
    weight=valid*(.37+.63*steep)
    softened=relax(v.copy(),f,6)
    v+=(softened-v)*weight[:,None]*.719
    n=norm(relax(vertex_normals(v,f),f,5))
    if face==MULEY:return point_cut(v,f,dist,n,face)
    rng=np.random.default_rng(6501+face.x+face.z)
    p=v.copy();p[:,1]-=face.foot
    lump=chisel(p,(17.,5.2,13.),rng)
    talus=chisel(p,(4.36,2.31,5.),rng)
    flake=chisel(p,(.842,.62,1.04),rng)
    fault=chisel(p,(3.863,17.42,4.956),rng)
    seam=chisel(p,(1.291,7.726,1.677),rng)
    dust=chisel(p,(.352,.372,.433),rng)
    grain=chisel(p,(28.9,.569,17.75),rng)
    base=1.-n[:,1]
    wall=ramp(.045,.331,base)
    # Above the first switchback the cap is a pale, thick-bedded visor.
    # The freestanding nose above the lower switchbacks has a deeply cut
    # red rib under a broken rim and a fan of splintered blocks below.
    shelf=np.exp(-((x+68)/64.)**2-((z-46)/156.)**2)
    brow=np.exp(-((x-208)/59.)**2-((z-281)/185.)**2)
    lower=np.exp(-((x+110)/330.)**2-((z-252)/165.)**2)
    t=y+.0132*x-.0067*z+.388*lump+.137*talus+.043*flake
    values,bites=np.array(BEDS).T
    index=np.searchsorted(values,t).clip(1,len(values)-1)
    lip=t-values[index-1];width=values[index]-values[index-1]
    part=lip/width
    # Alternate a thin, dark recess with a proud, sunlit lower edge.
    groove=(np.exp(-((lip-.175)/(.153+.036*width))**2)+
            .43*np.exp(-((lip-.801)/.116)**2)*ramp(2.,4.4,width))
    course=bites[index-1]*(.821*np.exp(-((part-.412)/.24)**2)-1.71*groove-.088)
    cleft=np.maximum(1-np.abs(fault+.086*flake)*9.,0)**1.29
    joint=np.maximum(1-np.abs(seam+.197*fault)*7.6,0)**1.21
    crust=.314*talus+.518*lump+.209*flake+.096*dust+.207*grain+.125*fault
    chasm=cleft*.609+.296*joint
    # Follow the dark broken upper shelves past the big south-pointing
    # nose and lose the broad visor again below the two central cuts.
    prow=np.exp(-((x-82)/75.)**2-((z-312)/168.)**2)
    step=(.976+1.144*shelf+1.106*brow+.302*lower+.516*prow)
    height=wall*(step*course+1.231*crust-1.174*chasm)
    depth=np.minimum(face.rx-np.abs(x-face.x),face.rz-np.abs(z-face.z))
    taper=ramp(.11,face.skirt,depth)
    weight=taper*valid
    # Low-slope hills cannot carry a cliff-sized cut. Prevent thin
    # teeth where a soft bench transitions into a steep face. Keep
    # the shadow lip but remove isolated tips within a bedding plane.
    push=(.08+.21*wall+(.156+.673*wall)*height+.142*base)*weight
    push=relax(push.copy()[:,None],f,2).ravel()*.34+push*.66
    push=np.minimum(push,np.maximum(0.,dist-.83))
    x+=n[:,0]*push;z+=n[:,2]*push
    y+=weight*(wall*(.097*flake+.076*talus+.095*grain)+.021*dust)
    # Let both copies meet on a wide strip with the original height.
    # Only the final few metres of the outer edge need to turn under.
    y-=9*(1-ramp(1.,face.skirt*.58,depth))**2
    cavity=1+weight*wall*(.244*course-.505*chasm+.229*crust)
    shade=exposure(v,vertex_normals(v,f),face)
    return np.stack([cavity.clip(.452,1.14),shade],axis=1)

def point_cut(v,f,dist,n,face):
    """Square-jointed limestone terraces at the south end of the point.
    Preserve each 1 m cap and especially the bare area beyond the road.
    """
    rng=np.random.default_rng(899196)
    x,y,z=v.T
    u=x+4698;w=z-4782
    p=v.copy()
    p[:,0]=.81*u+.586*w
    p[:,1]=y-1800
    p[:,2]=.81*w-.586*u
    relief=chisel(p,(19,9.5,15.2),rng)
    joint=chisel(p,(5.63,16.3,3.91),rng)
    spall=chisel(p,(.885,.8,1.22),rng)
    roll=chisel(p,(6.6,1.7,7.1),rng)
    courses=np.array([1490,1544,1561,1587,1593,1602,1629,1642,1665,1671,
       1675,1678,1692,1703,1715,1721,1727,1737,1743,1751,1758,1768,1773,
       1778,1782,1790,1791.3,1794.8,1804,1816.2,1822.1,1824,1827,1834,
       1839,1846,1859,1866.5,1872,1877,1882.8,1886,1888,1893,1897.4,1901,
       1904.6,1906.6,1909.3,1912.7,1916.6,1919.4,1920.1,1922.4,1923.7,1926.5,1933,1947,1955,1982])
    t=y+.003*u+.006*w+.339*relief+.147*spall
    part=np.interp(t,courses,np.arange(len(courses)))%1.
    notch=np.exp(-((part-.12)/.143)**2)
    lower=1.-ramp(1790.,1908.,y)
    west=np.exp(-((u+99.)/61.)**2-.3*((w+21.)/82.)**2)
    visor=np.exp(-((u-34.)/119.)**2-((w-24.)/44.)**2)
    bench=(.23+.528*lower+.723*west+.279*visor)
    rock=ramp(.041,.315,1-n[:,1])
    # Crossing fractures run through more than one shelf at a time.
    gouge=np.maximum(0.,1.-np.abs(joint+spall*.123)*8.2)
    tooth=.873*np.exp(-((part-.482)/.296)**2)-1.68*notch
    crumb=.48*roll+.274*spall+.628*relief
    edge=np.minimum(face.rx-abs(x-face.x),face.rz-abs(z-face.z))
    paint=ramp(.38,2.4,dist)*ramp(.4,face.skirt,edge)
    protrude=rock*(.423+tooth*bench+.87*crumb-.952*gouge)
    reach=paint*np.minimum(protrude,np.maximum(0.,dist-.67))
    x+=n[:,0]*reach;z+=n[:,2]*reach
    y+=paint*(.025+rock*(.127*spall+.091*roll))
    y-=10*(1-ramp(1.,face.skirt*.78,edge))**2
    cavity=1.+paint*rock*(.142*crumb-.339*notch-.272*gouge+.089*tooth)
    sun=exposure(v,vertex_normals(v,f),face)
    return np.stack([np.clip(cavity,.39,1.13),sun],axis=1)

def refit(bundle,indices,face,bed,gap,tolerance):
    # Quadrics may replace a long, nearly flat section with a single
    # triangle a few centimetres above the surface. Refit ONLY the
    # carriageway to the physics triangles. Share each new vertex with
    # all its incident neighbours, including the verge.
    def sample(p):
        x=np.clip(p[:,0]+face.rx-face.x,0,bed.shape[1]-1.001)
        z=np.clip(p[:,2]+face.rz-face.z,0,bed.shape[0]-1.001)
        i=x.astype('i4');j=z.astype('i4')
        s=x-i;t=z-j
        def grid(h):
            return np.where(s+t<=1,h[j,i]*(1-s-t)+h[j,i+1]*s+h[j+1,i]*t,
                    h[j+1,i+1]*(s+t-1)+h[j+1,i]*(1-s)+h[j,i+1]*(1-t))
        return grid(bed)-DATUM,grid(gap)
    p=bundle[:,:12].copy().view('<f4')/SCALE
    v=np.column_stack([p,bundle[:,16:18],bundle[:,12:15].copy().view('i1')]).astype('f4')
    tri=indices.reshape(-1,3).astype('i4')
    for n in range(6):
        y,d=sample(v)
        v[:,1]+=(y-v[:,1])*ramp(.35,-.51,d)
        if n==5:break
        take=(d[tri].min(1)<1.85)
        chosen=tri[take]
        if not len(chosen):break
        positions=v[chosen,:3]
        split=np.zeros(len(chosen),bool)
        for c in (positions.mean(1),.5*(positions[:,0]+positions[:,1]),
                  .5*(positions[:,1]+positions[:,2]),.5*(positions[:,2]+positions[:,0])):
            height,dist=sample(c)
            split|=(dist<-.442)&(np.abs(height-c[:,1])>tolerance)
        keep=take.copy()
        keep[take]=split
        if not keep.any():break
        v,tri=partition(v,tri,keep)
    a=np.zeros((len(v),32),'u1')
    a[:,:12].view('<f4')[:]=v[:,:3]*SCALE
    a[:,12:15].view('i1')[:]=np.rint(v[:,5:8])
    floor=d<-.182
    a[floor,12:15]=np.rint(vertex_normals(v[:,:3],tri)[floor]*127.).astype('i1').view('u1')
    a[:,16:18]=np.rint(v[:,3:5]).clip(0,255)
    a[:,28]=33
    return a,tri.astype('<u4').ravel()

def draw_cells(a,idx,side):
    """Spatial index without duplicating a single vertex at a seam."""
    points=a[:,:12].copy().view('<f4')/SCALE
    faces=idx.reshape(-1,3)
    mid=points[faces].mean(1)
    keys=np.floor(mid[:,0]/side)+2048*np.floor(mid[:,2]/side)
    order=np.argsort(keys,kind='stable')
    cells,counts=np.unique(keys,return_counts=True)
    start=0;draws=[]
    f=faces[order]
    for n in counts:
        pos=points[f[start:start+n].ravel()]
        lo=pos.min(0);hi=pos.max(0)
        draws.append([int(start*3),int(n*3),*((lo+hi)*.5).round(2).tolist(),
                      *((hi-lo)*.5+.1).round(2).tolist()])
        start+=n
    return f.ravel(),draws

def bake(face=MOKI):
    height,gap=imprint(face)
    print('height',height.shape,height.min(),height.max(),flush=True)
    cache=CACHE/('cut-axis.npz' if face==MOKI else face.key+'-axis.npz')
    if '--cache' in sys.argv:
        values=np.load(cache)
        v,f,attributes=values['v'],values['f'],values['attributes']
    else:
        v,f,d=refine(height,gap,face)
        print('carving',len(v),len(f),flush=True)
        attributes=cleave(v,f,d,face)
        print('carved',flush=True)
        np.savez(cache,v=v,f=f,attributes=attributes)
    data=[]
    for count in [face.light,face.detail]:
        a,idx=lod(v,f,attributes,count,face)
        a,idx=refit(a,idx,face,height,gap,.004 if count==face.detail else .025)
        ny=a[:,13].view('i1')/127
        a[:,15]=np.rint(127*ramp(.05,.275,1-ny)).astype('i1')
        # .6 distinguishes an exposed bench (accept road paint) from a
        # sculpted tower (1.0) or an ordinary rolling terrain tile (.0).
        a[:,19]=153
        a[:,20:28].view('<f4')[:,1]=.19
        idx,draws=draw_cells(a,idx,128 if count==face.detail else 288)
        files=dict(vb=store(a,predict=True),ib=store(idx,predict=True))
        data.append(dict(**files,count=len(idx),draws=[[round(v,3)for v in row]for row in draws]))
        print('baked',len(idx)//3,'triangles',round(bytes_on_disk(files)/1e6,2),'MB',flush=True)
    info=dict(name=face.key,box=[face.x,face.z,face.rx,face.rz,face.foot,face.skirt],
              top=round(float(v[:,1].max()),2),near=data[1],far=data[0],shelf=True)
    (PARTS/(face.key+'.json')).write_text(json.dumps(info,separators=(',',':')))
    return info

if __name__=='__main__':
    if '--muley' not in sys.argv:bake(MOKI)
    if '--moki' not in sys.argv:bake(MULEY)
