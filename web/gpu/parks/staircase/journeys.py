"""Park arrivals, foot starts, untimed drives and return desks."""
from country import (Trip, TITLES, PARKS, LAND, AREA, sectors, read, xy, timing,
                     np, timing_axes, plans, junction)

# Arrive in the kart with a second saved pose beside the subject on foot.
# Bearings in degrees clockwise from the north edge of each survey.
STOPS={
 'AMPH':[
  ('Sunset Point','At the head of the Navajo Loop','sunsetLot',99,None),
  ('Thor’s Hammer','Look up from below the cap','sunsetLot',118,108),
  ('Wall Street','Follow the switchbacks into the shade','sunsetLot',151,None),
  ('Two Bridges','A short path below the second arch','sunsetLot',178,None),
  ('Sunrise Point','Look across the fins at first light','morning',447,None),
  ('Queen’s Garden','The pale head above the trees','morning',313,None),
  ('Inspiration Point','The layers of the amphitheater','inspireLot',210,None),
  ('Bryce Point','The far end of the Rim Trail','pointLot',49,None),
  ('Wall of Windows','Daylight through the high ridge','pointLot',126,None),
  ('Peekaboo Loop','Follow the curve beneath Bryce Point','pointLot',69,None),
  ('The lodge road','Follow the green roof to the front steps','court',42,None),
  ('Fairyland Point','North to the end of the park road','fairyLot',92,None),
  ('Rim Trail','Face back toward Sunrise Point','inspireLot',181,'return')],
 'HOGB':[
  ('The Hogback','On the crest above Calf Creek','highway',13644,None),
  ('Escalante River','Cross the bridge into the canyon','highway',6024,None),
  ('Escalante River Trail','Take the footpath into the gorge','portal',71,None),
  ('Escalante Natural Bridge','The opening across the river','portal',36,None),
  ('Calf Creek','Descend into the cottonwood grove','calf',292,None),
  ('Cottonwood crossing','The footbridge above the creek','calf',773,None),
  ('Lower Calf Creek Falls','Follow the sound to the pool','calf',568,None),
  ('The climb','A bend high above the creek','highway',10623,None),
  ('Pale domes','The sandstone west of the ridge','highway',13530,None),
  ('East rim','A narrow shoulder with a view both ways','highway',13768,None),
  ('The last saddle','See the road ahead on the skyline','highway',15105,None),
  ('Upper Calf Creek Falls','On the path above the plunge','pullout',85,None),
  ('Boulder','Turn east from Scenic Byway 12','highway',26191,None)],
 'LCYN':[
  ('Long Canyon','Enter between the sandstone walls','burr',17775,None),
  ('Deer Creek','A ribbon of green below the road','burr',10067,None),
  ('The Gulch','Round the bend into the red wall','burr',15430,None),
  ('Singing Canyon','Walk into the echo chamber','turnout',19,None),
  ('The alcove','Follow the shelf below the overhang','burr',21400,None),
  ('Wingate wall','Face the high cliff from the low road','burr',22928,None),
  ('Exit towers','The last enclosed bend','burr',26365,None),
  ('East gate','The first long view after the narrows','burr',27703,None),
  ('Slickrock camp','Stay for first light above the tent','camp',62,None),
  ('Wolverine Loop','Leave the pavement at the junction','wolverine',178,None),
  ('Wolverine Wash','The crossing below the red bench','burr',31335,None),
  ('Circle Cliffs','The open run east from the canyon','burr',40200,None),
  ('Five summits','The Henry Mountains fill the horizon','burr',48800,None)],
 'BURR':[
  ('Waterpocket Fold','At the lip of the descent','fold',5380,None),
  ('Henry Mountains','From the open bench west of the cut','fold',485,None),
  ('Upper Muley Road','Leave the Burr Trail at the wash','upper',289,None),
  ('Upper Muley Twist','Pick up the trail above the turnout','upper',4570,None),
  ('Strike Valley Overlook','The Fold continues to the north','upper',4490,None),
  ('First return','Look for the lower traverse','fold',5854,None),
  ('Two turns down','See the road in the throat below','fold',6538,None),
  ('The lower turns','Climb back up through the hairpins','fold',7192,'return'),
  ('East narrows','Come out under the last ledge','fold',7320,None),
  ('Notom–Bullfrog Road','North along Strike Valley','notom',206,None),
  ('Surprise Canyon','The opening in the low red fins','fold',11201,None),
  ('Headquarters Canyon','A side canyon west of the road','fold',12076,None),
  ('The Post','The end of the south road','postLot',53,None)]
}
WALKS={
 'AMPH':{0:('rim',3692,86),1:('navajo',1752,36),2:('navajo',189,None),3:('navajo',1405,359),
         4:('rim',4431,118),5:('queens',1518,53),6:('rim',2536,42),7:('rim',83,69),
         8:('peek',646,270),9:('peek',180,None),10:('stoop',5.2,103),12:('rim',2941,None)},
 'HOGB':{0:('highway',13768,52),2:('escalante',27,None),3:('escalante',2517,209),
         5:('cottonwood',15,None),6:('falls',4480,317),8:('highway',13530,279),
         9:('highway',13768,52),10:('highway',15105,314),11:('pool',1456,256)},
 'LCYN':{0:('burr',17775,91),2:('burr',15430,77),3:('singing',57,328),4:('burr',21355,78),
         5:('burr',22928,10),6:('burr',26365,6),7:('burr',27703,356),8:('canvas',14,84),
         12:('burr',48800,82)},
 'BURR':{0:('fold',5380,60),1:('fold',485,85),3:('muley',84,None),4:('strike',711,69),
         5:('fold',5854,105),6:('fold',6538,115),8:('fold',7320,82),10:('surprise',829,None),
         11:('hq',1159,None)}
}

