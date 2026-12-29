"""Project the common ridge pages into the app's existing atlas and route readers."""
from pathlib import Path
import gzip
import hashlib
import json
import shutil
import re

CODES = ("SHEN", "ABBT", "LINN", "SMKY", "AKAK", "HILO", "HAVO", "COCR", "BOQU", "CHIS", "ROSS", "ELEN", "WACA", "BONI", "WUPA", "GRCA", "BALD", "MEND", "PSUR", "LEOC", "AMPH", "HOGB", "LCYN", "BURR", "GOOS", "VALL", "MOKI", "NABR", "DIAB", "DECP", "EBEY", "SEQU", "KICA", "TIOG")


def source(root):
    return root/"web/gpu/bundles"


def digest(data):
    return hashlib.sha256(data).hexdigest()


def parts(root, block):
    for path, offset, rows, width, size, key in block["chunks"]:
        if not re.fullmatch("[0-9a-f]{64}", key) or path != "pages/"+key[:24]+".bin":
            raise ValueError("Invalid regional page identity")
        data=(root/path).read_bytes()
        if size!=len(data) or digest(data)!=key or rows*width>3460000:
            raise ValueError("Damaged regional page "+path)
        yield path,data,offset,rows,width


def unpack(root,block):
    result=bytearray()
    for j,(_,data,offset,rows,width) in enumerate(parts(root,block)):
        planes=gzip.decompress(data)
        if offset!=len(result) or len(planes)!=rows*width:raise ValueError("regional route extent")
        mask=block["steps"][j] if "steps" in block else 0
        raw=bytearray(len(planes))
        for i in range(width):
            plane=planes[i*rows:(i+1)*rows]
            if mask & (1<<i):
                values=bytearray(plane)
                value=0
                for k,b in enumerate(plane):
                    value=(value+b)&255
                    values[k]=value
                plane=values
            raw[i::width]=plane
        result.extend(raw)
    if len(result)!=block["size"]:raise ValueError("regional route size")
    return result


def write(dest,name,obj):
    (dest/(name+".json")).write_text(json.dumps(obj,separators=(",",":"),allow_nan=False))


def routes(root,dest):
    src=source(root)
    for code in CODES:
        if code in ("SMKY","BONI","BALD","AMPH"): continue
        race=json.loads((src/(code+"-ridge.json")).read_bytes())["race"]
        trace=unpack(src,race["trace"])
        bank=unpack(src,race["bank"])
        if len(trace)!=7*len(bank): raise ValueError("Unmatched bank profile "+code)
        (dest/(code+".dat")).write_bytes(trace)
        (dest/(code+"-bank.dat")).write_bytes(bank)
        write(dest,code,race["profile"])


def checked_surveys(repo):
    """Verify the previews against the exact checksums the Mac reader accepts."""
    reader = (repo / "apple/Platform/RoadTerrain.swift").read_text()
    entries = re.findall(r'"(\w+Surveys\.bin)"\s*:\s*"([0-9a-f]{64})"', reader)
    expected = dict(entries)
    assets = sorted((repo / "apple/Assets").glob("*Surveys.bin"))
    if not assets or len(expected) != len(entries) or set(expected) != {p.name for p in assets}:
        raise ValueError("RoadTerrain.surveyDigests must cover each survey file exactly once")
    for path in assets:
        data = path.read_bytes()
        if digest(data) != expected[path.name]:
            raise ValueError(f"{path.name} differs from RoadTerrain.surveyDigests. Verify the map export and update the reader before packaging.")
        yield path.name, data


def deploy(repo,dest):
    for name, _ in checked_surveys(repo):
        print("Parkbound • verified", name)
    src=source(repo)
    desk=dest.parent/"Desk"
    def project(item):
        if isinstance(item,list):
            for child in item:project(child)
        elif isinstance(item,dict):
            if "chunks" in item:
                for p,data,_,_,_ in parts(src,item):
                    if not (dest/p).exists() or (dest/p).read_bytes()!=data:
                        (dest/p).write_bytes(data)
            else:
                for child in item.values():project(child)
    for code in CODES:
        item=json.loads((src/(code+"-ridge.json")).read_bytes())
        if item["version"]!=1 or item["code"]!=code: raise ValueError(code+" region version")
        pin=item.pop("pin")
        if pin:
            project(pin)
            write(dest,code,pin)
        item.pop("race")
        chart=item.pop("atlas")
        paths=unpack(src,item.pop("guides"))
        if digest(paths)!=chart["sha256"]:raise ValueError("Damaged guides "+code)
        project(chart)
        project(item)
        (dest/(code+"-guides.bin")).write_bytes(paths)
        write(dest,code+"-atlas",chart)
        write(dest,code+"-ridge",item)
        images=repo/"web/ui/art"
        cards=[images/(code+".webp")]+[images/"places"/(code+"-"+str(k)+".webp") for k in range(len(chart["stops"]))]
        for card in cards:
            shutil.copyfile(card,desk/card.name)
        print("Parkbound •",code,len(chart["stops"]),"starts,",len(chart["guides"]),"guides")
