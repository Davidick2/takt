"""Independent resource and numerical reference checks. Does not run Swift."""
import csv, io, json, struct, itertools, unittest, os
from pathlib import Path
from decimal import Decimal as D
from datetime import datetime, timedelta
from collections import Counter
os.chdir(Path(__file__).parent)
def read(f): return Path(f).read_text(encoding="utf-8")
def dec(s): return D(s.replace(",","."))
catalog=list(csv.reader(io.StringIO(read("Core/Sources/TaktCore/Data/catalog.tsv")),delimiter="\t"))
ex={r[0]:r for r in catalog}
class Verification(unittest.TestCase):
 def test_catalog(self):
  self.assertGreaterEqual(len(ex),100)
  self.assertEqual(len(ex),len(catalog))
  for r in catalog:
   self.assertEqual(len(r),11)
   # Ізольована вправа може не мати допоміжних м'язів, решта полів обов'язкова.
   self.assertTrue(all(r[:5]+r[6:]),r[0])
   self.assertIn(r[-1],"load sides time cardio pair extra body".split())
  for q in ["жим лежачи","bench press","press banca"]:
   self.assertIn(q," ".join(ex["bench"]).lower())
  self.assertNotEqual(ex['row'][-1],ex['one'][-1])
 @unittest.skipUnless(Path("Private/Days.takt").exists(),"no private resource")
 def test_plan(self):
  total,alt=Counter(),Counter()
  chest,seen=0,set()
  for line in read("Private/Days.takt").splitlines():
   if line.startswith("?"): continue
   d,name,key,w,n,lo,hi,sec,speed,grade,note=line.split("|")
   self.assertIn(key,ex)
   self.assertNotIn((d,key),seen); seen.add((d,key))
   self.assertTrue(0<int(lo)<=int(hi))
   self.assertTrue(0<=int(sec)<=3600)
   if key=="walk":
    self.assertEqual(int(lo),600 if d=="4" else 1200); continue
   self.assertTrue(dec(w)>0 if w else key=="fly")
   total[d]+=int(n)
   if ex[key][4]=="Груди":chest+=int(n)
   if (d,key)!=("6","wrist"):alt[d]+=int(n)-int((d,key)==("2","lat"))
  self.assertEqual(list(total.values()),[26,23,28])
  self.assertEqual(list(alt.values()),[25,23,26])
  self.assertEqual(chest,10)
 def test_plates(self):
  stock=[20,20,10,5,2.5,1.25]
  ways={}
  for n in range(len(stock)+1):
   for xs in itertools.combinations(stock,n): ways.setdefault(20+2*sum(xs),xs)
  self.assertEqual(ways[125],(20,20,10,2.5))
  self.assertNotIn(126,ways)
  self.assertNotIn(200,ways)
 def test_timer(self):
  now=datetime(2026,1,1)
  end=now+timedelta(seconds=180+30)
  self.assertEqual((end-now-timedelta(seconds=40+50)).total_seconds(),120)
 def test_volume(self):
  self.assertEqual(dec("87,6"),dec("87.6"))
  self.assertEqual(26*10*2,520)
  self.assertEqual(26*10+25*8,460)
  x,y=[70*sum(r) for r in [(8,8,6),(8,8,7)]]
  self.assertEqual((x,y,y-x),(1540,1610,70))
 def test_moves(self):
  for row in catalog:
   if len(row)==11:
    for t,mark in [("mp4",b"ftyp"),("webp",b"WEBP")]:
     self.assertIn(mark,(Path("App/Moves")/(row[0]+"."+t)).read_bytes()[:16],row[0])
 def test_resources(self):
  for target in ["App","Watch"]:
   data=(Path(target)/"Assets.xcassets/AppIcon.appiconset/Icon.png").read_bytes()
   self.assertEqual(struct.unpack(">II",data[16:24]),(1024,1024))
   self.assertEqual(data[25],2)
  for f in Path(".").glob("*/Assets.xcassets/**/Contents.json"): self.assertEqual(json.loads(read(f))["info"]["version"],1)
  strings=json.loads(read("Localizable.xcstrings"))
  self.assertEqual(strings["sourceLanguage"],"uk")
  for key in ["Сьогодні","Вправи","Історія","Музика","Профіль","Почати","Продовжити"]:
   self.assertIn(key,strings["strings"])
 def test_spotify_contract(self):
  s=read("App/Spotify.swift")
  self.assertIn("ua.takt.journal.connect://oauth/spotify",s)
  for f in ["Settings.xcconfig","Local.xcconfig.example"]:
   self.assertIn("ua.takt.journal.connect://oauth/spotify",read(f).replace("$()",""))
  self.assertIn("ua.takt.journal.connect",read("project.yml"))
  for t in ["S256","user-read-playback-state","user-modify-playback-state","playlist-read-private","QUOTA_EXCEEDED","Retry-After","context_uri","player/devices","case 401","case 404","case 403","case 429","case 204"]: self.assertIn(t,s)
  self.assertNotIn("client_secret",s.lower())
 def test_contrast(self):
  def lum(s):
   x=[int(s[i:i+2],16)/255 for i in [0,2,4]]
   return sum(c*(v/12.92 if v<=.04045 else ((v+.055)/1.055)**2.4) for c,v in zip([.2126,.7152,.0722],x))
  hues=['7A35B8','2B55DF','0A6C8C','B3236B','7A5A12','0B7355','4A45C0']
  theme=read("App/Theme.swift")
  for h in hues: self.assertIn("0x"+h,theme)
  for a,b in [('FFFFFF',h) for h in hues]+[('14161C','FF7F4D'),('14161C','35D483'),('14161C','FFC83D'),('FFFFFF','1A1D25'),('A9AFBC','1A1D25'),('A9AFBC','2A2E39'),('FF9D75','1A1D25'),('FF9D75','2A2E39'),('FFC83D','1A1D25'),('FFFFFF','143F2D'),('171A21','F2F3F7'),('565C68','E8EAF0'),('A8380B','F2F3F7'),('A8380B','E8EAF0'),('8A5600','FFFFFF'),('171A21','CDF3DC')]:
   self.assertGreater((max(lum(a),lum(b))+.05)/(min(lum(a),lum(b))+.05),4.5,a+" "+b)
if __name__=="__main__":unittest.main(verbosity=2)
