"""Arrival, cruise and Lost & Found plans in fitted road metres."""
import numpy as np

from country import (Trip, PLAY, AREA, TITLES, PARKS, LAND, choices, sectors, read,
                     xy, ground, timing, RIM_FORK, RIM_START)

# None follows the lane. A number faces an observation in grid degrees.
# An explicit return keeps the two through routes available from either end.
STOPS={
 'WACA':[
  ('Walnut Canyon Road','Begin south through the pines','entrance',155,None),
  ('North forest','The first long bend past the gate','entrance',452,None),
  ('Pine hollow','Look between the trunks on the return','entrance',987,'return'),
  ('Open shoulder','Face Anderson Mesa through the trees','entrance',2020,181.13),
  ('The clearing','Follow the light across the road','entrance',2310,None),
  ('Juniper bend','A lower canopy across the rise','entrance',3230,None),
  ('West turn','Round the last bend before the visitor area','entrance',4467,None),
  ('Visitor loop','Park near the rim approach','entranceTurn',103,None),
  ('Patio view','Look south over the wooded ridge','rimWalk',34,154),
  ('Second overlook','Face the pale ledges on the far wall','rimWalk',441,207),
  ('Upper path','A short forest return to the visitor loop','upperWalk',37,None)],
 'BONI':[
  ('Loop Road','Start on the south road through the pines','loop',570,None),
  ('Bonito Meadow','Look east toward the crater','loop',2460,103.44),
  ('The dark flow','Basalt against the edge of the forest','loop',4870,29.27),
  ('Lava Flow turn','Follow the paved spur to the path','lava',72,None),
  ('Bonito path','A walk beside the broken margin of the flow','bonito',74,None),
  ('Flow edge','Look north toward O’Leary Peak','bonito',145,352.33),
  ('Cinder Hills road','Follow the uphill bend to the overlook','cinder',107,None),
  ('Cinder Hills','Look back at the crater','cinderTurn',16,237.55),
  ('The cones','Follow the descent east','loop',10342,None),
  ('Lenox view','Look back across the cinders','loop',12700,254.74),
  ('Forest saddle','Start the return to the high pines','loop',19502,'return')],
 'WUPA':[
  ('Open grass','Start on Loop Road north of the saddle','loop',32150,None),
  ('The descent','Leave the forest behind','loop',23140,None),
  ('Painted horizon','Look northeast across the desert','loop',27900,37.19),
  ('Valley floor','Follow the road out of the wash','loop',30678,None),
  ('Visitor entrance','Return along the open road','visitorTurn',87,None),
  ('Doney view','Look west from the grassland','loop',36130,280.88),
  ('Foot of the climb','The grade begins to steepen','loop',37830,None),
  ('The high return','Look southwest toward the peaks','loop',40510,229.92),
  ('Juniper shelf','Turn north through scattered trees','loop',43590,None),
  ('Northern grasslands','Look back toward Strawberry Crater','loop',46750,182.57),
  ('North entrance','Take the long road back to the volcano','loop',54990,'return')],
 'GRCA':[
  ('Desert View Drive','East through the ponderosas','drive',7290,None),
  ('Duck on a Rock','Stop on the outer edge of the pullout','duck',65,41.12),
  ('High country','The wooded stretch before the junction','drive',11200,None),
  ('Grandview turn','Take the spur to the point','grandview',82,None),
  ('Last pines','The approach through the last trees','grandview',771,None),
  ('Grandview Point','Vishnu Temple beyond the nearer ledges','grandviewTurn',100,25.37),
  ('Horseshoe Mesa','Look down across the broad red bench','grandviewTurn',137,20.78),
  ('Moran Point','Face Cape Royal across the canyon','moranTurn',109,350.36),
  ('Navajo Point','A pullout on the eastern road','navajo',52,26),
  ('Lipan Point','Face northwest over the stepped walls','lipanTurn',77,310.56),
  ('Desert View','The eastern parking loop','parkingTurn',220,45.74)]
}
# Drive and Walk share a title. The kart stays on the approach when the
# subject is on a path. A walking visit can start at the subject itself.
# Select an orientation along the road to allow an immediate departure.
PARKING={
    ('WACA',8):('entranceTurn',110,True),
    ('WACA',9):('entranceTurn',133,False),
    ('WACA',10):('entranceTurn',153,False),
    ('BONI',4):('lavaTurn',43,False),
    ('BONI',5):('lavaTurn',62,True)
}
OUTLOOK={
    ('GRCA',6):('pointWalk',57,20.78),
    ('GRCA',7):('moranWalk',32,350.36),
    ('GRCA',9):('lipanWalk',34,315),
    ('GRCA',10):('towerWalk',312,338)
}

def park_and_walk(area,code,pin):
    idx=(code,pin['i'])
    if idx in PARKING:
        key,s,reverse=PARKING[idx]
        r=area.by[key]
        x,y,z=r.pos(s)
        pin['walk']={k:pin[k] for k in ('x','z','heading')}
        pin.update(x=round(float(x),3),z=round(float(z),3),elevation=round(float(y)+area.origin[2]),
                   heading=round(float(r.bearing(s)+np.pi*reverse),6))
    elif idx in OUTLOOK:
        key,s,compass=OUTLOOK[idx]
        r=area.by[key]
        assert s<r.axis[-1]
        x,_,z=r.pos(s)
        pin['walk']=dict(x=round(float(x),3),z=round(float(z),3),heading=round(np.radians(compass),6))

