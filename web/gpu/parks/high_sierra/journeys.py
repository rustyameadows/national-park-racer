"""High Sierra arrivals and local drives. Each foot pose has a road partner."""
from country import Trip, TITLES, PARKS, LAND, read, xy, timing, np, timing_axes, sectors
from sightlines import targets

# Drive poses are in the direction of travel. The separate Walk pose can
# begin farther along a path, so returning to a landmark takes a single pick.
STOPS={
 'SEQU':[
  ('Giant Forest','Descend the highway under the big trees','giants',380,None),
  ('General Sherman','Look up from the rail beside the giant','giants',898,None),
  ('Congress Trail','Walk south into the grove','shermanParking',300,None),
  ('Round Meadow','Follow the meadow edge on foot','giants',3939,None),
  ('Giant Forest Museum','Find the turn for Crescent Meadow','museum',54,None),
  ('Amphitheater Point','Look southeast across the switchbacks','ascent',7700,'return'),
  ('The lower climb','Take the first switchbacks uphill','ascent',832,None),
  ('Moro Rock','Take the stone steps to the open summit','turn',641,None),
  ('The forest loop','Wind back to the meadow road','turn',933,None),
  ('Tunnel Log','Line up with the opening through the trunk','giants',6829,None),
  ('The bypass','Stop beside the fallen sequoia','bypass',29,None),
  ('Crescent Meadow','See the clearing from the far side','crescentLot',156,None),
  ('Tharp’s Log','Follow Log Meadow to the cabin in a fallen tree','giants',8411,None)],
 'KICA':[
  ('Road’s End','Follow the South Fork west through the canyon','canyon',11176,'return'),
  ('Muir Rock','Reach the granite ledge beside the river','canyon',11462,None),
  ('North Dome','Look north from the boulder trail','canyon',11413,'return'),
  ('Zumwalt Meadow','Cross the footbridge to the meadow','canyon',10127,'return'),
  ('Granite Creek','Find the narrow crossing at the foot of the wall','canyon',9656,'return'),
  ('Grand Sentinel','Look back upriver from the bend','canyon',8374,None),
  ('Roaring River Falls','Walk to the granite chute and lower pool','canyon',7612,'return'),
  ('Moraine','Follow the small road into the campground','moraine',101,None),
  ('Cedar Grove','Cross to the lodge and camp roads','lodge',121,None),
  ('South Fork','Take the bend on the north bank','river',88,'return'),
  ('Sentinel Campground','Loop through the trees near the lodge','sentinelLoop',106,None),
  ('North Side Road','Look across the water to Grand Sentinel','north',6438,'return'),
  ('Lewis Creek','Climb back into the canyon from the west','canyon',207,None)],
 'TIOG':[
  ('Pothole Dome','Enter the meadows from the western bend','tioga',814,None),
  ('Tuolumne Meadows','Look over the grass to the granite skyline','tioga',2937,None),
  ('Parsons Memorial Lodge','Cross the Tuolumne on Old Tioga Road','tioga',3816,None),
  ('Soda Springs','Follow the meadow path toward the springs','meadows',1178,None),
  ('Tuolumne River','Cross the river below Lembert Dome','tioga',5252,None),
  ('Lembert Dome','Look across the meadows from the summit','meadows',78,None),
  ('Dog Lake','Walk to the quiet shore behind the dome','parking',108,None),
  ('Pacific Crest Trail','Pick up the eastbound path near the river','tioga',5522,None),
  ('Dana Fork','Follow the rising road beside the fork','tioga',8560,None),
  ('Dana Meadows','Face the high ridge across the grass','tioga',14500,None),
  ('Gaylor Lakes','Look west over the lake from the high trail','tioga',16538,None),
  ('Tioga Pass','Turn back down the long descent','tioga',16623,'return'),
  ('Tioga Lake','Outside Yosemite in Inyo National Forest','lake',1330,None)]
}

WALKS={
 'SEQU':{1:('returnGiant',78,21),2:('congress',109,None),
         3:('bigTrees',155,304),4:('foyer',100,133),5:('ascent',7698,135),
         7:('summit',313,168),8:('wall',84,None),10:('bypass',30,161),
         11:('crescent',1030,241),12:('tharp',829,96)},
 'KICA':{1:('muir',103,None),2:('talus',1140,338),3:('zumwalt',383,None),
         5:('canyon',8370,100),6:('falls',239,185),7:('stone',224,None),
         8:('lodge',220,None),9:('river',121,None),10:('sentinelLoop',240,None),
         11:('north',6440,97)},
 'TIOG':{1:('tioga',2990,74),2:('parsons',923,324),
         3:('soda',69,121),5:('dome',3595,251),6:('dog',532,None),
         7:('trail',206,None),9:('basin',629,75),10:('gaylor',2000,278),
         11:('gaylor',2954,'return'),12:('lake',1330,39)}
}

