"""The rounded tors at Indian Cove.

These are individual cuts, in metres before authoring scale. In contrast
to the narrow open joints of the Skull Rock fins, great lenticular bodies
sit in broader, curving sheets here. Keep one face broken across the grain,
often with a lip surviving the cut. Leave space for the talus at the feet.
"""
import numpy as np
from granite import box, rot
from form import normals

# Cross-section, near shoulder, tilt, colour, planes (normal, cut, feather)
# and solution hollows (position, radii and depth) in the unit solid.
CUTS=[
 # 29 — sunward shoulder, arching over a low water hollow
 ((2.74,2.58),(.13,-.056,.161),(12,4,-5),.43,
  [(1,.11,-.16,.73,.087),(-.4,.8,-.5,.884,.16),(-.1,-.7,.39,.876,.208)],
  [(-.12,-.24,.88,.644,.232,.55,.142),(.32,-.08,.94,.284,.133,.32,.068)]),
 # 30 — reclining loaf, one low planar end and high left edge
 ((2.55,2.24),(-.12,.047,.042),(-14,-3,9),.56,
  [(-.98,.12,.41,.812,.113),(.64,.77,.35,.699,.219),(.47,-.81,.14,.837,.16)],
  [(-.37,.071,-.92,.251,.336,.45,.093)]),
 # 31 — a short, canted toe, split against its neighbour
 ((3.48,2.96),(-.13,.083,.064),(8,-5,-8),.27,
  [(.91,-.37,-.13,.767,.126),(-.3,.8,.49,.808,.15),(-.18,.17,-.93,.88,.116)],
  [(-.276,.747,.24,.247,.514,.45,.112),(-.877,-.212,-.638,.48,.33,.374,.077)]),
 # 32 — rounded pedestal with a flat weathered base
 ((2.81,2.47),(-.16,.161,-.14),(-3,-7,1),.71,
  [(.97,.2,.36,.79,.21),(.22,-1,-.18,.736,.126),(.69,.617,-.59,.81,.12)],
  [(-.66,-.525,.254,.673,.247,.486,.232),(-.72,.22,-.58,.527,.273,.377,.062)]),
 # 33 — blunt narrow pinnacle leaning out over a vertical cut
 ((3.44,3.08),(.18,.022,.208),(-21,5,-13),.35,
  [(-.927,-.041,.19,.681,.17),(.78,-.52,-.33,.802,.125),(.06,.87,.31,.897,.104)],
  [( .534,-.251,.788,.228,.715,.386,.155),(.33,-.458,.927,.215,.233,.25,.088)]),
 # 34 — high dome tapering into a lower broad ledge
 ((2.43,2.248),(.046,-.091,.187),(26,4,8),.48,
  [(-.047,-.778,.42,.676,.14),(-.873,-.08,.06,.815,.16),(.333,-.081,-.878,.914,.19)],
  [(-.061,.864,-.26,.41,.64,.158,.052)]),
 # 35 — rounded split block. Low flake unzips at the west edge.
 ((3.67,2.751),(.16,.049,.098),(9,-5,1),.39,
  [(.26,.312,.891,.816,.107),(.062,.92,.11,.857,.175),(-.49,-.146,.78,.927,.187)],
  [(.415,-.373,.902,.72,.235,.49,.17),(.634,-.412,.7,.612,.192,.475,.093)]),
 # 36 — low joint at the toe of the second wall
 ((3.18,3.589),(.042,-.075,-.071),(-11,-2,1),.57,
  [(-.41,.406,-.76,.775,.208),(.806,.44,.1,.854,.193),(-.04,.94,.31,.872,.132)],
  [(-.921,.26,.192,.351,.254,.721,.125)]),
 # 37 — asymmetric apex, upper third almost completely exposed
 ((2.48,2.67),(-.142,-.098,.334),(19,-8,7),.45,
  [(-.6,.775,-.41,.91,.133),(.28,.344,-.939,.717,.211),(-.84,-.154,.26,.759,.167)],
  [(-.21,.054,.97,.425,.222,.425,.11)]),
 # 38 — darker, honeycombed lower half of a rolling shoulder
 ((3.39,2.861),(.191,.196,.047),(-16,-12,4),.218,
  [(.684,-.46,.52,.893,.167),(-.89,-.14,-.3,.709,.12),(.51,.421,-.82,.842,.152)],
  [(-.21,-.271,.888,.463,.321,.443,.216),(.296,-.092,.82,.265,.223,.451,.154),
   (-.287,.157,.904,.227,.136,.239,.088),(-.13,-.222,.813,.413,.212,.284,.124)]),
]