DRIVES={
 'WACA':[
  ('Pines to the rim','Take the full entrance road to the visitor loop',
   [('entrance',43,None),('entranceTurn',0,112)]),
  ('The climb back','Follow the winding road north',[('entrance',4580,220)]),
  ('Lower bends','A short drive along the last rise',[('entrance',3020,4620)]),
  ('Shaded return','Leave the visitor loop for the forest',
   [('entranceTurn',146,None),('entrance',None,3030)])],
 'BONI':[
  ('The lava road','Bonito Meadow to the flow',
   [('loop',1090,5590.482),('lava',0,None),('lavaTurn',0,49)]),
  ('Cinder Hills ascent','Climb into the overlook',
   [('loop',3190,8766.267),('cinder',0,None),('cinderTurn',0,16)]),
  ('Through the cones','Follow the dark ground through the pines',[('loop',9000,14100)]),
  ('Volcano to grassland','Take the full scenic road to the north entrance',[('loop',42,55558)])],
 'WUPA':[
  ('Painted Desert descent','Take the long view over the low country',[('loop',23590,31480)]),
  ('Doney climb','Up the shelf toward the peaks',[('loop',32130,40830)]),
  ('Northern return','Follow the grasslands back towards the ridge',[('loop',49100,45200)]),
  ('Grassland to volcano','Take the full scenic road to the pines',[('loop',55558,42)])],
 'GRCA':[
  ('To Grandview','Follow the forest road into the overlook',
   [('drive',RIM_START,RIM_FORK),('grandview',0,None),('grandviewTurn',0,100)]),
  ('The Moran turn','Leave the main road for a view north',
   [('drive',16910,23503.995),('moran',0,None),('moranTurn',0,109)]),
  ('Lipan approach','Climb past Navajo Point to the spur',
   [('drive',25730,31674.605),('lipan',0,None),('lipanTurn',0,77)]),
  ('Across the South Rim','The whole eastern drive to Desert View',
   [('drive',56,None),('parking',0,None),('parkingTurn',0,220)])]
}
# The Wupatki cases stay on pavement, out of the visitor area and
# well away from the heritage sites. Both item variants share a line.
WINDOWS={
 'WACA':(LAND['walnut'],'entranceTurn',65,1),
 'BONI':(LAND['loop'],'lavaTurn',119,1),
 'WUPA':(LAND['loop'],'loop',40624,1),
 'GRCA':(LAND['rim'],'parkingTurn',171,1)
}
ITEMS={
 'WACA':[(1,'entrance',468,2.71,1),(2,'entrance',962,-2.74,-1),(3,'entrance',2043,2.78,1),
         (5,'entrance',3245,-2.73,1),(7,'entranceTurn',111,1.87,1)],
 'BONI':[(1,'loop',2483,-2.8,1),(2,'loop',4846,2.63,-1),(3,'lava',84,1.94,1),
         (6,'cinder',131,-2.03,1),(8,'loop',10355,2.69,1)],
 'WUPA':[(1,'loop',23167,2.8,1),(2,'loop',27879,-2.79,-1),(6,'loop',37855,2.7,1),
         (7,'loop',40527,2.77,1),(10,'loop',54966,-2.68,-1)],
 'GRCA':[(1,'duck',72,-1.98,1),(2,'drive',11225,2.87,1),(3,'grandview',95,-2.64,1),
         (7,'moranTurn',83,1.93,-1),(10,'parkingTurn',232,2.14,1)]
}
ROWS={
 'WACA':[.038,.198,.384,.557,.76,.893],
 'WUPA':[.043,.147,.323,.527,.731,.903],
 'GRCA':[.04,.189,.382,.566,.747,.924]
}

class Visit(Trip):
    def __init__(self,code,area):
        self.code=code
        self.title,self.park=TITLES[code],PARKS[code]
        self.origin=area.origin
        self.stops,self.guides,self.landmarks=[],[],[]
        self.areas=[area]
        self.race=None
        if code!='BONI':
            _,key,a,b=choices()[code][0]
            self.race=area.by[key],a,b,sectors()[code]
        for title,sub,key,s,look in STOPS[code]:
            road=area.by[key]
            assert 0<s<road.axis[-1],(key,s)
            yaw=road.bearing(s)
            if look=='return':yaw-=np.pi
            elif look is not None:yaw=np.radians(look)
            self.pin(title,sub,road.pos(s),yaw)
            park_and_walk(area,code,self.stops[-1])
        for title,sub,steps in DRIVES[code]:
            self.guide(title,sub,area.guide(steps))
        seen=set()
        for parent,visits in read('profiles/sightlines.json').items():
            if AREA[parent]!=area.zone:continue
            for rec in visits:
                label=rec['target']
                if label in seen or label=='Open horizon':continue
                seen.add(label)
                x,z=xy(area.zone,rec['aim'])
                y=ground(area.zone,np.array([rec['aim']]))[0]
                if np.isfinite(y):self.landmarks.append([label,round(x,2),round(z,2),round(float(y))])

    def trace(self):
        return timing(self,ROWS[self.code])
