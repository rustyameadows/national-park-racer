"""Independent clocks in one continuous piece of southern Utah.

Stations are metres on the fitted lines. A return option reverses the
order of stations without changing the public inventory.
"""
from functools import lru_cache
import shapely as sh
from alignment import fitted

RIM=(2675.,6930.)
BUTTES=(11350.,26135.)
CLIFF=(225.,5365.)
BRIDGES=(1280.,10380.)

@lru_cache(None)
def survey():return fitted()

def junction(g,key,end=0,roads=None):
    return g.project(sh.Point((roads if roads is not None else survey())[key].coords[end]))

def choices():
    return {
      'GOOS':[('San Juan Rim','neck',*RIM),('Utah 316','neck',120.,5440.),
              ('Rim return','neck',6970.,2860.)],
      'VALL':[('Valley of the Gods','valley',*BUTTES),('Seven Sailors to Castle Butte','valley',340.,11660.),
              ('The wash to the notch','valley',19620.,12860.)],
      'MOKI':[('Moki Dugway','ascent',*CLIFF),('Down the Dugway','ascent',5530.,185.),
              ('Muley Point','muley',7820.,135.)],
      'NABR':[('Bridge View Drive','drive',*BRIDGES),('The long loop','drive',145.,13865.),
              ('White Canyon bends','drive',1970.,7520.)]}

def timing_axes():
    return {k:options[0][1:] for k,options in choices().items()}

def sectors():
    return {
      'GOOS':[(RIM[0],'Utah 316'),(3010.,'The elbow'),(3810.,'Outer bench'),(4670.,'San Juan'),
              (5510.,'Overlook turn'),(5880.,'East rim'),(6360.,'Double bend'),(6750.,'Last point')],
      'VALL':[(BUTTES[0],'Castle Butte'),(12110.,'The notch'),(12820.,'Red spires'),(14110.,'The shoulders'),
              (15700.,'The west wall'),(17450.,'Long view'),(19150.,'Dry wash'),(20640.,'Open floor'),
              (22650.,'Cedar Mesa'),(24740.,'Below the climb')],
      'MOKI':[(CLIFF[0],'At the foot'),(835.,'Pavement ends'),(1470.,'First hairpin'),
              (2215.,'Lower shelf'),(2670.,'The trough'),(3090.,'Return bend'),
              (3640.,'Across the face'),(4010.,'Valley window'),(4460.,'Hanging shelf'),(4835.,'White cap')],
      'NABR':[(BRIDGES[0],'Juniper'),(2110.,'Sipapu'),(3060.,'White Canyon'),
              (3870.,'The bends'),(4930.,'Cedar flats'),(5780.,'Sandstone'),
              (6750.,'Kachina'),(7520.,'South rim'),(8790.,'Armstrong Canyon'),(9790.,'Owachomo')]}
