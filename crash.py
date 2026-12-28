"""Коротко друкує звіти про аварії застосунку із симулятора."""
import glob, json, os

for path in sorted(glob.glob(os.path.expanduser("~/Library/Logs/DiagnosticReports/Takt*.ips")))[:3]:
    text = open(path, encoding="utf8").read()
    report = json.loads(text[text.index("\n"):])
    print("CRASH", os.path.basename(path), report.get("exception"), report.get("termination"))
    print("CRASH asi", report.get("asi"))
    images = report.get("usedImages", [])
    thread = report["threads"][report.get("faultingThread", 0)]
    for frames in (report.get("lastExceptionBacktrace") or [], thread["frames"]):
        for f in frames[:45]:
            print("CRASH  ", images[f["imageIndex"]].get("name"), f.get("symbol", hex(f["imageOffset"])), f.get("sourceFile", ""), f.get("sourceLine", ""))
        print("CRASH --")