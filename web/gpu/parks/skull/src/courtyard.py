"""A small amount of hand cut and fill around the mapped campground. Each run starts from the original soil."""
from ground import *
from plots import art
# centre, length along azimuth, width, clockwise angle. Stripe dimensions are in metres.
strips=[
 (-718.2,666.14,27,5.8,-9),(-663.9,679.12,15,6.25,12),(-649.1,680.69,13.6,5.9,-2),
 (-633.0,678.9,14.8,5.87,-10),(-616.78,676.69,14.66,6.3,-8),(-604.2,672.83,13.43,6.2,-37),
 (-595.5,665,10.41,7.28,-48),(-604.8,662.42,8.55,7.31,-41),
 (-531,632.09,16,5.4,-5.2),(-476.28,639.19,11.3,5.44,6),
 (-459.9,640.12,8.4,5.8,3),(-428.7,634.13,10.13,5.6,7),
 (-308,607.51,9.2,6.1,-43),(-251.4,560.81,11.5,5.43,-4),
 (-217.47,564.04,22.4,9.4,7),(-196.23,566.61,10.41,6.23,13),
 (-163.91,590.3,12.14,5.53,46),(-121.9,604.95,11.61,5.6,64),
 (-85.65,647.2,10.03,6.1,31),(-41.1,682.5,9.7,5.52,25)]
court=np.array([-251.71,623.58])
yaw=104.
front=np.array([-np.sin(np.radians(yaw)),np.cos(np.radians(yaw))])
join=np.array([[-218.07,566.72],[-218.9,573.31],[-219.49,574.66],[-226.1,578.62],[-229.12,582.2],[-230.92,586.92],[-237.23,593.21],[-247.33,599.78],[-251.19,603.15],[-253.74,609.69],[-254.28,615.72],[-255.34,619.8],[-256.73,622.24],[-260.66,621.32],[-270.53,618.88]])
path=sample(join,.35,1.11)
def yard():
 g=np.load('dist/desert.npy')
 bed=g[:,:,0]
 orig=g[:,:,1].copy()
 def inset(p,r):
  x,z=p
  a,b=int((x-x0)/DX),int((z-z0)/DX)
  m=round(r/DX+1)
  u,v=slice(b-m,b+m+1),slice(a-m,a+m+1)
  return g[u,v],X[v][None,:]-x,Z[u][:,None]-z,orig[u,v]
 for x,z,l,w,d in strips:
  q,u,v,_=inset([x,z],l*.66+5)
  c=np.cos(np.radians(d));s=np.sin(np.radians(d))
  a=np.abs(c*u+s*v)-l*.5+.75
  b=np.abs(-s*u+c*v)-w*.5+.75
  sd=np.hypot(a.clip(0),b.clip(0))+np.minimum(np.maximum(a,b),0)-.75
  # Leave the through lanes at their exact original grade.
  gg=gaussian_filter(q[:,:,0],1.85)
  q[:,:,0]+=(gg-q[:,:,0])*smooth((2.-sd)/2)*smooth(q[:,:,2]*.7)
  q[:,:,2]=np.minimum(q[:,:,2],sd)
 # hardstand and sandy flats
 for t,p,a,o in art():
  if t.isdigit():radius=3.72
  elif t.startswith('JR'):radius=2.92
  elif t=='info':radius=4.
  elif t=='bench':continue
  else:radius=1.67
  q,x,z,d=inset(p,12.)
  h=grade(bed,p[None])[0]
  r=np.hypot(x,z)-radius
  w=smooth((3.59-r)/3.7)*smooth((q[:,:,2]-.27)/1.29)*smooth((d-1.23)*.63)
  q[:,:,0]+=w*(h-q[:,:,0])
  q[:,:,1]=np.minimum(q[:,:,1],r)
 # Native sand on the entrance path leading to the bowl. No artificial curbs.
 u=leng(path);line=gaussian_filter1d(grade(bed,path),8.38)
 q,x,z,_=inset([-239,595],45)
 r,i=cKDTree(path).query(np.stack(np.broadcast_arrays(x-239,z+595),-1))
 q[:,:,1]=np.minimum(q[:,:,1],r-1.46)
 q[:,:,0]+=(line[i]-q[:,:,0])*smooth((4.5-r)/3.5)*smooth(q[:,:,2])
 q,x,z,_=inset(court,34.)
 a=x*front[0]+z*front[1]
 b=z*front[0]-x*front[1]
 sd=np.hypot((np.abs(a-8.75)-10.64).clip(0),(np.abs(b)-8.5).clip(0))-3.41
 # The back row spans well beyond the screen. The apron at the front is narrower.
 q[:,:,1]=np.minimum(q[:,:,1],np.maximum(sd,np.abs(b)-np.clip(.465*a+4.79,4.5,12.1)))
 q[:,:,0]+=(12.041+np.maximum(0.,a-4.5)*.057-q[:,:,0])*smooth((6.21-sd)/6.24)
 np.save('dist/beds.npy',g)
 if __name__=='__main__':
  print('max vertical adjustment on trail',np.max(abs(grade(bed,base)-np.load('dist/route.npy')[:,1])))
if __name__=='__main__':yard()
