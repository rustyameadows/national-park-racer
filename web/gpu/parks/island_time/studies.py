"""Four independent terrain cards from the same roads as the game."""
import argparse
import hashlib
import json
from pathlib import Path
import struct

import numpy as np

from voyage import Island, Journey, ROWS
from earth import Earth, panorama
from cartography import line, tile

PLATES={
    'AKAK':('akaka-falls',1,193,8),
    'HILO':('hilo-bay',1,222,4),
    'HAVO':('hawaii-volcanoes',4,1146,16),
    'COCR':('chain-of-craters',5,1320,16),
}


def build(cache,output):
    buf=bytearray()
    data={}
    for code,(slug,pitch,margin,wide) in PLATES.items():
        if code!='COCR':
            area=Island(code)
            far=panorama(area)
            ground=Earth(area,far,cache)
            bounds=np.asarray(ground.bounds)
            water=None if code=='AKAK' else .125-area.origin[2]
            whole=tile([ground],far,bounds[:2],bounds[2:],wide,buf,water)
        trip=Journey(code,area)
        stations=line(trip,ROWS[code])
        xz=stations[:,[1,3]]
        section=tile([ground],far,xz.min(0)-margin,xz.max(0)+margin,pitch,buf,water)
        # Both volcano cards use the very same regional relief block.
        data[slug]=dict(stations=stations.tolist(),route=section,whole=whole)
        print(slug,stations[-1,0],stations[:,2].min(),stations[:,2].max())
    header=json.dumps(data,allow_nan=False,separators=(',',':')).encode()
    out=b'PBI1'+struct.pack('<I',len(header))+header+buf
    output.write_bytes(out)
    print(output,len(out),hashlib.sha256(out).hexdigest())


if __name__=='__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('cache',type=Path)
    parser.add_argument('output',type=Path)
    args=parser.parse_args()
    build(args.cache,args.output)
