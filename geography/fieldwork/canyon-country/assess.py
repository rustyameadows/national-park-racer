"""Compare each alternative with its source. Keep the public inventory geometry and the design in separate layers."""
import argparse,json
from pathlib import Path
import numpy as np
import shapely as sh
from scipy.ndimage import gaussian_filter1d
from shapely.ops import substring
from paths import PLAY, RACES, AREA, ZONE, LINES, HERE, LL, TO, read, write, routes
from heights import follow, sample, bearing, fine
from plan import choices, sectors, survey
from alignment import fitted, comparison
from levels import wheels
from paths import features,CEDAR,cedar
from alignment import composed
from functools import lru_cache

def geometry(area,points):
    coords=np.atleast_2d(points)
    lonlat=np.array(LL[area].transform(*coords.T)).T.round(8)
    assert abs(np.array(TO[area].transform(*lonlat.T)).T-coords).max()<.002
    return dict(type='Point',coordinates=lonlat[0].tolist()) if len(lonlat)==1 else dict(type='LineString',coordinates=lonlat.tolist())

def feature(key,role,p,**props):
    frame=props.get('area') or AREA[key[:4]]
    return dict(type='Feature',id=key,properties=dict(role=role,**props),geometry=geometry(frame,p))

@lru_cache(None)
def reference():return composed(routes())

@lru_cache(None)
def sequences():
    by={**LINES,**cedar('ids')}
    back=lambda k:[-i for i in by[k][::-1]]
    by['ascent']=back('base')+back('dug')+back('mesaTop')
    by['valley']=back('valley')
    by['neck']=by['rim']+by['eastRim']
    return by

def match(code,choice,raw):
    title,key,lo,hi=choice
    g=substring(survey()[key],lo,hi)
    begin,end=map(sh.Point,[g.coords[0],g.coords[-1]])
    a=raw[key].project(begin);b=raw[key].project(end)
    assert (a<b)==(lo<hi),(code,key,a,b)
    return g,substring(raw[key],a,b),[key],[[a,b]]

def compare(code,choice,raw,features_length):
    title,key,start,end=choice
    area=AREA[code]
    g,src,keys,parts=match(code,choice,raw)
    s,p,d=sample(g,2)
    bare=fine(area,p)
    sides=p[:,None,:]+d[:,None,::-1]*[1,-1]*np.arange(-8,9)[None,:,None]
    surface=fine(area,sides)
    assert np.isfinite(surface).all(),title
    z=np.interp(start+s*np.sign(end-start),*wheels(key))
    cross=surface[:,11]-surface[:,5]
    ix=np.r_[np.arange(0,len(s)-1,10),len(s)-1]
    grade=(z[15:]-z[:-15])/(s[15:]-s[:-15])*100
    climb=gaussian_filter1d(z,8)
    bends=np.unwrap(np.radians(bearing(d)))
    delta=np.degrees(bends[23:]-bends[:-23])
    u=int(np.abs(delta).argmax());v=int(np.abs(grade).argmax())
    ids=[]
    for axis,(lo,hi) in zip(keys,parts):
        seq=sequences()[axis]
        lengths=[features_length[abs(i)] for i in seq]
        boundary=np.r_[0.,np.cumsum(lengths)]
        chosen=[i for i,a,b in zip(seq,boundary,boundary[1:]) if b>min(lo,hi) and a<max(lo,hi)]
        ids+=chosen if lo<hi else [-i for i in chosen[::-1]]
    assert g.is_simple
    run=np.c_[np.asarray(g.coords),np.interp(start+np.r_[0,np.cumsum(np.linalg.norm(np.diff(np.asarray(g.coords),axis=0),axis=1))]*np.sign(end-start),*wheels(key))]
    metric=dict(surfaceLength=round(float(np.linalg.norm(np.diff(run,axis=0),axis=1).sum()),3),title=title,key=key,ids=ids,start=start,end=end,length=round(g.length,3),input=np.round(parts,3).tolist(),
        raw=round(src.length,3),axis=round(survey()[key].length,3),simple=g.is_simple,ring=g.is_ring,
        forward=comparison(src,g),backward=comparison(g,src),
        min=round(float(z.min()),2),max=round(float(z.max()),2),
        climb=round(float(np.maximum(np.diff(climb),0).sum()),2),drop=round(float(np.maximum(-np.diff(climb),0).sum()),2),
        turn=[round(float(s[u+11]),1),round(float(delta[u]),1)],
        grade=[round(float(s[v+7]),1),round(float(grade[v]),2)],
        cross_p95=round(float(np.percentile(np.abs(cross),95)),3),stations=len(s),
        cuts=[dict(station=round(float(s[j]),1),metres=surface[j].round(2).tolist()) for j in (0,u+11,v+7,len(s)-1)],
        columns=['m','E','N','bare','wheelEstimate','rightMinusLeftAt3m'],
        profile=np.column_stack([s,p,bare,z,cross])[ix].round(3).tolist())
    return metric,src,g

def build(out):
    features_length={k:g.length for k,g in features().items()}
    doc=json.loads((CEDAR/'roads.json').read_text())
    for rows in doc['roads'].values():
        for key,_,_,path in rows:
            length=sh.LineString(path).length
            if key not in features_length:features_length[key]=length
    ref=reference()
    # Utah 316 continues to the overlook. Our stage turns off at the
    # east rim junction, a few metres short of the end of the last link.
    seq=LINES['rim']
    features_length[abs(seq[-1])]-=ref['rim'].length-(ref['neck'].length-ref['eastRim'].length)
    options={}
    for code,alts in choices().items():
        options[code]=[];geo=[]
        for i,choice in enumerate(alts):
            spec,orig,fit=compare(code,choice,ref,features_length)
            options[code].append(spec)
            geo.append(feature(code+'-source-'+str(i),'inventory',np.asarray(orig.coords),ids=spec['ids'],option=i))
            geo.append(feature(code+'-plan-'+str(i),'alternative' if i else 'design',
                np.asarray(fit.simplify(.18).coords),name=spec['title'],option=i,path=spec['key']))
            print(code,spec['title'],spec['length'],spec['forward'][-1],spec['turn'],spec['grade'],flush=True)
        for i,r in enumerate(read('profiles/sightlines.json')[code]):
            geo.append(feature(code+'-eye-'+str(i),'camera',r['utm'],name=r['name'],bearing=r['bearing']))
        for j,(at,title) in enumerate(sectors().get(code,[])):
            geo.append(feature(code+'-sector-'+str(j),'sector',follow(survey()[alts[0][1]],at),name=title))
        write(out/'maps'/(PLAY[code]+'.geojson'),dict(type='FeatureCollection',features=geo))
    write(out/'profiles/options.json',options)
    write(out/'maps/network.geojson',dict(type='FeatureCollection',features=[
        feature(name,'fit' if name in ref else 'interpretation',np.asarray(g.simplify(.5).coords),area=ZONE[name]) for name,g in fitted().items()]))

if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--output',type=Path,default=HERE)
    build(p.parse_args().output)
