"""Four atlas entries over the same world. A departure can face a view or follow the road."""
import numpy as np

from bend import (Trip, pace, PLAY, TITLES, PARK, ORIGIN, MAIN, OPTIONS, SECTORS,
                  read, xy, ground, timing, interp, TUNNEL)

STOPS={
 'BOQU':[
   ('Boquillas Canyon','East on the canyon road','boquillas',190,None),
   ('River overlook','The limestone gap to the northeast','boquillasView',815,51.11),
   ('Village overlook','Across the river toward Boquillas','villageTurn',65,169),
   ('Canyon trailhead','Take the path over the low ridge','boquillasEnd',63,None),
   ('Canyon floor','The river beneath the wall','canyonWalk',745,151.21),
   ('Daniel’s Ranch','Past the cottonwoods','daniels',250,None),
   ('Rio Grande Village','Campground loop','campEnd',125,None),
   ('East tunnel','Follow the road through limestone','village',29738,None),
   ('Hot Springs Road','Gravel spur above the wash','hot',832,None),
   ('Dugout Wells','Chihuahuan Desert nature trail','dugout',564,None),
   ('Panther Junction','Start west toward the Chisos','west',58,None)],
 'CHIS':[
   ('Green Gulch','Climb the east side of the Chisos','chisos',3375,None),
   ('Oak woodland','From scrub to shaded turns','chisos',5800,None),
   ('First hairpin','Approach the bend below the pass','chisos',7775,None),
   ('Panther Pass','Look toward Casa Grande','chisos',8190,190.40),
   ('Lost Mine','Upper switchbacks above the pass','lostMine',2082,None),
   ('Basin switchbacks','Two turns into the bowl','chisos',8435,None),
   ('Lower Basin','Follow the side road down','lowerBasin',490,None),
   ('Basin path','Leave the road for Window View','basinWalk',40,None),
   ('Window View','Look through the gap to the west','window',205,292.46),
   ('Chisos junction','West to the scenic drive','west',5142,None),
   ('Panther Junction','Start east toward the river','village',100,None)],
 'ROSS':[
   ('Ross Maxwell','To the crest above Sotol Vista','ross',11485,None),
   ('Sotol Vista','Find the distant notch above the river','sotolTurn',84,255.86),
   ('Tule Mountain','Northwest across the volcanic ridges','sotolTurn',107,298.85),
   ('Double back','Brake for the descending curves','ross',14725,None),
   ('Burro Mesa','Take the path into the box canyon','burro',2845,None),
   ('Mule Ears','Twin peaks, southeast of the loop','muleTurn',130,127.60),
   ('Tuff Canyon','Follow the trail into pale rock','tuff',80,None),
   ('Castolon','Adobe and cottonwood country','castolon',119,None),
   ('Oak Springs','Dirt road into the foothills','oak',1960,None),
   ('West Entrance Road','West of the basin turn','west',17180,None),
   ('Maverick Junction','Return on the gravel road','old',20210,180)],
 'ELEN':[
   ('Santa Elena Canyon','Along the river from Castolon','santa',5010,None),
   ('Dry crossing','Down onto the short bridge','santa',5390,None),
   ('Dorgan–Sublett','The path above the floodplain','farm',290,None),
   ('River landing','Off the road and into the trees','landing',244,306.88),
   ('Canyon overlook','The cut through the limestone','santaTurn',65,244.90),
   ('Canyon trailhead','Beside the path to the water','santaEnd',108,None),
   ('Terlingua Creek','From the gravel bar toward the gap','bank',197,250),
   ('Cottonwood','Turn by the shaded campground','cottonEnd',290,None),
   ('Old Maverick Road','Head north on gravel','old',720,None),
   ('Maverick Junction','Back on pavement toward the Chisos','old',20460,None),
   ('Castolon','Start upriver toward the canyon','santa',45,None)],
}

