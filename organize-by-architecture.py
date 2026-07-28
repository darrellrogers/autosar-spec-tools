#!/usr/bin/env python3
"""
Reorganize the AUTOSAR R25-11 mirror into AUTOSAR's OWN architecture taxonomy
(as presented on the Classic/Adaptive/Foundation standards pages).

AUTOSAR tags each document with one or more `architectureElement` facets in its
Solr index. This script queries those facets, assigns every doc to the HIGHEST
-PRIORITY group it belongs to (first match wins, so specific runtime clusters beat
generic tags), and files it under  <PLAT>/<NN Group>/ . Filenames are unchanged
(they already encode the doc type: SWS/PRS/RS/EXP/TPS/TR).

Bonus: any doc a facet lists but the local mirror lacks is downloaded, so the
result is a complete, authoritatively-grouped R25-11 mirror. Leftovers with no
facet fall back to the platform's 'General' group. Re-runnable.

Usage:  python3 organize-by-architecture.py [DEST_DIR]     (default: script dir)
HTTP goes through `curl` (python.org SSL can't verify autosar.org's chain).
"""
import os, re, sys, subprocess, urllib.parse, shutil, html

REL       = os.environ.get("AUTOSAR_RELEASE", "R25-11")
DEST      = sys.argv[1] if len(sys.argv) > 1 else os.path.dirname(os.path.abspath(__file__))
ROOT      = os.path.join(DEST, REL)
FILEADMIN = f"https://www.autosar.org/fileadmin/standards/{REL}"
SEARCH    = "https://www.autosar.org/search"

# Priority-ordered groups. First group (in list order) that claims a doc wins.
# Folder = "<NN> <name>"; facets are AUTOSAR's own architectureElement values.
GROUPS = {
 "CP": [
  ("Application Interfaces", ["Application Interfaces","AI-General","Body and Comfort",
        "Chassis","Powertrain","Mulitmedia and Telematics","Occupant and Pedestrian Safety",
        "Vehicle Motion Control Interface"]),
  ("Runtime Environment", ["Run Time Environment","RTE"]),
  ("System Services", ["System Services","Mode Management","Global Time Services","Global Time"]),
  ("Diagnostic Services", ["Diagnostic Services"]),
  ("Crypto Services", ["Crypto Services","Crypto Hardware Service"]),
  ("Memory Services", ["Memory Services"]),
  ("Communication Services", ["Communication Services"]),
  ("Off-board Communication Services", ["Off-board Communication Services","V2X Services"]),
  ("IO Hardware Abstraction", ["I/O HW Abstraction"]),
  ("Onboard Device Abstraction", ["Onboard Device Abstraction"]),
  ("Memory Hardware Abstraction", ["Memory HW Abstraction"]),
  ("Crypto Hardware Abstraction", ["Crypto HW Abstraction"]),
  ("Communication Hardware Abstraction", ["Communication HW Abstraction"]),
  ("Microcontroller Drivers", ["Microcontroller Drivers"]),
  ("Communication Drivers", ["Communication Drivers"]),
  ("Memory Drivers", ["Memory Drivers","Memory Driver"]),
  ("Crypto Drivers", ["Crypto Drivers"]),
  ("Wireless Communication Drivers", ["Wireless Communication Drivers"]),
  ("IO Drivers", ["I/O Drivers"]),
  ("Libraries", ["Libraries"]),
  ("Methodology and Templates", ["Methodology and Templates","Methodology","Templates"]),
  ("Safety and Security", ["Safety","Security"]),
  ("General and Types", ["BSW General","General"]),
  ("Release Documentation", ["Release Documentation"]),
 ],
 "AP": [
  ("Introduction", ["Introduction"]),
  ("Application APIs", ["Application","APIs"]),
  ("Runtime and Core", ["Runtime","Adaptive Core","Execution Management","State Management",
        "Operating System Interface","Platform Health Management"]),
  ("Communication", ["Communication","Communication Management","Communication Services",
        "Network Management","DDS","Log and Trace"]),
  ("Storage and Persistency", ["Storage","Persistency"]),
  ("Security and IAM", ["Security","Identity Access Management","Update and Configuration Management"]),
  ("Cryptography", ["Cryptography"]),
  ("Safety", ["Safety"]),
  ("Diagnostics", ["Diagnostics","Diagnostic Services"]),
  ("Configuration and Manifest", ["Configuration","Manifest"]),
  ("Adaptive Services and Foundation", ["Adaptive Services","Adaptive Foundation","System Services"]),
  ("Common Documents and Libraries", ["Common Documents","Language Binding For Modeled APdatatypes"]),
  ("Methodology and Templates", ["Methodology and Templates","Methodology","Templates","System Tests"]),
  ("Release Documentation", ["Release Documentation","General"]),
 ],
 "FO": [
  ("Objectives and Main Requirements", ["Objectives and Main Requirements"]),
  ("Software Architecture", ["Software Architecture"]),
  ("Protocols", ["Protocols","Communication","Communication Management","Communication Services",
        "Network Management","Log And Trace"]),
  ("Safety and Health", ["Safety","Health Monitoring","Platform Health Management"]),
  ("Security", ["Security"]),
  ("Diagnostics", ["Diagnostics"]),
  ("Methodology and Templates", ["Methodology and Templates","Templates"]),
  ("General and Release", ["General","Common Documents","System Services","Release Documentation"]),
 ],
}
FALLBACK = {"CP":"General and Types","AP":"Release Documentation","FO":"General and Release"}

