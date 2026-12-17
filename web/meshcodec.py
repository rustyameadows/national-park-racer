"""Reversible data layout for the desktop survey grid.

A regular patch repeats each easting in every row and each northing in
every column. Keep one copy and preserve elevation *bits*, including the
original skirt. Put like bytes of adjacent samples together for gzip.
"""
import gzip
import hashlib
from pathlib import Path
import struct
import numpy as np


def encode(samples):
    # Modular row differences (uint32 / int16 / uint8). No float subtraction.
    delta = samples.copy()
    delta[:, :, 1:] -= samples[:, :, :-1]
    parts = delta.view('u1').reshape(*samples.shape, delta.dtype.itemsize)
    return parts.transpose(3, 4, 0, 1, 2).tobytes()


def positions(p):
    if not ((p[:,:,:,0] == p[:,:1,:,0]).all() and (p[:,:,:,2] == p[:,:,:1,2]).all()):
        raise ValueError("This survey has a non-rectangular tile")
    return p[:,0,:,0].tobytes() + p[:,:,0,2].tobytes() + encode(p[:,:,:,1:2].view('<u4'))


def surface(normals,colors,preview):
    # The far field's already constant 4 x 4 regions need only one sample.
    if preview:
        normals = normals[:, ::4, ::4]
        colors = colors[:, ::4, ::4]
    if not (colors.min()>=0 and colors.max()<=1):
        raise ValueError("Out-of-range material parameter")
    return (encode(np.rint(normals*2048).astype('<i2')) +
            encode(np.rint(colors*(8 if preview else 255)).astype('u1')))


class MeshArchive:
    def __init__(self):
        self.pieces = bytearray()
        self.hashes = []

    def store(self, idx, kind, group, side, blob, reference):
        self.pieces += struct.pack('<IBHII', idx, kind, group, side, len(blob))
        self.pieces += blob
        self.hashes.append((idx, hashlib.sha256(reference).hexdigest()))
        return struct.pack('<iI', -idx, len(reference))

    def write(self, path, stub=b''):
        path=Path(path)
        path.parent.mkdir(exist_ok=True,parents=True)
        raw = struct.pack('<4sI', b'PBG2',len(stub))+stub+self.pieces
        path.write_bytes(gzip.compress(raw,compresslevel=7,mtime=0))
        # Only the binary is deployed. The verifier compares the decoder
        # in the browser sources with the original bytes for every batch.
        path.with_suffix('.checks').write_text(''.join(f'{i} {h}\n' for i,h in self.hashes))
