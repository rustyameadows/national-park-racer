"""Park arrivals, foot starts, untimed drives and return desks."""
from country import (Trip, TITLES, PARKS, LAND, AREA, sectors, read, xy, timing,
                     np, timing_axes, plans, junction)

# Arrive in the kart with a second saved pose beside the subject on foot.
# Always offer the first stretch of open road to the kart. Walkers face the landmark.
# Their bearings run clockwise from the north edge of the survey.
STOPS={
 'GOOS':[
  ('San Juan overlook','Walk to the lip above the two necks','neck',5707,None),
  ('East rim','The gravel road above the river','neck',5815,None),
  ('Far point','Across the canyon to the opposite wall','neck',7201,'return'),
  ('The approach','The turn off Utah 261','neck',83,None),
  ('High desert','The long road to the park','neck',1430,None),
  ('San Juan Rim','At the top of the starting grid','neck',2684,None),
  ('The elbow','Sight the second turn through the first','neck',2974,None),
  ('Alhambra Rock','Find the dark ridge to the south','neck',3950,None),
  ('The last rise','A first look at the gorge','neck',5394,None),
  ('Rim camp','The last tents near the overlook','neck',6096,None),
  ('Red ledges','Look back across the sandstone','neck',6500,None),
  ('Back to the junction','North on Utah 316','neck',320,'return'),
  ('Mexican Hat turn','Follow Utah 261 towards the valley','south261',154,None)],
 'VALL':[
  ('Castle Butte','Look up from the shoulder of the butte','valley',11595,None),
  ('East entrance','Leave US 163 for the dirt road','valley',54,None),
  ('Seven Sailors','Look back at the line of stone','valley',2223,None),
  ('Rooster Butte','The high point over the eastern wall','valley',3850,None),
  ('Between the towers','Head north into the valley','valley',6720,None),
  ('Battleship Rock','The bow above the flats','valley',8570,None),
  ('The notch','The first tight bend below Castle Butte','valley',12106,None),
  ('Red ramparts','Back towards the high walls','valley',14328,'return'),
  ('West of the wash','A single pillar against the mesa','valley',16680,None),
  ('Dry wash','The low crossing on the valley floor','valley',19740,None),
  ('Open floor','Turn west under the cliff','valley',21560,None),
  ('The next climb','Pick out the light road on Cedar Mesa','valley',24726,None),
  ('West entrance','Turn up the Dugway or head south','valley',26171,None)],
 'MOKI':[
  ('The shelf','The valley road is still visible below','ascent',3285,None),
  ('The foot','Leave Valley of the Gods Road','ascent',127,None),
  ('End of the pavement','Where the gravel climb starts','ascent',758,None),
  ('First hairpin','The turn under the orange cliffs','ascent',1464,None),
  ('Across the face','On the long lower traverse','ascent',2025,None),
  ('The trough','Two climbing turns above the valley','ascent',2680,None),
  ('Red towers','Rooster Butte on the skyline','ascent',3133,None),
  ('Upper turns','Climb through the last red band','ascent',3790,None),
  ('White cap','A look south to Alhambra Rock','ascent',4213,None),
  ('Cedar Mesa','Where the grade eases','ascent',5320,'return'),
  ('Muley Point Road','Across the mesa to the west rim','muley',7820,'return'),
  ('Muley Point','Walk out on the sandstone','muley',14,None),
  ('The high road','North towards Natural Bridges','high',7364,None)],
 'NABR':[
  ('Owachomo Bridge','The thin span below the last bend','drive',9981,None),
  ('Visitor center','Stop by the shade canopies','lotEast',42,None),
  ('Solar trail','A short path to the solar array','lotEast',68,None),
  ('The campground','A loop through the junipers','circle',47,None),
  ('Bridge View Drive','Take the one-way road','drive',79,None),
  ('Sipapu Bridge','The long view into White Canyon','drive',2235,None),
  ('Upper Sipapu Trail','Walk down to the closer shelf','drive',3255,None),
  ('White Canyon','Corners high above the sandstone','drive',4048,None),
  ('Kachina Bridge','Look into the bend of the canyon','drive',6895,None),
  ('Mesa trail','Between the two bridge overlooks','drive',6918,None),
  ('Armstrong Canyon','The long sweep back to the east','drive',9089,None),
  ('Under Owachomo','Walk under the sandstone roof','drive',10024,None),
  ('Juniper flats','Climb out of the canyons','drive',12080,None)]
}
WALKS={
 'GOOS':{0:('point',42.6,215),1:('point',38,194),2:('riverbend',27.6,318),
         6:('neck',3068,207),7:('neck',3950,169),8:('neck',5416,215),
         9:('neck',6090,209),10:('neck',6520,231),11:('neck',329,41)},
 'VALL':{0:('valley',11595,240),1:('valley',65,327),2:('valley',2223,214),
         3:('valley',3850,353),5:('valley',8570,236),6:('valley',12213,132),
         7:('valley',14318,35),8:('valley',16680,269),9:('valley',19761,'return'),
         11:('valley',24726,287),12:('valley',26168,321)},
 'MOKI':{0:('ascent',3285,107),1:('ascent',150,316),3:('ascent',1539,106),
         4:('ascent',2048,120),5:('ascent',2680,111),6:('ascent',3133,87),
         7:('ascent',3864,124),8:('ascent',4213,160),9:('ascent',5055,136),
         11:('ledge',50,142)},
 'NABR':{0:('owachomo',83,189),1:('lotEast',43,345),2:('nature',127,159),3:('circle',54,77),
         5:('sipapu',92.7,289),6:('upper',592,50),8:('kachina',208.5,321),
         9:('mesa',2705,72),10:('south',317,216),11:('under',390,25)}
}

