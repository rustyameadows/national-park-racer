"""Low-frequency occlusion at plants and exposed rock."""
from footprints import footprints

SHAPES={'tree-fir':(4.5,4.5,23),'tree-hemlock':(4.9,4.9,23),
        'tree-cypress':(4.4,4.4,18),'tree-sycamore':(4.9,4.5,21),
        'brush':(1.46,1.49,13),'bedrock-a':(.73,.62,15),'bedrock-b':(.73,.62,15),'ledge':(.81,.71,15),'rock':(.94,.91,11),'fern':(.84,.84,10)}

def contacts(p,g):footprints(p,g,SHAPES)
