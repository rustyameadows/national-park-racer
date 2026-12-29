"""Starts, views, separate walking arrivals, road guides and return windows."""
from country import (Trip, PLAY, AREA, TITLES, PARKS, LAND, choices, sectors, read,
        xy, timing, np, timing_axes, plans, GRID, connectors)
from sightlines import targets

# Each stop has an independently driveable starting pose. Where a visit
# covers a footpath, the Walk button uses a second measured pose.
STOPS={
 'DIAB':[
  ('Diablo Lake','Follow the upper shoreline east','cascade',1560,None),
  ('Dam road','Cross the curved crest above the gorge','dam',378,None),
  ('Pyramid Peak','Turn south along the high shelf','cascade',3155,None),
  ('Thunder Knob','Walk out through the trees to the high point','knobLot',121,None),
  ('Colonial Creek','Start among the campsites by the water','camp',381,None),
  ('Boat launch','Face the channel from the south bank','launch',138,None),
  ('Thunder Arm','Cross the water just above the lake','cascade',5554,None),
  ('Across the bridge','Look back toward Colonial Creek','cascade',5809,'return'),
  ('The climb','Thread the trees up the east side','cascade',7047,None),
  ('First water','Look left for the channel below','cascade',7524,None),
  ('Diablo Lake Overlook','Leave the parking loop for the rock shelf','turnout',152,None),
  ('Ross Dam trailhead','Look back through the gorge','gorge',95,'return'),
  ('Horsetail Creek','Follow the curve above the ravine','cascade',10361,None)],
 'DECP':[
  ('Deception Pass','Start on Fidalgo Island facing south','strait',3577,None),
  ('Pass Lake','Follow the bend along the shore','strait',1468,None),
  ('Bowman Bay','Walk the coves from the boat launch','rosario',742,None),
  ('Rosario Head','Take the path above the western cliffs','rosario',523,None),
  ('Lighthouse Point','See the two bridges from the west','bowman',139,'return'),
  ('Canoe Pass','Enter the short arch from Fidalgo','strait',3863,None),
  ('Pass Island','See the cantilever beyond the trees','strait',4104,None),
  ('The long span','Look back toward Pass Island','strait',4520,'return'),
  ('Goose Rock','Climb the path above the channel','northBeach',762,None),
  ('North Beach','Look up from the beach path','northLot',46,'return'),
  ('Cranberry Lake','Follow the north shore toward the sea','beach',701,None),
  ('West Beach','Look for the islands across the strait','west',84,None),
  ('Whidbey Island','Return north toward the crossing','strait',6264,'return')],
 'EBEY':[
  ('Ebey’s Prairie','Run south between the fields','landing',458,None),
  ('Engle Road','Look for the road to the ferry','landing',1829,None),
  ('Hill Road','Head west above the beach','landing',2606,None),
  ('The bluff road','Follow the drop to the water','landing',3110,None),
  ('Ebey’s Landing','Walk to the beach at the foot of the bluff','landing',3770,None),
  ('The beach turn','Round the hairpin or head up the bluff','landing',3822,None),
  ('Bluff Trail','Look south along the coast','landing',3940,None),
  ('Back to the fields','Climb away from the shore','landing',4291,None),
  ('Cook Road','Look across the reserve from the side road','cook',404,'return'),
  ('Terry Road','Return toward Coupeville','landing',6174,None),
  ('Coupeville','Face the prairie from town','coupeville',309,'return'),
  ('Admiralty Head','Walk to the lighthouse at Fort Casey','engle',2974,None),
  ('Keystone Harbor','Follow the road down to the ferry','engle',3461,None)],
}
WALKS={
 'DIAB':{3:('knob',2825,335),4:('forest',119,135),5:('launch',152,35),
         10:('shelf',33,224)},
 'DECP':{2:('point',270,199),3:('cliffs',310,257),4:('point',1050,101),
         8:('goose',863,327),9:('tideline',115,32)},
 'EBEY':{4:('bluff',218,223),5:('bluff',620,295),6:('bluff',1480,128),
         7:('bluffSouth',454,326),11:('lantern',116,32),12:('casey',785,103)}
}