def drives(k):
    r=plans()
    fork=junction(r['burr'],'wolverine')
    creek=junction(r['highway'],'calf')
    east=junction(r['highway'],'burr')
    summit=junction(r['burr'],'fold')
    first=junction(r['park'],'point')
    pass_=[('highway',221,east),('burr',0,summit),('fold',0,12065)]
    return {
     'AMPH':[
       ('To Bryce Point','Through the pines to the rim',[('park',2806,first),('point',0,3065)]),
       ('Fairyland Road','Out to the north rim',[('fairy',30,1515)]),
       ('The lodge loop','Drive beneath the ponderosas',[('lodge',29,1421)]),
       ('North to south','The length of the park road',[('park',81,4503)])],
     'HOGB':[
       ('Over the crest','Climb from the river to the high ridge',[('highway',5722,15509)]),
       ('Into the valley','Come back down to the creek',[('highway',14910,creek),('calf',0,328)]),
       ('The Boulder bends','Along the byway to the east turn',[('highway',17107,26153)]),
       ('Across the Staircase','From the byway to the Fold in one drive',pass_)],
     'LCYN':[
       ('Through Long Canyon','Follow the light between the walls',[('burr',15430,27934)]),
       ('Deer Creek','Start on the outskirts of Boulder',[('burr',320,11400)]),
       ('Back to the tent','Leave the bench for the camp road',[('burr',32200,fork),('wolverine',0,337),('camp',0,68)]),
       ('Out to the Fold','Follow the road onto the gravel',[('burr',35344,summit),('fold',0,5372)])],
     'BURR':[
       ('Down the Fold','All the returns from the high bench',[('fold',1928,7869)]),
       ('Up the switchbacks','Climb back through the narrows',[('fold',8010,4356)]),
       ('North along the Fold','A quieter drive through Strike Valley',[('notom',58,7522)]),
       ('Back across the Staircase','West through Boulder to the Escalante River',
           [(arm,b,a) for arm,a,b in reversed(pass_)])]
    }[k]

WINDOWS={'AMPH':(LAND['bry'],'sunsetLot',191,-1),'HOGB':(LAND['ctr'],'calf',318,1),
         'LCYN':(LAND['ctr'],'wolverine',212,-1),'BURR':(LAND['ctr'],'notom',85,1)}
ITEMS={
 'AMPH':[(1,'sunsetLot',118,1.91,1),(4,'morning',438,2.09,-1),(6,'inspireLot',210,-1.73,1),
         (7,'pointLot',86,1.87,-1),(11,'fairyLot',110,1.85,1)],
 'HOGB':[(2,'portal',53,-1.69,-1),(5,'calf',762,1.44,1),(7,'highway',10623,-2.78,1),
         (10,'highway',15105,2.96,-1),(11,'pullout',80,1.6,1)],
 'LCYN':[(1,'burr',10047,2.39,-1),(3,'turnout',48,1.71,1),(6,'burr',26385,-2.61,1),
         (8,'camp',49,-1.48,-1),(12,'burr',48800,2.45,1)],
 'BURR':[(1,'fold',494,2.11,1),(4,'upper',4490,1.55,-1),(7,'fold',7194,-2.22,1),
         (10,'fold',11203,2.07,-1),(12,'postLot',60,-1.59,1)]
}
ROWS={'HOGB':[.042,.186,.32,.51,.695,.86],
      'LCYN':[.048,.201,.352,.527,.741,.898],
      'BURR':[.035,.192,.338,.514,.648,.83]}

def pose(r,s,look):
    assert 0<s<r.axis[-1],(r.name,s,r.axis[-1])
    yaw=r.bearing(s)
    if look=='return':yaw-=np.pi
    elif look is not None:yaw=np.radians(look)
    return r.pos(s),yaw

class Visit(Trip):
    def __init__(self,code,area):
        self.code=code
        self.title,self.park=TITLES[code],PARKS[code]
        self.origin=area.origin
        self.stops,self.guides,self.landmarks=[],[],[]
        self.areas=[area]
        self.race=None
        if code!='AMPH':
            key,a,b=timing_axes()[code]
            self.race=area.by[key],a,b,sectors()[code]
        for i,(title,sub,key,s,look) in enumerate(STOPS[code]):
            pin=self.pin(title,sub,*pose(area.by[key],s,look))
            if i in WALKS[code]:
                road,at,head=WALKS[code][i]
                (x,_,z),yaw=pose(area.by[road],at,head)
                pin['walk']=dict(x=round(float(x),3),z=round(float(z),3),heading=round(float(yaw),6))
        for title,sub,steps in drives(code):
            self.guide(title,sub,area.guide(steps))
        seen=set()
        for rec in (v for c,records in read('profiles/sightlines.json').items()
                    if AREA[c]==area.zone for v in records):
            label=rec['target']
            if label in seen:continue
            seen.add(label)
            x,z=xy(area.zone,rec['aim'])
            self.landmarks.append([label,round(x,2),round(z,2),round(rec['aimHeight'])])

    def trace(self):
        return timing(self,ROWS[self.code])
