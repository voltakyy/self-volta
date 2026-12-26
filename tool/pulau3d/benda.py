import bpy, math, sys, os
from mathutils import Vector
OUT='/home/claude/aset3d/out/'
def lin(h):
    h=h.lstrip('#'); c=[int(h[i:i+2],16)/255 for i in (0,2,4)]
    return tuple(x/12.92 if x<=.04045 else ((x+.055)/1.055)**2.4 for x in c)+(1,)
def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    s=bpy.context.scene
    s.render.engine='CYCLES'; s.cycles.device='CPU'; s.cycles.samples=SAMPLES; s.cycles.use_denoising=True
    s.cycles.max_bounces=6; s.cycles.transparent_max_bounces=12
    s.render.film_transparent=True; s.render.resolution_x=s.render.resolution_y=RES
    s.view_settings.view_transform='Standard'
    s.render.image_settings.file_format='PNG'; s.render.image_settings.color_mode='RGBA'
    return s
def mat(col,rough=.42,coat=.25,metal=0,emit=0,sss=.0):
    m=bpy.data.materials.new('m'); m.use_nodes=True
    b=m.node_tree.nodes['Principled BSDF']
    b.inputs['Base Color'].default_value=lin(col); b.inputs['Roughness'].default_value=rough
    b.inputs['Metallic'].default_value=metal; b.inputs['Coat Weight'].default_value=coat; b.inputs['Coat Roughness'].default_value=.25
    if emit: b.inputs['Emission Color'].default_value=lin(col); b.inputs['Emission Strength'].default_value=emit
    return m
def fin(o,m,bev=.05,par=None,seg=5):
    if m: o.data.materials.append(m)
    if bev:
        b=o.modifiers.new('b','BEVEL'); b.width=bev; b.segments=seg; b.limit_method='ANGLE'; b.angle_limit=math.radians(40)
    for p in o.data.polygons: p.use_smooth=True
    if par: o.parent=par
    return o
def box(size,loc,m,bev=.05,rot=(0,0,0),par=None):
    bpy.ops.mesh.primitive_cube_add(size=1,location=loc,rotation=rot); o=bpy.context.object; o.scale=size
    bpy.ops.object.transform_apply(location=False,rotation=False,scale=True); return fin(o,m,bev,par)
def cyl(r,d,loc,m,bev=.04,rot=(0,0,0),par=None,v=64):
    bpy.ops.mesh.primitive_cylinder_add(radius=r,depth=d,location=loc,rotation=rot,vertices=v); return fin(bpy.context.object,m,bev,par)
def tor(R,r,loc,m,rot=(0,0,0),par=None):
    bpy.ops.mesh.primitive_torus_add(major_radius=R,minor_radius=r,location=loc,rotation=rot,major_segments=48,minor_segments=16); return fin(bpy.context.object,m,0,par)
def lathe(prof,m,loc=(0,0,0),par=None,n=72):
    vs=[];fs=[]
    for r,z in prof:
        for i in range(n):
            a=2*math.pi*i/n; vs.append((r*math.cos(a),r*math.sin(a),z))
    for k in range(len(prof)-1):
        for i in range(n):
            j=(i+1)%n; fs.append((k*n+i,k*n+j,(k+1)*n+j,(k+1)*n+i))
    me=bpy.data.meshes.new('l'); me.from_pydata(vs,[],fs); o=bpy.data.objects.new('l',me); bpy.context.collection.objects.link(o); o.location=loc
    return fin(o,m,0,par)
def tube(pts,r,m,par=None):
    cu=bpy.data.curves.new('c','CURVE'); cu.dimensions='3D'; cu.bevel_depth=r; cu.bevel_resolution=6; cu.use_fill_caps=True
    sp=cu.splines.new('POLY'); sp.points.add(len(pts)-1)
    for p,q in zip(sp.points,pts): p.co=(*q,1)
    o=bpy.data.objects.new('c',cu); bpy.context.collection.objects.link(o); cu.materials.append(m)
    if par:o.parent=par
    return o
def empty(rot=(0,0,0),loc=(0,0,0)):
    o=bpy.data.objects.new('e',None); bpy.context.collection.objects.link(o); o.rotation_euler=rot; o.location=loc; return o
def aim(o,t): o.rotation_euler=(Vector(t)-o.location).to_track_quat('-Z','Y').to_euler()
def area(loc,power,size,col,t=(0,0,.9)):
    l=bpy.data.lights.new('a','AREA'); l.energy=power; l.size=size; l.color=lin(col)[:3]
    o=bpy.data.objects.new('a',l); bpy.context.collection.objects.link(o); o.location=loc; aim(o,t); return o
