// Рендер WebGL2: м'які тіні від великого джерела й неба накопичуються за багато проходів.
import{add,sub,mul,dot,cross,norm,len}from'./rig.js';
const look=(e,c,u)=>{const z=norm(sub(e,c)),x=norm(cross(u,z)),y=cross(z,x);return[x[0],y[0],z[0],0,x[1],y[1],z[1],0,x[2],y[2],z[2],0,-dot(x,e),-dot(y,e),-dot(z,e),1]};
const m4=(a,b)=>{const r=new Array(16).fill(0);for(let c=0;c<4;c++)for(let i=0;i<4;i++)for(let k=0;k<4;k++)r[c*4+i]+=a[k*4+i]*b[c*4+k];return r};
const persp=(f,a,n,g)=>{const t=1/Math.tan(f/2);return[t/a,0,0,0,0,t,0,0,0,0,(g+n)/(n-g),-1,0,0,2*g*n/(n-g),0]};
const ortho=(r,n,g)=>[1/r,0,0,0,0,1/r,0,0,0,0,-2/(g-n),0,0,0,-(g+n)/(g-n),1];
const VS=`#version 300 es
layout(location=0)in vec3 p;layout(location=1)in vec3 n;layout(location=2)in vec2 uv;layout(location=3)in vec4 col;
uniform mat4 vp,A,B;uniform vec4 jit;out vec3 P,N;out vec2 T;out vec4 C,SA,SB;
void main(){P=p;N=n;T=uv;C=col;SA=A*vec4(p+n*.004,1.);SB=B*vec4(p+n*.006,1.);gl_Position=vp*vec4(p,1.);gl_Position.xy+=jit.xy*gl_Position.w;}`;
const FS=`#version 300 es
precision highp float;precision highp sampler2DShadow;
in vec3 P,N;in vec2 T;in vec4 C,SA,SB;out vec4 o;
uniform sampler2D alb,hgt;uniform sampler2DShadow sa,sb;uniform vec3 la,lb,eye;uniform float floorOn;uniform vec2 res;
float soft(sampler2DShadow s,vec4 c){vec3 q=c.xyz/c.w*.5+.5;q.z-=.001;float r=0.;for(int i=0;i<16;i++){float a=float(i)*2.4+c.x*37.,d=sqrt((float(i)+.5)/16.)*.021;r+=texture(s,vec3(q.xy+d*vec2(cos(a),sin(a)),q.z));}return r/16.;}
float sh(sampler2DShadow s,vec4 c){vec3 q=c.xyz/c.w*.5+.5;q.z-=.0009;return texture(s,q);}
void main(){
 vec3 n=normalize(N);
 vec3 v=normalize(eye-P);
 if(floorOn>.5){float k=soft(sa,SA),s=soft(sb,SB);float r=.36*k+.64*(1.-2.*max(lb.y,0.)*(1.-s));o=vec4(0.,0.,0.,(1.-r)*.72*smoothstep(3.2,1.2,length(P.xz)*.55));vec2 q=gl_FragCoord.xy/res;o.a*=smoothstep(0.,.11,min(min(q.x,1.-q.x),min(q.y,1.-q.y)));return;}
 if(dot(n,v)<-.25&&T.x<-.5&&C.a<0.)n=-n;
 vec3 a=C.rgb;float gloss=abs(C.a);
 if(T.x>-.5){a=pow(texture(alb,T).rgb,vec3(2.2));gloss=.22;
  vec3 dx=dFdx(P),dy=dFdy(P);vec2 ux=dFdx(T),uy=dFdy(T);float h=texture(hgt,T).r,hx=texture(hgt,T+ux).r-h,hy=texture(hgt,T+uy).r-h;
  vec3 r1=cross(dy,n),r2=cross(n,dx);float det=dot(dx,r1);vec3 g=sign(det)*(hx*r1+hy*r2);vec3 m=normalize(abs(det)*n-.0075*g);if(!any(isnan(m)))n=m;}
 else if(T.x<-1.5){a=vec3(.62);gloss=.5;}
 float na=max(dot(n,la),0.),nb=max(dot(n,lb),0.);
 float ka=na*(na>0.?sh(sa,SA):0.),kb=nb*(nb>0.?sh(sb,SB):0.);
 vec3 hv=normalize(la+v);float ex=mix(12.,140.,gloss);
 float sp=pow(max(dot(n,hv),0.),ex)*(ex+8.)*.012*gloss*ka;
 float rim=pow(1.-max(dot(n,v),0.),3.)*.10*(.4+gloss);
 vec3 c=a*(1.35*ka*vec3(1.,.985,.96)+1.62*kb*vec3(.95,.98,1.)+.10)+sp+rim*(.3+kb);
 o=vec4(c,1.);}`;
