"""Roaring River Falls • align the chute to the visible rock throat and pool.

The NHD line is a network reference. It crosses the side wall where the
stream turns between bowls. Use the one metre source resampled on the two
metre field grid, retain the residuals and let gravity constrain the water.
"""
import numpy as np
import shapely as sh
from scipy.ndimage import gaussian_filter1d
from heights import ground,units
from paths import DATA,write,read,project
from plan import survey

REFERENCE='kinrivers-6247494'
# Controls in a local frame at 355000 E, 4071000 N. The half widths are
# estimates from bank heights, dark water on kin-falls and two photo views.
CHUTE=[
    (319,738,5.0),(322,750,5.2),(321,758,4.2),(318,764,3.7),
    (313,774,2.0),(310,781,2.0),(302,785,3.5),(288,789,3.2),
    (281,795,2.0),(270,800,1.8),(268,805,1.2),(266,810,1.3),
    (268,815,1.7),(266,820,1.9),(263,825,1.9),(262,830,2.4),
    (264,835,2.1),(268,840,2.4),(272,845,1.7),(274,850,1.3),
    (273,855,1.85),(273,860,2.35),(276,865,6.4),(277,870,9.8),
    (277,875,10.4),(277,880,9.8),(275,885,6.5),(270,890,2.4),
    (269,895,3.2),(268,900,4.1),(265,905,3.7),(265,910,3.3),
    (266,916,2.7),(268,926,3.3),(267,940,3.9),(267,953,3.6),
    (263,970,3.6),(254,986,3.4),(250,995,4.4)]
# The DEM interpolates between the two pools in place of free-falling
# water. At the drop itself use a short lip then a plunging arc.
LIP=(355274.,4071850.)
TOE=(355273.,4071862.)

def study():
    ref=next(f for f in read('data/context.geojson')['features'] if f['id']==REFERENCE)
    line=project(ref)
    controls=np.array(CHUTE)
    anchors=controls[:,:2]+[355000,4071000]
    chain=np.r_[0,np.cumsum(np.linalg.norm(np.diff(anchors,axis=0),axis=1))]
    at=np.linspace(0,chain[-1],round(chain[-1])+1)
    p=gaussian_filter1d(np.column_stack([np.interp(at,chain,col) for col in anchors.T]),1.1,axis=0)
    r=np.interp(at,chain,controls[:,2])
    z=ground('kin',p)
    across=units(np.gradient(p,axis=0))[:,::-1]*[1,-1]
    sides=np.arange(-18,18.1,.5)
    rock=ground('kin',p[:,None,:]+across[:,None,:]*sides[None,:,None])
    # Use a central low quantile on the bed, never the far side of the bank.
    low=np.percentile(rock[:,np.abs(sides)<=1],30,axis=1)
    level=np.minimum.accumulate(gaussian_filter1d(low,1.28))+.24
    q=sh.points(p)
    nearest=sh.line_interpolate_point(line,sh.line_locate_point(line,q))
    err=sh.distance(nearest,q)
    sourceZ=ground('kin',sh.get_coordinates(nearest))
    i,j=[int(np.argmin(abs(p[:,1]-a[1]))) for a in (LIP,TOE)]
    # Independent estimates from quiet water on each side of the fall.
    f=(p[:,1]>4071825)&(p[:,1]<4071845)
    g=(p[:,1]>4071866)&(p[:,1]<4071884)
    upper=float(np.median(low[f]));lower=float(np.median(low[g]))
    if not 10<upper-lower<15:raise ValueError('Check the two pools')
    approach=(p[:,1]>=4071820)&(p[:,1]<=4071894)
    h=upper+.21-(upper-lower)*np.clip((at-at[i])/(at[j]-at[i]),0.,1.)**1.78
    level[approach]=h[approach]
    level=np.minimum.accumulate(level)
    assert np.isfinite(rock).all() and np.max(np.diff(level))<=0
    assert err.max()>12 and np.max(sourceZ-level)>15
    trail=survey()['falls']
    return dict(source=REFERENCE,plates=['kin-falls','kg0','kr9'],crs='NAD83 UTM 11N, NAVD88, metres',
       method='A fitted thalweg with designed widths and a falling sheet between the two measured pools. The inventory reference is retained separately.',
       high=round(upper,3),low=round(lower,3),poolDifference=round(upper-lower,3),
       lipIndex=i,toeIndex=j,viewDistance=round(float(trail.interpolate(trail.length).distance(q[i])),2),
       biggestOffset=round(float(err.max()),3),maxBankError=round(float(np.max(sourceZ-level)),3),
       columns=['along','east','north','ground','water','halfWidth','offsetFromNHD','groundOnNHD'],
       crossPositions=sides.tolist(),bed=rock.round(2).tolist(),
       path=np.column_stack([at,p,z,level,r,err,sourceZ]).round(3).tolist())

if __name__=='__main__':
    res=study()
    write(DATA/'roaring.json',res)
    print({k:res[k] for k in ('high','low','poolDifference','viewDistance','biggestOffset','maxBankError')})
