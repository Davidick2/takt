// Найпростіший контейнер MP4 для одного відеоряду H.264.
const B=(...a)=>{const n=a.reduce((s,x)=>s+x.length,0),r=new Uint8Array(n);let o=0;for(const x of a){r.set(x,o);o+=x.length}return r};
const u8=(...a)=>Uint8Array.from(a),u16=x=>u8(x>>8&255,x&255),u32=x=>u8(x>>>24&255,x>>>16&255,x>>>8&255,x&255),str=s=>Uint8Array.from(s,c=>c.charCodeAt(0));
const box=(t,...a)=>{const b=B(...a);return B(u32(b.length+8),str(t),b)},zero=n=>new Uint8Array(n),mat=B(u32(65536),zero(12),u32(65536),zero(12),u32(1<<30));
export function mux(chunks,conf,w,h,fps){
  const ts=fps*512,d=512,n=chunks.length,D=n*d,cs=conf.colorSpace||{},pr={bt709:1,smpte170m:6}[cs.primaries]||1,tf={bt709:1,smpte170m:6,'iec61966-2-1':13}[cs.transfer]||1,mx={bt709:1,smpte170m:6}[cs.matrix]||1;
  const avc1=box('avc1',zero(6),u16(1),zero(16),u16(w),u16(h),u32(0x480000),u32(0x480000),u32(0),u16(1),zero(32),u16(24),u16(0xffff),box('avcC',new Uint8Array(conf.description)),box('colr',str('nclx'),u16(pr),u16(tf),u16(mx),u8(cs.fullRange?128:0)));
  const keys=chunks.map((c,i)=>c.key?i+1:0).filter(Boolean);
  const make=off=>box('moov',box('mvhd',zero(12),u32(ts),u32(D),u32(65536),u16(256),zero(10),mat,zero(24),u32(2)),box('trak',box('tkhd',u32(3),zero(8),u32(1),zero(4),u32(D),zero(8),zero(8),mat,u32(w*65536),u32(h*65536)),
    box('mdia',box('mdhd',zero(12),u32(ts),u32(D),u16(0x55c4),u16(0)),box('hdlr',zero(8),str('vide'),zero(12),str('Takt\0')),box('minf',box('vmhd',u32(1),zero(8)),box('dinf',box('dref',zero(4),u32(1),box('url ',u32(1)))),
      box('stbl',box('stsd',zero(4),u32(1),avc1),box('stts',zero(4),u32(1),u32(n),u32(d)),box('stss',zero(4),u32(keys.length),...keys.map(u32)),box('stsc',zero(4),u32(1),u32(1),u32(n),u32(1)),box('stsz',zero(8),u32(n),...chunks.map(c=>u32(c.data.length))),box('stco',zero(4),u32(1),u32(off)))))));
  const ft=box('ftyp',str('mp42'),u32(1),str('mp42isomavc1')),m0=make(0),off=ft.length+m0.length+8;
  return new Blob([ft,make(off),box('mdat',...chunks.map(c=>c.data))],{type:'video/mp4'})}