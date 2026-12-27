"""Export GIS overlays and measured comparisons for the four independent races."""
from pathlib import Path
import argparse
import json
import numpy as np
import shapely as sh
from scipy.ndimage import gaussian_filter1d
from shapely.ops import substring

from capture import projected,routes
from alignment import fitted, distance
from plan import OPTIONS, SECTORS, TARGETS, VIEWS, wheel
from heights import follow, sample, bearing, ground, fine, units
from paths import PLAY, LINES, HERE, LL, TO, read, write, digest

def geometry(points):
    coords=np.atleast_2d(points)
    lonlat=np.array(LL.transform(*coords.T)).T.round(8)
    assert abs(np.array(TO.transform(*lonlat.T)).T-coords).max()<.002
    return dict(type='Point',coordinates=lonlat[0].tolist()) if len(lonlat)==1 else dict(type='LineString',coordinates=lonlat.tolist())

def feature(key,role,p,**props):
    return dict(type='Feature',id=key,properties=dict(role=role,**props),geometry=geometry(p))

def angles(p,eye,target):
    d=np.linalg.norm(target-p)
    step=np.unique(np.r_[np.arange(2,min(d,350),2),np.arange(350,d,8),d])
    x=p+step[:,None]*units(target-p)
    y=ground(x)
    a=np.degrees(np.arctan2(y-eye,step))
    limit=(step<d-10)
    j=np.argmax(a[limit]) if limit.any() else 0
    return dict(bearing=round(float(bearing(target-p)),3),distance=round(float(d),1),
        target=round(float(a[-1]),3),high=round(float(a[j]),3),highAt=round(float(step[j]),1),
        margin=round(float(a[-1]-a[j]),3))

def view(points,features,title,key,station,target):
    g=points[key];p=follow(g,station)
    bid,endpoint=TARGETS[target]
    aim=np.array(features[bid].geoms[endpoint].coords[0])
    facing=bearing(follow(g,station+6)-follow(g,station-6))
    h=wheel(key,[station],[float(ground(p))])[0]
    hits=[angles(p,h+height,aim) for height in [1.15,2.5]]
    return dict(name=title,path=key,station=station,utm=p.round(3).tolist(),altitude=round(float(h),3),
        forward=round(float(facing),2),target=target,id=bid,index=endpoint,aim=aim.round(3).tolist(),
        turn=round(float((hits[0]['bearing']-facing+180)%360-180),2),low=hits[0],chase=hits[1])

def fan(p,bearings,ranges):
    unit=np.stack([np.sin(np.radians(bearings)),np.cos(np.radians(bearings))],axis=1)
    samples=p+(unit[:,None,:]*ranges[None,:,None])
    return ground(samples)

def focus(points):
    # The river bottom can be hidden even when the notch between the rims reads.
    # Measure the foreground, wall and far ridge as separate angular bands.
    cuts={}
    for site,road,s in [('turn','sotolTurn',84),('return','sotolTurn',161),('highway','ross',13780)]:
        p=follow(points[road],s)
        b=np.arange(248.,267.001,.05)
        sections=[np.arange(4,401,4),np.arange(410,20200,30),np.arange(20200,26100,12),np.arange(26100,41000,40)]
        base=ground(p)
        columns=[b]
        for r in sections:
            y=fan(p,b,r)
            for h in (1.15,2.5):
                a=np.degrees(np.arctan2(y-base-h,r[None,:]))
                columns.extend([np.max(a,axis=1),r[np.argmax(a,axis=1)]])
        cuts[site]=dict(path=road,station=s,utm=p.round(3).tolist(),columns=np.column_stack(columns).round(4).tolist())
    # Western skyline at the river mouth. Geometric direct-light cutoff
    # for the stated azimuth. This is not a civil sunset time or a sky model.
    b=np.arange(239.,302.,1.)
    r=np.unique(np.r_[np.arange(4,400,2),np.arange(400,9500,12),np.arange(9500,27500,40)])
    p=np.array([635154.,3227130.])
    y=fan(p,b,r)
    light=np.degrees(np.arctan2(y-ground(p)-1.15,r))
    cuts['light']=dict(utm=p.tolist(),origin='Terlingua Creek bank, 1.15 m above grade',
                  columns=['grid_bearing','minimum_direct_sun_elevation_deg','range_m'],
                  profile=np.c_[b,light.max(axis=1),r[light.argmax(axis=1)]].round(3).tolist())
    return cuts

