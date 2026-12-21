"""Volcanic cinders, dry wash talus and small spring studies.
Lengths in metres. Each species and stone has persistent details across
its LODs. The profile and chisel plane survive even at the last level.
"""
from dry_kit import *
from scipy.spatial import ConvexHull
from ridgeline import vertex_normals

def geode(m,spec,lod,seed,offset,scale):
    # Elongated cores with shallow shear planes. Scatter smaller shards
    # along one or both edges where the basalt has broken on cooling.
    r=random.Random(12681+4751*seed)
    basalt=spec=='AMBO'
    oxide=['403739','453d44','443638','654035','474042','513d3e','382f35','645052']
    debris=['a57964','b8846e','916859','ceaa7e','78534c','a98682','725d5b','c08e67']
    dye=rgb((oxide if basalt else debris)[seed%8])
    sx=r.uniform(-.15,.23);sz=r.uniform(-.18,.26)
    bend=r.uniform(.63,.94) if basalt else r.uniform(.72,1.21)
    roll=r.uniform(-.28,.24)
    n=[112,54,26,13][lod]
    shell=[(0.,-.53,0.),(-.47,-.15,-.17),(.46,-.19,.13),(.04,.534,.026),(-.04,-.02,.457),(.11,.08,-.428)]
    while len(shell)<n:
        q=norm(np.array([r.gauss(0,1)for _ in range(3)]))
        q=.53*np.sign(q)*abs(q)**bend
        q*=r.uniform(.816,1.069)
        shell.append(q)
    v=np.array(shell)
    v[:,1]=np.minimum(v[:,1],.372+sx*v[:,0]+sz*v[:,2])
    v[:,1]=np.minimum(v[:,1],.534+roll*.84-.146*v[:,0]-.34*v[:,2])
    v[:,0]=np.minimum(v[:,0],.436-.12*v[:,1]+.087*v[:,2])
    v[:,0]+=roll*v[:,1]
    v[:,2]+=.238*v[:,0]
    f=ConvexHull(v).simplices.copy()
    # Fracture across the top. Do it after the hull so the inward faces
    # aren't lost to the convex fit. Use a different fracture per stone.
    x,y,z=v.T
    y-=np.exp(-np.abs(z+x*roll-.12)*27.)*np.maximum(0.,y+.04)*.31
    x+=np.sin(z*19.64+x*17.23-seed)*np.sin(y*17)*(.044 if basalt else .027)
    v[:]=v*scale+offset
    c=np.array(offset)
    a,b,t=v[f.T]
    rev=(np.cross(b-a,t-a)*(a-c)).sum(axis=1)<0
    f[rev]=f[rev,::-1]
    a,b,t=v[f.T]
    normals=np.cross(b-a,t-a)
    normals/=np.maximum(1.e-7,np.linalg.norm(normals,axis=1)[:,None])
    smoothed=np.zeros_like(v)
    for i in range(3):np.add.at(smoothed,f[:,i],normals)
    smoothed/=np.maximum(1.e-7,np.linalg.norm(smoothed,axis=1)[:,None])
    for tri,normal in zip(f,normals):
        k=len(m.p)
        facecolor=dye*r.uniform(.837,1.167)
        for j in tri:
            w=norm(.67*normal+.33*smoothed[j])
            p=v[j]
            hue=facecolor*(.966+.489*(p[1]-offset[1])/scale[1])
            m.point(p,w,hue,.14,(p[0],p[2]))
        m.f.append((k,k+1,k+2))

def clast(spec,seed,lod):
    m=Model()
    geode(m,spec,lod,seed,O,[1.,1.33,.98])
    if seed%3!=2 and lod<3:
        geode(m,spec,min(lod+1,3),seed+7,X*.319-Y*.134+Z*.279,[.526,.82,.62])
    if seed%4==1 and lod<2:
        geode(m,spec,min(lod+2,3),seed+13,-X*.457-Y*.107+Z*.127,[.417,.721,.39])
    return m.output()

