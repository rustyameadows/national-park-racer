"""The drive from Cedar Mesa to Comb Wash. Coordinates are local metres.

Preserve each UGRC approach, including the branch returning via US 163.
Use horizontal distance throughout, independent of presentation scale. The
source archive retains the opposite digitizing direction on the state roads.
"""
from pathlib import Path
import json
import numpy as np
from scipy.interpolate import CubicSpline
from scipy.ndimage import gaussian_filter1d

HERE = Path(__file__).resolve().parent
RECORDS = HERE.parents[3] / 'geography/fieldwork/cedar-mesa'
FRAME = (594000, 4126000, 1500)
SOURCE = json.loads((RECORDS / 'roads.json').read_text())['roads']
DUG = 'Moki Dugway'
VALLEY = 'Valley of the Gods Road'
MESA = 'Muley Point Road'

def collect(name, first=None, last=None):
    segments = SOURCE[name]
    ids = [r[0] for r in segments]
    rows = segments[ids.index(first) if first else 0:ids.index(last)+1 if last else None]
    assert all(a[3][-1] == b[3][0] for a,b in zip(rows,rows[1:]))
    return np.array([p for row in rows for p in row[3][:-1]] + [rows[-1][3][-1]])

def stations(p):
    return np.r_[0.,np.cumsum(np.hypot(*np.diff(p[:,:2],axis=0).T))]

def interpolate(p,s):
    d = stations(p)
    return np.stack([np.interp(s,d,axis) for axis in p.T],axis=-1)

def sample(p,step):
    d = stations(p)
    t = np.linspace(0.,d[-1],int(np.ceil(d[-1]/step))+1)
    return interpolate(p,t)

def fillet(p,spacing=3.5,smoothing=3.4):
    # Chord-length splines avoid a stop or reversal at a vertical tangent.
    # Clamp the possible departure from a very long straight survey chord.
    s = stations(p)
    t = np.linspace(0,s[-1],int(np.ceil(s[-1]))+1)
    line = interpolate(p,t)
    delta = CubicSpline(s,p,bc_type='natural')(t)-line
    limit = np.linalg.norm(delta,axis=1)[:,None]
    smooth = line + delta / np.maximum(1.,limit/1.65)
    fitted = gaussian_filter1d(smooth,smoothing,axis=0,mode='nearest')
    fitted += (p[0]-fitted[0])*np.maximum(0,1-t[:,None]/14)
    fitted += (p[-1]-fitted[-1])*np.maximum(0,1-(s[-1]-t[:,None])/14)
    return sample(fitted,spacing)

# Hand-picked apex and exit controls on NAIP 3710941 SE/SW and the 1 m DEM.
# First the hanging shelf, then the ramp below the white cap. Keep the two
# adjacent legs of the trough separate even when the ground falls away.
BENDS = [
 (24,27,[(-10.9,176.1),(-2.6,187.6),(5.3,197.4),(11.1,200.8),(17.1,200.4),
         (23.9,196.2),(30.1,187.4)]),
 (47,52,[(296,-134.9),(314,-131.4),(323.5,-129.1),(328.7,-125.6),(330.6,-121.0),
         (329.7,-116.1),(325.2,-113.1),(317,-113.5),(306,-114.7),(281,-117.8)]),
 (57,59,[(148.8,-127.7),(138,-126.4),(129,-121.3),(122,-111),(118.2,-93.)]),
 (71,74,[(193.9,249.1),(190,258.2),(190.9,266.4),(197.8,276.4),(212.9,290)]),
 (78,83,[(188,359),(181.1,366.5),(179.8,372.9),(182.1,378.7),(188.9,382.6),
         (198.6,382.2),(207.4,379.2),(211.8,375.3)]),
 (89,94,[(211,243),(223.1,199.4),(237.6,145.9),(250.7,97.4),(253.2,83.6),
         (256.6,76.2),(262.4,70.5),(269.3,69.4),(275.5,72.8),(279.2,80.5),(276,99)]),
 (109,113,[(258,449.3),(260.7,468.2),(260,479.6),(256.4,485.1),(249.6,488.5),(238.6,488.6)]),
 (135,139,[(-389.7,348.9),(-399.4,366.5),(-400.3,374.8),(-396.2,380.9),
           (-388.5,379),(-379.4,364.2),(-359,333)])
]