def stage(s,lit,scale=2.62,cz=.96,shadow=True,cool=False):
    c=bpy.data.cameras.new('c'); c.type='ORTHO'; c.ortho_scale=scale
    o=bpy.data.objects.new('c',c); bpy.context.collection.objects.link(o); o.location=(0,-10,cz+2.5); aim(o,(0,0,cz)); s.camera=o
    w=bpy.data.worlds.new('w'); w.use_nodes=True; s.world=w; bg=w.node_tree.nodes['Background']
    if lit:
        bg.inputs[0].default_value=lin('#F1FBFF' if cool else '#FFF6E6'); bg.inputs[1].default_value=.62
        area((-3.2,-4.5,5.2),330,3.2,'#FFFFFF' if cool else '#FFF6E2'); area((3.8,-4,2.0),70,3,'#CFE8EA')
        area((2.6,3.6,4.0),420,2.2,'#FFCB62'); area((-3.4,3,2.2),60 if cool else 190,2,'#FFCB62')
    else:
        bg.inputs[0].default_value=lin('#B9D2DE'); bg.inputs[1].default_value=.5
        area((-3.2,-4.5,5.2),215,3.2,'#EAF4FF'); area((3.8,-4,2.0),40,3,'#8FC0CC')
        area((2.6,3.6,4.0),260,2.2,'#BFE6EE'); area((-3.4,3,2.2),110,2,'#8FC0CC')
    if shadow:
        bpy.ops.mesh.primitive_plane_add(size=12); bpy.context.object.is_shadow_catcher=True
def shoot(s,name): s.render.filepath=OUT+name+'.png'; bpy.ops.render.render(write_still=True); print('ok',name,flush=True)

INK='#1B2B49'
def jadwal(lit,n):
    s=reset(); stage(s,lit); r=empty((0,0,math.radians(-22)))
    p=empty((math.radians(-13),0,0)); p.parent=r
    white=mat('#FBF7EF',.5); red=mat('#DE6A4A'); teal=mat('#0F9A92',.35); pale=mat('#CBD9DC',.6,.05); ink=mat(INK)
    # papan sandaran, tumpukan halaman, kepala merah
    box((1.86,.10,1.66),(0,.12,.92),ink,.09,par=p)
    for i in range(3): box((1.74,.045,1.52),(0,.045-.05*i,.90-.012*i),white,.05,par=p)
    box((1.74,.09,.40),(0,-.10,1.50),red,.05,par=p)
    for x in (-.52,.52):
        tor(.15,.036,(x,-.02,1.74),mat('#E9EEF0',.25,.6,.3),(0,math.pi/2,0),p); cyl(.062,.03,(x,-.145,1.60),ink,.01,(math.pi/2,0,0),p)
    k=0
    for row in range(3):
        for c in range(4):
            box((.30,.07,.24),(-.585+.39*c,-.10,1.11-.33*row),teal if k<n else pale,.05,par=p); k+=1
    if n==12:
        g=empty((0,0,0),(.62,-.30,.42)); g.parent=p
        cyl(.40,.14,(0,0,0),mat('#F0B93F',.32,.5),.06,(math.pi/2,0,0),g)
        tube([(-.17,-.10,.0),(-.05,-.10,-.13),(.19,-.10,.15)],.058,mat('#FFFFFF',.4),g)
    box((1.5,.75,.09),(0,.30,.05),ink,.04,par=r)
    shoot(s,f'jadwal_{n//4}{"_on" if lit else ""}')

def glassmat():
    m=bpy.data.materials.new('g'); m.use_nodes=True; t=m.node_tree; N=t.nodes; N.clear()
    o=N.new('ShaderNodeOutputMaterial'); mix=N.new('ShaderNodeMixShader'); tr=N.new('ShaderNodeBsdfTransparent'); gl=N.new('ShaderNodeBsdfPrincipled'); lw=N.new('ShaderNodeLayerWeight'); mr=N.new('ShaderNodeMapRange')
    tr.inputs[0].default_value=lin('#F6FCFD'); gl.inputs['Base Color'].default_value=lin('#E4F4F7'); gl.inputs['Roughness'].default_value=.08
    lw.inputs[0].default_value=.42; mr.inputs['To Min'].default_value=.03; mr.inputs['To Max'].default_value=.85
    t.links.new(lw.outputs['Facing'],mr.inputs['Value']); t.links.new(mr.outputs[0],mix.inputs[0]); t.links.new(tr.outputs[0],mix.inputs[1]); t.links.new(gl.outputs[0],mix.inputs[2]); t.links.new(mix.outputs[0],o.inputs[0])
    return m
