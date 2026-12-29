"""Compare the decoded release to the Island Time surveys, then check the Game Guide overlay.

Distances here test the transfer of a chosen design into the game. Source accuracy,
terrain coverage and authorship are separate questions in the field archive.
"""
import argparse
import hashlib
import json
import sys
from pathlib import Path

import numpy as np
import shapely

GPU = Path(__file__).resolve().parents[2]
ROOT = GPU.parents[1]
sys.path.insert(0, str(GPU))
from assetio import read_block

SURVEY = ROOT / 'geography/fieldwork/island-time'
BOOK = ROOT / 'game-guide/measurements/island-lines.json'
# Start counts, guided departures, sector counts, maximum ground adjustment.
# The rainforest loop uses a designed shelf. The garden is close to sea level.
LIMITS = {'AKAK': (11, 3, 5, 44), 'HILO': (13, 4, 5, .15),
          'HAVO': (15, 5, 6, 1.6), 'COCR': (14, 4, 6, 4.1)}


def read(file):
    return json.loads(file.read_bytes())


def require(ok, context):
    if not ok:
        raise ValueError(context)


def terrain_profile(folder, code, district, plan, bounds):
    profile = district['race']['profile']
    blob = read_block(district['race']['trace'], folder)
    data = np.frombuffer(blob, '<f4').reshape(-1, 7).astype(float)
    start = profile['apron']
    stage = profile['stage']
    end = start + profile['count'] + int(stage)
    require(stage == (plan['mode'] == 'stage') and len(data) == end + profile['after'],
            f'{code} run-up or timing boundary')
    require(np.isfinite(data).all() and data[start, 3] == 0, f'{code} invalid trace')
    require(profile['scale'] == 1.62 and
            profile['origin'] + [profile['datum']] == district['utm'], f'{code} frame')
    east, north, base = district['utm']
    route = data[start:end, [0, 2, 1]] * [1, -1, 1] / profile['scale'] + [east, north, base]
    if not stage:
        route = np.vstack([route, route[0]])
    line = shapely.LineString(route[:, :2])
    require(bounds.contains(line), f'{code} course outside the comparison map')
    require(abs(line.length - profile['length_gps']) < .03 and
            abs(line.length - plan['fitted_m']) < .03, f'{code} fitted centreline length')
    sectors = profile['sectors']
    require(len(sectors) == LIMITS[code][2] and sectors[0] == 0 and
            np.all(np.diff(sectors + [profile['length']]) > 0), f'{code} sector order')
    raw = np.asarray(plan['profile'])
    survey = raw[:, 1:3]
    # The studies are rounded to centimetres and the stage samples are
    # several metres apart. Compare in both directions, including the seam.
    to_survey = shapely.distance(shapely.points(route[:, :2]), shapely.LineString(survey))
    to_race = shapely.distance(shapely.points(survey), line)
    require(to_survey.max() < .20 and to_race.max() < .015, f'{code} line moved')
    grid = [np.interp(plan['grid'], raw[:, 0], dim) for dim in survey.T]
    require(np.linalg.norm(route[0, :2] - grid) < .025, f'{code} race grid')
    arc = np.r_[0, np.cumsum(np.linalg.norm(np.diff(route[:, :2], axis=0), axis=1))]
    # Include the closing chord. A circuit with a gap at the timing gate
    # must fail even if its grid point is correct.
    require(np.all((np.diff(arc) > .29) & (np.diff(arc) < .55)), f'{code} trace continuity')
    grade = np.diff(route[:, 2]) / np.diff(arc)
    require(np.all(np.isfinite(grade)) and abs(grade).max() < .14, f'{code} grade')
    # Project back to the corresponding point on the game ribbon. A
    # percentage of survey length misses curved sections and rotated grids.
    along = shapely.line_locate_point(line, shapely.points(survey))
    # Matching sets of points can still describe a reversed race. Unwrap
    # a single crossing of the grid, then require one forward traversal.
    advance = np.diff(along)
    if not stage:
        advance[advance < 0] += arc[-1]
    require(advance.min() > 0 and advance.max() < 11 and
            abs(advance.sum() - arc[-1]) < .03, f'{code} course direction')
    surface = np.interp(along, arc, route[:, 2])
    vertical = surface - raw[:, 3]
    require(abs(vertical).max() < LIMITS[code][3], f'{code} vertical adjustment')
    print(f'{code}  {line.length:9.2f} m   plan→game {to_race.max():.3f} m   '
          f'game→plan {to_survey.max():.3f} m   max vertical change {abs(vertical).max():.2f} m')
    return dict(trace_sha256=hashlib.sha256(blob).hexdigest(), fitted_m=round(line.length, 2),
                max_offset_m=round(float(to_survey.max()), 3), heights_m=surface.round(2).tolist())