def drives(k):
    r=plans()
    south=junction(r['south261'],'neck')
    west=junction(r['ascent'],'muley',-1)
    entry=junction(r['visitor'],'driveIn')
    return {
      'GOOS':[
        ('The rim road','Follow the canyon to the last point',[('neck',5140,7197)]),
        ('Down to the river','From the junction to the overlook',[('south261',927,south),('neck',0,5708)]),
        ('North from camp','Back across the desert to Utah 261',[('neck',6250,95)]),
        ('From rim to valley','Follow the highway to the foot of the climb',[('neck',5671,0),('south261',south,10240)])],
      'VALL':[
        ('East wall','Past the towers on the eastern side',[('valley',100,9208)]),
        ('Under the castle','North to the tight turns below Castle Butte',[('valley',9089,14667)]),
        ('Valley floor','Down through the wash and out to the flats',[('valley',16620,23337)]),
        ('Valley to rim','Stay with the road up the whole Dugway',[('valley',22895,None),('ascent',0,5250)])],
      'MOKI':[
        ('Up the Dugway','Climb from the blacktop to the white cap',[('ascent',596,5332)]),
        ('From the top','Come down the same turns into the valley',[('ascent',5324,0),('valley',None,24560)]),
        ('Muley Point','Leave the high road and follow the gravel west',[('ascent',5485,west),('muley',None,22)]),
        ('High country','From Cedar Mesa to the highway junction',[('high',21835,31340)])],
      'NABR':[
        ('Two overlooks','From Sipapu to the Kachina bend',[('drive',2040,6938)]),
        ('Last light','From the mesa trailhead to Owachomo',[('drive',6948,10012)]),
        ('Bridge View loop','From the visitor center around all three spans',[('visitor',1122,entry),
                          ('driveIn',0,None),('drive',0,None),('driveOut',0,None),('visitor',entry,1133)]),
        ('Approach road','Enter the monument from the east',[('gate',345,5788)])]}[k]

WINDOWS={k:(LAND['mes'],name,at,side) for k,name,at,side in (
 ('GOOS','neck',5638,-1),('VALL','valley',185,1),
 ('MOKI','ascent',477,-1),('NABR','lotEast',49,1))}
ITEMS={
 'GOOS':[(2,'neck',7195,2.19,-1),(4,'neck',1441,-1.83,1),(6,'neck',2978,2.2,1),
         (7,'neck',3950,-2.5,1),(9,'neck',6096,-1.94,-1)],
 'VALL':[(2,'valley',2223,2.12,-1),(5,'valley',8570,-1.78,1),(6,'valley',12106,2.01,1),
         (9,'valley',19740,-2.12,1),(11,'valley',24726,-1.9,1)],
 'MOKI':[(2,'ascent',758,2.1,1),(4,'ascent',2025,-1.96,1),(6,'ascent',3133,1.95,1),
         (9,'ascent',5320,-2.3,-1),(11,'muley',23,-1.67,-1)],
 'NABR':[(2,'lotEast',68,-1.78,-1),(3,'circle',47,1.58,1),(5,'drive',2235,2.23,1),
         (8,'drive',6895,-1.98,1),(11,'drive',10024,2.15,-1)]}
ROWS={'GOOS':[.052,.238,.452,.62,.824,.95],
      'VALL':[.025,.142,.254,.371,.508,.604,.721,.847,.95],
      'MOKI':[.039,.185,.345,.527,.698,.831,.95],
      'NABR':[.041,.19,.331,.488,.658,.792,.935]}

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
            label=rec['target'][0].upper()+rec['target'][1:]
            if label in seen:continue
            seen.add(label)
            x,z=xy(area.zone,rec['aim'])
            self.landmarks.append([label,round(x,2),round(z,2),round(rec['aimHeight'])])

    def trace(self):
        return timing(self,ROWS[self.code])
