import numpy as np,sys,os,json,cairo
from pathlib import Path
here=Path(__file__).resolve().parent
os.chdir(here)
sys.path.insert(0,'terrain')
from projection import Projection
def project(c):
 folder=Path('terrain')/c
 meta=json.loads((folder/'info.json').read_text())
 pr=Projection(meta['crs'])
 f=json.loads(Path('routes',c+'.geojson').read_text())['features'][0]
 en=np.asarray([pr.project(*p[:2]) for p in f['geometry']['coordinates']])
 src=meta['dem'];cx=(src['xmin']+src['xmax'])/2.;cy=(src['ymin']+src['ymax'])/2.
 points=(en-[cx,cy])*[1,-1]
 return folder,meta,pr,points,[cx,cy]
if __name__=='__main__':
 for c in sorted(i.stem for i in Path('routes').glob('*.json')):
  folder,meta,pr,p,center=project(c)
  rgb=np.load(folder/'rgb.npy');im=np.empty(rgb.shape[:2]+(4,),np.uint8);im[:,:,:3]=rgb[:,:,::-1];im[:,:,3]=255
  tex=cairo.ImageSurface.create_for_data(im,cairo.FORMAT_RGB24,im.shape[1],im.shape[0])
  panel=cairo.ImageSurface(cairo.FORMAT_ARGB32,660,660);ctx=cairo.Context(panel)
  dm=max(340.,float(np.abs(p).max()+100))
  ctx.translate(330,330);ctx.scale(330/dm,330/dm)
  ctx.save();ctx.scale(2,2);ctx.set_source_surface(tex,-680,-680);ctx.paint();ctx.restore()
  x=dm/330
  ctx.set_source_rgba(0.,.02,.08,.16);ctx.paint()
  for k in range(-5,6):
   ctx.set_source_rgba(1.,1.,1.,.22);ctx.set_line_width(x)
   ctx.move_to(-dm,k*100);ctx.line_to(dm,k*100);ctx.move_to(k*100,-dm);ctx.line_to(k*100,dm);ctx.stroke()
  ctx.move_to(*p[0])
  for q in p[1:]:ctx.line_to(*q)
  ctx.set_source_rgb(.16,.05,.02);ctx.set_line_width(5*x);ctx.stroke_preserve()
  ctx.set_source_rgb(1,.7,.2);ctx.set_line_width(3*x);ctx.stroke()
  ctx.arc(*p[0],7*x,0,6.3);ctx.set_source_rgb(1,.22,.1);ctx.fill()
  ctx.set_source_rgb(1,1,1);ctx.set_font_size(22*x);ctx.move_to(-dm+12*x,-dm+30*x);ctx.show_text(c+'   '+str(round(dm))+' m')
  panel.write_to_png('charts/'+c+'.png')