const DS=`#version 300 es
layout(location=0)in vec3 p;uniform mat4 vp;void main(){gl_Position=vp*vec4(p,1.);}`, DF=`#version 300 es
precision highp float;out vec4 o;void main(){o=vec4(1.);}`;
const QS=`#version 300 es
out vec2 t;void main(){vec2 q=vec2(gl_VertexID==1?3.:-1.,gl_VertexID==2?3.:-1.);t=q*.5+.5;gl_Position=vec4(q,0.,1.);}`;
const CF=`#version 300 es
precision highp float;uniform sampler2D s;in vec2 t;out vec4 o;void main(){o=texture(s,t);}`;
const TF=`#version 300 es
precision highp float;uniform sampler2D s;uniform float white;in vec2 t;out vec4 o;
vec3 tone(vec3 x){x*=.92;return clamp((x*(2.51*x+.03))/(x*(2.43*x+.59)+.14),0.,1.);}
void main(){vec4 q=texture(s,t);q/=max(1.,q.a>0.?1.:1.);float a=clamp(q.a,0.,1.);vec3 c=a>0.?q.rgb/max(a,.0001):vec3(0.);c=pow(tone(c),vec3(1./2.2));
 if(white>.5){o=vec4(c*a+vec3(1.)*(1.-a),1.);}else o=vec4(c*a,a);}`;