def air(lit,lv):
    s=reset(); stage(s,lit,cool=True); H=1.86; R=lambda z:.50+.17*z/H
    g=glassmat()
    lathe([(0,.0),(.44,.0),(.49,.03),(R(.1),.10)]+[(R(z),z) for z in [H*i/10 for i in range(1,11)]]+[(R(H)-.02,H+.03),(R(H)-.06,H)]+[(R(z)-.07,z) for z in [H*i/10 for i in range(10,0,-1)]]+[(.40,.16),(0,.16)],g)
    lathe([(0,.0),(.44,.0),(.485,.03),(.49,.10),(.42,.155),(0,.155)],mat('#BFE0E6',.15,.8))
    tor(R(H)-.035,.036,(0,0,H+.01),mat('#F2FBFC',.12,.9))
    if lv>0:
        top=.18+(H-.34)*lv; q=mat('#0F7FB0',.12,.6,0,.30); u=mat('#6FC9E0',.08,.9,0,.15)
        lathe([(0,.17)]+[(R(z)-.085,z) for z in [.17+(top-.17)*i/8 for i in range(9)]],q)
        lathe([(R(top)-.085,top),(.0,top+.004)],u); tor(R(top)-.105,.022,(0,0,top),mat('#BDEAF2',.1,.9))
        import random; random.seed(4)
        for i in range(7):
            z=.3+random.random()*max(.05,top-.45); a=random.uniform(-2.4,-.7)
            if z<top-.1:
                bpy.ops.mesh.primitive_uv_sphere_add(radius=random.uniform(.025,.05),location=(math.cos(a)*(R(z)-.08),math.sin(a)*(R(z)-.08),z)); fin(bpy.context.object,mat('#CFF1F6',.1,.9),0)
    # kilap memanjang
    for a,w in ((-2.25,.05),(-2.02,.022)):
        tube([(math.cos(a)*(R(z)+.004),math.sin(a)*(R(z)+.004),z) for z in [H*(.26+.05*i) for i in range(12)]],w*.55,mat('#FFFFFF',.3,0,0,.5))
    shoot(s,f'air_{round(lv*10)}{"_on" if lit else ""}')

def latihan(lit):
    s=reset(); stage(s,lit); r=empty((0,0,math.radians(-33)),(0,.0,.69)); r.scale=(1.13,)*3
    ink=mat('#24365A',.38,.4); red=mat('#DE6A4A',.36,.35); st=mat('#DCE5E8',.22,.6,.55)
    rot=(0,math.pi/2,0)
    cyl(.125,1.0,(0,0,0),st,.02,rot,r)
    for i in range(-5,6): tor(.128,.017,(i*.07,0,0),mat('#9FB1B8',.35,.3,.4),rot,r)
    for sgn in (-1,1):
        cyl(.60,.26,(sgn*.56,0,0),ink,.09,rot,r); cyl(.47,.22,(sgn*.80,0,0),red,.08,rot,r)
        cyl(.22,.10,(sgn*.95,0,0),st,.03,rot,r); cyl(.11,.06,(sgn*1.01,0,0),ink,.02,rot,r)
        tor(.43,.02,(sgn*.693,0,0),mat('#4A6190',.35,.4),rot,r)
    shoot(s,'latihan'+('_on' if lit else ''))

