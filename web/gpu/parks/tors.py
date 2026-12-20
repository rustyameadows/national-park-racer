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


# Indian Cove. Local cross sections authored from the approach, end and
# profile studies in UTM 11N. Each row is a height and the four limits
# (west, east, north, south) of that slice. A second ledge can lean back
# over an eroded base. The upper envelope is also used for wheel contact.
# Exponent, shear, stain, profile and incisions into the sunward face.
FINS=[
 # 40. The brow over the first table. More than half of this upper
 # sheet lies above a diagonal seam. The thin west edge is almost vertical.
 (3.38,.014,.234,[
  (0,-3.6,2.7,-7.9,5.9),(.155,-4.21,3.3,-9.41,6.22),(.32,-4.56,3.25,-10.2,6.27),
  (.44,-4.53,3.74,-10.27,6.88),(.538,-3.91,4.05,-9.94,7.33),
  (.761,-3.57,3.8,-8.51,6.56),(.816,-3.34,3.3,-7.97,5.96),
  (.84,-3.22,3.04,-7.86,5.67),(.86,-3.17,2.351,-7.44,5.38),
  (.916,-2.89,1.91,-6.8,5.15),(.953,-2.22,1.76,-5.39,4.81),
  (.993,-1.92,.7,-3.73,2.79),(1,-.31,-.31,-.12,-.12)],
  [(.73,.08,.2,.053,.072,.94),(-.634,.57,.387,-.113,.056,.87)]),
 # 41. Steep rib facing the second site, with a fluted rising edge.
 (2.37,.04,.193,[
  (0,-3.3,3.1,-6.5,5.),(.19,-3.64,2.99,-7.27,5.76),(.43,-3.27,2.91,-7.63,5.89),
  (.48,-3.18,2.71,-7.5,5.34),(.51,-3.19,2.51,-7.45,5.66),
  (.74,-3.42,2.45,-7.34,5.15),(.93,-2.78,1.63,-6.97,4.24),
  (.992,-2.14,.57,-5.92,3.46),(1,-.88,-.88,-4.1,-4.1)],
  [(-.316,.326,.39,.252,.088,1.241),(-.737,.794,.473,.054,.061,.878),
   (.583,.147,.406,-.317,.077,.653)]),
 # 42. Narrow oblique joint in the dark wall. The tip points west.
 (3.61,-.136,.41,[
  (0,-1.42,2.48,-2.21,3.9),(.34,-1.53,2.37,-2.9,3.46),
  (.56,-2.02,2.24,-2.88,3.25),(.595,-2.19,2.11,-2.87,3.13),
  (.61,-2.33,2.06,-2.86,3.32),(.785,-2.44,1.62,-2.87,2.97),
  (.917,-2.24,.85,-2.51,2.5),(.986,-2.13,-.29,-1.65,.51),(1,-1.37,-1.37,-.31,-.31)],
  [(-.386,.285,.51,-.21,.15,1.19),(.16,.83,.54,-.86,.062,.84)]),
 # 43. Warren of tall split flakes, rounded outer block.
 (2.65,.197,.28,[
  (0,-2.75,3.06,-4.3,3.9),(.163,-3.11,2.75,-4.67,4.5),
  (.42,-2.84,2.91,-4.56,4.39),(.47,-2.54,2.75,-4.26,4.21),
  (.5,-2.63,2.55,-4.15,4.58),(.64,-2.63,2.93,-4.11,4.36),
  (.783,-2.82,2.93,-4.38,4.03),(.942,-2.26,2.51,-3.81,2.94),
  (.99,-1.41,1.41,-3.32,1.59),(1,-.22,-.22,-.52,-.52)],
  [(.63,.63,.44,.11,.171,.634),(-.187,.18,.331,-.67,.081,.79)]),
 # 44. West tooth of the paired crowns at the third site. A pointed
 # shoulder with a high wedge broken out of the back.
 (3.13,-.06,.472,[
  (0,-8.6,3.17,-7.72,5.13),(.115,-8.61,3.83,-8.09,6.22),
  (.28,-7.44,4.02,-8.03,5.62),(.33,-6.79,3.86,-8.01,4.87),
  (.39,-6.61,4.72,-7.74,5.03),(.646,-5.13,4.78,-6.94,3.66),
  (.868,-4.11,2.73,-6.04,3.3),(.942,-3.21,1.53,-5.57,2.48),
  (.993,-2.11,-.98,-2.86,1.26),(1,-1.62,-1.62,-1.34,-1.34)],
  [(.082,.71,.31,-.13,.083,.46),(.68,.27,.39,-.21,.13,.796),(-.61,.79,.45,.46,.113,1.09)]),
 # 45. Worn eastern cap, right side of the saddle. A broader crown,
 # slightly higher at its south end, with a pale seam at centre height.
 (2.93,.24,.531,[
  (0,-4.73,6.17,-4.53,4.33),(.179,-5.87,7.11,-5.39,5.41),
  (.427,-6.16,6.21,-6.5,5.03),(.467,-6.19,5.85,-6.43,4.27),
  (.496,-6.41,5.73,-6.38,4.87),(.711,-6.18,5.16,-6.53,4.99),
  (.864,-5.77,4.68,-6.33,4.32),(.971,-3.62,2.17,-4.61,3.21),
  (.987,-2.41,1.34,-3.26,2.72),(1,-.83,-.83,1.17,1.17)],
  [(.29,.66,.367,.47,.053,.684),(-.641,.553,.314,-.639,.096,.82)]),
 # 46. Flake at the foot of a wall. Peels away on an oblique fracture.
 (2.9,-.11,.619,[
  (0,-3.2,2.31,-1.73,2.06),(.25,-3.31,2.81,-1.97,2.58),
  (.41,-3.17,3.46,-1.92,2.77),(.58,-3.07,3.49,-1.84,2.36),
  (.62,-2.84,3.43,-1.82,1.99),(.657,-2.79,3.39,-1.83,2.23),
  (.844,-2.52,2.2,-2.32,1.58),(.981,-1.92,.67,-1.76,.11),
  (1,-.86,-.86,-1.19,-1.19)],
  [(-.63,.62,.51,.33,.097,1.25),(-.13,.67,.63,.16,.06,.86)]),
]