def drives(k):
    gate=connectors(plans())['crossing'][0][2]
    fork=connectors(plans())['harbour'][0][2]
    return {
     'DIAB':[
       ('Through the Cascades','Follow the highway from west to east',[('cascade',142,11645)]),
       ('Water to sky','Cross Thunder Arm and climb to the overlook',[('cascade',4930,7931)]),
       ('The return descent','Roll downhill toward Colonial Creek',[('cascade',8431,5350)]),
       ('Horsetail Creek','From the upper road back to the lake',[('cascade',11383,7742)])],
     'DECP':[
       ('Island crossing','Both bridges, then west around Cranberry Lake',[('strait',656,gate),('beach',0,1440)]),
       ('Heading north','From Whidbey Island to Pass Lake',[('strait',7095,1246)]),
       ('Bowman Bay','Leave the highway for the boat launch',[('strait',1047,plans()['strait'].project(plans()['rosario'].boundary.geoms[0])),('rosario',0,737)]),
       ('To the beach','From Pass Island down to the water',[('strait',4086,gate),('beach',0,1460)])],
     'EBEY':[
       ('Around the prairie','One full circuit in race order',[('landing',GRID,None),('landing',0.,GRID)]),
       ('To the ferry','Turn south on Engle Road',[('landing',660,fork),('engle',0,3549)]),
       ('Beach to town','Climb from the water to Coupeville',[('landing',3650,6788)]),
       ('Back over the bluff','Drive the beach turn in reverse',[('landing',5449,1252)])]
    }[k]

WINDOWS={'DIAB':(LAND['dia'],'knobLot',48,1),'DECP':(LAND['pas'],'beach',156,1),
         'EBEY':(LAND['pra'],'coupeville',210,1)}
ITEMS={
 'DIAB':[(2,'cascade',3155,2.74,-1),(3,'knobLot',121,-1.79,1),(4,'camp',381,1.91,1),
         (8,'cascade',7047,-2.65,1),(10,'turnout',152,1.83,-1)],
 'DECP':[(1,'strait',1468,-2.61,1),(2,'rosario',742,1.78,-1),(7,'strait',4520,-2.54,-1),
         (9,'northLot',46,1.88,1),(11,'west',84,-1.87,1)],
 'EBEY':[(2,'landing',2606,-2.22,1),(4,'landing',3770,1.91,-1),(7,'landing',4291,2.15,1),
         (8,'cook',404,-1.86,-1),(11,'engle',2974,2.11,1)]
}
ROWS={'DIAB':[.043,.201,.362,.541,.765,.918],
      'DECP':[.034,.187,.393,.513,.684,.821,.923],
      'EBEY':[.053,.218,.375,.463,.591,.784,.904]}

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
        for title,sub,steps in drives(code):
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
        marks={
          'DIAB':{45789:'peak',150610:'forest',30482:'water',131681:'water',79991:'water'},
          'DECP':{45802:'coast',45812:'coast',117437:'coast',157879:'coast',195538:'peak',235735:'coast',21824:'water'},
          'EBEY':{209270:'coast',210309:'coast',93990:'harbor'}}[code]
        types={'Diablo Lake':'water','Thunder Arm bridge':'bridge','Canoe Pass':'bridge','Deception Pass':'bridge',
               'Cranberry Lake':'water','Pass Lake':'water','West Beach':'coast','The strait':'water',
               'Ebey’s Prairie':'field','Hill Road':'road','Beach turn':'road'}
        for rec in read('profiles/sightlines.json')[code]:
            label=rec['target']
            mark(label,xy(area.zone,rec['aim']),types.get(label,'peak'),rec['aimHeight'])
        for f in read('data/context.geojson')['features']:
            oid=int(f['id'].split('-')[1])
            if f['properties']['area']!=area.zone or oid not in marks:continue
            pt=project(f).centroid
            mark(f['properties']['gaz_name'],xy(area.zone,[pt.x,pt.y]),marks[oid])
        if code=='DIAB':
            mark('Diablo Dam',area.by['dam'].pos(535)[[0,2]],'dam',373.109)
            mark('Thunder Knob',area.by['knob'].pos(2874)[[0,2]],'peak')
            r,lo,hi=area.spans['horsetail']
            v=r.pos((lo+hi)*.5)
            mark('Horsetail Creek',v[[0,2]],'bridge',v[1]+area.origin[2])
        if code=='EBEY':
            mark('Admiralty Head Light',[716.,5270.],'light')
            mark('Coupeville ferry',[1341.,5463.],'ferry')
            mark('Fort Casey',[932.,5708.],'fort')
            mark('Coupeville',[311.,-419.],'town')
            mark('Bluff Trail',area.by['bluff'].pos(2213)[[0,2]],'walk')

    def trace(self):
        return timing(self,ROWS[self.code])
