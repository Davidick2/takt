// Збирання кадру: поза + обладнання + камера.
import{add,sub,mul,dot,cross,norm,len}from'./rig.js';import{Gear,C}from'./gear.js';import M from'./moves.js';
const WORK={'Плечі':{'Плечі':1,'Передні дельти':1},'Спина':{'Спина':1},'Корпус':{'Прес':1,'Косі м’язи':1},'Кардіо':{'Квадрицепси':1,'Литки':1,'Сідниці':1},'Ноги':{'Задня поверхня стегна':1},'Згиначі стегна':{},'Стопи':{}};
export async function catalog(){return(await(await fetch('catalog.tsv')).text()).split(/\r?\n/).map(l=>l.split('\t')).filter(a=>a.length===11).map(a=>({id:a[0],name:a[1],en:a[2],main:a[4],second:a[5],gear:a[6],motion:a[7]}))}
export function heat(e){const o={};const put=(g,k)=>{const w=g==='Плечі'&&e.motion==='Відведення'?{'Плечі':1}:WORK[g]||{[g]:1};for(const n in w)o[n]=Math.max(o[n]||0,k)};if(e.second!=='Корпус')put(e.second,.5);put(e.main,1);return o}
export const ids=Object.keys(M),move=id=>M[id];
export function build(rig,id,t){const m=M[id],g=new Gear();rig.pose(m.pose(t));m.gear&&m.gear(g,t,rig);
  const n=rig.verts.length,k=g.v.length/12,v=new Float32Array((n+k+4)*12);let j=0;
  for(const x of rig.verts){const i=x.i*3;v[j++]=rig.pos[i];v[j++]=rig.pos[i+1];v[j++]=rig.pos[i+2];v[j++]=rig.nrm[i];v[j++]=rig.nrm[i+1];v[j++]=rig.nrm[i+2];v[j++]=x.uv[0];v[j++]=x.uv[1];v[j++]=.8;v[j++]=.8;v[j++]=.8;v[j++]=.2}
  v.set(g.v,j);j+=g.v.length;const L=7;for(const[a,b]of[[-L,-L],[L,-L],[L,L],[-L,L]]){v.set([a,0,b,0,1,0,-1,0,1,1,1,0],j);j+=12}
  const a=rig.tris.length,b=g.i.length,ix=new Uint32Array(a+b+6),f=n+k;ix.set(rig.tris);for(let i=0;i<b;i++)ix[a+i]=g.i[i]+n;ix.set([f,f+2,f+1,f,f+3,f+2],a+b);return{v,ix,n,k}}
// Камера охоплює весь рух. aspect — ширина до висоти.
export function camera(rig,id,aspect,{body=false,pad=1.06}={}){const m=M[id],[yaw,pitch]=m.cam,y=yaw*Math.PI/180,p=pitch*Math.PI/180,d=[Math.sin(y)*Math.cos(p),Math.sin(p),Math.cos(y)*Math.cos(p)],r=norm(cross([0,1,0],d)),u=cross(d,r),fov=.42;
  const pts=[];let lo=[1e9,1e9,1e9],hi=[-1e9,-1e9,-1e9];
  for(const t of m.cycle?[0,.25,.5,.75]:[0,.5,1]){const s=build(rig,id,t);const step=(from,to,st)=>{for(let i=from;i<to;i+=st){const q=[s.v[i*12],s.v[i*12+1],s.v[i*12+2]];if(q[1]<-.05)continue;pts.push(q);for(let k=0;k<3;k++){lo[k]=Math.min(lo[k],q[k]);hi[k]=Math.max(hi[k],q[k])}}};
    if(m.fit==='arm'){for(let i=0;i<s.n;i+=5){const q=[s.v[i*12],s.v[i*12+1],s.v[i*12+2]];if(q[1]>.3)pts.push(q)}}else step(0,s.n,7);if(!body&&m.fit!=='arm'){const a=lo.slice(),b=hi.slice();for(let i=s.n;i<s.n+s.k;i+=3){const q=[s.v[i*12],s.v[i*12+1],s.v[i*12+2]];if(q[1]<0||q[1]>b[1]+.14||q[1]<a[1]-.25)continue;const X=m.wide??.44;if(q[0]<a[0]-X||q[0]>b[0]+X||q[2]<a[2]-X||q[2]>b[2]+X)continue;pts.push(q)}}}
  // Відстань і центр: ітеративно під перспективу.
  for(const q of pts)for(let k=0;k<3;k++){lo[k]=Math.min(lo[k],q[k]);hi[k]=Math.max(hi[k],q[k])}let at=mul(add(lo,hi),.5),D=5;const th=Math.tan(fov/2);
  for(let i=0;i<12;i++){let x0=1e9,x1=-1e9,y0=1e9,y1=-1e9;for(const q of pts){const e=sub(q,at),z=D-dot(e,d),x=dot(e,r)/z,w=dot(e,u)/z;x0=Math.min(x0,x);x1=Math.max(x1,x);y0=Math.min(y0,w);y1=Math.max(y1,w)}
    at=add(at,add(mul(r,(x0+x1)/2*D),mul(u,(y0+y1)/2*D)));D*=Math.max((y1-y0)/2/th,(x1-x0)/2/th/aspect)*pad}
  return{eye:add(at,mul(d,D)),at,fov,radius:2.1}}