def gravel(spec,seed,lod):
    m=Model();r=random.Random(573235+seed)
    colors={'AMBO':['483a38','564449','70463d','493736','5f4841','d3a789'],
            'ARTD':['ac7358','e2c399','966253','936d6c','6a4841','836753'],
            'KELS':['be9365','dab689','cca973','eec593','785947','c8905b']}[spec]
    for i in range([13,6,3][lod]):
        d=face(i*2.3994)
        u=face(i*2.3994+pi/2)
        o=d*r.uniform(.0,.356)-Y*.008
        a=r.uniform(.018,.076)
        b=a*r.uniform(.364,.92)
        dye=rgb(colors[(i+seed)%len(colors)])
        verts=[o-d*a,o+u*b,o+d*a*.83+u*.27*b,o-u*b*.94]
        tip=o+Y*b*.93+d*.21*a
        k=len(m.p)
        for q in verts:m.point(q,norm(q-o+Y*b*.33),dye*.747,.427,(0,0))
        m.point(tip,Y,dye*1.24,.427,(.48,.69))
        for j in range(4):m.f.append((k+4,k+j,k+(j-1)%4))
    return m.output()

def larrea(seed,lod):
    """Long woody fans, pairs of small leaves and yellow buttons."""
    m=Model();r=random.Random(26971*seed+141)
    bark=rgb('88633d')
    yell=rgb('ffdc5b')
    foliage=rgb(['827937','88923b','a69d47','9d9042'][seed])
    count=[14,10,6,4][lod]
    for j in range(count):
        angle=seed*.37+j*2.4
        a,w=face(angle),face(angle+1.57)
        ext=.129+.712*((j*5+seed)%14)/14
        h=.933+r.uniform(-.157,.139)-ext*.57
        root=a*.046-Y*.071
        mid=a*ext*.49+Y*h*.46
        neck=a*ext*.59+Y*h*.71
        tip=a*ext*.82+Y*h
        if lod==0:
            m.tube([root,mid,neck,tip],[.019,.013,.007,.004],bark,.107,5)
        else:stem(m,root,neck,.036,bark*.71)
        for side in [-1,1] if lod<2 else [1]:
            twig=neck+w*side*.16+a*.08
            if lod<2:stem(m,mid,twig,.008,bark)
            reach=[.143,.189,.322,.461][lod]
            card(m,twig-Y*.058,norm(w+a*.43*side)*reach,
                (Y*.292+side*w*.06+a*.12)*(1.+lod*.22),foliage*(.851+.273*(j%3)/2.),side*.33,seed%2)
            if lod==0:
                stem(m,twig,twig+Y*.213+w*.019*side,.005,bark)
                for m0 in range(5):
                    at=twig+Y*(.051+.035*m0)
                    m.plate(at,w*.014+a*.003,Y*.036+w*(m0%2-.5)*.041,foliage*1.2,.63)
                if (j+side+seed)%4==0:m.oval(twig+Y*.224+w*.019*side,[.019,.021,.019],yell,.569,sides=5,segments=3)
        if lod<2:card(m,neck,a*.19,Y*.31,foliage,.07,4)
    return m.output()

