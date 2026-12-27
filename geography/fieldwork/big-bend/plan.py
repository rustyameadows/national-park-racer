"""Far West Texas • alternatives and view stations. All distances on fitted axes."""
import numpy as np
from paths import PLAY, read
# Each selected line stays inside a single road assembly, in forward order.
OPTIONS={
    'BOQU':[
      ('East to the trailhead','boquillas',200,5700),
      ('River bluff','boquillasView',70,780),
      ('Through the limestone','village',26800,30750)],
    'CHIS':[
      ('Green Gulch to the basin','chisos',3330,9610),
      ('Desert climb','chisos',160,7440),
      ('Below the lodge','lowerBasin',72,670)],
    'ROSS':[
      ('Sotol descent','ross',11420,19240),
      ('Mule Ears to Tuff Canyon','ross',23900,32250),
      ('Burro Mesa','burro',110,2750)],
    'ELEN':[
      ('Dry crossing to the cut','santa',4970,12920),
      ('Castolon river bends','santa',370,4890),
      ('Maverick gravel','old',420,7440)]
}
SECTORS={
    'BOQU':[(200,'First light'),(1160,'Low ridge'),(2410,'The dip'),(3050,'Limestone crest'),
            (3860,'Village view'),(4350,'Overlook fork'),(5010,'Last wash')],
    'CHIS':[(3330,'Green Gulch'),(4770,'The shelf'),(6220,'Tree line'),(7620,'First hairpin'),
            (8160,'Panther Pass'),(8510,'The switchbacks'),(9090,'Basin rim')],
    'ROSS':[(11420,'High grass'),(12750,'Sotol crest'),(13380,'Vista turn'),(14760,'The double back'),
            (15710,'Open descent'),(18390,'Burro Mesa')],
    'ELEN':[(4970,'River terrace'),(5428,'Dry crossing'),(7330,'The floodplain'),
            (8650,'Cane bends'),(10390,'River access'),(12175,'The overlook'),(12410,'Maverick turn')]
}
# View targets identify a feature, never an inferred camera GPS position.
# GNIS names can have more than one end. Index the intended end explicitly.
TARGETS={
    'eastGap':(180714,1),'casa':(38874,0),'window':(45255,0),'pass':(187396,0),
    'elena':(187126,0),'kit':(4094,0),'tule':(14878,0),'ears':(112529,0),'castellan':(56555,0)
}
VIEWS={
    'BOQU':[
      ('East light','boquillas',200,'eastGap'),('High shelf','boquillas',3060,'eastGap'),
      ('Village spur','villageTurn',65,'eastGap'),('River bluff','boquillasView',815,'eastGap'),
      ('Last bend','boquillas',5140,'eastGap'),('Canyon foot','canyonWalk',745,'eastGap')],
    'CHIS':[
      ('Green Gulch','chisos',3440,'casa'),('The tree zone','chisos',5790,'casa'),
      ('Below the pass','chisos',7845,'pass'),('Panther Pass','chisos',8190,'casa'),
      ('The second hairpin','chisos',8550,'window'),('Window View','window',205,'window')],
    'ROSS':[
      ('Above the spur','ross',13120,'elena'),('Sotol Vista','sotolTurn',84,'elena'),
      ('Return side','sotolTurn',161,'elena'),('Kit Mountain','sotolTurn',84,'kit'),
      ('Tule Mountain','sotolTurn',84,'tule'),('Lower bench','ross',13780,'elena'),
      ('Mule Ears','muleTurn',130,'ears'),('Volcanic shelf','ross',31700,'castellan')],
    'ELEN':[
      ('Dry crossing','santa',5445,'elena'),('River bends','santa',8750,'elena'),
      ('Landing','landing',244,'elena'),('High turn','santaTurn',65,'elena'),
      ('Behind the crest','santa',12500,'elena'),('Runoff','santa',13170,'elena')]
}
BRIDGE=(5428.,5469.)
TUNNEL=(29822.,29915.)

def wheel(key,s,h):
    """Independent abutment and opening estimates. Keep the original earth profile."""
    s=np.asarray(s);y=np.array(h,dtype=float)
    controls=read('data/laser.json')['sites']
    if key=='santa':
        c=controls['creek']
        sel=(s>=BRIDGE[0]-4)&(s<=BRIDGE[1]+4)
        y[sel]=np.polyval(c['polynomial'],s[sel]-c['origin'])
    if key=='village':
        # The two low groups just outside the openings constrain the chord.
        obs=np.array([[k,z] for k,n,z,_ in controls['tunnel']['samples'] if n>=8 and (k<29820 or k>=29918)])
        fit=np.polyfit(obs[:,0]-29860,obs[:,1],1)
        sel=(s>=TUNNEL[0]-10)&(s<=TUNNEL[1]+10)
        y[sel]=np.polyval(fit,s[sel]-29860)
    return y
