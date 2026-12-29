// М'язи поверх тіла: кожен — смуга волокон між двома кривими, спроєктована на поверхню.
import{add,sub,mul,dot,cross,len,norm,lerp,clamp}from'./rig.js';
const perp=(v,n)=>sub(v,mul(n,dot(v,n))),ss=(a,b,x)=>{x=clamp((x-a)/(b-a),0,1);return x*x*(3-2*x)};
const noise=(()=>{const h=(x,y,z)=>{let n=Math.sin(x*127.1+y*311.7+z*74.7)*43758.5453;return n-Math.floor(n)};return(x,y,z)=>{const X=Math.floor(x),Y=Math.floor(y),Z=Math.floor(z),f=t=>t*t*(3-2*t),u=f(x-X),v=f(y-Y),w=f(z-Z);let r=0;for(let i=0;i<8;i++){const a=i&1,b=i>>1&1,c=i>>2;r+=h(X+a,Y+b,Z+c)*(a?u:1-u)*(b?v:1-v)*(c?w:1-w)}return r}})();
export function define(rig){
  const V=[],N=[];rig.rest();const used=new Set(rig.verts.filter(v=>v.uv[0]>-1).map(v=>v.i));
  for(const i of used){V.push([rig.pos[i*3],rig.pos[i*3+1],rig.pos[i*3+2]]);N.push([rig.nrm[i*3],rig.nrm[i*3+1],rig.nrm[i*3+2]])}
  // Точка поверхні вздовж променя.
  const ray=(o,d,reach=.32)=>{d=norm(d);let W=0,p=[0,0,0];const c=[];for(let i=0;i<V.length;i++){const v=sub(V[i],o),t=dot(v,d);if(t<0||t>reach)continue;const e=len(sub(v,mul(d,t)));if(e<.03&&dot(N[i],d)>.1)c.push([e,t,i])}
    if(!c.length)return add(o,mul(d,.05));let k=0;for(const[e,t]of c){const w=Math.exp(-e*e/.00009);W+=w;k+=w*t}return add(o,mul(d,k/W))};
  const F=(x,y)=>ray([x,y,-.02],[0,0,1]),K=(x,y)=>ray([x,y,-.02],[0,0,-1]);
  const R=(y,a)=>{a*=Math.PI/180;return ray([0,y,-.02],[Math.sin(a),0,Math.cos(a)])};
  const s=rig.side.L,seg={A:[s.sh,s.el,[0,.15,1],[1,1,0]],U:[s.el,s.wr,s.n,s.th],T:[s.hp,s.k,[0,0,1],[1,0,0]],S:[s.k,s.an,[0,0,1],[1,0,0]]};
  const G=(n,t,a)=>{const[p,q,f,l]=seg[n],u=norm(sub(q,p)),x=norm(perp(f,u));let y=norm(perp(l,u));y=norm(sub(y,mul(x,dot(y,x))));a*=Math.PI/180;return ray(add(p,mul(sub(q,p),t)),add(mul(x,Math.cos(a)),mul(y,Math.sin(a))),n==='T'?.2:.12)};
  const g=(n,t,a,b)=>[0,.25,.5,.75,1].map(k=>G(n,t,a+(b-a)*k)),r=(y,a,b)=>[0,.25,.5,.75,1].map(k=>R(y,a+(b-a)*k));
  const S=(x,y,z)=>[x,y,z];
  const list=[
  // назва, група, шар, криві від початку до кінця
  ['pecs','Груди',2,[[F(.2,1.352),F(.192,1.318)],[F(.13,1.385),F(.11,1.34),F(.12,1.29),F(.14,1.262)],[F(.012,1.402),F(.012,1.33),F(.016,1.262),F(.07,1.238),F(.128,1.243)]]],
  ['pecu','Груди',2,[[F(.206,1.375),F(.2,1.355)],[F(.15,1.412),F(.13,1.388)],[F(.098,1.432),F(.012,1.408)]]],
  ['df','Передні дельти',4,[[G('A',.52,78),G('A',.52,62)],[G('A',.2,62),G('A',.16,12)],[S(.185,1.452,.045),F(.112,1.436)]]],
  ['dm','Плечі',4,[[G('A',.54,96),G('A',.54,80)],[G('A',.22,108),G('A',.2,64)],[S(.196,1.462,-.03),S(.186,1.456,.04)]]],
  ['dr','Задні дельти',5,[[G('A',.5,96),G('A',.44,118)],[G('A',.22,104),G('A',.2,150)],[S(.19,1.45,-.035),K(.15,1.4)],[K(.15,1.428),K(.115,1.4)]]],
  ['bi','Біцепс',3,[g('A',.2,-28,28),g('A',.62,-62,52),g('A',.86,-40,34),g('A',1.03,-12,14)]],
  ['br','Біцепс',2,[g('A',.52,54,80),g('A',.75,46,84),g('A',.98,30,60)]],
  ['tl','Трицепс',3,[g('A',.12,196,236),g('A',.45,186,268),g('A',.72,184,240)]],
  ['tt','Трицепс',3,[g('A',.22,122,176),g('A',.45,98,180),g('A',.74,124,178)]],
  ['tm','Трицепс',1,[g('A',.6,232,284),g('A',.85,196,262),g('A',.95,190,215)]],
  ['fb','Передпліччя',3,[G('A',.72,66),G('A',.8,80)].length?[[G('A',.76,50),G('A',.8,76)],g('U',.12,52,96),g('U',.38,58,98),g('U',.7,76,92)]:0],
  ['f1','Передпліччя',2,[g('U',.02,-20,30),g('U',.25,0,50),g('U',.5,14,48),g('U',.82,18,34)]],
  ['f2','Передпліччя',2,[g('U',.0,-60,-22),g('U',.25,-52,-3),g('U',.5,-30,12),g('U',.86,-14,14)]],
  ['f3','Передпліччя',2,[g('U',-.02,-105,-62),g('U',.28,-100,-54),g('U',.55,-85,-32),g('U',.88,-60,-20)]],
  ['e1','Передпліччя',2,[g('U',.04,100,140),g('U',.28,100,146),g('U',.55,100,136),g('U',.84,110,140)]],
  ['e2','Передпліччя',2,[g('U',.04,142,190),g('U',.28,148,196),g('U',.55,138,184),g('U',.86,142,180)]],
  ['e3','Передпліччя',2,[g('U',.04,192,240),g('U',.3,198,248),g('U',.55,186,238),g('U',.84,184,220)]],
  ...[[1.234,1.182,.078],[1.183,1.13,.077],[1.131,1.078,.075]].map(([a,b,w],i)=>['ab'+i,'Прес',2,[[F(.004,a),F(w*.5,a+.004),F(w-.004,a-.004)],[F(.004,b),F(w*.5,b-.002),F(w-.004,b+.003)]]]),
  ['ab3','Прес',2,[[F(.004,1.08),F(.035,1.081),F(.073,1.078)],[F(.004,1.0),F(.03,1.0),F(.064,1.0)],[F(.004,.91),F(.02,.915),F(.034,.93)]]],
  ['ob','Косі м’язи',1,[[F(.06,1.0),R(1.02,48),R(1.035,75),R(1.04,104)],[F(.074,1.1),R(1.11,52),R(1.115,80),R(1.12,108)],[F(.078,1.19),R(1.19,55),R(1.18,80),R(1.17,108)]]],
  ...[0,1,2,3].map(i=>['s'+i,'',3,[[R(1.268-.036*i,50+i*3),R(1.244-.036*i,54+i*3)],[R(1.292-.034*i,74),R(1.262-.034*i,74)],[R(1.305-.03*i,100),R(1.28-.03*i,100)]]]),
  ['trU','Трапеції',4,[[K(.03,1.56),K(.006,1.52),K(.006,1.44)],[S(.075,1.49,-.01),K(.07,1.47),K(.07,1.435)],[S(.165,1.462,-.005),S(.17,1.458,-.03),K(.145,1.432)]]],
  ['trM','Трапеції',4,[[K(.006,1.438),K(.006,1.365)],[K(.07,1.43),K(.05,1.385)],[K(.14,1.43),K(.095,1.398)]]],
  ['trL','Трапеції',4,[[K(.006,1.362),K(.006,1.27),K(.006,1.17)],[K(.05,1.375),K(.035,1.33),K(.02,1.25)],[K(.092,1.395),K(.082,1.37),K(.074,1.352)]]],
  ['inf','Спина',3,[[K(.102,1.392),K(.088,1.34),K(.092,1.292)],[K(.165,1.392),K(.165,1.372),K(.162,1.35)]]],
  ['ter','Спина',3,[[K(.09,1.288),K(.1,1.262)],[K(.14,1.312),K(.146,1.286)],[K(.172,1.346),K(.178,1.322)]]],
  ['lat','Спина',2,[[K(.183,1.33),R(1.32,108),R(1.3,98)],[K(.1,1.262),K(.125,1.2),R(1.19,112)],[K(.014,1.235),K(.012,1.13),K(.045,1.045),R(1.055,122)]]],
  ['er','Спина',3,[[K(.008,1.15),K(.03,1.15)],[K(.008,1.06),K(.05,1.06)],[K(.008,.975),K(.03,.985)]]],
  ['gm','Сідниці',3,[[K(.03,1.0),K(.012,.965),K(.012,.9)],[K(.1,.965),K(.09,.92),K(.07,.865)],[G('T',.08,104),G('T',.16,122),G('T',.2,160)]]],
  ['gd','Сідниці',2,[[R(1.03,72),R(1.045,100),K(.05,1.015)],[R(.985,80),R(.99,100),K(.1,.98)],[G('T',.03,84),G('T',.05,100),G('T',.08,112)]]],
  ['rf','Квадрицепси',3,[g('T',.06,8,28),g('T',.35,-20,26),g('T',.62,-20,22),g('T',.88,-10,14)]],
  ['vl','Квадрицепси',2,[g('T',.14,50,92),g('T',.4,24,96),g('T',.68,20,88),g('T',.92,24,56)]],
  ['vm','Квадрицепси',2,[g('T',.4,-34,-22),g('T',.66,-62,-18),g('T',.84,-72,-16),g('T',.98,-58,-28)]],
  ['sa','Привідні м’язи',4,[[G('T',.0,46),G('T',.03,34)],[G('T',.22,-4),G('T',.2,-16)],[G('T',.5,-54),G('T',.46,-62)],[G('T',.78,-84),G('T',.78,-94)],[G('T',1.03,-78),G('T',1.03,-90)]]],
  ['ad','Привідні м’язи',1,[[G('T',.06,-40),G('T',.1,-80),G('T',.12,-125)],g('T',.3,-26,-140),g('T',.55,-58,-128),g('T',.75,-80,-108)]],
  ['bf','Задня поверхня стегна',2,[g('T',.2,146,176),g('T',.45,112,178),g('T',.75,118,172),g('T',1.03,108,128)]],
  ['st','Задня поверхня стегна',2,[g('T',.2,178,206),g('T',.45,181,232),g('T',.75,182,240),g('T',1.03,222,250)]],
  ['gl','Литки',3,[g('S',-.02,132,172),g('S',.18,104,177),g('S',.34,110,177),g('S',.44,130,172)]],
  ['gmm','Литки',3,[g('S',-.02,188,228),g('S',.18,182,262),g('S',.36,182,262),g('S',.5,190,238)]],
  ['so','Литки',2,[g('S',.3,96,264),g('S',.55,104,256),g('S',.8,150,205)]],
  ['ta','',2,[g('S',.06,16,44),g('S',.3,8,48),g('S',.6,2,34),g('S',.86,-14,8)]],
  ['pe','',2,[g('S',.08,52,86),g('S',.3,56,100),g('S',.6,56,98),g('S',.86,78,108)]],
  ['scm','',3,[[S(.068,1.61,.015),S(.064,1.6,.0)],[S(.05,1.53,.05),S(.055,1.515,.03)],[S(.012,1.445,.07),S(.045,1.442,.062)]]]];
  const near=(p,k=2)=>{for(let j=0;j<k;j++){let W=0,a=[0,0,0],n=[0,0,0];let best=1e9;for(let i=0;i<V.length;i++){const d=len(sub(V[i],p));if(d<best)best=d}for(let i=0;i<V.length;i++){const d=len(sub(V[i],p));if(d>best+.05)continue;const w=Math.exp(-(d-best)*(d+best)/.0005);W+=w;a=add(a,mul(V[i],w));n=add(n,mul(N[i],w))}p=mul(a,1/W);near.n=norm(n)}return p};
  const along=(c,u)=>{const x=u*(c.length-1),i=Math.min(c.length-2,Math.floor(x));return lerp(c[i],c[i+1],x-i)};
  const spline=(c,t)=>{const n=c.length-1;if(n===1)return lerp(c[0],c[1],t);const x=t*n,i=Math.min(n-1,Math.floor(x)),f=x-i,a=c[Math.max(0,i-1)],b=c[i],d=c[i+1],e=c[Math.min(n,i+2)];return b.map((_,k)=>.5*((2*b[k])+(-a[k]+d[k])*f+(2*a[k]-5*b[k]+4*d[k]-e[k])*f*f+(-a[k]+3*b[k]-3*d[k]+e[k])*f*f*f))};
  const nu=8,nt=12;
  return list.map(([name,group,layer,curves],id)=>{const P=[],M=[];
    for(let j=0;j<=nt;j++)for(let i=0;i<=nu;i++){const c=curves.map(q=>along(q,i/nu));P.push(near(spline(c,j/nt)));M.push(near.n)}
    const at=(i,j)=>P[j*(nu+1)+i],W=[],L=[];
    for(let j=0;j<=nt;j++){let s=0;for(let i=0;i<nu;i++)s+=len(sub(at(i,j),at(i+1,j)));W.push(s)}
    for(let i=0;i<=nu;i++){let s=0;for(let j=0;j<nt;j++)s+=len(sub(at(i,j),at(i,j+1)));L.push(s)}
    return{id,name,group,layer,P,M,W,L,nu,nt,wide:Math.max(...W)}});
}
function closest(p,a,b,c){ // найближча точка трикутника, барицентричні координати
  const ab=sub(b,a),ac=sub(c,a),ap=sub(p,a),d1=dot(ab,ap),d2=dot(ac,ap);if(d1<=0&&d2<=0)return[1,0,0];
  const bp=sub(p,b),d3=dot(ab,bp),d4=dot(ac,bp);if(d3>=0&&d4<=d3)return[0,1,0];
  const vc=d1*d4-d3*d2;if(vc<=0&&d1>=0&&d3<=0){const v=d1/(d1-d3);return[1-v,v,0]}
  const cp=sub(p,c),d5=dot(ab,cp),d6=dot(ac,cp);if(d6>=0&&d5<=d6)return[0,0,1];
  const vb=d5*d2-d1*d6;if(vb<=0&&d2>=0&&d6<=0){const w=d2/(d2-d6);return[1-w,0,w]}
  const va=d3*d6-d5*d4;if(va<=0&&d4-d3>=0&&d5-d6>=0){const w=(d4-d3)/((d4-d3)+(d5-d6));return[0,1-w,w]}
  const k=1/(va+vb+vc);return[1-vb*k-vc*k,vb*k,vc*k];
}
export const HAIR=250,SHORTS=251;
export function bake(rig,size=1024){
  const list=define(rig),cell=.02,grid=new Map(),pad=.02,key=(x,y,z)=>(x+200)*160000+(y+200)*400+(z+200);
  for(const m of list)for(let j=0;j<m.nt;j++)for(let i=0;i<m.nu;i++){const q=[[i,j],[i+1,j],[i+1,j+1],[i,j+1]].map(([a,b])=>({p:m.P[b*(m.nu+1)+a],n:m.M[b*(m.nu+1)+a],u:a/m.nu,t:b/m.nt}));
    for(const t of[[q[0],q[1],q[2]],[q[0],q[2],q[3]]]){const T={m,a:t[0],b:t[1],c:t[2],n:norm(add(add(t[0].n,t[1].n),t[2].n))},lo=[0,1,2].map(k=>Math.floor((Math.min(...t.map(x=>x.p[k]))-pad)/cell)),hi=[0,1,2].map(k=>Math.floor((Math.max(...t.map(x=>x.p[k]))+pad)/cell));
      for(let x=lo[0];x<=hi[0];x++)for(let y=lo[1];y<=hi[1];y++)for(let z=lo[2];z<=hi[2];z++){const k=key(x,y,z);let g=grid.get(k);if(!g)grid.set(k,g=[]);g.push(T)}}}
  const n=size*size,id=new Uint8Array(n),shade=new Float32Array(n),height=new Float32Array(n),mask=new Uint8Array(n),lay=new Uint8Array(n);
  const eval_=(p,nn,o)=>{const x=Math.abs(p[0]);nn=[p[0]<0?-nn[0]:nn[0],nn[1],nn[2]];const q=[x,p[1],p[2]];
    const g=grid.get(key(Math.floor(x/cell),Math.floor(q[1]/cell),Math.floor(q[2]/cell))),best=new Map();
    if(g)for(const T of g){if(dot(T.n,nn)<.15)continue;const w=closest(q,T.a.p,T.b.p,T.c.p),c=[0,1,2].map(k=>w[0]*T.a.p[k]+w[1]*T.b.p[k]+w[2]*T.c.p[k]),v=sub(q,c),d=len(v),b=best.get(T.m.id);if(!b||d<b.d)best.set(T.m.id,{d,v,T,u:w[0]*T.a.u+w[1]*T.b.u+w[2]*T.c.u,t:w[0]*T.a.t+w[1]*T.b.t+w[2]*T.c.t})}
    let top=null;const all=[];
    for(const b of best.values()){const m=b.T.m,jt=b.t*m.nt,j0=Math.min(m.nt-1,Math.floor(jt)),W=m.W[j0]+(m.W[j0+1]-m.W[j0])*(jt-j0),iu=b.u*m.nu,i0=Math.min(m.nu-1,Math.floor(iu)),L=m.L[i0]+(m.L[i0+1]-m.L[i0])*(iu-i0);
      const au=Math.abs(2*b.u-1)**4,at=Math.abs(2*b.t-1)**4,inside=(1-(au+at)**.25)*((au*W+at*L)/(2*(au+at)+1e-9)),edge=b.u<.002||b.u>.998||b.t<.002||b.t>.998,lat=len(perp(b.v,nn));b.s=edge?-lat:inside;b.W=W;b.L=L;all.push(b);
      if(b.s>0&&(!top||m.layer>top.T.m.layer||(m.layer===top.T.m.layer&&b.s>top.s)))top=b}
    let s=top?top.s:0,c=1,h=.42;const wob=noise(q[0]*60,q[1]*60,q[2]*60);
    if(top){
      for(const b of all)if(b!==top&&b.s<=0&&b.T.m.layer>=top.T.m.layer)s=Math.min(s,-b.s);
      const m=top.T.m,dome=Math.min(1,s/.013);h=.42+.58*Math.sqrt(Math.max(0,1-(1-dome)*(1-dome)));
      const cnt=Math.max(4,m.wide/.0062),ph=(top.u+(wob-.5)*.008)*cnt+(noise(top.u*cnt*.5,top.t*4,m.id)-.5)*.7,st=Math.abs((ph-Math.floor(ph))*2-1);
      const ends=ss(0,.16,top.t)*ss(0,.16,1-top.t),line=1-ss(.0,.42,st);
      c=(.40+.60*ss(-.001,.007,s))*(1-.34*line*ends*ss(.002,.008,s))*(1.07-.10*ends);h-=.13*line*ends;o.id=m.id+1;
    }else{for(const b of all)if(b.s<=0)s=Math.max(s||-1,-1),c=Math.min(c,.72+.28*ss(0,.006,-b.s));o.id=0}
    c*=.98+.04*wob;
    const y=p[1],z=p[2];
    if(y>1.5&&y>1.592+(z+.06)*.44+Math.max(0,.02-Math.abs(x-.075))*0){o.under=o.id;o.id=HAIR;c=.9+.2*noise(x*220,y*30,z*220);h=.5+.4*noise(x*260,y*40,z*260)}
    else if(x<.3&&y<1.003+.012*Math.cos(x*9)&&y>.795-(x-.1)*.12){o.under=o.id;o.id=SHORTS;const hem=Math.min(1.003+.012*Math.cos(x*9)-y,y-.795+(x-.1)*.12);o.keep=c;o.kh=h;c=(hem<.012?.75:1)*(.92+.16*noise(q[0]*26,q[1]*14,q[2]*26));h=.6+.5*noise(q[0]*22+3,q[1]*11,q[2]*22)*ss(0,.03,hem)}
    else o.under=0;
    o.c=c;o.h=h};
  const o={};
  const {verts,tris,pos,nrm}=rig,under=new Uint8Array(n),keep=new Float32Array(n);
  for(let k=0;k<tris.length;k+=3){const v=[verts[tris[k]],verts[tris[k+1]],verts[tris[k+2]]];if(v[0].uv[0]<-1)continue;
    const P=v.map(a=>[a.uv[0]*size-.5,a.uv[1]*size-.5]),A=(P[1][0]-P[0][0])*(P[2][1]-P[0][1])-(P[2][0]-P[0][0])*(P[1][1]-P[0][1]);if(!A)continue;
    const x0=Math.max(0,Math.floor(Math.min(P[0][0],P[1][0],P[2][0])-1)),x1=Math.min(size-1,Math.ceil(Math.max(P[0][0],P[1][0],P[2][0])+1)),y0=Math.max(0,Math.floor(Math.min(P[0][1],P[1][1],P[2][1])-1)),y1=Math.min(size-1,Math.ceil(Math.max(P[0][1],P[1][1],P[2][1])+1));
    const X=v.map(a=>[pos[a.i*3],pos[a.i*3+1],pos[a.i*3+2]]),M=v.map(a=>[nrm[a.i*3],nrm[a.i*3+1],nrm[a.i*3+2]]);
    for(let y=y0;y<=y1;y++)for(let x=x0;x<=x1;x++){let b=((P[1][0]-x)*(P[2][1]-y)-(P[2][0]-x)*(P[1][1]-y))/A,c=((P[2][0]-x)*(P[0][1]-y)-(P[0][0]-x)*(P[2][1]-y))/A,a=1-b-c;const e=-1e-3,e2=-1.4/Math.sqrt(Math.abs(A)),inn=b>=e&&c>=e&&a>=e;const j=y*size+x;if(!inn&&(mask[j]||b<e2||c<e2||a<e2))continue;if(mask[j]===2)continue;
      const p=[0,1,2].map(i=>b*X[0][i]+c*X[1][i]+a*X[2][i]),q=norm([0,1,2].map(i=>b*M[0][i]+c*M[1][i]+a*M[2][i]));eval_(p,q,o);id[j]=o.id;under[j]=o.under||0;keep[j]=o.id===SHORTS?o.keep:0;shade[j]=o.c;height[j]=o.h;mask[j]=inn?2:1}}
  // Поля навколо швів розгортки.
  for(let r=0;r<5;r++){const m=mask.slice();for(let y=1;y<size-1;y++)for(let x=1;x<size-1;x++){const j=y*size+x;if(m[j])continue;for(const d of[1,-1,size,-size])if(m[j+d]){id[j]=id[j+d];under[j]=under[j+d];keep[j]=keep[j+d];shade[j]=shade[j+d];height[j]=height[j+d];mask[j]=1;break}}}
  for(let r=0;r<3;r++){const a=height.slice();for(let y=1;y<size-1;y++)for(let x=1;x<size-1;x++){const j=y*size+x;if(mask[j])height[j]=(a[j]*2+a[j-1]+a[j+1]+a[j-size]+a[j+size])/6}}
  return wrap({size,id,under,keep,shade,height,groups:['',...list.map(m=>m.group)],names:['',...list.map(m=>m.name)]});
}
export const pack=b=>new Blob([b.id,b.under,b.keep,b.shade,b.height]);
export async function read(rig,url,size){const a=await(await fetch(url)).arrayBuffer(),n=size*size,l=define(rig);return wrap({size,id:new Uint8Array(a,0,n),under:new Uint8Array(a,n,n),keep:new Float32Array(a,2*n,n),shade:new Float32Array(a,6*n,n),height:new Float32Array(a,10*n,n),groups:['',...l.map(m=>m.group)],names:['',...l.map(m=>m.name)]})}
export function wrap(b){
  // hi: {смуга: яскравість 0…1}
  b.albedo=hi=>{const{size,id,under,keep,shade,groups}=b,out=new Uint8Array(size*size*4),L=b.names.map(g=>g&&hi[g]||0);
    for(let j=0;j<id.length;j++){let i=id[j],c=shade[j]**1.35,r,g,bl;
      if(i===SHORTS&&L[under[j]]){i=under[j];c=.3+.7*keep[j]}
      if(i===HAIR){r=30*c;g=30*c;bl=34*c}else if(i===SHORTS){r=40*c;g=42*c;bl=50*c}
      else{const k=L[i]||0;r=206*c;g=207*c;bl=212*c;if(k){const d=.12+.88*c;const R=k>.75?[238,58,30]:[255,150,96];r=R[0]*d;g=R[1]*d*d;bl=R[2]*d*d}}
      out[j*4]=Math.min(255,r);out[j*4+1]=Math.min(255,g);out[j*4+2]=Math.min(255,bl);out[j*4+3]=255}
    return out};
  return b}
