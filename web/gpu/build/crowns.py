"""Keep Explore's native moving tree and shrub detail in the WebGPU scene."""
import struct
import numpy as np
from scipy.spatial import cKDTree

# Other instance offsets are signed relative to the vertex buffer. A positive
# one-GiB byte offset is out of range of the visibility bake on every device.
MARK = 0x40000000

class Crowns:
    def __init__(self):
        self.clusters = []
        self.variants = set()

    def record(self, rec, uid, draw, transforms, addresses):
        if 'crown' not in rec:
            return
        lods = tuple((m,*uid[1:]) for m in rec['crown'])
        assert uid in lods and uid[2] in (4,8)
        self.variants.update(lods)
        self.clusters.append((draw,transforms,addresses,uid,lods))

    def pack(self, scene, meshes, light, bounds):
        # The same original geometry appears in the race, at permanent
        # points of interest and in several levels. Keep a single copy.
        if not self.clusters:
            return None
        groups = []
        by_lod = {}
        maps = {}
        matching = {}
        trees = {}
        boxes = {}
        def append(values):
            start = len(light)//4
            light.extend(struct.pack('<'+'I'*len(values),*values))
            return start
        def remap(uid, lods):
            if (uid,lods) in maps:
                return maps[uid,lods]
            # The visibility bake at a measured root captures the surrounding
            # canopy. Project its samples onto the alternate leaves once per
            # pair of meshes, including those with a different topology.
            geometry = scene.meshdata
            tree = trees.get(uid)
            if tree is None:
                tree = trees[uid] = cKDTree(geometry[uid][0])
            assert tree.n<65536
            indices = [meshes[uid][2]]
            for alt in dict.fromkeys(lods):
                if uid==alt:
                    continue
                pair = (uid,alt)
                if pair not in matching:
                    pts = geometry[alt][0]
                    nearest = tree.query(pts)[1].astype('<u2')
                    matching[pair] = [meshes[alt][2],len(pts),len(light)//4]
                    light.extend(nearest.tobytes())
                    if len(pts)%2:
                        light.extend(b'\0\0')
                indices.extend(matching[pair])
            assert len(indices)<=7
            indices.extend([0]*(7-len(indices)))
            maps[uid,lods]=append(indices)
            return maps[uid,lods]
        light.extend(bytes((-len(light))%4))
        for draw,t,addresses,uid,lods in self.clusters:
            if lods not in by_lod:
                by_lod[lods]=len(groups)
                groups.append([meshes[m] for m in lods])
                pts = np.concatenate([scene.meshdata[m][0] for m in lods])
                boxes[lods] = np.stack([pts.min(0),pts.max(0)])
            draw.append(by_lod[lods])
            draw[6:12] = bounds(t,boxes[lods])
            at = remap(uid,lods)
            use = np.flatnonzero(addresses)
            pairs = np.empty((len(use),2),'<u4')
            pairs[:,0] = addresses[use]+meshes[uid][2]-1
            pairs[:,1] = at
            addresses[use] = MARK+len(light)//4+np.arange(len(use))*2
            light.extend(pairs.tobytes())
        assert len(light)<MARK
        return groups