# Roadside drawing, metres beyond the nominal 2.35 m half width. The
# cut widens at the noses of the named switchbacks. Allow a driver room
# to turn or pull alongside another vehicle. Hand-edited against the
# overhead and road photographs. These are game widths, not lane surveys.
SHELVES={
    MESA: [(0,1.8),(14,1.59),(41,.21),(97,0),(7930,0),(8010,.42),(8028,1.15)],
    DUG: [
     (0,.96),(41,.72),(185,.6),(259,1.27),(288,1.85),(317,1.62),(363,.59),
     (447,.39),(509,.47),(567,.49),(593,.97),(615,1.71),(644,2.53),(662,2.16),
     (680,1.47),(716,.45),(750,.46),(849,.42),(924,.67),(1037,.76),
     (1076,1.48),(1106,1.23),(1147,.63),(1231,.54),(1278,.81),
     (1294,1.08),(1308,1.62),(1323,1.01),(1340,.74),(1371,.62),
     (1467,.84),(1513,1.71),(1532,1.59),(1571,.48),(1675,.69),(1729,1.12),
     (1765,.63),(1818,.94),(1863,.51),(1905,.48),(1967,.53),(1998,.92),
     (2030,1.29),(2063,1.88),(2080,1.95),(2106,1.15),(2146,.78),
     (2187,.56),(2227,.43),(2274,.56),(2338,.69),(2388,.91),(2417,1.65),
     (2434,1.78),(2455,1.55),(2474,1.1),(2517,.44),(2593,.48),(2695,.51),
     (2782,.62),(2853,1.48),(2880,1.91),(2903,1.48),(2927,.67),
     (3030,.46),(3187,.55),(3284,.48),(3508,.51),(3566,.93),(3600,1.61),
     (3624,2.24),(3645,1.77),(3670,.91),(3716,.53),(3940,.59),
     (4147,.62),(4270,.88),(4349,1.28)],
    VALLEY:[(0,1.67),(24,1.48),(51,.68),(114,.36),(820,.18),(1708,.32),
      (3860,.19),(5550,.21),(7420,.07),(9177,.33),(10696,.13),(11361,.05),
      (12941,.29),(13974,.12),(15244,.08),(16364,.27),(18110,.14),(19890,.26),
      (21944,.16),(24047,.31),(26033,.44),(26218,.65),(26254,.92),(26279,1.83)]
}

def allowances():
    # Store the small linearly interpolated width profile as vertex
    # indices so decimetre quantization cannot move a hairpin turnout.
    out={}
    for name,kind,p in roads():
        if name not in SHELVES:continue
        s=stations(p)
        out[name]=[[int(abs(s-at).argmin()),w]for at,w in SHELVES[name]]
    return out

def roads():
    raw = collect('HWY 261',358637,358637)[::-1]
    assert len(raw)==158
    dug = raw
    for i,j,p in reversed(BENDS):
        dug = np.vstack((dug[:i],p,dug[j+1:]))
    road = fillet(dug,1.75,1.72)
    # Signed distance from the digitized line to the road bench, read in
    # cross sections of USGS UT_WestEast_B22 x59y413. At 875 m the state
    # line grazes the upper wall. Sample the level shelf to its right.
    section = np.array([
        [0,0],[42,.6],[96,1.2],[218,1.3],[300,0],[416,1.3],[485,0],[620,.72],
        [650,0],[733,-.7],[764,2.55],[790,3.65],[809,3.5],[838,2.44],
        [870,3.83],[890,3.69],[912,1.55],[950,1.24],[997,0],[1050,2.1],
        [1070,2],[1095,3.2],[1111,2.84],[1138,1.55],[1193,1.4],[1255,0],
        [1310,0],[1431,-1.1],[1468,0],[1512,1.8],[1576,0],[1804,-.7],
        [1875,1],[1921,1.35],[1950,0],[2100,-1],[2187,-.85],[2240,-.55],
        [2347,1.41],[2400,0],[2435,-1.84],[2459,-1.2],[2485,1.53],[2518,.65],
        [2566,-1.1],[2608,1.23],[2661,1.48],[2728,1],[2820,.6],[2890,0],
        [3630,0],[3745,.7],[3833,1.4],[3874,.72],[3924,1.58],[3982,2.12],
        [4040,1.32],[4110,2.24],[4154,1.09],[4220,1.3],[4300,.46],[4336,0]
    ])
    slope = np.gradient(road,axis=0)
    right = slope[:,::-1]*[-1,1]/np.linalg.norm(slope,axis=1)[:,None]
    shift = gaussian_filter1d(np.interp(stations(road),*section.T),5.8)
    shift[[0,-1]] = 0
    road += right*shift[:,None]
    mesa = collect('MULEY POINT RD')[::-1].copy()
    k = np.linalg.norm(road-mesa[-1],axis=1).argmin()
    mesa[-1] = road[k]
    north = collect('HWY 261',294382,294376)[::-1]
    low = collect('HWY 261',last=358635)[::-1]
    east = collect('HWY 163')[::-1]
    lane = collect('VALLEY OF THE GODS RD')
    # Insert the actual three-way junctions as common nodes on both lines.
    def split(line,at):
        k = np.linalg.norm(line-at,axis=1).argmin()
        assert np.allclose(line[k],at)
        return line[:k+1],line[k:]
    to_turn,ret = split(low,lane[0])
    before,after = split(east,lane[-1])
    back,tail = split(after,low[-1])
    arm = collect('HWY 316')[::-1]
    ret_a,ret_b = split(ret,arm[0])
    return [
        (MESA,4,fillet(mesa,3)),
        ('UT 261',6,fillet(north,6)),
        (DUG,4,road),
        ('UT 261',6,fillet(to_turn)),
        (VALLEY,4,fillet(lane,2.8,2.7)),
        ('US 163',6,fillet(back,5)),
        ('UT 261',6,np.vstack((fillet(ret_b,5)[:0:-1],fillet(ret_a,5)[::-1]))),
        ('US 163',6,fillet(before,5)),
        ('US 163',6,fillet(tail,5)),
        ('UT 316',6,fillet(arm,5))
    ]

if __name__ == '__main__':
    for n,k,p in roads():
        angle = np.unwrap(np.arctan2(*np.diff(p,axis=0).T))
        radius = stations(p)[-1]/(len(p)-1)/max(abs(np.diff(angle)))
        print(n,k,len(p),round(stations(p)[-1],2),'m',p[0],p[-1],'min R',round(radius,1))
