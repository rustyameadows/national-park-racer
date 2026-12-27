"""Trace selection for Island Time. All saved plans use NAD83 / UTM 5N (E, N)."""
from pathlib import Path
import hashlib
import json
import numpy as np
from pyproj import Transformer
import shapely as sh

HERE=Path(__file__).resolve().parent
DATA=HERE/'data'
ROOT=HERE.parents[2]
TO=Transformer.from_crs(4326,26905,always_xy=True)
LL=Transformer.from_crs(26905,4326,always_xy=True)
PLAY={'AKAK':'akaka-falls','HILO':'hilo-bay','HAVO':'hawaii-volcanoes','COCR':'chain-of-craters'}
FRAME={'AKAK':[275000,2197000,355],'HILO':[283000,2182500,0],
       'HAVO':[269000,2141000,640],'COCR':[269000,2141000,640]}


def read(p):
    return json.loads((HERE/p).read_text())


def digest(p):
    with p.open('rb') as f:
        return hashlib.file_digest(f,'sha256').hexdigest()


def write(p,d):
    p.parent.mkdir(parents=True,exist_ok=True)
    p.write_text(json.dumps(d,indent=2,ensure_ascii=False,allow_nan=False)+'\n')


def project(f):
    return sh.transform(sh.geometry.shape(f['geometry']),TO.transform,interleaved=False)


# Signed object IDs record digitization direction, not traffic restrictions.
# Preserve every raw join. Avoid implicitly closing a loop by nearest endpoints.
BAY=[1692,5404,5403]
PEN=[2584,11142,7552,5895,12664,11143,12666,12665,2583,-7180,-7179,-4359,1407]
PLANS={
 'approach':('akaTr6',[11317,11318,11319,7474,7475,11321,12170,11320,13082,12171,4817,13363,12172]),
 'state220':('akaTr12',[679]),
 'town':('akaTr6',[4686,4073,4072,11316]),
 'kalani':('akaTr6',[-9519,-9520,-6663]),
 'garden':('hilTr6',BAY+[-2208]),
 'outer':('hilTr6',BAY+PEN),
 'peninsula':('hilTr6',PEN),
 'baycheck':('hil32',[21450160,28628780,12876609,16707420]),
 'pier':('hil32',[7513229]),
 'rim':('rim32',[-18117536,-3048370,-22090763,37108758,37108759,37108760,37108761,37108763,20425304,25038857,3302761,23372509,7769098,4194155,25935885,4576888,-19015954,-21194661]),
 'iki':('rim37',[2594569,2594570,-2594573,2594577,2594576]),
 'vent':('rim37',[2594631]), 'steam':('rim32',[11599443]),
 'cinder':('rim37',[2594557]), 'devastation':('coc32',[27601231]),
 'cone':('coc32',[27858148]),
 'ikiRoad':('rim32',[-12493806]),
 'west':('rim32',[18502664]),
 'craterTrail':('rim37',[-2594600,-2594602,-2594627,-2594630,-2594629,-2594625]),
 'rimPath':('rim37',[-2594603]),
 'rimApron':('rim32',[4832485]),
 'chain':('coc32',[22603384,27216278,16835702,-2920733,-11727090,-16580171,37108818,-37108817,-37108815,-37108813]),
 'pali':('coc32',[37108814]),
 'puhimau':('coc32',[22090742]),
 'turnout':('coc32',[1775782]),
 'maunaulu':('coc32',[-22347210,-249214,-3302746]),
 'return':('coc32',[6621048]),
 'kolekole':('akahyd6',[19677051,11945625,16212788,17579161]),
 'tributary':('akahyd6',[14737529])
}

# The park map gives a boundary, the NHD gives the stream, and the photo
# sequence fixes the views. These are designed curves for play, NOT a GPS
# trace of the pedestrian stairs. Keep the gorge entirely on the outside.
DRAWN={
 'falls':[(274601,2196819),(274616,2196855),(274630,2196880),(274632,2196906),
          (274606,2196937),(274582,2196947),(274560,2196934),(274554,2196903),
          (274530,2196875),(274523,2196855),(274494,2196837),(274460,2196844),
          (274425,2196835),(274405,2196814),(274402,2196788),(274414,2196764),
          (274439,2196747),(274472,2196743),(274505,2196749),(274536,2196747),
          (274552,2196727),(274570,2196726),(274587,2196746),(274591,2196779),(274601,2196819)],
 'gardenPath':[(283074,2182463),(283101,2182452),(283131,2182460),(283154,2182454),(283179,2182463),
               (283191,2182478),(283220,2182470),(283248,2182462),(283281,2182470),(283307,2182491),
               (283317,2182519),(283306,2182554),(283287,2182571),(283263,2182594),(283248,2182613),(283208,2182641)],
 'red':[(283119,2182457),(283134,2182482),(283163,2182499),(283184,2182517),(283204,2182533),
        (283225,2182552),(283242,2182575),(283256,2182591)],
 'islet':[(283296,2182763),(283282,2182778),(283255,2182801),(283236,2182818),
          (283223,2182830),(283210,2182853),(283215,2182872),(283208,2182894),(283193,2182896)]
}


def assemble(f):
    lines={};stats={}
    for name,(key,ids) in PLANS.items():
        parts=[];gaps=[]
        for num in ids:
            geom=project(f[key+'/'+str(abs(num))])
            assert geom.geom_type=='LineString'
            part=sh.get_coordinates(geom)[::1 if num>0 else -1]
            if parts:
                gap=np.linalg.norm(parts[-1][-1]-part[0])
                gaps.append(round(float(gap),3))
                if gap>.005:raise ValueError(f'{name} → {num}: {gap:.2f} m break')
            parts.append(part)
        line=sh.remove_repeated_points(sh.LineString(np.vstack(parts)))
        lines[name]=line
        stats[name]=dict(source=key,oriented=ids,joins_m=gaps,length_m=round(line.length,3),
                         closed=bool(line.is_closed),simple=bool(line.is_simple))
    for name,points in DRAWN.items():
        line=sh.LineString(points)
        lines[name]=line
        stats[name]=dict(source='game construction',length_m=round(line.length,3),closed=bool(line.is_closed),simple=bool(line.is_simple))
    return lines,stats


def axes():
    return assemble({f["id"]:f for f in read("data/features.geojson")['features']})[0]


def station(line,step=1.):
    d=np.linspace(0,line.length,1+round(line.length/step))
    return d,sh.get_coordinates(sh.line_interpolate_point(line,d))