def get(url):
    r = subprocess.run(["curl","-fsSL","--max-time","45",url], capture_output=True, timeout=60)
    if r.returncode: raise RuntimeError(f"curl {r.returncode}")
    return r.stdout.decode("utf-8","ignore")

def docs_for(plat, facet):
    found, page, stale = set(), 0, 0
    while page < 25 and stale < 2:
        qs = urllib.parse.urlencode({
            "tx_solr[filter][1]": f"platform:{plat}",
            "tx_solr[filter][2]": f"arhitectureElement:{facet}",
            "tx_solr[filter][3]": f"category:{REL}",
            "tx_solr[page]": page})
        try: h = get(f"{SEARCH}?{qs}")
        except Exception: break
        names = set(re.findall(rf"AUTOSAR_{plat}_[A-Za-z0-9]+_[A-Za-z0-9]+\.pdf", h))
        new = names - found; found |= names
        stale = stale+1 if not new else 0; page += 1
    return found

def download(plat, fname, dest_dir):
    os.makedirs(dest_dir, exist_ok=True)
    out = os.path.join(dest_dir, fname)
    r = subprocess.run(["curl","-fsS","--retry","3","--max-time","180","-o",out,
                        f"{FILEADMIN}/{plat}/{fname}"], capture_output=True)
    if r.returncode == 0 and os.path.getsize(out) > 0: return True
    if os.path.exists(out): os.remove(out)
    return False

def main():
    if not os.path.isdir(ROOT): sys.exit(f"Not found: {ROOT}")
    disk = {fn: os.path.join(dp,fn) for dp,_,fs in os.walk(ROOT) for fn in fs
            if fn.lower().endswith(".pdf")}
    assigned, report, fetched = {}, {}, []

    for plat in ("CP","AP","FO"):
        for idx,(folder,facets) in enumerate(GROUPS[plat], 1):
            names = set()
            for f in facets:
                names |= docs_for(plat, f)
            tgt = os.path.join(ROOT, plat, f"{idx:02d} {folder}")
            placed = 0
            for fn in sorted(names):
                if fn in assigned: continue          # higher-priority group already took it
                assigned[fn] = f"{plat}/{idx:02d} {folder}"
                if fn in disk:
                    src = disk[fn]; dst = os.path.join(tgt, fn)
                    if os.path.abspath(src) != os.path.abspath(dst):
                        os.makedirs(tgt, exist_ok=True); shutil.move(src, dst); disk[fn]=dst
                    placed += 1
                elif download(plat, fn, tgt):
                    disk[fn] = os.path.join(tgt, fn); fetched.append(fn); placed += 1
            if names: report[f"{plat}/{idx:02d} {folder}"] = placed

    # leftovers on disk with no facet -> platform fallback group
    fb = 0
    for fn, path in list(disk.items()):
        if fn in assigned: continue
        m = re.match(r"AUTOSAR_(CP|AP|FO)_", fn); plat = m.group(1) if m else "FO"
        names=[g for g in GROUPS[plat]]  # locate fallback index
        fbname=FALLBACK[plat]; idx=[i for i,(f,_) in enumerate(GROUPS[plat],1) if f==fbname][0]
        tgt = os.path.join(ROOT, plat, f"{idx:02d} {fbname}")
        dst = os.path.join(tgt, fn)
        if os.path.abspath(path)!=os.path.abspath(dst):
            os.makedirs(tgt, exist_ok=True); shutil.move(path, dst)
        report[f"{plat}/{idx:02d} {fbname}"] = report.get(f"{plat}/{idx:02d} {fbname}",0)+1
        fb += 1

    # prune emptied category dirs
    for dp,_,_ in os.walk(ROOT, topdown=False):
        if os.path.isdir(dp) and not os.listdir(dp) and os.path.abspath(dp)!=os.path.abspath(ROOT):
            try: os.rmdir(dp)
            except OSError: pass

    print(f"\nAUTOSAR architecture taxonomy under {ROOT}\n")
    for k in sorted(report): print(f"   {k:52} {report[k]:3d}")
    if fetched:
        print(f"\n   Fetched {len(fetched)} docs Solr listed but the mirror lacked:")
        for fn in sorted(fetched): print(f"      + {fn}")
    if fb: print(f"\n   {fb} unfaceted doc(s) sent to platform fallback group.")
    tot = sum(len(fs) for _,_,fs in os.walk(ROOT))
    print(f"\n   Grand total on disk: {tot} PDFs")

if __name__ == "__main__":
    main()