# Paths are in fitted station metres. None denotes the far end of a road.
DRIVES={
 'BOQU':[
   ('Over the ridge','East to the trailhead',[('boquillas',40,5740)]),
   ('Tunnel to the village','Through the hill to the campground',[('village',28700,None),('rgv',0,None),('camp',0,872)]),
   ('Back to Panther Junction','Climb out of the river valley',[('village',31028,34)])],
 'CHIS':[
   ('Over Panther Pass','Up Green Gulch and into the basin',[('chisos',57,10220)]),
   ('Down to the desert','Return over the three bends',[('chisos',10014,41)]),
   ('Across the foothills','From the Chisos turn to Ross Maxwell',[('west',5020,None),('ross',0,5049)])],
 'ROSS':[
   ('Up to Sotol','Finish facing the western rim',[('ross',11600,13381.36),('sotol',0,None),('sotolTurn',0,84)]),
   ('High grass to Mule Ears','Down the double bend to the overlook',[('ross',13397,24839.40),('mule',0,None),('muleTurn',0,130)]),
   ('Tuff Canyon to Castolon','The last descent to the river',[('ross',31038,None),('castolon',0,160)])],
 'ELEN':[
   ('Castolon to the canyon','West to the trailhead',[('santa',64,13360)]),
   ('Gravel to pavement','Old Maverick to the scenic drive',[('old',34,None),('ross',0,175)]),
   ('West side loop','Ross Maxwell, the river and Old Maverick',
      [('ross',0,None),('santa',0,12461.72),('old',0,None)])],
}
CROSS=[('boquillas',None,0),('village',None,0),('west',0,None),('ross',0,None),('santa',0,None)]
WINDOWS={
 'BOQU':('Big Bend','boquillasEnd',46,-1),
 'CHIS':('Big Bend','chisos',10108,-1),
 'ROSS':('Big Bend','sotol',376,1),
 'ELEN':('Big Bend','santaEnd',59,-1),
}
ITEMS={
 'BOQU':[(1,'boquillasView',792,2.2,1),(2,'villageTurn',68,-1.8,-1),(3,'boquillasEnd',89,1.7,1),
         (4,'canyonWalk',764,-.91,1),(6,'campEnd',127,1.97,1)],
 'CHIS':[(1,'chisos',5818,-2.69,1),(3,'chisos',8199,2.65,-1),(6,'lowerBasin',503,2.27,1),
         (7,'basinWalk',58,-1.16,1),(8,'window',201,1.12,1)],
 'ROSS':[(1,'sotolTurn',74,1.9,-1),(2,'sotolTurn',128,-1.9,1),(3,'ross',14705,2.75,1),
         (4,'burro',2836,-2.25,-1),(5,'muleTurn',138,2.15,1)],
 'ELEN':[(2,'farm',305,.92,-1),(3,'landing',235,1.91,-1),(4,'santaTurn',62,-2.04,1),
         (5,'santaEnd',98,1.91,1),(6,'bank',186,-1.12,1)]
}
ROWS={
 'BOQU':[.049,.229,.373,.559,.712,.861],
 'CHIS':[.046,.239,.395,.59,.745,.901],
 'ROSS':[.061,.202,.36,.549,.718,.894],
 'ELEN':[.027,.171,.367,.51,.698,.883],
}
NAMES=dict(eastGap='Boquillas Canyon',casa='Casa Grande',window='The Window',pass_='Panther Pass',
           elena='Santa Elena Canyon',kit='Kit Mountain',tule='Tule Mountain',ears='Mule Ears',castellan='Cerro Castellan')

class Visit(Trip):
    def __init__(self,code,area):
        self.code=code
        self.title,self.park=TITLES[code],PARK
        self.origin=ORIGIN
        self.stops,self.guides,self.landmarks=[],[],[]
        self.areas=[area]
        title,r,start,end=OPTIONS[code][0]
        self.race=area.by[r],start,end,SECTORS[code]
        for title,sub,key,s,look in STOPS[code]:
            road=area.by[key]
            assert 0<s<road.axis[-1],(key,s)
            if key=='old' and look==180:yaw=road.bearing(s)-np.pi
            else:yaw=road.bearing(s) if look is None else np.radians(look)
            self.pin(title,sub,road.pos(s),yaw)
        for title,sub,steps in DRIVES[code]:
            self.guide(title,sub,area.guide(steps))
        if code in ('BOQU','ELEN'):
            # One centre line, with braking for the approaching junctions
            # and the correct arrival end in each direction.
            line=area.guide(CROSS)
            if code=='BOQU':
                self.guide('Canyon to canyon','From Boquillas to Santa Elena',line)
            else:
                line=line[::-1].copy()
                s=line[0,2]-line[:,2].astype(float)
                line=pace(line[:,:2].astype(float),s)
                self.guide('Back to Boquillas','From Santa Elena to the east end',line)
        if code=='CHIS':
            self.guide('Toward Boquillas','From the junction to the tunnel',area.guide([('village',94,29975)]))
        if code=='ROSS':
            self.guide('The whole scenic drive','From the north turn to Castolon',area.guide([('ross',64,36131)]))
        seen=set()
        for visits in read('profiles/sightlines.json').values():
            for record in visits:
                key=record['target']
                if key in seen:continue
                seen.add(key)
                x,z=xy(record['aim'])
                h=ground(np.array([record['aim']]))[0]
                self.landmarks.append([NAMES[key if key!='pass' else 'pass_'],round(x,2),round(z,2),round(float(h))])

    def trace(self):
        return timing(self,ROWS[self.code])