def carve(i,res):
    (a,b),(dx,dz,taper),angles,tone,cuts,hollows=CUTS[i]
    surface,faces=box(res)
    x,y,z=surface.T
    h=(abs(x)**a+abs(z)**a)**(b/a)
    p=surface/(h+abs(y)**b)[:,None]**(1./b)
    x,y,z=p.T
    y0=y.copy()
    phase=.78+.63*i
    # Flared skirt, worn crown. Pull the sunward shoulder over to one
    # side. Intervening split faces are flattened in the next pass.
    x*=1.-y*taper
    x+=dx*y+.064*np.cos(phase+1.83*y+.7*z)*np.cos(1.96*x+.92*y)
    z*=1.-y*taper*.69
    z+=dz*y+.096*np.sin(x*2.12+phase+1.18*y)*np.cos(z*2.04-y)
    y+=.065*np.sin(2.1*x+.57*phase-1.36*z)*np.cos(.89*y+.521*z+1.24*x)
    for nx,ny,nz,plane,r in cuts:
        n=np.array((nx,ny,nz))
        n/=np.linalg.norm(n)
        d=p@n-plane
        alpha=.5*(d+np.sqrt(d*d+r*r))
        p-=alpha[:,None]*n*.964
    cavity=np.zeros(len(p))
    for u,v,w,rx,ry,rz,depth in hollows:
        d=((p-(u,v,w))/(rx,ry,rz))**2
        pocket=depth*np.exp(-d.sum(1)*1.52)
        cavity+=pocket
        p-=pocket[:,None]*np.asarray((u,v,w))
    # Slightly wavering lamination, broken at the outer corner. Use this
    # sparingly to keep larger sheets from reading as a stack of stripes.
    line=np.zeros(len(p))
    if i in (2,6,7):
        offset=(.286 if i==2 else -.319 if i==6 else .551)
        seed=y+z*.139-x*.193+np.sin(4.21*x+phase+3.3*z)*.046-offset
        line=np.exp(-(seed/.065)**2)*np.maximum(0,np.cos(x*.813-z*1.61+.772*i))
    pinch=np.sin(x*5.11+phase+z*4.51)*np.sin(4.5*y-z*2.92+phase)
    rind=np.sin(12.93*x-7.91*y+11*z+phase)*np.sin(8.477*y-3.452*z)
    p*=1.+(.0194*pinch+.0061*rind-.045*line)[:,None]
    p=p@rot(*angles).T
    p=(p-p.min(0))/np.ptp(p,axis=0)-(.5,.366,.5)
    n=normals(p,faces)
    pigment=tone+.041*np.cos(phase+1.94*x-2.57*y+2.31*z)+.063*pinch
    ink=np.column_stack((pigment,np.clip(1.32*cavity+.76*line,0,1),
                         np.full_like(y,.093*(i+1)),np.ones_like(y)))
    uv=np.column_stack((y0*.5+.5,np.zeros_like(y)))
    return p.astype('f'),faces,n.astype('f'),ink.astype('f'),uv.astype('f')


def belle(res):
    """Leaning cap on the outside of the paved bend into Belle.

    View along the road. The western corner slopes toward a narrow
    overhanging cheek below a near-flat skyline. A low spall rises at
    the right lip. Worn shallow channel midway along the shaded underside.
    """
    surface,faces=box(res)
    b=surface/(np.sum(abs(surface)**5.063,axis=1)**(1/5.063))[:,None]
    x,y,z=b.T
    raw=y.copy()
    # Split an oblique slab along the near vertical fracture at the right.
    x+=.134*y-.088*z+.057*np.sin(1.587*z+2.694*y+.59)+.021*np.sin(y*4.81-x)
    z+=.036*np.cos(2.082*y+2.981*x)+.046*y+.062*x
    y+=.074*np.sin(.987*x+.686*z-.129)-.027*x+.038*np.cos(4.233*x+y+z)
    for nx,ny,nz,cut,r in [(-.83,.451,-.11,.777,.083),(-.42,.88,.221,.92,.161),
                            (.74,-.69,.34,.835,.052),(.83,.61,.36,1.186,.038),
                            (-.04,-.85,-.36,.888,.046),(.76,-.32,-.7,1.09,.071)]:
        n=np.array([nx,ny,nz])
        n/=np.linalg.norm(n)
        e=b@n-cut
        b-=.488*(e+np.sqrt(e*e+r*r))[:,None]*n
    loss=np.exp(-((x-.478)**2/.16+(y+.769)**2/.016+(z-.73)**2/.31))
    crack=np.exp(-((x-.837+.064*z-.16*y-.042*np.sin(4*y+3*z))/.066)**2)
    crack*=np.clip(1.4*(y-.17),0.,1.)
    y+=loss*.148
    z-=loss*.119
    flake=.016*np.cos(5.1*x+1.98*y+z)*np.sin(2.277*x+4.96*y-3.214*z)
    flake+=.008*np.sin(14.91*x+9.98*z)*np.sin(8.27*y-10.88*z)
    b*=1.+(flake-.037*crack)[:,None]
    p=(b-b.min(0))/np.ptp(b,axis=0)-(.5,.366,.5)
    n=normals(p,faces)
    tone=.59+.034*np.sin(.84+2.54*x-.921*y+2.11*z)+2.35*flake
    ink=np.column_stack((tone,.68*crack+.43*loss,np.full_like(y,.41),np.ones_like(y)))
    uv=np.column_stack((raw*.5+.5,np.zeros_like(y)))
    return p.astype('f'),faces,n.astype('f'),ink.astype('f'),uv.astype('f')