def streams(folder, district):
    """Ray-test the *exported* contact panels over all five reaches.

    Under the two overhanging sills the highest contact is rock. Beyond
    them the channel should be clear throughout, including the elbow at
    Kahūnā. Skip only the tapered ends of the source window.
    """
    from basins import reaches
    g=district['geometry']
    v=np.frombuffer(read_block(g['v'],folder),'<f4').reshape(-1,8)[:,:3].astype(float)
    idx=np.frombuffer(read_block(g['i'],folder),'<u4')
    blocks=district['banks']
    faces=np.concatenate([idx[o:o+c] for o,c,k in blocks]).reshape(-1,3)
    kinds=np.concatenate([np.full(c//3,k) for o,c,k in blocks])
    tri=v[faces]
    low=tri.min(axis=1)[:,[0,2]]
    high=tri.max(axis=1)[:,[0,2]]
    tree=shapely.STRtree(shapely.box(low[:,0],low[:,1],high[:,0],high[:,1]))
    count=0
    for j,s,p,h,w in reaches():
        start=(15.,10.,0.,38.,139.)[j]
        finish=(0.,0.,36.,1.,1.)[j]
        within=(s>=start)&(s<=s[-1]-finish)
        plan=p[within]
        sample,face=tree.query(shapely.points(plan))
        cut=tri[face]
        mat=(cut[:,1:]-cut[:,0:1])[:,:,[0,2]].transpose(0,2,1)
        valid=abs(np.linalg.det(mat))>1.e-10
        cut=cut[valid]
        sample=sample[valid]
        kind=kinds[face[valid]]
        uv=np.linalg.solve(mat[valid],(plan[sample]-cut[:,0,[0,2]])[:,:,None])[:,:,0]
        inside=(uv.min(axis=1)>=-1.e-8)&(uv.sum(axis=1)<=1.00000001)
        y=cut[:,0,1]+np.sum(uv*(cut[:,1:,1]-cut[:,0:1,1]),axis=1)
        water=np.full(len(plan),-np.inf)
        solid=water.copy()
        for dest,style in [(water,[7,32]),(solid,[30,33])]:
            use=inside&np.isin(kind,style)
            np.maximum.at(dest,sample[use],y[use])
        require(np.all(np.isfinite(water)),f'reach {j} gap in water')
        require(np.all(water>solid),f'reach {j} occlusion above stream')
        residual=abs(water+355-h[within])
        require(np.percentile(residual,99)<.2 and residual.max()<.4,f'reach {j} water height')
        count+=len(plan)
    print(f'AKAK  {count:,} camera casts · both feeder runs, outlets and shared river')


def check_chart(folder, code, district):
    """Read the exported map. A dry test at the stops alone cannot catch
    a flipped harbour, a shifted coast or a missing road at low zoom."""
    atlas = district['atlas']
    paper = atlas['paper']
    step = paper['step']
    require(step == {'HILO': 2, 'AKAK': 4, 'HAVO': 8, 'COCR': 8}[code] and
            len(paper['palette']) == 768 and all(0 <= v < 256 for v in paper['palette']), code+' inks')
    west, north, width, height = atlas['bounds']
    pixels = np.frombuffer(read_block(paper['indices'],folder),'u1').reshape(height//step, width//step)
    a = district['areas'][0]
    pitch = a['pitch']
    x, z, X, Z = a['bounds']
    actual = np.frombuffer(read_block(a['field'],folder),'u1').reshape(
        1+(Z-z)//pitch,1+(X-x)//pitch,4)[::step//pitch,::step//pitch,3]
    i, j = (z-north)//step, (x-west)//step
    ink = pixels[i:i+actual.shape[0],j:j+actual.shape[1]]
    blue = ink >= 224
    if code == 'AKAK':
        # The narrow streams widen by one index pixel in every direction.
        from scipy.ndimage import maximum_filter
        wet = (actual == 80) | maximum_filter(actual == 81, size=3)
    else:
        wet = actual >= 80
    require(np.array_equal(wet,blue), code+' map and drivable shore differ')
    kinds = [line['kind'] for line in atlas['lines']]
    require(kinds[0]==0 and set(kinds[1:]) == {4,5,6} and
            kinds.count(6) == (2 if code in ('HAVO','COCR') else 1), code+' atlas roads')
    print(f'{code}  {pixels.shape[1]} × {pixels.shape[0]} map · {ink.size:,} shoreline samples')
    return paper


def check_visits(folder, code, district, bounds, region, shared):
    atlas = district['atlas']
    east, north, _ = district['utm']
    stops = atlas['stops']
    guides = atlas['guides']
    require(atlas['utm'] == district['utm'] and
            (len(stops), len(guides)) == LIMITS[code][:2], f'{code} atlas')
    for i, stop in enumerate(stops):
        require(stop['i'] == i and bounds.contains(shapely.Point(east + stop['x'], north - stop['z'])),
                f'{code} misplaced start {i}')
    paths = np.frombuffer(read_block(district['guides'], folder), '<f4').reshape(-1, 4)
    cursor = 0
    for g in guides:
        stop = stops[g['stop']]
        require(g['first'] == cursor and g['count'] > 1, f'{code} invalid path offset')
        part = paths[cursor:cursor + g['count']]
        cursor += g['count']
        route = part[:, :2]
        require(np.isfinite(part).all() and np.all(np.diff(part[:, 2]) > 0) and
                abs(part[-1, 2] - g['span']) < .01 and part[0, 2] == 0 and
                np.linalg.norm(route[0] - [stop['x'], stop['z']]) < .003, f"{code} {g['title']}")
        line = shapely.LineString(route * [1, -1] + [east, north])
        if g['title'] in ('Summit to sea', 'Back to the rim'):
            shared[code] = route
            require(region.contains(line), f"{code} gap between sheets")
        else:
            require(bounds.contains(line), f"{code} {g['title']} leaves study")
    require(cursor == len(paths), f'{code} unused guide samples')


def roadside(folder, code, geometry, cells):
    """Culling uses a single centre and range per draw row. Verify that each
    exported board contains its supports and markings in that same row.
    The two volcano catalogues share all the signs in both directions.
    """
    indices = np.frombuffer(read_block(geometry['i'], folder), '<u4')
    rows = np.frombuffer(read_block(geometry['rows'], folder), '<f4').reshape(-1, 13)
    totals = {'AKAK': (29, 1, 1, 4), 'HILO': (25, 5, 3, 3)}.get(code, (184, 77, 8, 13))
    fixtures = [
        (295, (216,), '654831 123939 ffbf37'),           # post, face, arrows
        (310, (3384,), '754828 55331f c94321 e8ac21'),   # both ends of the hanging row
        (320, (504, 576, 648), '865a3a 153b38 ffcf59'),  # side road barriers
        (530, (360,), '754320 5b321d 224840 d7ac68'),    # park plaques, separate lettering
    ]
    for total, (reach, sizes, colours) in zip(totals, fixtures):
        group = rows[(rows[:, 12] == reach) & np.isin(rows[:, 1], sizes)]
        require(group[:, 3].sum() == total and np.all(group[:, 10] == int(reach != 530))
                and np.all(group[:, 11] == 0), f'{code} {reach} m fixture coverage')
        for start, count in np.unique(group[:, :2].astype(int), axis=0):
            faces = cells[indices[start:start+count], 16:19]
            used = {bytes(c).hex() for c in faces}
            require(used.issuperset(colours.split()), f'{code} split fixture at {start}')


def lava_contacts(folder,district):
    """Independently intersect the exported geometry, using world coordinates.

    These points are sampled again by RidgeGround in the Mac test suite.
    A box or the old underlay both return a different grade at the coast.
    """
    g=district['geometry']
    v=np.frombuffer(read_block(g['v'],folder),'<f4').reshape(-1,8)[:,:3].astype(float)
    ix=np.frombuffer(read_block(g['i'],folder),'<u4')
    rows=np.frombuffer(read_block(g['rows'],folder),'<f4').reshape(-1,13)
    objects=np.frombuffer(read_block(g['objects'],folder),'<f4').reshape(-1,16)
    kinds=np.frombuffer(read_block(g['v'],folder),'<u2')[14::16]
    live=rows[(rows[:,11]==0) & (rows[:,10]==0)]
    spans=live[kinds[ix[live[:,0].astype(int)]]==31,:4].astype(int)
    ranges=district['floes']
    require(len(ranges)==2 and set(spans[:,0])=={r[0] for r in ranges},'lava plate meshes')
    probes=np.array([[10546.29,6171.50,-622.013070],[10547.20,6171.92,-621.903837],
                     [10548.10,6172.35,-621.887757],[10549.01,6172.77,-621.755605],
                     [10550.82,6173.61,-621.762331],[10552.63,6174.46,-621.734739]])
    top=np.full(len(probes),-np.inf)
    for first,n,offset,count in ranges:
        draw=spans[spans[:,0]==first]
        require(n%3==0 and offset+count<=len(objects) and (draw[:,1]==n).all() and
                draw[0,2]==offset and sum(draw[:,3])==count and
                (np.diff(draw[:,2])==draw[:-1,3]).all(),'lava plate placement')
        t=objects[offset:offset+count,:12].reshape(-1,3,4).astype(float)
        require(np.isfinite(t).all() and (abs(t[:,:,:3])<20).all(),'lava transform')
        near=np.max(np.abs(t[:,[0,2],3]-probes[2,:2]),axis=1)<26
        faces=ix[first:first+n]
        require((kinds[faces]==31).all(),'lava surface')
        projected=v[faces][None]@t[near,:,:3].transpose(0,2,1)+t[near,None,:,3]
        a,b,c=projected.reshape(-1,3,3).transpose(1,0,2)
        u,w=b-a,c-a
        det=u[:,0]*w[:,2]-u[:,2]*w[:,0]
        for j,(x,z,_) in enumerate(probes):
            d=[x,0,z]-a
            with np.errstate(invalid='ignore',divide='ignore'):
                l=(d[:,0]*w[:,2]-d[:,2]*w[:,0])/det
                k=(u[:,0]*d[:,2]-u[:,2]*d[:,0])/det
            ok=(l>=0)&(k>=0)&(l+k<=1)
            if ok.any():top[j]=max(top[j],(a[ok,1]+u[ok,1]*l[ok]+w[ok,1]*k[ok]).max())
    require(np.max(abs(probes[:,2]-top))<.001,'coastal wheel supports')
    print(sum(r[3] for r in ranges),'cooled lava contacts and',len(probes),'independent top heights')


def materials(folder,code,district):
    """Paint must only be emitted on the tread, never on the wet rocks."""
    geometry=district['geometry']
    raw=read_block(geometry['v'],folder)
    cells=np.frombuffer(raw,'u1').reshape(-1,32)
    roadside(folder, code, geometry, cells)
    kinds=np.frombuffer(raw,'<u2')[14::16]
    require(33 in kinds if code=='AKAK' else 34 in kinds if code in ('HAVO','COCR')
            else {37,38}.issubset(set(kinds)),code+' missing riverbed, crater or town')
    paint=np.flatnonzero(kinds>=40)
    style=kinds[paint]
    half_width=cells[paint,19]*.01+3.
    lateral=np.abs(np.frombuffer(raw,'<f4')[5::8][paint])
    pairs={(int(tag),int(cm)+300) for tag,cm in np.unique(cells[paint][:,[28,19]],axis=0)}
    wanted={'AKAK':{(41,353),(42,351)},'HILO':{(40,442),(42,366)}}
    require(pairs==wanted.get(code,{(40,312),(41,448),(41,450),(43,448)}) and
            style.max()<=43 and np.all((lateral==0)|(abs(lateral-half_width)<.0001)),
            code+' painted surface frame')
    side={'AKAK':1024,'HILO':1536}.get(code,2560)
    require(geometry['habitat']['size']==side*side*4,code+' vegetation texture size')
    require(geometry['flanks']['size']==2176*2880*4,code+' distant slope coverage')
    if code in ('COCR','HAVO'):
        require(geometry['summit']['size']==2980*2260*4 and geometry['strata']['size']==2560**2*4,
                code+' summit and measured relief')


def check_menu(folder):
    """Check the profile, extent and water mask on the four relief cards."""
    import zlib
    app=ROOT/'apple'
    source=(app/'Assets/IslandTimeSurveys.bin').read_bytes()
    key=hashlib.sha256(source).hexdigest()
    require(key in (app/'Platform/RoadTerrain.swift').read_text() and source[:4]==b'PBI1','Mac survey digest')
    start=8+int.from_bytes(source[4:8],'little')
    studies=json.loads(source[8:start])
    stamps=[]
    for code,name in [('AKAK','akaka-falls'),('HILO','hilo-bay'),('HAVO','hawaii-volcanoes'),('COCR','chain-of-craters')]:
        card=studies[name]
        d=read(folder/(code+'-ridge.json'))
        a,=d['areas']
        x,z,X,Z=a['bounds']
        pitch=a['pitch']
        page=card['whole']
        step=page['pitch']
        cols,rows=page['width'],page['height']
        require([x,z,X-x,Z-z]==[page['x0'],page['z0'],cols*step,rows*step],code+' menu bounds')
        # The card samples at pixel centres, including the mask packed
        # into the top bit after differencing in the horizontal direction.
        at=start+page['offset']
        data=zlib.decompress(source[at:at+page['size']])
        view=np.frombuffer(data,'<u2').reshape(rows,cols).cumsum(axis=1,dtype='<u2')
        field=np.frombuffer(read_block(a['field'],folder),'u1').reshape(
            1+(Z-z)//pitch,1+(X-x)//pitch,4)
        j=np.rint((np.arange(cols)+.5)*step/pitch).astype(int)
        i=np.rint((np.arange(rows)+.5)*step/pitch).astype(int)
        require(np.array_equal(view>=32768,field[i[:,None],j,3]==80),code+' menu waterline')
        # Use the timed line only. A lap returns to the start, a stage
        # stops at the end of the last sector, before the braking apron.
        race=d['race']
        trace=np.frombuffer(read_block(race['trace'],folder),'<f4').reshape(-1,7)
        meta=race['profile']
        lo=meta['apron']
        points=trace[lo:lo+meta['count']+int(meta['stage']),:3].astype(float)/meta['scale']
        if not meta['stage']:points=np.vstack((points,points[0]))
        points[:,1]+=d['utm'][2]
        meters=np.r_[0.,np.cumsum(np.linalg.norm(np.diff(points[:,[0,2]],axis=0),axis=1))]
        stations=np.array(card['stations'])
        expected=np.stack([np.interp(stations[:,0],meters,axis) for axis in points.T],axis=1)
        require(abs(stations[-1,0]-meters[-1])<.01 and np.max(abs(stations[:,1:]-expected))<.015,
                code+' menu route profile')
        stamps.append(page)
    require(stamps[-2]==stamps[-1],'summit and coast menu terrain')
    print('Four menu profiles and relief sheets match the game')


def south_shore(folder,district,close):
    """Keep game water, tide break and independent field sheet aligned."""
    import rasterio
    from scipy.spatial import cKDTree
    area,=district['areas']
    e,n,y=district['utm']
    l,t,r,b=area['bounds']
    pitch=area['pitch']
    # The survey relief stores decimetres. Find its 20 cm crossing, then
    # independently test the actual 12.5 cm water plane on the 4 m grid.
    with rasterio.open(SURVEY/'terrain/shore.tif') as src:
        h=src.read(1)
        east,north=src.xy(np.argmax(h<2,axis=0),np.arange(h.shape[1]))
    j=np.rint((np.array(east)-e-l)/pitch).astype(int)
    i=(8000-t)//pitch
    level=32768+(.125-y)*16
    wet=close[i:,j]<level
    delta=wet.argmax(axis=0)*pitch+8000-(n-np.array(north))
    require(wet.shape[1]==1320 and wet.any(axis=0).all() and
            np.max(abs(delta))<=16 and np.percentile(abs(delta),99)<=10,
            'shore does not match the southern extension')
    # Check every north–south crossing, including the far side of each
    # islet. Skip only the deliberate fade at the outer ends of the band.
    verts=np.frombuffer(read_block(district['geometry']['v'],folder),'<f4').reshape(-1,8)
    plane=verts[verts.view('<u2')[:,14]==27]
    require(np.all(plane[:,1]==.125-y) and np.array_equal(np.unique(plane[:,0]),np.arange(-6144,12289,4)),
            'coastal water plane')
    band=np.unique(plane[:,[0,2]],axis=0)
    _,nrows=np.unique(band[:,0],return_counts=True)
    require((nrows==nrows[0]).all() and np.abs(np.diff(band[:,1].reshape(len(nrows),-1),axis=0)).max()<=pitch+.002,
            'stretched wave triangles at the side of a cape')
    x=np.arange(-5320,11460,pitch)
    top=(4352-t)//pitch
    grid=close[top:,(x-l)//pitch].astype(float)
    v,u=np.nonzero(np.diff(grid<level,axis=0))
    frac=(level-grid[v,u])/(grid[v+1,u]-grid[v,u])
    target=np.c_[x[u],4352+pitch*(v+frac)]
    distance=cKDTree(plane[abs(plane[:,5])<7][:,[0,2]]).query(target)[0]
    require(len(target)>len(x) and np.max(distance)<7,'missing shore break')
    print(len(delta),'coast sections,',len(target),'breaking water crossings,',
          round(np.max(distance),2),'m to nearest surf mesh sample')


def skyline(folder, code, district):
    """Two real high points and every post where the far mesh meets the local one."""
    h = district['horizon']
    cols, rows = h['columns'], h['rows']
    require((cols-1)%128==(rows-1)%128==0, 'Far tile alignment')
    pixels = np.frombuffer(read_block(h['field'],folder),'<u2').reshape(rows,cols)
    # The 64 m source is sampled every 32 m in each park's frame.
    # These values pin the conversion, not surveyed summit heights.
    e,n,y = district['utm']
    for i,(name,east,north) in enumerate([('Mauna Kea',241336,2193796),('Mauna Loa',226424,2155524)]):
        x,z = round((east-e)/32)*32,round((n-north)/32)*32
        row, col = (z-h['z'])//32,(x-h['x'])//32
        expected = {'AKAK':(4198.,4164.25),'HILO':(4198.5,4164.25)}.get(code,(4195.5,4156.5))[i]
        require(160<row<rows-160 and 160<col<cols-160, name+' in edge fade')
        height = (int(pixels[row,col])-32768)*h['heightUnit']+y
        require(abs(height-expected)<=.25, f'{name} relief {height} m')
    area, = district['areas']
    l,t,r,b=area['bounds']
    pitch=area['pitch']
    close=np.frombuffer(read_block(area['field'],folder),'<u2')[::2].reshape((b-t)//pitch+1,(r-l)//pitch+1)
    if code=='COCR':south_shore(folder,district,close)
    # Walk each edge once, including the four corners only once.
    perimeter=([(x,t) for x in range(l,r,32)]+[(r,z) for z in range(t,b,32)]+
               [(x,b) for x in range(r,l,-32)]+[(l,z) for z in range(b,t,-32)])
    for x,z in perimeter:
        near=(int(close[(z-t)//pitch,(x-l)//pitch])-32768)/16.
        far=(int(pixels[(z-h['z'])//32,(x-h['x'])//32])-32768)*h['heightUnit']
        require(near==far,f'{code} open skyline join at {x},{z}')
    print(code, 'both summits and',len(perimeter),'shared edge heights')


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--bundles', type=Path, default=GPU / 'bundles')
    parser.add_argument('--write', action='store_true', help='Refresh the measured game heights for the Game Guide.')
    args = parser.parse_args()
    check_menu(args.bundles)
    options = (SURVEY / 'profiles/options.json').read_bytes()
    plans = json.loads(options)
    sheets = {k: shapely.box(*s['bounds']) for k, s in read(SURVEY / 'maps/sheets.json').items()}
    region = sheets['HAVO'].union(sheets['COCR'])
    shared, results, charts = {}, {}, {}
    for code in LIMITS:
        d = read(args.bundles / (code + '-ridge.json'))
        require(d['code'] == code and len(plans[code]) == 3, f'{code} district')
        materials(args.bundles, code, d)
        if code=='AKAK':streams(args.bundles,d)
        if code=='HAVO':
            lava_contacts(args.bundles,d)
            shared_terrain=[d[k] for k in ('geometry','floes','areas','horizon')]
        if code=='COCR':
            require(shared_terrain==[d[k] for k in ('geometry','floes','areas','horizon')],
                    'both entrances use the same park and contacts')
        results[code] = terrain_profile(args.bundles, code, d, plans[code][0], sheets[code])
        check_visits(args.bundles, code, d, sheets[code], region, shared)
        charts[code] = check_chart(args.bundles, code, d)
        skyline(args.bundles,code,d)
    require(charts['HAVO'] == charts['COCR'], 'The coast and rim must share their map')
    require(len(shared['HAVO']) == len(shared['COCR']) and
            np.max(abs(shared['HAVO'] - shared['COCR'][::-1])) < .001, 'Opposing volcano drives')
    report = dict(options_sha256=hashlib.sha256(options).hexdigest(), courses=results)
    if args.write:
        BOOK.write_text(json.dumps(report, separators=(',', ':')) + '\n')
    require(report == read(BOOK), 'Recheck surveyed heights before refreshing with --write')
    print('4 race traces, 53 starts, 16 guides, paired rim / sea drives and Game Guide elevations checked.')


if __name__ == '__main__':
    main()
