// Тіло MakeHuman (CC0): сітка, скелет, поза за цілями рук і ніг.
export const add=(a,b)=>[a[0]+b[0],a[1]+b[1],a[2]+b[2]], sub=(a,b)=>[a[0]-b[0],a[1]-b[1],a[2]-b[2]], mul=(a,k)=>[a[0]*k,a[1]*k,a[2]*k];
export const dot=(a,b)=>a[0]*b[0]+a[1]*b[1]+a[2]*b[2], cross=(a,b)=>[a[1]*b[2]-a[2]*b[1],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0]];
export const len=a=>Math.hypot(a[0],a[1],a[2]), norm=a=>{const l=len(a)||1;return[a[0]/l,a[1]/l,a[2]/l]}, lerp=(a,b,t)=>a.map((x,i)=>x+(b[i]-x)*t);
export const rad=Math.PI/180, clamp=(x,a,b)=>Math.min(b,Math.max(a,x));
// Матриця 3×3 за рядками.
export const mm=(a,b)=>{const r=[];for(let i=0;i<3;i++)for(let j=0;j<3;j++)r.push(a[i*3]*b[j]+a[i*3+1]*b[3+j]+a[i*3+2]*b[6+j]);return r};
export const mv=(m,v)=>[m[0]*v[0]+m[1]*v[1]+m[2]*v[2],m[3]*v[0]+m[4]*v[1]+m[5]*v[2],m[6]*v[0]+m[7]*v[1]+m[8]*v[2]];
export const tr=m=>[m[0],m[3],m[6],m[1],m[4],m[7],m[2],m[5],m[8]], I=[1,0,0,0,1,0,0,0,1];
const cols=(x,y,z)=>[x[0],y[0],z[0],x[1],y[1],z[1],x[2],y[2],z[2]];
// Система координат: перша вісь точна, друга вирівняна до неї.
export const frame=(x,y)=>{x=norm(x);y=norm(sub(y,mul(x,dot(x,y))));return cols(x,y,cross(x,y))};
export const axis=(a,t)=>{a=norm(a);const c=Math.cos(t),s=Math.sin(t),k=1-c,[x,y,z]=a;return[c+x*x*k,x*y*k-z*s,x*z*k+y*s,y*x*k+z*s,c+y*y*k,y*z*k-x*s,z*x*k-y*s,z*y*k+x*s,c+z*z*k]};
// Кути тіла в градусах: нахил уперед, поворот ліворуч, нахил убік.
export const euler=([p=0,y=0,r=0])=>mm(axis([0,1,0],y*rad),mm(axis([1,0,0],p*rad),axis([0,0,1],r*rad)));
export const part=(m,t)=>{ // частка повороту
  const a=[m[7]-m[5],m[2]-m[6],m[3]-m[1]],c=clamp((m[0]+m[4]+m[8]-1)/2,-1,1);
  if(len(a)<1e-6)return c>0?I:axis([1,0,0],Math.PI*t);return axis(a,Math.acos(c)*t)};
export const slerp=(a,b,t)=>mm(part(mm(b,tr(a)),t),a);
const perp=(v,n)=>sub(v,mul(n,dot(v,n)));

