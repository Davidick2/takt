// М'язи кожної вправи: головні | допоміжні. Назви — смуги з muscles.js.
const TRI='tl tt tm',QUAD='rf vl vm',HAM='bf st',ADD='ad sa',CALF='gl gmm so',ABS='ab0 ab1 ab2 ab3',PULL='trM trL dr bi br',FORE='f1 f2 f3';
const T=`
bench flat smith floor chpress push wide knee incline inclb decline raised|pecs pecu|df ${TRI}
fly dbfly cross lowfly|pecs pecu|df
lat latv under single pull chin weighted neutral|lat ter|${PULL}
row one seated tbar supported band dbrow|lat ter inf|${PULL}
bent|lat ter inf|${PULL} er
ohp mil shoulder arnold kpress|df dm|${TRI} trU
lateral dblat mlat|dm|df trU
reverse revdb revc pullapart|dr|trM inf ter
shrug bshrug mshrug|trU|${FORE}
down v rope tri skull kick trid|${TRI}|
curl preacher hammer bcurl ccurl conc ez spider|bi br|fb
wrist wristb wristd|${FORE}|
hack press singlepress goblet air sm|${QUAD}|gm ${ADD} ${HAM}
squat front|${QUAD}|gm ${ADD} ${HAM} er
sumo|${QUAD}|gm ${ADD} ${HAM}
split lunge rear bulg|${QUAD}|gm gd ${ADD} ${HAM}
ext extone|${QUAD}|
legcurl lying standing|${HAM}|gl gmm
back|er|gm ${HAM}
rdl drdl good|${HAM}|gm er
dead|gm ${HAM}|er ${QUAD} trU trM
through|gm|${HAM} er
hip bridge hipm|gm gd|${HAM}
adduct adc|${ADD}|
abd abc|gd|gm
calf dbcalf freecalf|${CALF}|
sitcalf|so|gl gmm
crunch floorabs cababs revabs|${ABS}|ob
rotate|ob|${ABS}
chop|ob|${ABS} dm df
plank high|${ABS} ob|df
side|ob|${ABS} gd gm dm
walk run|${QUAD} ${CALF}|gm ${HAM}
stairs elliptic|${QUAD} gm|${HAM} ${CALF}`;
export const WORK={};
for(const l of T.trim().split('\n')){const[a,m,s]=l.split('|'),o={};for(const n of s.split(' '))if(n)o[n]=.5;for(const n of m.split(' '))o[n]=1;for(const i of a.split(' '))WORK[i]=o}