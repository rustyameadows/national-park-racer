"""Starts, views, separate walking arrivals, road guides and return windows."""
from country import (Trip, PLAY, AREA, TITLES, PARKS, LAND, choices, sectors, read,
        xy, timing, np, timing_axes, plans, GRID, connectors)
from sightlines import targets

# Each stop has an independently driveable starting pose. Where a visit
# covers a footpath, the Walk button uses a second measured pose.
STOPS={
 'BALD':[
  ('Bald Hills Road','Face the cut below the grove','bald',4095,None),
  ('Lady Bird Johnson Grove','Park below the trail and walk the loop','groveLot',33,'return'),
  ('The timber bridge','Look up from the bend or cross on foot','bald',4178,'return'),
  ('Berry Glen','A descending trail under the big trees','bald',4243,None),
  ('The old growth','The high side of the grove circuit','groveLot',24,'return'),
  ('Prairie Creek','The low bridge near the western entrance','bald',96,'return'),
  ('Redwood Creek','Take the road down to the creek','creek',224,None),
  ('By the water','Leave the parking loop for the river path','parking',71,None),
  ('The first hairpin','Climb the tight bends above the valley','bald',2800,None),
  ('Ridge forest','Take the high road above the grove','bald',6442,'return'),
  # GNIS feature 224032 projected onto the fitted Bald Hills Road.
  ('Gans Prairie','Return downhill between the stands','bald',7802.742,'return')],
 'MEND':[
  ('Heeser Drive','West past the meadow to the first headland','heeser',330,None),
  ('Goat Island','Look out across the channel','heeser',1181,260),
  ('The bluff path','Follow the edge towards the offshore stacks','spur',175,None),
  ('The sea arch','Walk to the window across the inlet','village',301,'return'),
  ('Little Lake Street','Look downhill towards the ocean','heeser',1653,'return'),
  ('Main Street','Pass the village on the bay side','village',416,None),
  ('Albion Street','Turn uphill through the village','albion',218,None),
  ('Kasten Street','Cross the grid to the meadow','kasten',121,None),
  ('Lansing Street','Look down the last hill into town','heeser',2482,'return'),
  ('Big River','Leave Main Street for the river mouth','village',744,None),
  ('Mendocino Bay','See the beach from the south bluff','village',510,'return')],
 'PSUR':[
  ('Rocky Creek','Southbound towards the first arch','one',2945,None),
  ('Bixby Creek Bridge','The arch from the north turnout','castle',74,138),
  ('Castle Rock','A last look north before the span','castle',38,302),
  ('The climbing bend','Climb the far side of Bixby Creek','one',4812,None),
  ('Hurricane Point','Look back over the bridges','one',6010,358),
  ('The high turnout','Pull off above the long curve','hurricane',54,291),
  ('Little Sur River','The low bridge beneath the hills','one',9510,None),
  ('The sand spit','Look north from the sand hills','sand',56,351),
  ('The headland','Point Sur across the open shore','one',11210,194),
  ('Point Sur','Face the buildings on the rock','one',12412,231),
  ('Lightstation walk','Leave the car at the gate for the walking tour','one',12962,'return'),
  ('Lantern room','Walk to the lighthouse on the seaward side','one',13024,'return'),
  ('Keepers’ houses','A separate visit on the upper terrace','one',13126,'return'),
  ('Rocky Point','Return south along the coast','one',325,None)],
 'LEOC':[
  ('Leo Carrillo','Take the park road down to the beach','beach',94,None),
  ('Upper Mulholland','Start high in the Santa Monica Mountains','snake',365,None),
  ('Sequit Canyon','The long descent towards the sycamores','snake',4740,None),
  ('Lower bends','The last tight turns above the park','snake',8935,None),
  ('Pacific Coast Highway','East along the ocean','pch',830,None),
  ('Campground','Shade along the inside loop','camp',243,None),
  ('The sycamores','Cross the stream and follow the trees','camp',1005,None),
  ('Canyon overlook','A trail above the campground','daylot',130,None),
  ('Arroyo Sequit','Descend beneath the Coast Highway','beach',367,None),
  ('Sequit Point','Take the shore path out to the rocks','beach',787,'return'),
  ('South cove','Walk to the two windows in the rock','beach',501,None),
  ('South Beach','Walk the sand beyond the creek mouth','daylot',85,'return'),
  ('North Beach','Follow the water to the west','beach',1120,None),
  ('The dunes','Take the beach path back towards the point','beach',1185,'return')]
}
WALKS={
 'BALD':{1:('approach',75,None),2:('approach',34,None),3:('berry',41,None),
          4:('grove',1218,None),7:('lower',554,224)},
 'MEND':{1:('bluffs',399,258),2:('bluffs',868,334),3:('window',576,300),5:('arch',397,71),
          9:('river',113,None),10:('window',220,83)},
 'PSUR':{1:('castle',80,138),4:('one',6096,357),7:('sand',44,355),10:('station',64,None),
          11:('station',965,295),12:('keepers',36,None)},
 'LEOC':{5:('tent',226,None),7:('willow',1522,264),9:('north',793,156),10:('tide',67,246),
         11:('south',491,240),12:('north',195,None),13:('dune',22,None)}
}