export class Stage{
  constructor(w,h,shadow=2048){
    const c=this.canvas=new OffscreenCanvas(w,h),g=this.g=c.getContext('webgl2',{alpha:true,premultipliedAlpha:true,antialias:false,preserveDrawingBuffer:true});
    if(!g)throw Error('no webgl2');for(const e of['EXT_color_buffer_float','EXT_float_blend','OES_texture_float_linear'])if(!g.getExtension(e))console.log('no '+e);
    const d=g.getExtension('WEBGL_debug_renderer_info');this.gpu=d?g.getParameter(d.UNMASKED_RENDERER_WEBGL):'?';
    this.w=w;this.h=h;this.sz=shadow;
    this.main=this.prog(VS,FS);this.depth=this.prog(DS,DF);this.copy=this.prog(QS,CF);this.tone=this.prog(QS,TF);
    this.va=g.createVertexArray();g.bindVertexArray(this.va);this.vb=g.createBuffer();this.ib=g.createBuffer();
    g.bindBuffer(g.ARRAY_BUFFER,this.vb);g.bindBuffer(g.ELEMENT_ARRAY_BUFFER,this.ib);
    [[0,3,0],[1,3,12],[2,2,24],[3,4,32]].forEach(([l,n,o])=>{g.enableVertexAttribArray(l);g.vertexAttribPointer(l,n,g.FLOAT,false,48,o)});
    this.empty=g.createVertexArray();
    this.fa=this.shadow();this.fb=this.shadow();
    this.one=this.target(g.RGBA16F,g.HALF_FLOAT,true);this.sum=this.target(g.RGBA32F,g.FLOAT,false);
  }
  prog(v,f){const g=this.g,p=g.createProgram();for(const[t,s]of[[g.VERTEX_SHADER,v],[g.FRAGMENT_SHADER,f]]){const o=g.createShader(t);g.shaderSource(o,s);g.compileShader(o);if(!g.getShaderParameter(o,g.COMPILE_STATUS))throw Error(g.getShaderInfoLog(o));g.attachShader(p,o)}
    g.linkProgram(p);if(!g.getProgramParameter(p,g.LINK_STATUS))throw Error(g.getProgramInfoLog(p));const u={};for(let i=0,n=g.getProgramParameter(p,g.ACTIVE_UNIFORMS);i<n;i++){const a=g.getActiveUniform(p,i).name;u[a]=g.getUniformLocation(p,a)}return{p,u}}
  shadow(){const g=this.g,t=g.createTexture();g.bindTexture(g.TEXTURE_2D,t);g.texStorage2D(g.TEXTURE_2D,1,g.DEPTH_COMPONENT32F,this.sz,this.sz);
    for(const[k,v]of[[g.TEXTURE_MIN_FILTER,g.LINEAR],[g.TEXTURE_MAG_FILTER,g.LINEAR],[g.TEXTURE_COMPARE_MODE,g.COMPARE_REF_TO_TEXTURE],[g.TEXTURE_WRAP_S,g.CLAMP_TO_EDGE],[g.TEXTURE_WRAP_T,g.CLAMP_TO_EDGE]])g.texParameteri(g.TEXTURE_2D,k,v);
    const f=g.createFramebuffer();g.bindFramebuffer(g.FRAMEBUFFER,f);g.framebufferTexture2D(g.FRAMEBUFFER,g.DEPTH_ATTACHMENT,g.TEXTURE_2D,t,0);g.drawBuffers([g.NONE]);return{t,f}}
  target(fmt,type,depth){const g=this.g,t=g.createTexture();g.bindTexture(g.TEXTURE_2D,t);g.texStorage2D(g.TEXTURE_2D,1,fmt,this.w,this.h);for(const k of[g.TEXTURE_MIN_FILTER,g.TEXTURE_MAG_FILTER])g.texParameteri(g.TEXTURE_2D,k,g.NEAREST);
    const f=g.createFramebuffer();g.bindFramebuffer(g.FRAMEBUFFER,f);g.framebufferTexture2D(g.FRAMEBUFFER,g.COLOR_ATTACHMENT0,g.TEXTURE_2D,t,0);
    if(depth){const r=g.createRenderbuffer();g.bindRenderbuffer(g.RENDERBUFFER,r);g.renderbufferStorage(g.RENDERBUFFER,g.DEPTH_COMPONENT24,this.w,this.h);g.framebufferRenderbuffer(g.FRAMEBUFFER,g.DEPTH_ATTACHMENT,g.RENDERBUFFER,r)}return{t,f}}
  texture(old,size,data,rgba){const g=this.g,t=old||g.createTexture();g.bindTexture(g.TEXTURE_2D,t);g.pixelStorei(g.UNPACK_ALIGNMENT,1);
    rgba?g.texImage2D(g.TEXTURE_2D,0,g.RGBA8,size,size,0,g.RGBA,g.UNSIGNED_BYTE,data):g.texImage2D(g.TEXTURE_2D,0,g.R16F,size,size,0,g.RED,g.FLOAT,data);
    g.generateMipmap(g.TEXTURE_2D);g.texParameteri(g.TEXTURE_2D,g.TEXTURE_MIN_FILTER,g.LINEAR_MIPMAP_LINEAR);g.texParameteri(g.TEXTURE_2D,g.TEXTURE_MAG_FILTER,g.LINEAR);return t}
  // vert: Float32Array по 12 чисел, idx: Uint32Array, cam: {eye,at,fov}
  draw(vert,idx,cam,{samples=40,floor=true,white=true}={}){
    const g=this.g;g.bindVertexArray(this.va);g.bindBuffer(g.ARRAY_BUFFER,this.vb);g.bufferData(g.ARRAY_BUFFER,vert,g.DYNAMIC_DRAW);g.bufferData(g.ELEMENT_ARRAY_BUFFER,idx,g.DYNAMIC_DRAW);
    const n=idx.length-6,c=cam.at,R=cam.radius||1.8,vp=m4(persp(cam.fov,this.w/this.h,.1,30),look(cam.eye,cam.at,[0,1,0])),f=norm(sub(cam.at,cam.eye)),rt=norm(cross(f,[0,1,0]));
    const key=norm(add(add(mul(f,-.62),mul(rt,-.62)),[0,1.05,0]));
    g.bindFramebuffer(g.FRAMEBUFFER,this.sum.f);g.clearColor(0,0,0,0);g.clear(g.COLOR_BUFFER_BIT);g.enable(g.DEPTH_TEST);
    for(let i=0;i<samples;i++){
      const h=(b)=>{let r=0,q=1/b,k=i+1;while(k){r+=(k%b)*q;k=Math.floor(k/b);q/=b}return r},a1=h(2),a2=h(3),b1=h(5),b2=h(7);
      const t1=norm(cross(key,[0,1,0])),t2=cross(key,t1),ang=6.283*a1,rr=.26*Math.sqrt(a2),la=norm(add(key,add(mul(t1,Math.cos(ang)*rr),mul(t2,Math.sin(ang)*rr))));
      const cz=1-1.02*((i+.5)/samples),sr=Math.sqrt(1-cz*cz),ph=6.283*b1+i*2.4,lb=norm([Math.cos(ph)*sr,cz,Math.sin(ph)*sr]);
      const sm=(l,o)=>{const m=m4(ortho(R,-6,6),look(add(c,l),c,Math.abs(l[1])>.95?[1,0,0]:[0,1,0]));g.bindFramebuffer(g.FRAMEBUFFER,o.f);g.viewport(0,0,this.sz,this.sz);g.clear(g.DEPTH_BUFFER_BIT);g.useProgram(this.depth.p);g.uniformMatrix4fv(this.depth.u.vp,false,m);g.drawElements(g.TRIANGLES,n,g.UNSIGNED_INT,0);return m};
      const A=sm(la,this.fa),B=sm(lb,this.fb),u=this.main.u;
      g.bindFramebuffer(g.FRAMEBUFFER,this.one.f);g.viewport(0,0,this.w,this.h);g.clear(g.COLOR_BUFFER_BIT|g.DEPTH_BUFFER_BIT);g.useProgram(this.main.p);
      g.uniformMatrix4fv(u.vp,false,vp);g.uniformMatrix4fv(u.A,false,A);g.uniformMatrix4fv(u.B,false,B);g.uniform4f(u.jit,(b1-.5)*2/this.w,(b2-.5)*2/this.h,0,0);
      g.uniform2f(u.res,this.w,this.h);g.uniform3fv(u.la,la);g.uniform3fv(u.lb,lb);g.uniform3fv(u.eye,cam.eye);
      [[this.alb,'alb'],[this.hgt,'hgt'],[this.fa.t,'sa'],[this.fb.t,'sb']].forEach(([t,k],j)=>{g.activeTexture(g.TEXTURE0+j);g.bindTexture(g.TEXTURE_2D,t);g.uniform1i(u[k],j)});
      g.uniform1f(u.floorOn,0);g.drawElements(g.TRIANGLES,n,g.UNSIGNED_INT,0);
      if(floor){g.uniform1f(u.floorOn,1);g.drawElements(g.TRIANGLES,6,g.UNSIGNED_INT,n*4)}
      g.bindFramebuffer(g.FRAMEBUFFER,this.sum.f);g.disable(g.DEPTH_TEST);g.enable(g.BLEND);g.blendColor(1/samples,1/samples,1/samples,1/samples);g.blendFunc(g.CONSTANT_COLOR,g.ONE);
      g.useProgram(this.copy.p);g.bindVertexArray(this.empty);g.activeTexture(g.TEXTURE0);g.bindTexture(g.TEXTURE_2D,this.one.t);g.uniform1i(this.copy.u.s,0);g.drawArrays(g.TRIANGLES,0,3);
      g.disable(g.BLEND);g.enable(g.DEPTH_TEST);g.bindVertexArray(this.va);
    }
    g.bindFramebuffer(g.FRAMEBUFFER,null);g.viewport(0,0,this.w,this.h);g.disable(g.DEPTH_TEST);g.useProgram(this.tone.p);g.bindVertexArray(this.empty);g.activeTexture(g.TEXTURE0);g.bindTexture(g.TEXTURE_2D,this.sum.t);g.uniform1i(this.tone.u.s,0);g.uniform1f(this.tone.u.white,white?1:0);g.drawArrays(g.TRIANGLES,0,3);
    return this.canvas;
  }
}
