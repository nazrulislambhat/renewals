"""TickPocket mark. A pocket with the tick cut out of it; where the tick leaves
the pocket it turns solid red. One colour is enough to draw it."""
import pathlib
import pathops, uharfbuzz as hb
HERE=pathlib.Path(__file__).parent
from pathops import Path, PathVerb, LineCap, LineJoin
K=.5523
def rounded(pts):
    """polygon [(x,y,r)] with circularly rounded corners"""
    import math
    p=Path();n=len(pts);first=True
    for i in range(n):
        x,y,r=pts[i];ax,ay,_=pts[i-1];bx,by,_=pts[(i+1)%n]
        da=math.hypot(ax-x,ay-y);db=math.hypot(bx-x,by-y)
        ua=((ax-x)/da,(ay-y)/da);ub=((bx-x)/db,(by-y)/db)
        ang=math.acos(max(-1,min(1,ua[0]*ub[0]+ua[1]*ub[1])));t=r/math.tan(ang/2)
        s=(x+ua[0]*t,y+ua[1]*t);e=(x+ub[0]*t,y+ub[1]*t)
        k=4/3*math.tan((math.pi-ang)/4)*r
        c1=(s[0]-ua[0]*k,s[1]-ua[1]*k);c2=(e[0]-ub[0]*k,e[1]-ub[1]*k)
        (p.moveTo if first else p.lineTo)(*s);first=False
        p.cubicTo(*c1,*c2,*e)
    p.close();return p
def line(pts,w,cap=LineCap.ROUND_CAP):
    p=Path();p.moveTo(*pts[0]);[p.lineTo(*q) for q in pts[1:]]
    p.stroke(w,cap,LineJoin.ROUND_JOIN,4);p.convertConicsToQuads();p.simplify();return p
TOP=32
POCKET=[(12,TOP,5),(76,TOP,5),(76,76,9),(44,95,9),(12,76,9)]
TICK=[(27.5,57),(40.5,70),(82,13)];W=11.5
pocket=rounded(POCKET);tick=line(TICK,W)
above=Path();above.moveTo(-50,-50);above.lineTo(150,-50);above.lineTo(150,TOP);above.lineTo(-50,TOP);above.close()
body=pathops.op(pocket,tick,pathops.PathOp.DIFFERENCE)
tail=pathops.op(tick,above,pathops.PathOp.INTERSECTION)
inner=pathops.op(tick,above,pathops.PathOp.DIFFERENCE)
mark=pathops.op(body,tail,pathops.PathOp.UNION)
def d(p,s=1,dx=0,dy=0):
    """SVG path data. pathops merges quads TrueType-style, so split them again."""
    o=[];P=lambda q:f'{q[0]*s+dx:.2f},{q[1]*s+dy:.2f}'
    for v,pts in p.segments:
        if v=='moveTo':o.append('M'+P(pts[0]))
        elif v=='lineTo':o.append('L'+P(pts[0]))
        elif v=='curveTo':o.append('C'+' '.join(map(P,pts)))
        elif v=='qCurveTo':
            off,end=pts[:-1],pts[-1]
            for i,c in enumerate(off):
                e=end if i==len(off)-1 else ((c[0]+off[i+1][0])/2,(c[1]+off[i+1][1])/2)
                o.append('Q'+P(c)+' '+P(e))
        elif v=='closePath':o.append('Z')
    return ''.join(o)
_f={}
def text(s,font,size,track=0):
    """(svg path at baseline 0, advance width)"""
    if font not in _f:
        b=hb.Blob.from_file_path(HERE.parents[1]/f'assets/fonts/InstrumentSans-{font}.ttf');_f[font]=hb.Font(hb.Face(b))
    F=_f[font];u=F.face.upem;k=size/u;B=hb.Buffer();B.add_str(s);B.guess_segment_properties();hb.shape(F,B,{'kern':True})
    x=0;o=[]
    for i,q in zip(B.glyph_infos,B.glyph_positions):
        c=[]
        class P:pass
        fn=hb.DrawFuncs();X=x
        t=lambda a,b:f'{X+(a+q.x_offset)*k:.2f},{-(b+q.y_offset)*k:.2f}'
        fn.set_move_to_func(lambda a,b,_:c.append('M'+t(a,b)));fn.set_line_to_func(lambda a,b,_:c.append('L'+t(a,b)))
        fn.set_quadratic_to_func(lambda a,b,e,f,_:c.append('Q'+t(a,b)+' '+t(e,f)));fn.set_cubic_to_func(lambda a,b,e,f,g,h,_:c.append('C'+t(a,b)+' '+t(e,f)+' '+t(g,h)));fn.set_close_path_func(lambda _:c.append('Z'))
        F.draw_glyph(i.codepoint,fn,None);o+=c;x+=q.x_advance*k+track*size
    return ''.join(o),x-track*size
