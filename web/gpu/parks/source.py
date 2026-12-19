from pathlib import Path
from urllib.request import urlopen, Request
from urllib.parse import urlencode
from concurrent.futures import ThreadPoolExecutor
import json,time,os
d=Path("field/source")
d.mkdir(exist_ok=True,parents=True)
def save(rec):
 p,link=rec
 file=d/p
 if file.is_file() and (d/(p+'.url')).is_file(): return json.loads(file.read_bytes())
 for i in range(3):
  try:
   with urlopen(Request(link,headers={'User-Agent':'PARKBOUND terrain reference / 1.0'}),timeout=70) as r:b=r.read()
   j=json.loads(b)
   if "error" in j:raise ValueError(str(j)[:400])
   file.write_bytes(b)
   (d/(p+'.url')).write_text(link)
   print(p,len(b),len(j['features']),j.get('exceededTransferLimit',False),flush=True)
   return j
  except Exception as err:
   print(p,str(err)[:200],flush=True)
   if 'name resolution' in str(err) or 'permitted' in str(err) or 'known' in str(err):raise
   time.sleep(1+2*i)
 raise Exception(link)
desc={'JOTR':26911,'YOSE':32611,'OLYM':32610}
def fetch(t):
 key,n=t
 prefix="https://mapservices.nps.gov/arcgis/rest/services/NationalDatasets/NPS_Public_"
 if n=='Boundary':
  pre="https://services1.arcgis.com/fBc8EJBxQRMcHlei/arcgis/rest/services/NPS_Land_Resources_Division_Boundary_and_Tract_Data_Service/FeatureServer/2/query?"
  f="UNIT_CODE"
 else:
  pre=prefix+n+'/FeatureServer/0/query?'
  f="UNITCODE"
 params=dict(where=f+"='"+key+"'",outFields='*',returnGeometry='true',outSR=desc[key],f='geojson',geometryPrecision=2)
 rows=[]
 for j in range(9):
  p=f'{key}-{n}-{j}.json'
  if j:params['resultOffset']=len(rows)
  data=save((p,pre+urlencode(params)))
  items=data.get('features',[])
  rows.extend(items)
  if not data.get('exceededTransferLimit') and len(items)<2000:break
 assert rows,key+n
 return len(rows)
if __name__=='__main__':
 import sys
 pairs=[(key,'Boundary') for key in desc]+[('YOSE','Roads'),('JOTR','Trails')]
 with ThreadPoolExecutor(4) as pool:
  for job in [pool.submit(fetch,t) for t in pairs]:
   print(job.result())