def compare(origin,r,choice):
    title,key,start,end=choice
    g=substring(r[key],start,end)
    s,p,d=sample(g,2)
    bare=fine(p)
    assert np.isfinite(bare).all(),title
    sides=p[:,None,:]+d[:,None,::-1]*[1,-1]*np.arange(-8,9)[None,:,None]
    assert np.isfinite(fine(sides)).all(),title
    z=wheel(key,s+start,bare)
    right=d[:,::-1]*[1,-1]
    cross=ground(p+right*3)-ground(p-right*3)
    plan=origin[key]
    # Retain the input span with matching end normals (nearest location
    # along the reference). Reversals and closes are never implicit.
    a=plan.project(sh.Point(p[0]));b=plan.project(sh.Point(p[-1]))
    assert b>a
    raw=substring(plan,a,b)
    ix=np.r_[np.arange(0,len(s)-1,10),len(s)-1]
    grade=(z[15:]-z[:-15])/(s[15:]-s[:-15])*100
    climb=gaussian_filter1d(z,8)
    bends=np.unwrap(np.radians(bearing(d)))
    delta=np.degrees(bends[23:]-bends[:-23])
    bendIndex=int(np.abs(delta).argmax())
    gradeIndex=int(np.abs(grade).argmax())
    metric=dict(title=title,key=key,ids=LINES[key],start=start,end=end,length=end-start,
        input=[round(a,2),round(b,2)],axis=round(plan.length,2),fit=round(r[key].length,2),
        forward=distance(raw,g),backward=distance(g,raw),
        min=round(float(z.min()),2),max=round(float(z.max()),2),
        climb=round(float(np.maximum(np.diff(climb),0).sum()),2),drop=round(float(np.maximum(-np.diff(climb),0).sum()),2),
        turn=[round(float(s[bendIndex+11]),1),round(float(delta[bendIndex]),1)],
        grade=[round(float(s[gradeIndex+7]),1),round(float(grade[gradeIndex]),2)],
        cross_p95=round(float(np.percentile(np.abs(cross),95)),3),stations=len(s),
        columns=['m','E','N','bare','wheelEstimate','rightMinusLeftAt3m'],
        profile=np.column_stack([s,p,bare,z,cross])[ix].round(3).tolist())
    return metric,raw,g

def main(out):
    raw=routes();paths=fitted();f=projected()
    options={};views={}
    for code,choices in OPTIONS.items():
        options[code]=[];views[code]=[]
        geo=[]
        for i,choice in enumerate(choices):
            spec,orig,trace=compare(raw,paths,choice)
            options[code].append(spec)
            geo.append(feature(code+'-source-'+str(i),'inventory',np.asarray(orig.coords),ids=spec['ids'],option=i))
            geo.append(feature(code+'-plan-'+str(i),'alternative' if i else 'design',
                np.asarray(trace.simplify(.18).coords),name=spec['title'],option=i,path=spec['key']))
            print(code,spec['title'],spec['length'],spec['forward'][-1],spec['turn'],spec['grade'],flush=True)
        for i,args in enumerate(VIEWS[code]):
            record=view(paths,f,*args)
            views[code].append(record)
            geo.append(feature(code+'-eye-'+str(i),'camera',record['utm'],name=record['name'],bearing=record['low']['bearing']))
        for j,(s,title) in enumerate(SECTORS[code]):
            geo.append(feature(code+'-sector-'+str(j),'sector',follow(paths[choices[0][1]],s),name=title))
        write(out/'maps'/(PLAY[code]+'.geojson'),dict(type='FeatureCollection',features=geo))
    write(out/'profiles/options.json',options)
    write(out/'profiles/sightlines.json',views)
    write(out/'profiles/sotol.json',focus(paths))
    write(out/'maps/network.geojson',dict(type='FeatureCollection',features=[
        feature(key,'fit',np.asarray(g.simplify(.6).coords),ids=LINES[key]) for key,g in paths.items()]))

if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--output',type=Path,default=HERE)
    main(p.parse_args().output)