const text=u=>fetch(u).then(r=>r.text());
export async function load(){
  const [obj,skel,w,...targets]=await Promise.all(['base.obj','default.mhskel','default_weights.mhw','caucasian-male-young.target','universal-male-young-maxmuscle-averageweight.target','male-young-maxmuscle-averageweight-idealproportions.target'].map(f=>text('data/'+f)));
  const P=[],UV=[],quads=[],eyes=[];let g='';
  for(const l of obj.split('\n')){
    if(l[0]==='v'&&l[1]===' '){const a=l.split(/\s+/);P.push([+a[1],+a[2],+a[3]])}
    else if(l[0]==='v'&&l[1]==='t'){const a=l.split(/\s+/);UV.push([+a[1],+a[2]])}
    else if(l[0]==='g')g=l.slice(2).trim();
    else if(l[0]==='f'&&(g==='body'||/helper-[lr]-eye$/.test(g))){const q=l.trim().split(/\s+/).slice(1).map(x=>x.split('/').map(n=>n-1));(g==='body'?quads:eyes).push(q)}
  }
  for(const t of targets)for(const l of t.split('\n')){if(!l||l[0]==='#')continue;const a=l.trim().split(/\s+/);if(a.length===4){const p=P[a[0]];p[0]+=+a[1];p[1]+=+a[2];p[2]+=+a[3]}}
  let low=1e9;for(const q of quads)for(const[i]of q)low=Math.min(low,P[i][1]);
  for(const p of P){p[0]*=.1;p[1]=(p[1]-low)*.1;p[2]*=.1}
  const S=JSON.parse(skel),W=JSON.parse(w).weights,joint=n=>{const a=S.joints[n];return mul(a.reduce((s,i)=>add(s,P[i]),[0,0,0]),1/a.length)};
  const names=[],done=new Set();
  const visit=n=>{if(done.has(n))return;const p=S.bones[n].parent;if(p)visit(p);done.add(n);names.push(n)};
  Object.keys(S.bones).forEach(visit);
  const bones=names.map(n=>({n,parent:names.indexOf(S.bones[n].parent),h:joint(S.bones[n].head),t:joint(S.bones[n].tail)}));
  // Вершини для малювання: пара «точка + координата текстури».
  const map=new Map(),verts=[],tris=[];
  const put=([i,t],eye)=>{const k=i+'/'+t;if(!map.has(k)){map.set(k,verts.length);verts.push({i,uv:eye?[-2,0]:UV[t]})}return map.get(k)};
  for(const q of quads){const a=q.map(x=>put(x));tris.push(a[0],a[1],a[2],a[0],a[2],a[3])}
  for(const q of eyes){const a=q.map(x=>put(x,true));tris.push(a[0],a[1],a[2],a[0],a[2],a[3])}
  const inf=P.map(()=>[]);
  names.forEach((n,b)=>{for(const[i,k]of W[n]||[])if(k>.004)inf[i].push([b,k])});
  for(const v of verts){const a=inf[v.i],s=a.reduce((x,y)=>x+y[1],0);if(s)a.forEach(x=>x[1]/=s);else a.push([names.indexOf('head'),1])}
  return new Rig(P,verts,new Uint32Array(tris),inf,bones);
}
// М'язові обсяги не «складаються» на згинах: частина ваги змішується через подвійні кватерніони не потрібна для цього ракурсу.
export class Rig{
  constructor(P,verts,tris,inf,bones){Object.assign(this,{P,verts,tris,inf,bones});this.b={};bones.forEach((x,i)=>this.b[x.n]=i);
    const h=n=>bones[this.b[n]].h;this.h=h;
    this.hip=lerp(h('upperleg01.L'),h('upperleg01.R'),.5);
    this.side={};
    for(const s of['L','R']){
      const kn=n=>h(`finger${n}-1.${s}`),wr=h('wrist.'+s),mid=lerp(kn(3),kn(4),.5),f=norm(sub(mid,wr)),th=norm(perp(sub(kn(2),kn(5)),f)),n=s==='L'?cross(f,th):cross(th,f);
      const sh=h('upperarm01.'+s),el=h('lowerarm01.'+s),hp=h('upperleg01.'+s),k=h('lowerleg01.'+s),an=h('foot.'+s),toe=h('toe2-1.'+s);
      this.side[s]={wr,f,th,n,grip:add(add(wr,mul(sub(mid,wr),.86)),mul(n,.026)),sh,el,hp,k,an,sole:[an[0],0,an[2]],toe:norm([toe[0]-an[0],0,toe[2]-an[2]]),
        arm:[len(sub(el,sh)),len(sub(wr,el))],leg:[len(sub(k,hp)),len(sub(an,k))],
        // Вісь ліктя й коліна в стані спокою: згин спрямований уперед.
        elbow:norm(cross(sub(el,sh),add(sub(wr,el),mul([0,.12,1],.25)))),knee:norm(cross(sub(k,hp),add(sub(an,k),[0,0,-.12])))};
    }
    this.pos=new Float32Array(P.length*3);this.nrm=new Float32Array(P.length*3);
  }
  ik(a,c,l1,l2,pole){ // середній суглоб
    let d=sub(c,a),D=len(d);const max=(l1+l2)*.9995;let miss=Math.max(0,D-max);if(D>max){c=add(a,mul(d,max/D));D=max;d=sub(c,a)}
    const u=norm(d),x=(l1*l1-l2*l2+D*D)/(2*D),y=Math.sqrt(Math.max(0,l1*l1-x*x)),p=norm(perp(pole,u));
    return{m:add(a,add(mul(u,x),mul(p,y))),c,miss,p};
  }
  // Поза: hips — центр тазу, pel/chest/head — кути, L/R — цілі рук і ніг.
  pose(t){
    const B=this.bones,b=this.b,Q=new Array(B.length),X=new Array(B.length),miss={};
    const Qp=euler(t.pel||[0]),Qc=euler(t.chest||t.pel||[0]),Qh=euler(t.head||t.chest||t.pel||[0]);
    const set=(n,q)=>{const i=b[n],o=B[i];Q[i]=q;if(o.parent>=0){const p=o.parent;X[i]=add(X[p],mv(Q[p],sub(o.h,B[p].h)))}return X[i]};
    X[b.root]=add(t.hips,mv(Qp,sub(this.h('root'),this.hip)));Q[b.root]=Qp;
    ['spine05','spine04','spine03','spine02','spine01'].forEach((n,i)=>set(n,slerp(Qp,Qc,[.1,.35,.65,.9,1][i])));
    ['neck01','neck02','neck03','head'].forEach((n,i)=>set(n,slerp(Qc,Qh,[.25,.5,.75,1][i])));
    for(const s of['L','R']){
      const r=this.side[s],sg=s==='L'?1:-1,G=t['leg'+s];let A=t['arm'+s];if(typeof A==='function')A=A((x,y,z)=>this.fix(Q,X,'spine01',[x,y,z]),(x,y,z)=>this.fix(Q,X,'head',[x,y,z]));
      // Рука
      let cl=Qc,sw=Qc,wrist=null,el,hand,Qu,Ql;
      const p=A.p||A.w,thumb=norm(A.t);let f=A.f?norm(A.f):null;
      let guess=f||norm(perp(sub(p,X[b.spine01]),thumb));
      for(let k=0;k<7;k++){
        const S=set('clavicle.'+s,cl),S1=set('shoulder01.'+s,cl),Sh=set('upperarm01.'+s,I);
        const F=f||guess,n=s==='L'?cross(F,thumb):cross(thumb,F);
        hand=mm(frame(F,thumb),tr(frame(r.f,r.th)));
        const w=A.w||sub(p,mv(hand,sub(r.grip,r.wr))),o=this.ik(Sh,w,r.arm[0],r.arm[1],A.pole||[sg*.6,-1,-.3]);
        el=o.m;wrist=o.c;miss['arm'+s]=o.miss;
        const d1=norm(sub(el,Sh)),d2=norm(sub(wrist,el)),bend=cross(d1,d2),N=len(bend)>.02?norm(bend):norm(cross(d1,mul(o.p,-1)));
        Qu=mm(frame(d1,N),tr(frame(sub(r.el,r.sh),r.elbow)));Ql=mm(frame(d2,N),tr(frame(sub(r.wr,r.el),r.elbow)));
        guess=norm(perp(norm(add(mul(d2,1),mul(guess,.3))),thumb));
        // Ключиця підіймається разом із рукою.
        const local=mv(tr(Qc),d1),up=Math.asin(clamp(local[1],-1,1))/rad,lift=clamp((up+35)*.3,0,32)+(t.shrug||0),fw=clamp(local[2],-1,1)*(up>-60?14:6)+(A.reach||0);
        cl=mm(Qc,mm(axis([0,0,1],sg*lift*rad),axis([0,1,0],-sg*fw*rad)));
      }
      set('clavicle.'+s,cl);
      const swing=mm(Qu,tr(cl));set('shoulder01.'+s,mm(part(swing,.28),cl));
      // Скручування розподілене вздовж плеча й передпліччя.
      const d1r=norm(sub(r.el,r.sh)),d1=mv(Qu,d1r),base=mm(minRot(mv(cl,d1r),d1),cl);
      set('upperarm01.'+s,slerp(base,Qu,.45));set('upperarm02.'+s,slerp(base,Qu,.85));
      // Кисть повертає передпліччя.
      const d2r=norm(sub(r.wr,r.el)),d2=mv(Ql,d2r),hb=mm(minRot(mv(hand,d2r),d2),hand),tw=mm(hb,tr(Ql));
      set('lowerarm01.'+s,mm(part(tw,.3),Ql));X[b['lowerarm01.'+s]]=el;set('lowerarm02.'+s,mm(part(tw,.75),Ql));set('wrist.'+s,hand);X[b['wrist.'+s]]=wrist;
      const g=A.grip??1,n=r.n;
      for(let k=1;k<5;k++)set(`metacarpal${k}.${s}`,hand);
      for(let k=2;k<=5;k++){let q=hand,sum=0;const ang=[66,88,54];for(let j=1;j<=3;j++){const nm=`finger${k}-${j}.${s}`,o=B[b[nm]],d=norm(sub(o.t,o.h));sum+=(ang[j-1]*g+(1-g)*4)*rad;set(nm,mm(hand,axis(cross(r.f,n),sum)))}}
      // Великий палець огинає рукоять назустріч решті пальців.
      {const w=A.thumb??g,mix=(x,y,z)=>add(add(mul(r.f,x),mul(r.n,y)),mul(r.th,z));
        [[.42,.80,.36],[.80,.42,-.22],[.62,-.06,-.78]].forEach((k,j)=>{const nm=`finger1-${j+1}.${s}`,o=B[b[nm]],d=norm(sub(o.t,o.h));set(nm,mm(hand,minRot(d,norm(lerp(d,norm(mix(...k)),w)))))})}
      // Нога
      set('pelvis.'+s,Qp);const H=set('upperleg01.'+s,I);
      const up=norm(G.up||[0,1,0]),dir=norm(G.dir||[sg*.18,0,1]),foot=mm(frame(dir,up),tr(frame(r.toe,[0,1,0])));
      const an=add(G.p,mv(foot,sub(r.an,r.sole))),o=this.ik(H,an,r.leg[0],r.leg[1],G.pole||add(dir,[sg*.1,0,0]));miss['leg'+s]=o.miss;
      const d3=norm(sub(o.m,H)),d4=norm(sub(o.c,o.m)),bend=cross(d3,d4),N=len(bend)>.02?norm(bend):norm(cross(d3,mul(o.p,-1)));
      const Qt=mm(frame(d3,N),tr(frame(sub(r.k,r.hp),r.knee))),Qs=mm(frame(d4,N),tr(frame(sub(r.an,r.k),r.knee)));
      const d3r=norm(sub(r.k,r.hp)),bt=mm(minRot(mv(Qp,d3r),d3),Qp);
      set('upperleg01.'+s,slerp(bt,Qt,.5));set('upperleg02.'+s,Qt);set('lowerleg01.'+s,Qs);X[b['lowerleg01.'+s]]=o.m;set('lowerleg02.'+s,Qs);set('foot.'+s,foot);X[b['foot.'+s]]=o.c;
      for(let k=1;k<=5;k++)for(let j=1;j<=3;j++){const nm=`toe${k}-${j}.${s}`;if(nm in b)set(nm,G.toes?mm(foot,axis([1,0,0],-G.toes*rad)):foot)}
      this[s]={grip:add(wrist,mv(hand,sub(r.grip,r.wr))),th:thumb,el,wrist,sh:X[b['upperarm01.'+s]],knee:o.m,ankle:o.c,hip:H};
    }
    B.forEach((o,i)=>{if(!Q[i])set(o.n,Q[o.parent])});
    this.Q=Q;this.X=X;this.miss=miss;this.skin();return this;
  }
  fix(Q,X,n,p){const i=this.b[n];return add(X[i],mv(Q[i],sub(p,this.bones[i].h)))}
  at(n){return this.X[this.b[n]]}
  // Точка тіла зі стану спокою, прикріплена до кістки.
  on(n,p){const i=this.b[n];return add(this.X[i],mv(this.Q[i],sub(p,this.bones[i].h)))}
  skin(){
    const{P,inf,bones,Q,X,pos,nrm,tris,verts}=this,off=bones.map((o,i)=>sub(X[i],mv(Q[i],o.h)));
    for(let i=0;i<P.length;i++){const a=inf[i];if(!a.length)continue;const p=P[i];let x=0,y=0,z=0;
      for(const[b,k]of a){const m=Q[b],o=off[b];x+=k*(m[0]*p[0]+m[1]*p[1]+m[2]*p[2]+o[0]);y+=k*(m[3]*p[0]+m[4]*p[1]+m[5]*p[2]+o[1]);z+=k*(m[6]*p[0]+m[7]*p[1]+m[8]*p[2]+o[2])}
      pos[i*3]=x;pos[i*3+1]=y;pos[i*3+2]=z}
    this.normals();
  }
  normals(){const{pos,nrm,tris,verts}=this;nrm.fill(0);
    for(let k=0;k<tris.length;k+=3){const a=verts[tris[k]].i*3,b=verts[tris[k+1]].i*3,c=verts[tris[k+2]].i*3;
      const ux=pos[b]-pos[a],uy=pos[b+1]-pos[a+1],uz=pos[b+2]-pos[a+2],vx=pos[c]-pos[a],vy=pos[c+1]-pos[a+1],vz=pos[c+2]-pos[a+2],x=uy*vz-uz*vy,y=uz*vx-ux*vz,z=ux*vy-uy*vx;
      for(const i of[a,b,c]){nrm[i]+=x;nrm[i+1]+=y;nrm[i+2]+=z}}
    for(let i=0;i<nrm.length;i+=3){const l=Math.hypot(nrm[i],nrm[i+1],nrm[i+2])||1;nrm[i]/=l;nrm[i+1]/=l;nrm[i+2]/=l}}
  rest(){const{P,pos}=this;for(let i=0;i<P.length;i++){pos[i*3]=P[i][0];pos[i*3+1]=P[i][1];pos[i*3+2]=P[i][2]}this.normals()}
}
// Найкоротший поворот від одного напряму до іншого.
export function minRot(a,b){a=norm(a);b=norm(b);const c=cross(a,b),d=dot(a,b);if(len(c)<1e-6)return d>0?I:axis(perp([.3,1,.2],a),Math.PI);return axis(c,Math.atan2(len(c),d))}
