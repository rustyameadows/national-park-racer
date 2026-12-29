"""Giant Forest. Two orthographic laser views and the road through the trunk."""
import io,base64,subprocess,argparse
from pathlib import Path
from html import escape
import numpy as np
from PIL import Image
from scipy.ndimage import maximum_filter,gaussian_filter
from timber import returns,read,AXIS,ACROSS,GATE,STEM
from paths import HERE

INK='#18221d'
INK2='#4f5952'
CORAL='#e85728'
SOIL='#70442e'
GREEN='#285141'

def cloud(x,y,dims,weight,tone,radius=1.6):
    # Orthographic projection of raw points. Weight encodes depth.
    w,h=dims
    keep=(x>=0)&(y>=0)&(x<w)&(y<h)
    z=np.zeros((h*2,w*2),np.float32)
    v=(2*y[keep]).astype(int);u=(2*x[keep]).astype(int)
    np.add.at(z,(v,u),weight[keep])
    size=int(round(radius*2))
    z=gaussian_filter(maximum_filter(z,size),.65)
    rgb=np.array([[int(col[i:i+2],16) for i in [1,3,5]] for col in tone])
    a=np.zeros((*z.shape,4),np.uint8)
    a[:,:,:3]=rgb[0] if len(rgb)==1 else (rgb[0]+np.clip(np.expand_dims(z*.51,axis=-1),0,1)*(rgb[-1]-rgb[0]))
    a[:,:,3]=(255*(1-np.exp(-z))).astype('u1')
    out=io.BytesIO()
    Image.fromarray(a).save(out,format='PNG')
    return base64.b64encode(out.getvalue()).decode()

def image(left,top,w,h,item):
    return f'<image x="{left}" y="{top}" width="{w}" height="{h}" xlink:href="data:image/png;base64,{item}" />'

def label(x,y,s,pt=21,color=INK,weight=400,anchor='start'):
    return f'<text x="{x}" y="{y}" font-size="{pt}" fill="{color}" font-weight="{weight}" text-anchor="{anchor}">{escape(s)}</text>'

def rule(d,c='#c6cbc5',width=1,dash=False):
    phase='stroke-dasharray="4 6"' if dash else ''
    return f'<path d="{d}" fill="none" stroke="{c}" stroke-width="{width}" {phase}/>'

