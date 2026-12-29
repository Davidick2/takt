// Обладнання з простих тіл: коробки зі скругленням, циліндри, диски.
import{add,sub,mul,dot,cross,len,norm,lerp,frame,mv,axis,I}from'./rig.js';
export const C={pad:[.022,.024,.034,.35],steel:[.17,.18,.20,.85],frame:[.50,.52,.56,.35],dark:[.045,.048,.055,.4],plate:[.02,.021,.024,.45],rubber:[.03,.03,.034,.2],mat:[.12,.22,.5,.1],cable:[.05,.05,.055,.5],band:[.75,.09,.06,.3],belt:[.06,.06,.065,.15],hot:[.8,.12,.05,.4]};
export class Gear{
  constructor(){this.v=[];this.i=[];this.fit=[]}
  put(p,n,c){this.v.push(...p,...n,-1,0,...c);return this.v.length/12-1}
  // Випукле тіло: нормалі від «скругленої» коробки.
  box(c,s,R=I,col=C.frame,b=.012){const h=mul(s,.5),e=Math.min(b,...h),k=3;
    for(const[a,u,v]of[[0,1,2],[1,2,0],[2,0,1]])for(const sg of[1,-1]){const g=[-h[u],-h[u]+e,h[u]-e,h[u]],q=[-h[v],-h[v]+e,h[v]-e,h[v]],o=[];
      for(const y of q)for(const x of g){const p=[0,0,0];p[a]=sg*h[a];p[u]=x;p[v]=y;const core=p.map((t,i)=>Math.max(-h[i]+e,Math.min(h[i]-e,t)));const n=norm(sub(p,core)),w=add(core,mul(n,e));o.push(this.put(add(c,mv(R,w)),mv(R,n),col))}
      for(let y=0;y<k;y++)for(let x=0;x<k;x++){const A=o[y*4+x],B=o[y*4+x+1],D=o[y*4+x+5],E=o[y*4+x+4];sg>0?this.i.push(A,B,D,A,D,E):this.i.push(A,D,B,A,E,D)}}
    return this}
  // Брус між двома точками.
  beam(a,b,w=.05,col=C.frame,d=w,up=[0,1,0]){const l=sub(b,a);if(Math.abs(dot(norm(l),up))>.98)up=[0,0,1];const R=frame(l,up);return this.box(lerp(a,b,.5),[len(l)+w*.6,w,d],R,col,Math.min(.012,w*.3))}
  cyl(a,b,r,col=C.steel,r2=r,seg=20,cap=true){const l=sub(b,a),R=frame(l,Math.abs(norm(l)[1])>.9?[1,0,0]:[0,1,0]),ring=(c,q,nx)=>{const o=[];for(let i=0;i<seg;i++){const t=i/seg*6.2832,d=mv(R,[0,Math.cos(t),Math.sin(t)]);o.push(this.put(add(c,mul(d,q)),nx||d,col))}return o};
    const A=ring(a,r),B=ring(b,r2);for(let i=0;i<seg;i++){const j=(i+1)%seg;this.i.push(A[i],B[i],B[j],A[i],B[j],A[j])}
    if(cap){const x=norm(l);for(const[c,q,n,f]of[[a,r,mul(x,-1),1],[b,r2,x,0]]){const o=ring(c,q,n),m=this.put(c,n,col);for(let i=0;i<seg;i++){const j=(i+1)%seg;f?this.i.push(m,o[i],o[j]):this.i.push(m,o[j],o[i])}}}
    return this}
  tube(pts,r,col){for(let i=0;i<pts.length-1;i++)this.cyl(pts[i],pts[i+1],r,col,r,14);return this}
  roll(a,b,r=.045,col=C.pad){return this.cyl(a,b,r,col,r,24)}
  disc(c,x,r,w=.035,col=C.plate){x=norm(x);const a=add(c,mul(x,-w/2)),b=add(c,mul(x,w/2)),e=.008;
    this.cyl(add(a,mul(x,e)),sub(b,mul(x,e)),r,col,r,40,false);this.cyl(a,add(a,mul(x,e)),r-e,col,r,40);this.cyl(sub(b,mul(x,e)),b,r,col,r-e,40);
    const g=[.16,.165,.175,.4];for(const s of[-1,1]){const m=add(c,mul(x,s*w/2));this.cyl(m,add(m,mul(x,s*.004)),r*.32,g,r*.3,30);const R=frame(x,Math.abs(x[1])>.9?[1,0,0]:[0,1,0]);for(let k=0;k<3;k++){const t=k*2.094+.5,d=mv(R,[0,Math.cos(t),Math.sin(t)]);this.cyl(add(m,mul(d,r*.62)),add(add(m,mul(d,r*.62)),mul(x,s*.003)),r*.13,g,r*.12,16)}}
    return this}
  bar(c,{x=[1,0,0],half=.86,r=.2,at=.62,n=2,ez=false}={}){x=norm(x);const p=k=>add(c,mul(x,k));
    if(ez){const u=norm(cross(x,[0,1,0])),o=[-at,-.27,-.2,-.09,0,.09,.2,.27,at],h=[0,0,.03,-.005,.03,-.005,.03,0,0].map(q=>q-.0);this.tube(o.map((k,i)=>add(p(k),mul([0,1,0],h[i]-.02))),.014,C.steel)}else this.cyl(p(-at),p(at),.014,C.steel);
    for(const s of[-1,1]){this.cyl(p(s*at),p(s*half),.025,C.steel);this.cyl(p(s*(at-.02)),p(s*at),.036,C.steel);for(let k=0;k<n;k++)this.disc(p(s*(at+.03+k*.045)),x,k?r*.8:r,.04)}return this}
  bell(c,x=[1,0,0],s=1){x=norm(x);const p=k=>add(c,mul(x,k*s));this.cyl(p(-.07),p(.07),.0155,C.steel);for(const q of[-1,1]){this.cyl(p(q*.066),p(q*.076),.03,C.steel);this.disc(p(q*.105),x,.072*s,.055*s);this.disc(p(q*.15),x,.056*s,.032*s)}return this}
  kettle(c,x=[1,0,0],d=[0,-1,0]){d=norm(d);x=norm(x);const h=k=>add(c,add(mul(x,k[0]),mul(d,k[1])));this.tube([[-.06,.1],[-.062,.04],[-.045,0],[.045,0],[.062,.04],[.06,.1]].map(h),.015,C.dark);const o=add(c,mul(d,.16)),R=6;
    for(let i=0;i<R*2;i++){const a=-1.5+i/(R*2)*2.75,b=-1.5+(i+1)/(R*2)*2.75,q=.098;this.cyl(add(o,mul(d,-Math.sin(a)*q)),add(o,mul(d,-Math.sin(b)*q)),Math.max(.002,Math.cos(a)*q),C.dark,Math.max(.002,Math.cos(b)*q),28,false)}return this}
  // V-подібна рукоять: дві похилі ручки сходяться під карабіном. a, b — точки хвату, k — ролик.
  vee(a,b,k){const o=lerp(a,b,.5),w=len(sub(a,b))/2,top=add(o,[0,w*.62,0]);
    for(const q of[a,b]){const d=norm(sub(q,top)),e=add(q,mul(d,.075));this.cyl(top,e,.0125,C.steel);this.cyl(sub(q,mul(d,.05)),add(q,mul(d,.055)),.0185,C.rubber);this.cyl(add(q,mul(d,.055)),e,.026,C.dark)}
    this.cyl(sub(top,[0,.012,0]),add(top,[0,.03,0]),.021,C.steel);this.cyl(add(top,[0,.03,0]),add(top,[0,.075,0]),.009,C.dark);this.cable(k,add(top,[0,.07,0]));return this}
  cable(...p){for(let i=0;i<p.length-1;i++)this.cyl(p[i],p[i+1],.005,C.cable,.005,8);return this}
  // Башта блока: стійка з вагами, ролик на висоті y. dir — куди дивиться.
  tower(b,y,dir=[0,0,1],h=2.1){const d=norm(dir),s=cross([0,1,0],d),o=(k,u,f)=>add(add(add(b,mul(s,k)),[0,u,0]),mul(d,f));
    this.box(o(0,.03,0),[.1,.06,.62],frame(s,[0,1,0]),C.frame);for(const k of[-.14,.14])this.beam(o(k,.03,-.08),o(k,h,-.08),.045);this.beam(o(-.16,h,-.08),o(.16,h,-.08),.05);
    for(let i=0;i<9;i++)this.box(o(0,.13+i*.062,-.08),[.2,.055,.1],frame(s,[0,1,0]),C.dark,.006);for(const k of[-.06,.06])this.cyl(o(k,.1,-.08),o(k,h,-.08),.007,C.steel);
    const p=o(0,y,.02);this.beam(o(-.14,y,-.05),o(.14,y,-.05),.04,C.dark);this.disc(p,s,.045,.022,C.dark);return p}
  bench({y=.43,z0=-.78,z1=.22,w=.28,pitch=0,seat=false,c=0}={}){ // пласка або похила лава; голова вздовж −z
    if(!pitch){this.box([c,y-.035,(z0+z1)/2],[w,.07,z1-z0],I,C.pad,.025);this.beam([c,y-.1,z0+.06],[c,y-.1,z1-.06],.06);for(const z of[z0+.14,z1-.14]){this.beam([c,y-.1,z],[c,.05,z],.055);this.beam([c-.2,.025,z],[c+.2,.025,z],.05)}}
    else{const a=pitch*Math.PI/180,u=[0,Math.cos(a),-Math.sin(a)],n=[0,Math.sin(a),Math.cos(a)],m=add([c,y,-.1],mul(u,.42));this.box(sub(m,mul(n,.035)),[w,.84,.07],frame([1,0,0],u),C.pad,.025);this.box([c,y-.035,.09],[w,.07,.34],I,C.pad,.025);
      this.beam([c,y-.1,.2],[c,y-.1,-.5],.06);this.beam([c,.05,.12],[c,y-.1,.12],.055);this.beam([c,.05,-.46],[c,y-.1,-.46],.055);this.beam([c,y-.08,-.4],sub(add(m,mul(u,.12)),mul(n,.08)),.04);for(const z of[.12,-.46])this.beam([c-.22,.025,z],[c+.22,.025,z],.05)}
    return this}
  // Сидіння тренажера зі спинкою.
  seat({y=.485,back=8,h=.62,w=.36,z=0,rest=true,base=true}={}){this.box([0,y-.035,z+.12],[w,.07,.42],I,C.pad,.028);const a=back*Math.PI/180,u=[0,Math.cos(a),-Math.sin(a)],n=[0,Math.sin(a),Math.cos(a)],m=add([0,y+.08,z-.155],mul(u,h/2));
    if(rest){this.box(sub(m,mul(n,.035)),[w*.86,h,.07],frame([1,0,0],u),C.pad,.028);this.beam(sub(m,mul(n,.09)),[0,.05,z-.3],.055)}
    if(base){this.beam([0,.03,z+.3],[0,.03,z-.45],.07);this.beam([0,.05,z+.1],[0,y-.07,z+.1],.07);this.beam([-.26,.03,z+.3],[.26,.03,z+.3],.05);this.beam([-.26,.03,z-.45],[.26,.03,z-.45],.05)}return this}
  stack(x,z,h=1.3){for(const k of[-.13,.13])this.beam([x+k,0,z],[x+k,h,z],.04);this.beam([x-.15,h,z],[x+.15,h,z],.05);this.beam([x-.17,.025,z],[x+.17,.025,z],.05);for(let i=0;i<10;i++)this.box([x,.1+i*.055,z],[.2,.05,.12],I,C.dark,.006);return this}
  mat(z0=-1,z1=1,w=.62){return this.box([0,.006,(z0+z1)/2],[w,.012,z1-z0],I,C.mat,.005)}
}