def fokus(lit):
    s=reset(); stage(s,lit); r=empty((0,0,math.radians(-20)))
    cream=mat('#F6EBD6',.6,.05); 
    def book(z,w,d,h,col,turn):
        b=empty((0,0,math.radians(turn)),(0,0,z)); b.parent=r; c=mat(col,.42,.3)
        box((w,d,.055),(0,0,.03),c,.025,par=b); box((w,d,.055),(0,0,h-.03),c,.025,par=b)
        box((.07,d,h),(-w/2+.02,0,h/2),c,.03,par=b); box((w-.10,d-.10,h-.09),(.02,0,h/2),cream,.012,par=b)
        for k in range(3): box((w-.12,.004,.008),(.02,-(d-.10)/2-.001,h*(.3+.2*k)),mat('#D9C7A4',.7,0),0,par=b)
        return b
    book(0,1.72,1.06,.32,'#0F8F88',4); b=book(.32,1.50,.96,.28,'#E3A93A',-7)
    box((.16,.03,.34),(.38,-.49,-.02),mat('#DE6A4A'),.008,par=b)
    w=empty((math.radians(-9),0,0),(0.02,.02,1.22)); w.parent=r
    red=mat('#DE6A4A',.34,.45); ink=mat(INK); st=mat('#E6ECEE',.2,.6,.5)
    q=(math.pi/2,0,0)
    cyl(.60,.26,(0,0,0),red,.09,q,w); tor(.505,.045,(0,-.125,0),st,q,w); cyl(.485,.05,(0,-.125,0),mat('#FFFDF7',.4),.01,q,w)
    cyl(.10,.16,(0,0,.67),st,.02,(0,0,0),w); cyl(.16,.13,(0,0,.80),red,.05,(0,0,0),w)
    for a in (.72,-.72): cyl(.075,.16,(math.sin(a)*.66,0,math.cos(a)*.66),st,.025,(0,a,0),w)
    # sektor waktu yang sudah berjalan
    n=24; vs=[(0,-.158,0)]+[(math.sin(x)*.36,-.158,math.cos(x)*.36) for x in [i/n*math.radians(105) for i in range(n+1)]]
    me=bpy.data.meshes.new('p'); me.from_pydata(vs,[],[(0,i+1,i+2) for i in range(n)]); o=bpy.data.objects.new('p',me); bpy.context.collection.objects.link(o); fin(o,mat('#8FD0C8',.5),0,w)
    for i in range(12):
        a=i*math.pi/6; L=.07 if i%3==0 else .035; box((.028,.02,L),(math.sin(a)*(.43-L/2),-.158,math.cos(a)*(.43-L/2)),ink,.004,(0,a,0),w)
    tube([(0,-.185,0),(0,-.185,.31)],.028,ink,w); tube([(0,-.185,0),(.225*math.sin(math.radians(105))/.95,-.185,.225*math.cos(math.radians(105)))],.032,ink,w)
    cyl(.055,.05,(0,-.185,0),red,.015,q,w)
    shoot(s,'fokus'+('_on' if lit else ''))

def uang(lit):
    s=reset(); stage(s,lit); r=empty((0,0,math.radians(-20))); p=empty((math.radians(-8),0,0)); p.parent=r
    lea=mat('#A9552F',.5,.2); dark=mat('#7C3A1D',.55,.12); gold=mat('#F0B53A',.26,.6,.35); ed=mat('#C98B22',.3,.4,.4)
    # uang kertas menyembul
    for i,(x,z,t,c) in enumerate([(.10,1.30,8,'#4E9A68'),(-.10,1.20,-3,'#6CB583')]):
        n=empty((0,math.radians(t),0),(x,.05-.07*i,z)); n.parent=p
        box((1.42,.035,.86),(0,0,0),mat(c,.6,.05),.012,par=n); box((1.28,.01,.72),(0,-.018,0),mat('#DDF0DD',.6,0),.01,par=n); box((1.22,.012,.66),(0,-.020,0),mat(c,.6,.05),.01,par=n)
        cyl(.21,.014,(0,-.024,.10),mat('#DDF0DD',.6,0),.003,(math.pi/2,0,0),n)
        for sx in (-.46,.46): cyl(.07,.014,(sx,-.024,.20),mat('#DDF0DD',.6,0),.003,(math.pi/2,0,0),n)
    box((1.86,.16,1.22),(0,.14,.66),dark,.14,par=p)
    box((1.86,.20,1.10),(0,-.10,.60),lea,.14,par=p)
    # jahitan
    def dash(a,b,k):
        for i in range(k):
            t0=(i+.2)/k; t1=(i+.75)/k; q=lambda t:tuple(a[j]+(b[j]-a[j])*t for j in range(3)); tube([q(t0),q(t1)],.012,mat('#E8B98A',.6,0),p)
    dash((-.80,-.205,1.04),(.80,-.205,1.04),15); dash((-.80,-.205,.16),(.80,-.205,.16),15); dash((-.82,-.205,.20),(-.82,-.205,1.0),8)
    box((.62,.13,.36),(.70,-.20,.62),dark,.11,par=p); cyl(.10,.06,(.55,-.28,.62),gold,.025,(math.pi/2,0,0),p)
    def coin(loc,R,rot):
        c=empty(rot,loc); c.parent=r; q=(math.pi/2,0,0)
        cyl(R,.12,(0,0,0),gold,.035,q,c); tor(R*.80,.022,(0,-.062,0),ed,q,c)
        for a,b in (((-R*.30,-.066,R*.34),(-R*.30,-.066,-R*.34)),((-R*.30,-.066,R*.34),(R*.05,-.066,R*.34)),((-R*.30,-.066,.0),(R*.05,-.066,.0)),((R*.05,-.066,R*.34),(R*.17,-.066,R*.25)),((R*.17,-.066,R*.25),(R*.17,-.066,R*.09)),((R*.17,-.066,R*.09),(R*.05,-.066,0)),((-.02,-.066,0),(R*.16,-.066,-R*.34)),((R*.30,-.066,R*.10),(R*.30,-.066,-R*.52))): tube([a,b],.022,ed,c)
        tor(R*.18,.022,(R*.42,-.066,-R*.12),ed,q,c)
    coin((-.62,-.52,.40),.40,(math.radians(-14),0,math.radians(6)))
    shoot(s,'uang'+('_on' if lit else ''))
