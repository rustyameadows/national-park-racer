"""Jumbo Rocks survey and layout, shared by the regional atlas and the site.

Map x,z are in metres east and south of the Joshua Tree origin. The
Skull Rock model measures from the same datum plus (10320, 1800).
The paper trace supplies order, bins and small signs. Every numbered
location comes from the same table register used by the atlas.
"""
import csv
import json
from functools import cache
from pathlib import Path
import numpy as np

here=Path(__file__).resolve().parent.parent
survey=here/'geo'/'jumbo'
if not survey.is_dir():
 survey=here.parents[3]/'geography/fieldwork/joshua-tree/camps/survey'
origin=np.array([10320.,1800.])

@cache
def plan(name):
 return json.loads((survey/('jumbo-'+name+'.json')).read_bytes())

@cache
def records(name):
 with (survey/('jumbo-'+name+'.csv')).open(encoding='utf-8',newline='') as f:
  return list(csv.DictReader(f))

def point(item,x='x',z='z'):
 return np.array([float(item[x]),float(item[z])])-origin

def paper():
 for line in (here/'art/camp.map').read_text().splitlines():
  line=line.split('#')[0].split()
  if not line:continue
  u,v,a,*deltas=map(float,line[1:])
  p=np.array([(u-177.12)/1.2274 - 820.,(v-105.57)/1.2274 +300])
  yield line[0],p+np.array(deltas or [0.,0.]),a,p

@cache
def tables():
 return {r['site']:r for r in records('crosswalk-v3')}

def art():
 for title,p,a,old in paper():
  if title.isdigit():
   row=tables()[title]
   p=point(row)
   a=float(row['cwFromEast'])
  elif title.startswith('JR') or title in ('info','board','pay','bench','parking','nature'):
   # These facilities now have their own roof and ground controls.
   continue
  yield title,p,a,old
 for v in records('vaults'):
  # The catalogue numbers do not index the roofs. Only JR10 is identified.
  a=float(v['degCwEast'])+(180 if int(v['ventEnd'])>0 else 0)
  p=point(v)
  yield 'JR'+v['order'],p,a,p

def markers():
 return [[n,*np.round(p+origin,2).tolist()] for n,p,_,_ in art() if n.isdigit()]

def approaches():
 # A walk-in may sit over fifty metres from its own approach, closer
 # to another loop. Route from the post at the head of its path.
 out={}
 for n,p,_,_ in art():
  if n.isdigit():
   q=next(fittings(n,p))
   out[n]=np.round(q+origin,2).tolist()
 return out

def lanes():
 # Loops can share both ends. Spurs 47 and 48 share start and count.
 # Keep start, count and end. Index 4 stays the hand-traced polyline.
 return [[s['id'],len(s['source']),*np.round(s['source'][0],2).tolist(),
          np.ravel(s['trace']).tolist(),*np.round(s['source'][-1],2).tolist()] for s in plan('roads-final')['features']]

@cache
def studies():
 out={}
 for line in (here/'art/pitches.txt').read_text().splitlines():
  words=line.split('#')[0].split()
  if words:
   n,*values=words
   assert n not in out and len(values)==3
   out[n]=[np.array(list(map(float,item.split(',')))) if item!='-' else None for item in values]
 return out

def fittings(n,p):
 # Keep each measured secondary point, even when the nearest centre
 # line belongs to a different branch. Positions move with their own
 # campsite unless specifically tied by the survey.
 offsets=studies().get(n,(None,)*3)
 for i,key in enumerate(('post','grill','ring')):
  row=tables()[n]
  if n=='93' and key=='post':
   # The later roadside frame shows the front of the post and four
   # curb stones together. Keep this with the 93E group in guard.stones.
   yield point(next(r for r in records('close-details') if r['id']=='93EP'))
  elif row[key+'X']:
   yield point(row,key+'X',key+'Z')
  else:
   assert offsets[i] is not None,(n,key)
   yield offsets[i]+(p if i else np.array([10000,2400])-origin)
