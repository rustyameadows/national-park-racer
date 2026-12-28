"""Soft grounding for canopy and talus in all four districts."""
from footprints import footprints

SHAPES={'tree-grove':(6.6,6.6,24),'tree-coast':(5.9,5.9,20),
        'tree-cypress':(5.,5.,18),'tree-sycamore':(5.5,5.1,23),
        'tree-oak':(4.2,4.2,17),'brush':(1.56,1.56,15),
        'ledge':(.81,.71,15),'rock':(.94,.91,11),'fern':(.99,.99,11)}

def contacts(p,g):
    footprints(p,g,SHAPES)