def bola(loc,r,m,sq=1):
    bpy.ops.mesh.primitive_uv_sphere_add(radius=r,location=loc,segments=48,ring_count=32); o=bpy.context.object; o.scale=(1,1,sq); return fin(o,m,0)
def bukit():
    # 1 satuan = 100 px rancangan; kanvas 390 x 264, pusat dunia di tengahnya.
    import random; random.seed(11)
    s=reset(); s.render.resolution_x=1170; s.render.resolution_y=792
    stage(s,False,3.9,0,False); s.camera.location=(0,-10,1.6); aim(s.camera,(0,0,0))
    # y rancangan (200..464) -> z = (332-y)/100
    g=mat('#79C98C',.85,0)
    b=bola((0,0,-1.22),1,g); b.scale=(1.97,1.25,1.34)
    d=[mat(c,.9,0) for c in ('#3A936C','#4BA877','#69BE86')]
    def rumpun(x,z,k,n,y=.95):
        for i in range(n):
            a=random.uniform(-1,1); rr=k*random.uniform(.55,.9)*(1-.35*abs(a))
            bola((x+a*k*1.5,y+random.uniform(-.12,.12),z+rr*.45),rr,d[i%3])
    rumpun(-1.66,-.74,.30,9,.3); rumpun(1.66,-.74,.30,9,.3); rumpun(-1.30,-.50,.19,6,.3); rumpun(1.28,-.50,.20,6,.3)
    rumpun(-.88,-.30,.13,5,.2); rumpun(.86,-.30,.13,5,.2)
    # bunga dan batu kecil di lereng depan
    for i in range(26):
        x=random.uniform(-1.6,1.6); y=-random.uniform(.55,1.0); q=1-(x/1.97)**2-(y/1.25)**2
        if q<=0: continue
        z=-1.22+1.34*math.sqrt(q)
        bola((x,y,z+.005),random.choice((.018,.022,.028)),mat(random.choice(('#F0D79A','#FBF7EF','#DE6A4A')),.6),.7)
    shoot(s,'bukit')
def awan():
    import random; random.seed(5)
    s=reset(); s.render.resolution_x=480; s.render.resolution_y=240
    stage(s,False,2.4,0,False); s.camera.location=(0,-10,1.0); aim(s.camera,(0,0,0))
    m=mat('#E9F3F5',.95,0)
    for x,z,r in ((-.72,-.18,.24),(-.42,.0,.33),(-.02,.13,.42),(.40,.02,.34),(.72,-.17,.25),(.12,-.2,.30),(-.25,-.2,.28)): bola((x,random.uniform(-.1,.1),z),r,m)
    shoot(s,'awan')
if __name__=='__main__':
    RES=int(os.environ.get('RES','360')); SAMPLES=int(os.environ.get('SPP','48'))
    a=sys.argv[1:]
    if a[0]=='alam': bukit(); awan()
    elif a[0]=='uji2': air(True,1); air(False,.4); latihan(False); latihan(True); uang(True)
    elif a[0]=='uji': jadwal(False,4); jadwal(True,12); air(False,.5); air(True,1); latihan(False); latihan(True); fokus(False); fokus(True); uang(False); uang(True)
    else:
        for n in (0,4,8,12): jadwal(False,n)
        jadwal(True,12)
        for i in range(11): air(False,i/10)
        air(True,1)
        for f in (latihan,fokus,uang): f(False); f(True)