# White Tank. Profiles in the camera-facing plane, looking SE along
# the line from 12 toward 4. Each tuple is (profile, principal joint,
# side fissures). The profile is shaped here and scaled to the surveyed
# crown and apron in camp-white. The same sections drive all three LODs.
WALLS=[
 # 53. Tall blade east of 4. Close parallel cracks run up a sloping
 # shoulder to a blunt, undercut crown. The eye sees the top 8 m.
 ((2.36,-.058,.375,[
  (0,-3.71,3.28,-7.94,6.47),(.154,-4.26,4.06,-10.24,8.43),(.417,-4.12,4.51,-10.38,9.21),
  (.632,-4.33,4.55,-10.41,10.04),(.69,-4.33,4.39,-10.18,10.27),
  (.735,-4.17,4.29,-9.67,9.38),(.779,-4.13,4.06,-9.35,8.77),
  (.85,-3.76,3.94,-8.37,8.46),(.902,-3.22,3.84,-7.38,7.4),
  (.945,-2.59,3.49,-5.78,6.32),(.967,-1.83,3.12,-4.31,5.4),
  (.986,-.78,2.61,-2.33,4.45),(.997,.29,1.98,-.35,3.44),(1,1.06,1.06,2.5,2.5)],
  [(-.43,.733,.215,2.54,.095,1.48),(-.231,.699,.323,2.38,.052,.61),
   (.227,.662,.127,-.56,.174,1.37),(.56,.775,.215,.37,.091,.83)]),
  (.612,-.242),[(-.179,.773,.225,2.33,.034,.97),(.292,.788,.154,.64,.084,.76)]),
 # 54. Broad shoulder at 8. The right face falls steeply into the
 # saddle. A small facet on the far side rises above the main sweep.
 ((2.68,.035,.426,[
  (0,-4.13,3.81,-5.96,5.53),(.22,-4.51,4.58,-7.1,6.79),
  (.389,-4.73,4.86,-7.51,6.98),(.523,-4.77,4.52,-7.43,7.29),
  (.663,-4.68,4.05,-7.26,6.85),(.789,-4.45,3.46,-6.43,6.27),
  (.85,-4.09,3.02,-5.56,5.18),(.911,-3.77,2.24,-4.38,4.29),
  (.939,-3.31,1.47,-3.54,3.97),(.976,-2.51,.36,-2.61,3.1),
  (.991,-2.1,-.33,-1.24,2.42),(1,-1.6,-1.6,.52,.52)],
  [(-.204,.421,.396,.316,.159,1.48),(-.594,.743,.213,.889,.069,.87),
   (.445,.491,.314,-.169,.326,1.06),(.163,.719,.234,-.629,.06,.758)]),
  (.731,.551),[(-.134,.432,.368,.375,.044,.85),(-.11,.861,.164,-.926,.046,.81)]),
 # 55. The tilted near block above the bend.
 ((2.21,-.064,.352,[
  (0,-3.7,3.1,-3.6,4.2),(.238,-3.93,4.27,-4.1,4.5),(.518,-4.21,3.94,-4.21,4.27),
  (.677,-4.28,3.26,-4.14,4.11),(.761,-4.17,2.67,-3.76,3.64),
  (.823,-3.87,2.16,-3.35,3.2),(.858,-3.31,1.57,-3.22,2.76),
  (.926,-2.94,.46,-2.44,2.34),(.975,-2.31,-.4,-1.92,1.77),
  (.993,-1.89,-1.03,-1.16,1.13),(1,-1.44,-1.44,.65,.65)],
  [(-.333,.624,.355,.74,.101,1.42),(-.019,.718,.198,.62,.164,.75),
   (.72,.491,.193,-.457,.148,1.02)]),
  (.513,.321),[(-.487,.729,.278,.241,.046,.79)]),
 # 56. Perched cap at the fork. Arch the underside and turn down the
 # end, with a dark recess where it contacts the supporting slab.
 ((2.54,.033,.361,[
  (0,-.23,.23,-.23,.23),(.087,-1.16,.89,-1.11,.59),(.212,-1.88,1.11,-1.45,.89),
  (.346,-1.98,1.78,-1.72,.917),(.448,-1.951,1.87,-1.81,1.01),
  (.649,-1.85,1.38,-1.66,.933),(.801,-1.75,.54,-1.56,.734),
  (.936,-1.51,-.14,-1.27,.525),(.987,-1.18,-.51,-.88,.221),(1,-.847,-.847,-.524,-.524)],
  [(-.631,.379,.28,.354,.17,.637),(.416,.483,.437,-.389,.322,.79)]),
  (.474,.132),[(.614,.63,.452,-.41,.063,.55)]),
 # 57. Flare at the foot of the nearer three ribs and a hollow high
 # on one side. Keep a thin curl at the exposed edge.
 ((2.624,.027,.49,[
  (0,-3.78,3.13,-4.06,3.58),(.189,-3.67,3.84,-4.29,3.66),(.27,-3.73,3.81,-4.2,3.81),
  (.496,-3.63,3.78,-4.15,3.84),(.576,-3.26,3.34,-4.04,3.52),
  (.661,-2.88,3.18,-3.82,3.09),(.739,-3.04,3.34,-3.74,3.28),
  (.854,-2.17,3.23,-2.98,2.87),(.923,-1.63,3.03,-2.17,2.53),
  (.981,-.722,2.37,-1.19,1.78),(.996,-.116,1.97,-.48,1.08),(1,.966,.966,.49,.49)],
  [(.128,.68,.152,.2,.613,1.372),(-.489,.472,.269,.167,.116,.974),
   (.48,.754,.366,.54,.089,1.35)]),
  (.557,-.193),[(-.13,.749,.231,-2.3,.07,.88),(.37,.421,.3,.639,.068,.677)]),
 # 58. Stone above 6. The offset crown is wedged on two tiny points.
 # The angle narrows to a dark V in the horizontal bedding.
 ((2.733,.095,.503,[
  (0,-.66,-.26,-.35,-.12),(.041,-.91,-.14,-.54,.09),
  (.179,-1.12,.42,-.94,.65),(.286,-1.65,1.06,-1.11,.994),
  (.367,-2.29,1.71,-1.32,1.24),(.473,-2.34,1.973,-1.65,1.393),
  (.612,-2.05,2.096,-1.73,1.66),(.759,-1.54,2.074,-1.57,1.74),
  (.887,-.531,1.855,-1.22,1.531),(.972,.32,1.531,-.783,1.218),
  (.994,.547,1.24,-.338,.811),(1,.94,.94,.243,.243)],
  [(-.245,.534,.469,.426,.162,1.67),(.233,.44,.175,1.14,.338,.66),
   (.344,.921,.361,.324,.197,1.063)]),
  (.282,-.216),[(-.309,.673,.478,.517,.081,1.27),(.393,.556,.224,.678,.065,.68)]),
 # 59. Pear-shaped central fin. The tip narrows at the foot, then
 # opens into paired lobes above an asymmetric vertical fracture.
 ((2.53,-.014,.448,[
  (0,-.878,1.02,-2.35,1.16),(.214,-.91,1.16,-2.61,1.24),(.344,-1.21,1.34,-2.81,1.57),
  (.46,-1.42,1.52,-2.67,1.91),(.593,-1.71,1.89,-2.72,2.23),
  (.739,-2.16,2.28,-2.63,2.22),(.827,-2.21,2.15,-2.47,2.09),
  (.902,-1.969,1.961,-2.22,1.91),(.95,-1.457,1.55,-1.74,1.56),
  (.985,-.741,.92,-1.45,1.11),(.997,-.49,.36,-.58,.806),(1,-.09,-.09,-.111,-.111)],
  [(.108,.575,.228,-.083,.105,1.26),(.427,.375,.237,.493,.176,1.534),
   (-.619,.476,.333,-.654,.149,1.22)]),
  (.74,.29),[(.096,.671,.178,-.101,.052,1.51),(-.197,.281,.132,-.604,.182,1.108)]),
 # 60. The deep flake overhanging the sandy pad at the grill.
 ((2.527,.041,.485,[
  (0,-2.767,4.101,-3.131,3.057),(.176,-3.9,4.46,-4.21,4.197),
  (.305,-4.312,4.544,-4.266,4.341),(.397,-4.263,4.48,-4.31,4.242),
  (.499,-4.081,4.277,-4.28,4.622),(.584,-3.928,4.211,-4.06,4.618),
  (.669,-3.43,3.88,-3.229,4.188),(.735,-3.06,3.38,-3.05,3.66),
  (.784,-2.56,3.02,-2.76,3.31),(.88,-1.939,2.02,-2.11,2.799),
  (.962,-1.403,.534,-1.62,1.817),(.989,-1.043,-.217,-.88,.955),(1,-.716,-.716,.23,.23)],
  [(-.274,.319,.097,-.619,.451,1.426),(-.461,.249,.177,.84,.137,1.092),
   (.099,.417,.263,-.447,.078,1.76),(-.611,.672,.316,.71,.106,.671),(.674,.467,.387,-.386,.08,1.028)]),
  (.49,-.096),[(.101,.371,.227,-.441,.034,1.12),(.056,.761,.207,-.286,.064,.77)]),
 # 61. Belle. E. Edge-on sheet beside the split crown, a backwards
 # lean and a sharply undercut inner edge. Two pieces share the notch.
 ((2.68,.101,.36,[
  (0,-.51,1.22,-2.41,2.04),(.192,-.66,1.32,-2.64,2.18),(.416,-.83,.78,-2.36,2.45),
  (.594,-1.11,.44,-2.49,2.34),(.76,-1.26,.06,-2.34,2.57),
  (.879,-1.307,-.19,-2.18,2.52),(.935,-1.33,-.45,-2.02,2.11),
  (.97,-1.29,-.68,-1.12,1.71),(.997,-1.167,-.921,-.54,.61),(1,-1.033,-1.033,-.12,-.12)],
  [(-.392,.58,.472,.19,.17,1.55),(.76,.47,.311,-.63,.185,1.08)]),
  (.71,.183),[(-.409,.682,.236,.188,.094,1.17),(.271,.414,.214,-.412,.071,.93)]),
 # 62. D. Low wide beds stack up to the left of the two projecting
 # ribs. Keep the high right corner. The sheet recedes underneath.
 ((4.17,.021,.54,[
  (0,-3.51,3.61,-3.12,3.22),(.216,-3.84,3.78,-3.74,3.43),
  (.311,-3.76,3.67,-3.83,3.59),(.473,-3.53,3.42,-3.34,3.73),
  (.622,-3.36,3.14,-3.41,3.63),(.772,-2.84,2.89,-3.18,3.43),
  (.843,-2.65,2.54,-2.79,2.88),(.96,-1.86,2.31,-2.33,2.51),
  (.991,-1.31,1.78,-1.68,1.72),(1,.6,.6,.63,.63)],
  [(.767,.479,.451,-.314,.064,1.03),(-.614,.762,.281,.28,.113,1.3)]),
  (.437,.019),[(.646,.353,.214,-.338,.107,.75)]),
 # 63. G. A dark, steep strut under the bright end. A shadowed
 # incision tips towards the shoulder looking from the north.
 ((2.753,.156,.419,[
  (0,-2.72,2.36,-2.81,1.86),(.292,-2.86,2.86,-2.86,2.64),(.477,-2.76,2.72,-3.1,2.73),
  (.58,-2.54,2.23,-3.2,2.76),(.705,-2.31,1.91,-3.11,3.15),
  (.861,-2.18,1.33,-2.74,3.31),(.942,-1.77,.77,-2.27,3.13),
  (.983,-1.56,.32,-1.62,2.84),(.995,-1.38,-.32,-.27,2.41),(1,-.87,-.87,1.25,1.25)],
  [(.087,.616,.441,-.133,.114,1.53),(.53,.583,.462,-.233,.187,1.36),
   (-.53,.832,.142,.315,.131,.88)]),
  (.727,-.154),[(.091,.557,.451,-.163,.042,1.28),(-.417,.71,.167,.354,.095,.73)]),
 # 64. A. Steeply dipping pale sheet curving over the dark recess
 # above the west loop. Width varies dramatically through the neck.
 ((2.47,.097,.548,[
  (0,-6.52,1.27,-5.64,5.11),(.164,-7.43,1.75,-6.03,5.89),(.28,-7.57,2.38,-6.27,6.04),
  (.44,-7.56,3.19,-6.57,6.24),(.519,-7.12,2.21,-6.52,5.36),
  (.645,-6.31,2.36,-6.61,5.71),(.769,-4.51,3.89,-6.35,5.67),
  (.873,-2.95,5.93,-5.4,5.11),(.929,-1.44,7.06,-4.39,4.19),
  (.965,.13,7.62,-3.58,3.61),(.994,2.39,6.73,-1.91,2.01),(1,4.94,4.94,.58,.58)],
  [(.813,.566,.314,-.214,.242,1.446),(.272,.861,.286,.517,.103,1.014),
   (-.381,.587,.177,1.36,.11,.846)]),
  (.613,-.223),[(-.071,.713,.337,.552,.061,.77)]),
 # 65. Single blade directly behind the bike clearing at Ryan. The tip
 # moves northwest with height. Shoulder and foot seen at very different
 # angles from the gravel fork and the wheel rack. Three unequal faces.
 ((2.49,.061,.531,[
  (0,-3.06,2.81,-2.39,2.53),(.113,-3.53,3.41,-2.74,2.68),
  (.239,-3.84,3.91,-3.03,3.16),(.379,-4.08,3.95,-3.16,3.26),
  (.465,-3.99,4.01,-3.27,3.14),(.556,-3.82,3.96,-3.09,2.98),
  (.645,-3.36,3.48,-2.97,2.79),(.731,-3.02,3.14,-2.73,2.44),
  (.805,-2.83,2.99,-2.43,2.03),(.876,-2.67,2.83,-2.14,1.6),
  (.933,-2.43,2.77,-2.06,1.19),(.968,-2.18,2.71,-1.84,.83),
  (.986,-1.13,2.19,-1.75,.27),(.998,-.21,1.72,-1.48,-.27),(1,.91,.91,-.95,-.95)],
  [(.129,.793,.157,-.257,.092,.436),(.417,.691,.29,-.088,.063,.378),
   (.624,.731,.062,.038,.126,.839),(-.201,.593,.216,.271,.106,.317),
   (.844,.529,.276,.091,.065,.606),(-.579,.862,.126,-.83,.084,.724)]),
  (.215,.035),[(.336,.59,.117,.881,.065,.546)]),
 # 66. Crown of the northern island. A hollow below the hood, an
 # angled neck and a much broader round cap, seen almost end-on at 4.
 ((2.58,-.078,.573,[
  (0,-3.35,3.46,-2.53,2.54),(.28,-3.84,4.1,-2.56,2.61),
  (.46,-3.94,4.06,-2.44,2.71),(.547,-4.27,4.43,-2.49,2.17),
  (.599,-4.08,4.14,-2.21,1.73),(.674,-4.16,4.51,-2.51,2.34),
  (.741,-4.76,4.98,-2.76,2.71),(.829,-4.82,4.81,-2.77,2.62),
  (.907,-4.08,4.11,-2.02,1.96),(.956,-2.99,3.24,-1.37,1.14),
  (.986,-1.77,2.05,-.88,.83),(1,.21,.21,-.47,-.47)],
  [(.414,.699,.183,-.344,.116,1.16),(-.523,.578,.141,-.169,.143,1.09),
   (-.66,.821,.17,.212,.128,.817),(.09,.843,.133,.451,.056,1.029)]),
  (.61,-.052),[(-.14,.571,.291,-.25,.068,.78)]),
 # 67. Edge-on horn photographed above the tents at 2.
 ((2.16,.22,.611,[
  (0,-1.92,1.31,-1.71,1.21),(.237,-1.73,1.47,-1.89,1.54),
  (.374,-1.77,1.63,-1.58,1.43),(.521,-1.62,1.43,-1.27,1.39),
  (.696,-1.47,1.02,-1.11,1.13),(.781,-1.29,1.09,-.87,.74),
  (.868,-.98,.82,-.72,.64),(.914,-.56,.77,-.58,.68),
  (.975,-.18,.74,-.47,.59),(1,.31,.31,.33,.33)],
  [(-.097,.82,.162,.39,.151,1.09),(.615,.326,.197,.831,.124,.911)]),
  (.729,-.07),[(-.428,.573,.16,.92,.053,.6)]),
 # 68. Northwest face at 9. Right contour follows the slant above
 # the lip. The tip rolls forward above the transverse dark parting.
 ((2.52,.018,.499,[
  (0,-6.72,.29,-6.25,5.93),(.17,-6.61,1.86,-6.45,5.76),
  (.31,-6.46,2.78,-6.98,4.58),(.448,-6.08,3.33,-7.23,3.46),
  (.544,-5.67,3.62,-7.15,2.24),(.678,-4.93,3.82,-6.99,.74),
  (.764,-4.49,3.86,-6.76,.15),(.786,-3.11,3.69,-6.25,-.2),
  (.853,-3.23,4.08,-5.36,.02),(.924,-2.45,4.01,-4.39,-.19),
  (.973,-.86,3.47,-3.97,-.49),(1,1.96,1.96,-1.49,-1.49)],
  [(.45,.506,.184,.982,.145,1.25),(.352,.734,.057,.17,.093,.901),
   (-.352,.574,.291,.721,.094,.978),(-.721,.761,.113,1.16,.155,.814)]),
  (.766,.041),[(.127,.45,.263,-1.3,.045,.966),(.864,.53,.237,.129,.048,1.07)]),
 # 69. The bright half of the split. Flattened shoulder, break on right.
 ((2.35,.012,.591,[
  (0,1.28,16.68,-14.14,6.82),(.11,1.82,16.57,-15.69,6.12),
  (.287,3.06,14.71,-15.24,4.42),(.463,4.11,14.17,-14.11,2.36),
  (.584,4.29,13.68,-13.93,.42),(.705,4.15,12.36,-13.56,-.8),
  (.777,3.72,11.01,-12.39,-2.21),(.834,3.36,9.72,-11.33,-2.47),
  (.914,2.64,8.87,-10.63,-3.88),(.961,3.12,7.39,-9.7,-5.01),
  (.99,4.31,6.82,-8.21,-6.35),(1,5.58,5.58,-7.26,-7.26)],
  [(-.86,.62,.249,-.293,.171,.854),(-.41,.704,.131,.216,.083,.671),
   (.089,.69,.15,.214,.118,.532),(.619,.486,.321,.317,.134,1.13)]),
  (.834,-.132),[(-.038,.656,.182,-1.48,.037,.98),(.549,.49,.256,.914,.05,.948)]),
 # 70. The smaller projecting slab in front of the crack in 68.
 ((2.412,.012,.521,[
  (0,-.57,-.18,-.29,-.08),(.063,-2.09,1.02,-.62,.69),
  (.132,-2.89,1.42,-.97,.96),(.22,-3.04,1.73,-1.39,1.21),
  (.451,-3.48,1.96,-1.99,1.17),(.627,-3.61,1.84,-2.52,.97),
  (.807,-2.36,1.69,-2.77,.63),(.919,-1.18,.99,-2.79,-.11),
  (1,.08,.08,-1.94,-1.94)],
  [(-.77,.496,.223,.68,.169,.868),(.112,.389,.104,-1.46,.206,.94),
   (.825,.702,.163,.27,.107,.777)]),
  (.619,-.213),[(.619,.49,.264,.89,.045,.93)]),
 # 71. West-leaning slab beside the bike spur, steeply tapered east
 # edge. The upper surface catches the light in both directions.
 ((3.114,-.114,.594,[
  (0,-4.11,4.58,-2.014,1.42),(.29,-4.48,4.93,-2.74,2.43),
  (.487,-4.89,4.81,-2.99,2.85),(.617,-4.79,4.84,-3.01,2.84),
  (.776,-4.48,3.88,-3.07,2.67),(.866,-4.05,3.59,-2.93,.99),
  (.93,-3.25,2.96,-2.84,-.87),(.984,-2.46,1.08,-2.69,-1.6),
  (1,-.84,-.84,-2.13,-2.13)],
  [(-.651,.549,.173,.832,.106,.831),(.514,.393,.329,-.526,.131,.956)]),
  (.41,.152),[(-.522,.567,.212,-.638,.068,.817)]),
 # 72. Group 13. The small pedestal has a clear neck viewed from
 # the southeast, then a round bulb which tips towards the wash.
 ((2.617,-.062,.656,[
  (0,-1.65,1.55,-1.55,1.755),(.123,-1.88,1.76,-1.29,1.641),
  (.246,-1.58,1.44,-1.17,1.445),(.302,-1.39,1.13,-1.06,1.201),
  (.368,-1.09,.882,-.729,1.15),(.417,-1.11,.961,-.863,1.13),
  (.518,-1.046,1.386,-1.25,1.227),(.582,-1.312,1.64,-1.53,1.269),
  (.668,-1.346,1.61,-1.81,1.454),(.771,-1.271,1.538,-1.823,1.58),
  (.854,-1.1,1.418,-1.711,1.552),(.926,-.949,1.26,-1.644,.895),
  (.968,-.573,.981,-1.47,.493),(.99,-.27,.647,-1.36,-.202),
  (1,.184,.184,-.987,-.987)],
  [(-.533,.716,.318,.45,.089,.626),(.569,.558,.171,.291,.166,.783)]),
  (.506,.082),[(-.165,.93,.246,.73,.046,.657)]),
 # 73–74. The two sides of a sloping break at 21. Their profiles are
 # fitted together after the grooves have been cut. Do not fuse them.
 ((3.32,-.088,.554,[
  (0,-3.11,2.69,-1.58,2.37),(.13,-3.23,3.09,-2.03,2.504),
  (.29,-3.11,3.24,-2.28,2.38),(.53,-3.041,3.01,-2.38,2.15),
  (.697,-2.89,2.95,-2.21,2.095),(.82,-2.796,2.867,-2.388,1.673),
  (.91,-2.709,2.59,-2.09,1.19),(.958,-2.351,2.39,-1.87,.916),
  (.992,-1.19,1.78,-1.29,.771),(1,1.45,1.45,-.05,-.05)],
  [(.631,.424,.386,-.241,.153,1.082),(.351,.603,.272,-.52,.083,.635),
   (-.584,.791,.292,.432,.11,.884),(-.372,.352,.462,-.192,.06,.519)]),
  (.827,-.049),[(.782,.361,.243,-.49,.118,.921),(.054,.789,.13,-1.57,.137,.931)]),
 ((3.671,-.046,.56,[
  (0,-2.215,-1.05,-.34,.127),(.077,-2.261,2.307,-1.46,1.079),
  (.178,-2.362,2.536,-1.629,1.598),(.32,-2.427,2.7,-1.789,1.756),
  (.523,-2.479,2.656,-2.049,1.841),(.676,-2.461,2.539,-2.06,1.578),
  (.784,-2.372,2.332,-1.991,1.479),(.872,-1.918,2.166,-1.739,1.35),
  (.943,-1.627,1.979,-1.567,1.2),(.989,-1.293,1.691,-.887,.985),
  (1,-.41,-.41,-.655,-.655)],
  [(-.69,.523,.51,.64,.091,.798),(.56,.769,.344,.42,.067,.428),
   (.741,.463,.219,.95,.144,.823),(-.22,.943,.245,-.921,.061,.575)]),
  (.214,.044),[(-.516,.73,.212,-.49,.082,.767),(.328,.269,.135,.77,.057,.91)]),
 # 75. Dark, blunt blade to the east of the table at site 15.
 ((3.128,-.194,.398,[
  (0,-2.63,2.71,-1.73,1.43),(.207,-2.69,2.81,-1.681,1.57),
  (.403,-2.395,2.699,-1.588,1.704),(.544,-2.41,2.59,-1.604,1.407),
  (.665,-2.384,2.49,-1.625,1.31),(.774,-2.466,2.21,-1.473,1.303),
  (.886,-2.42,2.036,-1.45,1.12),(.929,-2.15,1.834,-1.286,1.088),
  (.973,-1.97,1.258,-.789,.613),(.996,-1.858,.23,-.567,.38),
  (1,-1.287,-1.287,-.087,-.087)],
  [(-.5,.59,.436,-.22,.048,.331),(.467,.42,.432,-.488,.094,.632)]),
  (.43,.26),[(.771,.69,.31,-.026,.086,.614),(-.697,.353,.244,.33,.091,.87)]),
 # 76. Short, half-buried block with an inclined top, tapering into
 # the sand. Also used in the passage on the east side of the wash.
 ((3.18,.042,.622,[
  (0,-2.069,2.61,-1.24,.918),(.16,-2.38,2.58,-1.507,1.111),
  (.292,-2.73,2.53,-1.57,1.139),(.481,-2.695,2.528,-1.545,1.314),
  (.658,-2.46,2.677,-1.38,1.34),(.799,-2.14,2.684,-1.163,1.31),
  (.891,-1.756,2.45,-.968,1.242),(.956,-.878,2.183,-.923,.846),
  (.985,.05,1.919,-.596,.635),(1,1.452,1.452,-.47,-.47)],
  [(-.593,.673,.367,.212,.093,.532),(.484,.395,.375,.193,.075,.74)]),
  (.376,.175),[(.316,.68,.281,.23,.056,.553)])
]


