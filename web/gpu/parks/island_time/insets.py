"""Metre detail on the Kīlauea sheet, registered to the contact triangles.

Each 128 m cell has either no page or 129 × 129 signed residuals at 1/64 m.
The prefix is a row-major list of 1-based page IDs. Every fourth sample is
exactly zero along both axes. The fine and regional meshes agree at every
shared vertex, including the outside edge, as the camera changes scale.
"""
import numpy as np
from scipy.ndimage import distance_transform_edt, map_coordinates

from strata import SHELVES, sheet
from landform import smooth

METRES=128
SIDE=METRES+1
SIZE=SIDE*SIDE
UNITS=64


def triangle(a,b,c,d,s,t):
    return np.where(s+t<=1,a+(b-a)*s+(c-a)*t,d+(c-d)*(1-s)+(b-d)*(1-t))


def upsample(h,step):
    """Use the same minor diagonal as the terrain and kart, even on cliffs."""
    z,x=np.ogrid[:(len(h)-1)*step+1,:(h.shape[1]-1)*step+1]
    i=np.minimum(x//step,h.shape[1]-2)
    j=np.minimum(z//step,h.shape[0]-2)
    return triangle(h[j,i],h[j,i+1],h[j+1,i],h[j+1,i+1],
                    (x/np.float32(step)-i.astype('f')),(z/np.float32(step)-j.astype('f')))


def pages(p,key):
    _,(x,z),dx,dz,pitch=SHELVES[key]
    h,w,_=sheet(key)
    # Go beyond the flight edges so that a parent cut exactly on a
    # 128 m boundary still has the last four samples supporting its rim.
    bounds=np.array([x,z,x+dx*pitch,z+dz*pitch])
    a,b=np.floor_divide(bounds[:2],METRES)*METRES
    X,Z=-np.floor_divide(-bounds[2:],METRES)*METRES
    sl,_=p.selection(a,b,X,Z)
    buffer=distance_transform_edt(p.kind[sl]!=4)*4.
    # Weight fades at the measured edge. Never undo any of the grade
    # within the playable width or interfere with approaches to a deck.
    road=smooth(6.,15.,buffer).astype('f')
    desired=np.zeros((Z-b+1,X-a+1),'i2')
    for j in range(0,Z-b,METRES):
        row=slice(j,j+METRES+1)
        cols=np.arange(a,X+1,dtype='f')
        rows=np.arange(b+j,b+j+METRES+1,dtype='f')
        u,v=np.meshgrid((cols-x)/pitch-.5,(rows-z)/pitch-.5)
        target=map_coordinates(h,[v,u],order=1,mode='nearest')
        mask=map_coordinates(w,[v,u],order=1,mode='constant')
        r=j//4
        if key=='edge':target=np.where(target<=.16,-3.8,target)
        if key=='collapse':
            # Match the wider HVO study edge in landform.surface.
            mask*=smooth(.3,.99,mask)
        if key=='Puhimau':
            # The cut along Chain of Craters stops short of the rim.
            # Check that grading cannot propagate into the drop again.
            parent=p.y[sl][r:r+33]+p.area.origin[2]
            zs=rows[::4,None]
            xs=cols[None,::4]
            wall=(abs(xs+5215)<48)&(zs<-4782)&(zs>-4890)
            if np.max(abs(parent-target[::4,::4])[wall],initial=0.)>1.:
                raise ValueError('Puhimau road fill crosses the pit')
        mask*=upsample(road[r:r+33],4)
        base=upsample(target[::4,::4],4)
        mismatch=abs(p.y[sl][r:r+33]+p.area.origin[2]-target[::4,::4])
        # Coarse surveys can have a very different toe at a road cut, a
        # missing swath or a seam. Do not reapply a cliff on graded fill.
        reliability=1-smooth(.09,1.72,mismatch)
        mask*=upsample(reliability,4)
        delta=mask*(target-base)
        # Leave no cracks at the outer row and shared anchors.
        if abs(delta[::4,::4]).max()>1.e-4:
            raise ValueError(key+' subcell alignment')
        signed=np.rint(delta*UNITS)
        if not np.isfinite(signed).all() or abs(signed).max()>32767:
            raise ValueError(key+' outside residual range')
        desired[row]=signed.astype('<i2')
    if (desired[:,[0,-1]].any() or desired[[0,-1]].any()):
        raise ValueError(key+' inset seam')
    for j in range(0,Z-b,METRES):
        for i in range(0,X-a,METRES):
            cell=desired[j:j+SIDE,i:i+SIDE]
            if cell.any():yield int(a+i),int(b+j),cell


def validate(data,width,height):
    """Compare every metre along adjoining pages, including empty neighbours."""
    table=data[:width*height].reshape(height,width)
    pages=data[width*height:].reshape(-1,SIDE,SIDE)
    if (table.min()<0 or not np.array_equal(np.sort(table[table>0]),np.arange(1,len(pages)+1))):
        raise ValueError('Invalid page directory')
    if pages[:,::4,::4].any():
        raise ValueError('Residual on a regional anchor')
    for row,col in zip(*np.nonzero(table)):
        page=pages[table[row,col]-1]
        edges=((0,-1,page[:,0]),(0,1,page[:,-1]),(-1,0,page[0]),(1,0,page[-1]))
        for dy,dx,edge in edges:
            y,x=row+dy,col+dx
            index=table[y,x] if 0<=x<width and 0<=y<height else 0
            if index:
                side=pages[index-1]
                other=side[:,-1 if dx<0 else 0] if dx else side[-1 if dy<0 else 0]
                if np.array_equal(edge,other):continue
            elif not edge.any():continue
            raise ValueError(f'Open relief edge {row},{col} to {y},{x}')


def pack(p):
    if p.pitch!=4:raise ValueError('Requires 4 m regional field')
    table=np.zeros(((p.Z-p.z)//METRES,(p.X-p.x)//METRES),'<i2')
    fields=[]
    for key in SHELVES:
        for x,z,page in pages(p,key):
            col=(x-p.x)//METRES
            row=(z-p.z)//METRES
            if table[row,col]:raise ValueError(key+' duplicate cell')
            fields.append(page.ravel())
            table[row,col]=len(fields)
    data=np.concatenate([table.ravel(),*fields])
    validate(data,table.shape[1],table.shape[0])
    print('Landforms',len(fields),'metre patches',data.nbytes,'bytes',flush=True)
    return data


class Relief:
    def __init__(self,p,data):
        self.x,self.z=p.x,p.z
        self.data=data
        self.w=(p.X-p.x)//METRES
        self.h=(p.Z-p.z)//METRES
        self.count=self.w*self.h

    def height(self,x,z):
        # Broadcast to a flat list first. The same query serves the foam
        # ribbon, individual stones and landscape-wide planting.
        x,z=np.broadcast_arrays(x,z)
        u=x.ravel()-self.x
        v=z.ravel()-self.z
        i=np.floor(u).astype(int)
        j=np.floor(v).astype(int)
        inside=(i>=0)&(j>=0)&(i<self.w*METRES)&(j<self.h*METRES)
        slot=self.data[np.clip(j//METRES*self.w+i//METRES,0,self.count-1)]
        rows=np.where((slot>0)&inside)[0]
        y=np.zeros(len(i),'f')
        if len(rows):
            k=self.count+(slot[rows].astype(int)-1)*SIZE+(j[rows]%METRES)*SIDE+i[rows]%METRES
            y[rows]=triangle(self.data[k],self.data[k+1],self.data[k+SIDE],self.data[k+SIDE+1],
                             u[rows]-i[rows],v[rows]-j[rows])/UNITS
        return y.reshape(x.shape)