def make(dest):
    doc=read('data/timber.json')
    t=doc['tunnel'];g=doc['sherman']
    a=returns('LA4349')
    dx,dy=(a[:,:2]-g['origin']).T
    z=a[:,2]-g['soil']
    i=(np.hypot(dx,dy)<14.5)&(z<83.55)
    # View to grid north from the trail. Thin columns remain visible below.
    sx=196+dx[i]*8.85;sy=802-z[i]*8.85
    weight=np.clip(1.38-dy[i]*.057,.4,2.3)
    keep=z[i]>34
    back=cloud(sx[keep],sy[keep],(390,825),weight[keep],['#92a788','#183e31'],1.18)
    trunk=cloud(sx[~keep],sy[~keep],(390,825),weight[~keep]*np.clip(2.5-.27*np.hypot(dx[i][~keep],dy[i][~keep]),.15,1.35),[SOIL],2.4)
    svg=['<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" width="1920" height="1080" viewBox="0 0 1920 1080">',
         '<rect width="1920" height="1080" fill="#fff"/>',
         '<g font-family="Helvetica Neue, Helvetica, sans-serif" stroke-linejoin="round" stroke-linecap="round">',
         label(55,67,'Giant Forest',48,INK,700),
         label(1865,65,'Sequoia National Park   /   California',25,INK2,400,'end'),
         rule('M55 99 H1865 M55 987 H1865 M752 136 V951'),
         label(55,155,'General Sherman Tree',30,INK,600),
         label(812,155,'Tunnel Log',30,INK,600),
         label(1865,153,'6.77 km from the start',22,INK2,400,'end')]
    svg+=[rule('M90 190 V942 H700','#d5dad4')]
    for v in (0,20,40,60,80):
        py=942-v*8.85
        svg += [rule(f'M83 {py}h14'),label(72,py+6,str(v),16,INK2,400,'end')]
    svg += [image(91,140,390,825,back),image(91,140,390,825,trunk)]
    for v,s,sub in [(83.21,'83.2 m','Scanned height'),(39.6,'39.6 m','First large branch'),(18.3,'5.3 m across','At 18.3 m above ground')]:
        py=942-v*9.4
        if v>80:py=206
        svg += [rule(f'M{376 if v>80 else 324} {py} H451',INK2,1,True),label(468,py+7,s,25,INK,600),label(468,py+34,sub,19,INK2)]
    svg += [label(468,894,'83.8 m',23,INK,600),label(468,921,'Published height',19,INK2)]
    b=returns('LA4246')
    x=(b[:,:2]-GATE)@AXIS
    along=(b[:,:2]-GATE)@ACROSS
    z=b[:,2]-t['roadElevation']
    m=(along>-4.6)&(along<4.6)&(z<8.6)&(z>-5)
    # View from the approach. Root ball on the left. Independent scale.
    ox=1201;oy=529;k=31.4
    hx=ox-812-x[m]*k;hy=oy-172-z[m]*k
    elev=cloud(hx,hy,(1053,491),np.clip(1.8-abs(along[m])*.35,.25,1.9),
               ['#97a99f','#263e34'],1.75)
    svg += [image(812,172,1053,491,elev)]
    half=.5*k*t['width'];h=k*t['clearance']
    svg += [rule(f'M{ox-half} {oy}v{-h}h{2*half}v{h}',CORAL,3),
            rule(f'M{ox-1} {oy+4} V653 H831 V680',CORAL,1.5,True),
            label(815,717,'17 ft wide  ×  8 ft high',27,INK,600),
            label(815,754,'Park records give the clearance.',23,INK2),
            label(815,787,'The laser records the top of the log.',23,INK2),
            rule('M1690 254v-9h157v9',INK,2),label(1769,232,'5 m',17,INK,400,'middle')]
    # Axis plan, directly registered to the path. Locate the drive-around.
    from plan import survey
    from heights import sample
    sx=1435;sy=690;ww=430;hh=250;step=8.7
    xx=215+(b[:,0]-GATE[0]-3)*step
    yy=125-(b[:,1]-GATE[1])*step
    m=(b[:,3]>.35)&(b[:,3]<9.2)
    plan=cloud(xx[m],yy[m],(ww,hh),np.clip(b[m,3]*.32,.32,1.27),['#c4d2b5','#405c47'],.9)
    svg+=['<defs><clipPath id="plan"><rect x="1435" y="690" width="430" height="250"/></clipPath></defs>',
          '<g clip-path="url(#plan)"><rect x="1435" y="690" width="430" height="250" fill="#f4f3eb"/>',
          image(sx,sy,ww,hh,plan)]
    for key,dash,col in [('bypass',True,INK),('giants',False,CORAL)]:
        p=sample(survey()[key],.5)[1]-GATE
        p=p[np.linalg.norm(p,axis=1)<43]
        coords=' '.join(f'{sx+215+(x-3)*step:.1f},{sy+125-y*step:.1f}' for x,y in p)
        svg.append(rule('M'+coords,'#ffffff',6))
        svg.append(rule('M'+coords,col,3,dash))
    svg+=['</g>',rule('M815 888h52',CORAL,4),label(882,895,'Race line',20),rule('M1050 888h52',INK,3,True),
          label(1117,895,'Bypass in Explore',20),label(1864,965,'Plan  /  North up',16,INK2,400,'end'),
          label(55,1043,'High Sierra    /    Sequoia',22,INK,600),
          label(1865,1043,'USGS 3DEP airborne lidar   /   National Park Service dimensions   /   Independent scales',19,INK2,400,'end'),
          '</g></svg>']
    subprocess.run(['rsvg-convert','--unlimited','-w','3840','-o',str(dest)],input='\n'.join(svg).encode(),check=True)

if __name__=='__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('output',type=Path)
    opt=parser.parse_args()
    make(opt.output)