def skeleton(seed,lod):
    """Pale grey, densely forked dry crowns under the taller yellow-green
    sprays. Feathered tips leave the structure of the twig visible."""
    m=Model();rng=random.Random(31713+seed*9734)
    twig=rgb(['916739','805e3a','997251','947647'][seed])
    mist=rgb(['bfae84','999777','949768','c0aa81'][seed])
    for j in range([16,10,5,3][lod]):
        across=face(2.401*j+seed)
        wing=cross(across,Y)
        r=.34+.39*((j*3+seed)%8)/7
        h=.43-.334*r+rng.uniform(-.043,.065)
        ankle=across*.134+Y*.03
        fork=across*(.51*r)+Y*h*.76
        peak=across*r+Y*h
        if not lod:
            m.tube([-Y*.16,ankle,fork,peak],[.024,.019,.012,.004],twig,.127,4)
        elif lod<3:stem(m,-Y*.12,peak,.019,twig)
        else:stem(m,-Y*.085,fork,.044,twig)
        color=mist*rng.uniform(.799,1.126)
        for v0 in [-1,1] if lod<2 else [1]:
            apex=peak+wing*(v0*.143)+Y*(.172+.066*sin(j+seed))
            if lod<2:stem(m,fork,apex,.009,twig*.81)
            base=(fork+peak)*.5 if lod<2 else fork
            span=[.177,.254,.396,.509][lod]
            card(m,base,norm(wing*v0+across*.58)*span,
                     Y*(.237+.067*lod)+across*.134+wing*v0*.093,color,.21,4)
            if lod==0:
                for l in range(3):
                    leaf=peak+(apex-peak)*(.26+l*.261)
                    d=norm(across*(.48-l*.43)+wing*v0*.163+Y*.824)
                    stem(m,fork+(apex-fork)*(.28+.14*l),leaf,.004,twig)
                    m.plate(leaf,wing*.01,d*.036,color*.89,.677)
                    m.plate(leaf+d*.061,across*.017,(Y+wing*.623)*.051,mist*.97,.677)
    return m.output()

def meadow(seed,lod):
    """Flowers are a spring interpretation, concentrated in sand pockets."""
    m=Model()
    r=random.Random(3451*seed+63)
    main=rgb(['ffcd31','cf69a4','fff9df'][seed])
    corolla=rgb(['a65315','ffe3b4','fdd662'][seed])
    leaves=rgb(['7f9735','76935a','94a55c'][seed])
    for j in range([11,7,4][lod]):
        a=face(j*2.4);w=cross(a,Y)
        o=a*r.uniform(0,.274)
        h=r.uniform(.168,.353) if seed==0 else r.uniform(.125,.267)
        tip=o+a*.064+Y*h
        stem(m,o-Y*.017,tip,.004+lod*.0023,leaves)
        blade(m,o-Y*.02,w,.017+lod*.02,h*.721,.121,leaves)
        if not lod:blade(m,o-Y*.02,-w,.013,h*.521,.116,leaves*.76)
        n=norm(Y*.85+a*r.uniform(.22,1.45))
        b=cross(w,n)
        size=[.041,.034,.052][seed]*(1.+.29*lod)
        if lod==0:
            count=[11,5,4][seed]
            for k in range(count):
                phi=k*2*pi/count
                d=w*cos(phi)+b*sin(phi)
                v=cross(n,d)
                length=d*size
                side=v*size*(.193 if seed==0 else .413)
                lift=n*(.26 if seed==0 else .42)*size
                m.quad([tip,tip+length*.74+side+lift,tip+length+lift,tip+length*.74-side+lift],n,main,.58)
            m.oval(tip+n*.009,[.013,.011,.013],corolla,.53,sides=6,segments=4)
        else:
            m.plate(tip,w*.76*size,b*.83*size,main,.487)
            if lod==1:m.plate(tip+n*.003,w*.27*size,b*.29*size,corolla,.487)
    return m.output()

def roadside(kit,code):
    kit.family('scree',41,lambda s,l:gravel(code,s,l),4,[12,27,53])
    if code!='KELS':
        kit.family('clast',58,lambda s,l:clast(code,s,l),8,[21,71,173,404])
    if code!='ARTD':
        kit.family('scrub',35,skeleton,4,[12,35,84,161])
        kit.family('tuft',35,grasses,3,[13,34,81])
        kit.family('leaf',35,sprig,4,[16,54,112,225])
        kit.family('larrea',35,larrea,4,[13,37,97,255])
        kit.family('flower',35,meadow,3,[11,22,52])