def fluted(index, detail, ridge=None):
    exponent, shear, tint, shape, grooves = FINS[index] if ridge is None else ridge[0]
    # Keep the important cross sections at every distance. At close
    # range, interpolate the measured sections and carve smaller details.
    controls=np.array(shape)
    u=np.arange(len(shape))
    around=(56,30,14)[detail]
    steps=(4,2,1)[detail]
    t=np.arange((len(shape)-1)*steps)/steps
    i=t.astype(int)
    s=(t-i)[:,None]
    v=controls[i+1]-controls[i]
    prev=controls[i]-controls[np.maximum(i-1,0)]
    after=controls[np.minimum(i+2,len(u)-1)]-controls[i+1]
    def slope(x,a):
        return np.where(x*a<=0,0.,2*x*a/np.where(x*a<=0,1.,x+a))
    curves=controls[i]+v*s*s*(3-2*s)+s*(1-s)*((1-s)*slope(v,prev)-s*slope(v,after))
    y,left,right,north,south=np.repeat(curves,around,axis=0).T
    phi=np.arange(len(y))*(2*np.pi/around)
    phase=.68+index*2.47
    x,z=np.cos(phi),np.sin(phi)
    radius=(np.abs(x)**exponent+np.abs(z)**exponent)**(-1./exponent)
    x*=radius
    z*=radius
    # Erosion runnels follow each face rather than world space. Narrow
    # fractures and broader pale shoulders read even on a moving camera.
    pocket=np.zeros_like(y)
    for mid,high,extent,tilt,width,power in grooves:
        groove=x-mid-tilt*(y-high)-.019*np.sin(10*y+phase)+.016*np.sin(24*y+3*phase)
        pocket+=power*np.exp(-((y-high)/extent)**2-(groove/width)**2)
    pocket*=np.clip(z*2.24,0,1)
    if ridge is None:
        seam=[.579,.426,.594,.463,.323,.544,.624][index]
        tilt=(.183,-.243,-.095,.123,.217,-.132,.164)[index]
    else:
        seam,tilt=ridge[1]
    offset=y-seam+tilt*x-.061*z+.036*np.sin(2.231*x+phase+1.87*z)
    # The beds at White Tank have several wider, often interrupted
    # joints. Keep the narrower lines in the colour as facets coarsen.
    width=.014 if ridge is None else (.03,.042,.068)[detail]
    joint=np.exp(-(offset/width)**2)*np.clip(.42+.71*z+.26*x,0,1)
    flake=np.sin(5*x+phase+11.3*y)*np.sin(7.2*z-3.7*x+phase)
    chip=np.cos(22.213*x+7.78*z+28.51*y)*np.sin(7.741*z-22.12*y+phase)
    if ridge is not None:
        for mid,high,extent,skew,width,weight in ridge[2]:
            suture=x-mid-skew*(y-high)+.019*np.sin(28*y+phase)+.036*np.cos(6*z+phase)
            lip=weight*np.exp(-((y-high)/extent)**2-(suture/width)**2)
            joint+=lip*np.clip(.27+z,0,1)
        pocket+=np.maximum(0.,flake-.35)*np.maximum(0.,chip+.29)*.341
    loss=.143*pocket+.071*joint
    if ridge is not None:
        loss=.121*pocket+(.038,.025,.014)[detail]*joint
    sway=.019*flake+.009*chip-.041*np.cos(phase+y*6.8+3.72*z)
    xx=x*(1+sway-loss)+shear*z
    zz=z*(1+.78*sway-loss)+.069*np.cos(phase+3.12*x+3.1*y)
    p=np.column_stack(((left+right+xx*(right-left))*.5,y,
                       (north+south+zz*(south-north))*.5))
    p[:,1]+=y*(1-y)*(.049*x-.032*z+.092*np.sin(1.9*x+phase+1.4*z)+.014*flake)
    if index==0:
        # A1. Its left cheek is nearly flat, and there is a pronounced
        # oblique rift in the exposed tip above the sand fan.
        p[:,1]+=y*(1-y)*.671*x
        p[:,0]-=y*(1-y)*1.05*x
        p[:,0]+=np.minimum(0.,p[:,0]+3.51)*-.625
        p[:,0]+=np.minimum(0.,2.1-.64*z-p[:,0]+1.82*(1.-y))*.63
        p[:,2]-=.774*np.exp(-((y-.552+x*.209)**2/.0017))*np.clip(z,0.,1.)
    if index==4:
        # C2. Chisel a long triangular face down to two curved basal
        # scarps. The wedge narrows towards the south-west corner.
        p[:,2]+=1.43*x*(.34+.66*y)-1.87*y*y
        p[:,0]+=z*(1.26*y-1.08)+np.sin(y*3.8)*.95
        p[:,0]+=np.minimum(0.,2.18+9.2*(.73-y)-p[:,0])*.628
        p[:,1]-=.426*y*(1-y)*z
    if index==5:
        # The second crown falls away to the east in long thin sheets.
        p[:,0]+=1.32*np.sin(4.42*y)
        p[:,1]-=y*(1-y)*.45*x
    if index in (1,2,4,5):
        p[:,1]+=(.29 if index<4 else -.26)*z*y*(1-y)
    if ridge is not None:
        # Round, asymmetric peel lines left by thermal exfoliation.
        p[:,1]+=y*(1.-y)*(-.128*x+.14*z+.097*np.cos(3.27*x+2.19*z+phase))
        flake_scale=.33 if index==12 else .87
        p[:,2]+=(.084*flake+.051*chip)*flake_scale
        p[:,0]+=(.058*chip-.048*flake)*flake_scale
        if index==19:
            # Ryan. Shallow salt-weathered pockets across the two faces,
            # concentrated beneath the angled top of the east shoulder.
            a=x*.847-.533*z
            flank=np.sin(27*a+3.2*y+5.3*z)*np.sin(36*y-3.37*a+6.8*z)
            tooth=np.maximum(0.,flank+.031*chip-.38)*np.clip(3.*(y-.24),0.,1.)
            p[:,2]-=.179*tooth*z
            p[:,0]-=.166*tooth*x
            pocket+=tooth*.887
            p[:,1]-=.183*(x-z*.51)*y*(1-y)
        elif index in (22,23):
            # The two slabs lean into the slot, with a tighter neck at
            # the tip. At 10 the right slab shows a slanting shoulder.
            xi=1. if index==23 else -1.
            inner=np.clip((-x*xi-.21)*1.54,0.,1.)
            p[:,0]-=xi*inner*(.33+.49*y+.401*np.maximum(0.,z))*np.sin(y*2.89)
            p[:,2]+=.234*(.46*x+flake*.31)*np.maximum(0.,z)
            angle=.092*x-.027*z+.011*flake
            level=(.8 if index==22 else .881)+angle
            seam=(.013,.022,.033)[detail]
            parting=np.exp(-((y-level)/seam)**2)*np.clip(.44+.65*z+.166*x,.0,1.)
            ledge=np.exp(-((y-(level-.022))/.048)**2)
            p[:,2]-=(.54*parting+.142*ledge)*np.maximum(0.,z)
            p[:,0]-=x*(.408*parting+.216*ledge)
            joint+=1.52*parting+.174*ledge
            if index==23:
                p[:,0]-=1.24*np.maximum(x,0.)*np.sin(4.41*y)*np.sin(np.pi*y)
                p[:,1]-=(.334*x-.139*z)*y*(1-y)
            else:
                p[:,1]-=.176*x*y*(1-y)
        elif index==24:
            # Broken edge under the sloping plate over the left half.
            p[:,1]+=.659*y*(1.-y)*(.71*x+.819*z)
            p[:,2]-=np.maximum(0.,z)*np.maximum(.0,np.minimum(.296,.55-y))*1.02
            p[:,2]-=(.159*flake+.127*chip)*np.maximum(.0,z)
        elif index==26:
            line=y-.517+.083*x+.016*z+.0042*flake
            gap=np.exp(-(line/.023)**2)*np.clip(.41+.72*z+.071*chip,0.,1.)
            p[:,2]-=.21*gap
            p[:,0]+=.197*y*y+.09*(1.-z)
            p[:,1]-=.13*x*y*(1.-y)
            joint+=1.18*gap
        elif index in (27,28):
            # A common oblique contact plane. The dark return just
            # under the rim is visible from the parking cut.
            t=np.clip((p[:,0]+3.2)/6.4,0.,1.)
            rib=(.008*flake-.017*z+.011*chip)
            if index==27:
                p[:,1]=p[:,1]*(.58+.472*t+rib)
                slot=np.maximum(0.,x-.116)*np.maximum(0.,z)*np.maximum(0.,1.-y)
                p[:,2]-=slot*.92
                # Shallow scallops under the high lip, and a deeper
                # dark pocket low on the warm east end of the face.
                eye=np.exp(-((x-.49)/.297)**2-((y-.701+x*.142)/.086)**2)
                foot=np.exp(-((x-.777)/.152)**2-((y-.277+x*.168)/.318)**2)
                shade=(eye+foot)*np.maximum(0.,z)
                p[:,2]-=.89*shade
                pocket+=shade
                joint+=1.317*shade
                pocket+=slot
            else:
                p[:,1]+=(1.-p[:,1])*(.569*t+rib)
                p[:,0]+=(.402-.287*z)*y*y+.28*z*y
                p[:,2]-=.177*np.exp(-((y-.143)/.075)**2)*np.maximum(0.,z)
            joint+=.614*np.exp(-((y-(.954 if index==27 else .114))/.069)**2)
        elif index==29:
            p[:,0]-=1.638*y*y
            p[:,2]-=.67*y-.17*x
        elif index==30:
            p[:,1]+=.696*x*y*(1.-y)
            p[:,0]+=.21*z*y
            p[:,2]+=.076*chip*z
        if 20<=index<=24:
            # Small facets catch the sky, joined by a few sharp seams.
            cut=np.maximum(0.,.276+np.sin(8.31*x+phase+5.7*z+14.1*y)*.737)
            p[:,0]-=.157*cut*x
            p[:,2]-=.193*cut*z
            pocket+=.311*cut
        if index==12:
            # Slant the cap into its seat. A short vertical parting
            # turns underneath the west face.
            p[:,1]+=.286*x*y*(1-y)
            p[:,2]-=.31*np.exp(-((x+.19-.35*y)/.109)**2)*np.maximum(0.,z)
        elif index==14:
            p[:,1]-=.154*z*y*(1-y)
            p[:,2]-=.29*np.exp(-((y-.45-.106*x)/.067)**2)*np.maximum(0.,z)
    # The closing vertex follows the lateral offset on a sloping cap.
    tip=(p[-around:,0].mean(),1.,p[-around:,2].mean())
    p=np.vstack((p,tip,(np.mean(controls[0,1:3]),0.,np.mean(controls[0,3:5]))))
    p=(p-p.min(0))/np.ptp(p,axis=0)-(.5,.366,.5)
    a=np.arange(len(y)-around)
    b=np.where(a%around==around-1,a+1-around,a+1)
    first=np.arange(around)
    next_=(first+1)%around
    last=len(y)-around
    faces=np.vstack((np.stack((a,a+around,b+around),axis=1),
                     np.stack((a,b+around,b),axis=1),
                     np.stack((last+first,np.full(around,len(y)),last+next_),axis=1),
                     np.stack((first,next_,np.full(around,len(y)+1)),axis=1))).astype('i')
    n=normals(p,faces)
    tone=tint+.109*flake+.058*chip-.066*pocket+.087*np.cos(phase+2.38*x+y*5.68-3.32*z)
    ink=np.column_stack((np.r_[tone,tint,tint*.8],np.r_[np.clip(.56*pocket+.876*joint,0,1),0.,0.],
                          np.full(len(p),.74+.032*index if ridge is None else .497+.037*((index-7)%9)),np.ones(len(p))))
    uv=np.column_stack((p[:,1]+.366,np.r_[np.clip(.78*loss,0,1),0.,0.]))
    return p.astype('f'),faces,n.astype('f'),ink.astype('f'),uv.astype('f')


