"""National Trails Highway. Two separate class-17 surfaces.

The wearing surfaces, lengths, grades and skew use surveyed returns.
The timber bays, hardware and rail details are period interpretations.
Use both the original deck and a race-only lateral accommodation for the
first crossing. The abutment stations are fixed in either version.
"""
from desert_shop import *
from desert_lines import spans

BLACK='312620'
PITCH='544235'
CEDAR='835634'
ZINC='a19f98'
MORTAR='b4aa94'
ALUMINUM='c7c5b8'
GOLD='f7ae1b'

def crossing(shop,index,entry,race=False):
    x,z,ax,az,deck,fall,camber,half,skew,width,bed=entry
    width+=1.086 if race else 0.
    painter='Bristol' if not index else 'Crater'
    name=painter+'Ditch'+('Open' if race else '')
    def at(u,b=0.,lift=0.):
        a=u+skew*b
        return v(a,fall*a+camber*b+lift,b)
    def plate(m,u,b,lift,w,h,d,col,mat):
        m.box(at(u,b,lift),at(w*.5),Y*(h*.5),at(0.,d*.5),col,mat)
    def timber(m):
        length=2.*half
        # End faces are skewed in plan at Crater Ditch.
        plate(m,0.,0.,-.244,length+.14,.332,2.*width+.172,'6f6156',WOOD)
        plate(m,0.,0.,-.044,length+.446,.098,2.*width+.086,'43413d',.766)
        for side in [-1,1]:
            end=side*(half-.347)
            plate(m,end,0.,-1.965,.692,3.77,2.*width+.21,'7e7262',BASALT)
            plate(m,end,0.,-.42,.779,.237,2.*width+.324,MORTAR,ENAMEL)
            if m.detail:
                plate(m,side*(half-.133),0.,.009,.104,.009,2.*width,'473b34',ENAMEL)
                for v0 in np.arange(-width+.13,width,.39):
                    plate(m,end-.38*side,v0,-1.221,.221,1.892,.184,'6f4e31',WOOD)
            for b in [-width,width]:
                # Keep the wing walls back from the through way.
                plate(m,side*(half+.388),b,-1.172,1.973,2.182,.243,'a1927b',WOOD)
                if m.detail:
                    for corner in [-1,1]:
                        plate(m,side*(half+.376)+.582*corner,b*1.056,-1.052,.21,2.15,.24,PITCH,WOOD)
        # Weathered stringers, timber bents and caps in deep shade.
        bays=5 if index else 2
        for i,b in enumerate(np.linspace(-width+.128,width-.128,12 if m.detail else 4)):
            m.span(at(-half,b,-.553),at(half,b,-.553),.38,.197,[BLACK,PITCH,'63452e'][i%3],WOOD)
        for u in np.linspace(-half,half,bays+1)[1:-1]:
            plate(m,u,0.,-.785,.361,.293,2.*width+.124,CEDAR,WOOD)
            for b in np.linspace(.29-width,width-.29,6 if m.detail else 3):
                m.pipe(at(u,b,-4.07),at(u,b,-.824),.156,PITCH,WOOD,9 if m.close else 6)
            if m.detail:
                for sign in [-1,1]:
                    m.span(at(u+.206,sign*.92*width,-.942),at(u+.206,-sign*.88*width,-2.134),.16,.081,'725036',WOOD)
        # Low weathered guard rail with rolled lip and recessed web.
        for sg in [-1,1]:
            b=width*sg
            posts=np.linspace(-half+.2,half-.2,bays*3+1)
            plate(m,0.,b,.084,length+.32,.227,.287,'aea08e',ENAMEL)
            def guard(y,g,w,h,color):
                m.span(at(-half-.52,b+g*sg,y),at(half+.52,b+g*sg,y),w,h,color,STEEL)
            guard(.663,-.025,.227,.051,'8e8673')
            if m.detail:
                guard(.79,-.042,.062,.117,ALUMINUM)
                guard(.539,-.042,.059,.117,ZINC)
                guard(.659,-.022,.061,.084,'b5afa1')
                guard(.714,-.049,.043,.049,'655c54')
            for u in posts:
                plate(m,u,b+.059*sg,.231,.19,1.283,.178,CEDAR,WOOD)
                if m.close:
                    plate(m,u,b+.057*sg,.867,.204,.039,.193,'aea79c',STEEL)
                    for y in [.612,.721]:
                        m.pipe(at(u,b-.038*sg,y),at(u,b-.093*sg,y),.019,'655a50',STEEL,6)
            for end in [-1,1]:
                t=end*(half+.588)
                m.span(at(t,b,.519),at(t,b,.822),.12,.207,ZINC)
                # Small amber tab over a dark bolt at each end.
                if m.detail:
                    plate(m,t,b,.791,.085,.618,.103,ALUMINUM,STEEL)
                    plate(m,t+.061*end,b,1.005,.043,.166,.132,GOLD,ENAMEL)
    shop.model(name,[49,186,667],timber)
    posts=[]
    shade=[(0,0,half*.736,.407,0)]
    for b in (-width,width):
        for u in np.linspace(-half-.32,half+.32,int(np.ceil(half*2.43))+2):
            q=at(u,b)
            posts.append((q[0],q[2],.425,q[1]+.838,0))
        for u in np.linspace(-half,half,int(np.ceil(half))):
            q=at(u,b)
            shade.append((q[0],q[2],1.93,.462,0))
    shop.place(name,[x,z,deck],atan2(az,ax),posts,shade,layer=1 if race else 2 if index==0 else 0)

def build(shop):
    for i,q in enumerate(spans(shop.s)):
        crossing(shop,i,q)
        if i==0:crossing(shop,i,q,True)