def drives(k,a):
    if k=='SEQU':
        start,end=a.junctions['bypass']
        return [
          ('Through Giant Forest','From the upper road to Crescent Meadow',[('giants',170,8421)]),
          ('Below the big trees','Climb the switchbacks to the museum',[('ascent',181,16498)]),
          ('By the fallen giant','Pass the trunk on the bypass and rejoin the road',
              [('giants',5098,start),('bypass',0,None),('giants',end,8378)]),
          ('The return drive','Through Tunnel Log in the other direction',[('giants',8246,3707)])]
    if k=='KICA':
        west,cedar=a.junctions['lodge']
        low,_=a.junctions['north']
        return [
          ('Into Kings Canyon','Follow the river east to Road’s End',[('canyon',202,11189)]),
          ('From the high walls','Descend from Zumwalt to the lodge crossing',
             [('canyon',10279,west),('lodge',0,None),('north',cedar,456)]),
          ('North Side Road','Return uphill on the other bank',[('north',137,6880)]),
          ('Over the South Fork','Cross below Cedar Grove, then head east',
              [('canyon',654,low),('north',0,cedar),('lodge',None,0),('canyon',west,5983)])]
    return [
      ('Over the meadows','From Pothole Dome to Lembert Dome',[('tioga',724,6460)]),
      ('Climb to the pass','Follow Dana Fork into the high country',[('tioga',5880,16620)]),
      ('Down to Tioga Lake','Continue past the park gate to the eastern lakeshore',
         [('tioga',13550,None),('lake',0,1987)]),
      ('Westbound','Descend from the pass to the meadows',[('tioga',16532,840)])]

WINDOWS={'SEQU':(LAND['seq'],'museumLoop',204,1),
         'KICA':(LAND['kin'],'sentinel',101,-1),
         'TIOG':(LAND['tio'],'campRoad',150,1)}
ITEMS={
 'SEQU':[(1,'giants',898,2.72,-1),(3,'giants',3939,-2.18,1),(5,'ascent',7700,2.86,-1),
         (7,'turn',641,1.88,1),(11,'crescentLot',156,-1.87,-1)],
 'KICA':[(1,'canyon',11462,2.89,1),(3,'canyon',10127,-2.87,-1),(6,'canyon',7612,2.68,-1),
         (7,'moraine',101,-1.87,1),(11,'north',6438,2.38,-1)],
 'TIOG':[(1,'tioga',2937,2.91,-1),(3,'meadows',1178,-1.89,1),(6,'parking',108,-1.73,-1),
         (9,'tioga',14500,2.86,1),(12,'lake',1330,2.95,-1)]}
ROWS={'SEQU':[.045,.19,.308,.438,.601,.74,.89],
      'KICA':[.036,.157,.344,.507,.641,.829,.937],
      'TIOG':[.041,.157,.26,.388,.527,.671,.801,.924]}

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
        key,a,b=timing_axes()[code]
        self.race=area.by[key],a,b,sectors()[code]
        for i,(title,sub,key,s,look) in enumerate(STOPS[code]):
            pin=self.pin(title,sub,*pose(area.by[key],s,look))
            if i in WALKS[code]:
                road,at,head=WALKS[code][i]
                (x,_,z),yaw=pose(area.by[road],at,head)
                pin['walk']=dict(x=round(float(x),3),z=round(float(z),3),heading=round(float(yaw),6))
        for title,sub,steps in drives(code,area):
            self.guide(title,sub,area.guide(steps))
        self.symbols={}
        def mark(label,point,kind,elevation=None):
            if label in self.symbols:return
            x,z=point
            if elevation is None:
                from heights import ground
                from paths import utm
                elevation=float(ground(area.zone,utm(area.zone,np.array([x,z]))))
            self.landmarks.append([label,round(float(x),2),round(float(z),2),round(elevation)])
            self.symbols[label]=kind
        from paths import project
        marks={'SEQU':{140878:'peak',83509:'peak',27383:'field',88284:'field'},
               'KICA':{},'TIOG':{57439:'peak',31947:'field',94675:'water',107457:'water',
                                  132777:'walk',176510:'field',182746:'water'}}[code]
        types={'General Sherman Tree':'forest','Round Meadow':'field','Crescent Meadow':'field',
               'Tunnel Log':'forest','South Fork':'bridge','West Side bridge':'bridge',
               'Zumwalt Meadow':'field','Lower pool':'water','Roaring River Falls':'water',
               'Tioga Lake':'water'}
        for rec in read('profiles/sightlines.json')[code]:
            label=rec['target']
            mark(label,xy(area.zone,rec['aim']),types.get(label,'peak'),rec['aimHeight'])
        for f in read('data/context.geojson')['features']:
            oid=int(f['id'].split('-')[1])
            if f['properties']['area']!=area.zone or oid not in marks or 'gaz_name' not in f['properties']:continue
            pt=project(f).centroid
            mark(f['properties']['gaz_name'],xy(area.zone,[pt.x,pt.y]),marks[oid])
        def at(title,key,s,kind):
            v=area.by[key].pos(s)
            mark(title,v[[0,2]],kind,v[1]+area.origin[2])
        if code=='SEQU':
            at('Giant Forest Museum','foyer',100,'town')
            at('Congress Trail','congress',982,'walk')
            at('Moro Rock steps','summit',149,'walk')
        if code=='KICA':
            at('Muir Rock','muir',110,'walk')
            at('Cedar Grove','river',108,'forest')
            at('Moraine','stone',34,'forest')
            at('Granite Creek','canyon',9569,'bridge')
            at('Lewis Creek','canyon',283,'bridge')
        if code=='TIOG':
            at('Parsons Memorial Lodge','parsons',937,'walk')
            at('Tuolumne River','tioga',5329,'bridge')
            at('Pacific Crest Trail','trail',827,'walk')
            at('Dana Fork','basin',732,'water')

    def trace(self):
        return timing(self,ROWS[self.code])