# The central island of rock seen directly behind the fork. Heights
# of the two upper pieces and the step between them were read looking
# uphill from the signs. Local +Z is the face seen on approach.
CAPS=[
 # 47. The rising slab on the left meets a shallow, raked skyline.
 (4.61, (.246,-.042,-.196),.485,[
   (-.83,.41,.15,.853,.083),(-.52,.91,.237,1.034,.059),
   (.287,.912,-.12,.697,.172),(.96,.23,.08,.845,.077),
   (.063,-.972,.235,.937,.048),(-.144,.532,.827,.933,.18)],
   [(-.37,.656,.679,.34,.22,.287,.089),(.805,.306,.808,.331,.477,.418,.178)],
   (-.11,-.44,.81,.14,.11)),
 # 48. Outside rounded almost to an egg. An interior flat split face
 # abuts a midnight slot. Chip off the corner at the lower left.
 (3.754,(-.131,.035,.089),.412,[
   (-1.,.079,-.24,.706,.066),(.591,.709,.439,.911,.221),
   (.388,.933,-.043,.849,.221),(-.027,-.994,.23,.688,.109),
   (-.54,-.767,.532,.871,.078),(.187,.012,.94,.962,.092)],
   [(-.4,.179,.883,.257,.616,.411,.131),(.424,-.521,.912,.68,.237,.39,.124)],
   (.062,.156,.53,-.293,.085)),
 # 49. Scarp broken by a lower dark, near-horizontal joint.
 (3.49,(.054,-.042,.168),.269,[
   (.481,-.597,.662,.736,.089),(.78,-.667,.18,.863,.134),
   (-.12,.974,.128,.81,.147),(-.53,.022,.719,.881,.068),
   (-.931,.169,.142,.864,.062)],
   [(-.419,.514,.837,.377,.408,.46,.197),(.124,.456,.986,.307,.376,.366,.256),
    (.376,.511,.932,.245,.414,.407,.095),(.294,-.32,.87,.711,.335,.451,.127)],
   (.477,.131,-.134,.184,.119)),
 # 50. Broad shell with a missing wedge, windward runnels.
 (2.936,(-.056,-.198,.137),.55,[
   (.893,-.147,.039,.739,.125),(-.041,.439,.914,.746,.133),
   (-.083,.923,-.447,.895,.237),(-.5,-.371,-.812,.872,.213)],
   [(-.661,-.133,.701,.534,.512,.388,.255),(.129,-.048,.77,.348,.412,.213,.098)],
   (-.186,-.812,.298,.447,.137)),
 # 51. Toe block with a plunging joint and rounded nose.
 (3.116,(.186,-.117,.064),.36,[
   (-.809,.13,.31,.848,.114),(.713,.502,.576,1.018,.084),
   (.173,-.986,.114,.824,.123),(.682,-.157,-.751,.757,.123)],
   [(-.811,-.38,.781,.351,.516,.517,.168),(.382,.642,.86,.372,.284,.32,.127)],
   (-.157,-.214,1.,-.576,.124)),
 # 52. The thin book of warm rock near the base. Keep the split on
 # the narrow, high side of the block when turning the model around.
 (4.37,(-.29,.047,-.052),.504,[
   (.053,.698,.493,.872,.273),(.61,-.31,.65,.848,.178),
   (-.11,-.894,-.497,.866,.103),(-.751,.519,.446,.814,.11)],
   [(.873,.377,.119,.255,.671,.321,.242),(.834,-.217,.085,.315,.371,.593,.16)],
   (.12,.873,.174,-.041,.134)),
]