def drives(k):
    arms=connectors(plans())
    return {
     'BALD':[
       ('Into the redwoods','Climb from Prairie Creek to the grove',[('bald',69,4188)]),
       ('The ridge road','From the upper road down to the bridge',[('bald',10850,4140)]),
       ('Creek road','Follow the valley to the parking loop',[('creek',12,689)]),
       ('Over Bald Hills','Continue uphill past the old growth',[('bald',4178,10950)])],
     'MEND':[
       ('The headlands','A complete lap of Heeser Drive',arms['lap']),
       ('Village return','Leave Little Lake for Main Street',arms['town']),
       ('Down to the bluffs','Via Ukiah Street to the shore',arms['streets'][:-1]+[('spur',0,161)]),
       ('Looking north','Take the coast road in reverse',[('heeser',2018,132)])],
     'PSUR':[
       ('The two arches','Rocky Creek and Bixby Creek',[('one',1012,4840)]),
       ('Return to Bixby','Face north on the high bend',[('one',7850,3950)]),
       ('Little Sur to Point Sur','Follow the shore past the gate',[('one',9540,13860)]),
       ('Coast Highway','The full drive from Rocky Point',[('one',93,15892)])],
     'LEOC':[
       ('From the ridge','Wind through upper Mulholland',[('snake',129,5790)]),
       ('Out to the beach','Cross the highway and come back below it',arms['descent'][:-1]+[('beach',0,1238)]),
       ('Along the Pacific','Drive west past the park entrance',[('pch',4810,255)]),
       ('Sycamore canyon','Return down the campground road',[('camp',1155,54)])]
    }[k]

WINDOWS={'BALD':(LAND['red'],'parking',51,1),'MEND':(LAND['men'],'spur',79,-1),
         'PSUR':(LAND['sur'],'hurricane',49,-1),'LEOC':(LAND['leo'],'daylot',143,1)}
ITEMS={
 'BALD':[(1,'groveLot',31,1.83,-1),(2,'bald',4177,-2.31,1),(5,'bald',96,-2.56,-1),
         (6,'creek',224,1.77,1),(9,'bald',6442,-2.52,-1)],
 'MEND':[(1,'heeser',1181,2.91,1),(2,'spur',158,-1.65,-1),(4,'heeser',1653,-2.79,-1),
         (5,'village',416,2.24,1),(8,'heeser',2482,-2.47,-1)],
 'PSUR':[(1,'castle',72,1.99,1),(3,'one',4812,2.67,1),(4,'one',6010,2.99,-1),
         (7,'sand',54,-1.92,1),(9,'one',12412,2.83,1)],
 'LEOC':[(2,'snake',4740,-2.46,1),(4,'pch',830,2.66,1),(5,'camp',243,1.55,1),
         (8,'beach',359,-2.31,-1),(12,'beach',1120,2.37,1)]
}
ROWS={'MEND':[.05,.20,.32,.512,.729,.893],
      'PSUR':[.037,.184,.325,.482,.717,.891],
      'LEOC':[.057,.213,.409,.601,.777,.932]}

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
        if code!='BALD':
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
        for rec in read('profiles/sightlines.json')[code]:
            label=rec['target']
            if label in seen:continue
            seen.add(label)
            x,z=xy(area.zone,rec['aim'])
            self.landmarks.append([label,round(x,2),round(z,2),round(rec['aimHeight'])])

    def trace(self):
        return timing(self,ROWS[self.code])