def cove_blocks(i,detail):
    exponent,slant,tint,cuts,hollows,seam=CAPS[i]
    mesh,faces=box((25,12,5)[detail])
    phase=3.737*i+.817
    p=mesh/(abs(mesh)**exponent).sum(1)[:,None]**(1/exponent)
    x,y,z=p.T
    high=y.copy()
    x+=slant[0]*y+.065*np.cos(1.14*y+1.61*z+phase)+.057*np.sin(2.91*x+.79*z+.721*y)
    y+=slant[2]*x+.094*np.cos(1.879*x+.86*y+2.113*z+phase)
    z+=slant[1]*y+.065*np.sin(.931*x-1.941*y+.72*z-phase)
    for nx,ny,nz,offset,r in cuts:
        n=np.array((nx,ny,nz))
        n/=np.linalg.norm(n)
        k=p@n-offset
        p-=.493*(k+np.sqrt(k*k+r*r))[:,None]*n
    worn=np.zeros(len(p))
    for u,v,w,rx,ry,rz,d in hollows:
        a=((p-(u,v,w))/(rx,ry,rz))**2
        hollow=d*np.exp(-1.48*a.sum(1))
        worn+=hollow
        p-=hollow[:,None]*np.asarray((u,v,w))
    line,sx,sy,sz,depth=seam
    joint=x*sx+y*sy+z*sz-line+.029*np.cos(2.32*x-3.43*y+3.19*z+phase)
    split=np.exp(-(joint/.049)**2)*np.clip(z*.87+.462,0,1)
    waviness=np.sin(6.86*x+phase+3.7*z)*np.cos(4.94*y-3.31*z+1.08*x)
    fleck=np.sin(16.8*y+11.77*z-6.58*x)*np.sin(10.64*x+.887*y-4.25*z)
    p*=1.+(.018*waviness+.008*fleck-depth*split)[:,None]
    p=(p-p.min(0))/np.ptp(p,axis=0)-(.5,.366,.5)
    pigment=tint+.098*np.sin(3.164*x-2.89*y+phase)+.07*waviness+.04*fleck
    ink=np.column_stack((pigment,np.clip(worn*1.96+split*.88,0,1),np.full(len(p),.227+.076*i),np.ones(len(p))))
    uv=np.column_stack((high*.5+.5,np.zeros(len(p))))
    return p.astype('f'),faces,normals(p,faces).astype('f'),ink.astype('f'),uv.astype('f')
