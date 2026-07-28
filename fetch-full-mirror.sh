#!/usr/bin/env bash
# Full AUTOSAR R25-11 mirror (CP + AP + FO, every document).
# Strategy: enumerate filenames from the three ReleaseOverview PDFs, HEAD-validate
# each candidate (+ trimmed fallbacks to strip changelog pollution), download hits
# into  <DEST>/<REL>/<PLAT>/<CAT>/  in parallel.
#
# Usage:  ./fetch-full-mirror.sh [DEST_DIR]   (default: dir of this script)
# Requires the CP/AP/FO ReleaseOverview PDFs already present under DEST/REL/*/TR/.
# Re-runnable: existing non-empty files are skipped.

set -uo pipefail
REL="${AUTOSAR_RELEASE:-R25-11}"
BASE="https://www.autosar.org/fileadmin/standards/${REL}"
DEST="${1:-$(cd "$(dirname "$0")" && pwd)}"
ROOT="${DEST%/}/${REL}"
JOBS="${JOBS:-14}"
CAND="$(mktemp)"; trap 'rm -f "$CAND"' EXIT

echo "Enumerating documents from ReleaseOverview PDFs under ${ROOT} ..."
python3 - "$ROOT" > "$CAND" <<'PY'
import re, zlib, glob, os, sys
root=sys.argv[1]
CATS="SWS|SRS|RS|TR|EXP|TPS|PRS|MMOD|ASWS|AUP|PDS|MOD|EXR"
PLAT="CP|AP|FO"
pat=re.compile(rf"AUTOSAR_({PLAT})_({CATS})_([A-Za-z0-9]+?)(?=({PLAT})({CATS})[A-Z]|AUTOSAR_|$)")
# changelog words that get glued onto names; used to make trimmed fallbacks
NOISE=("Initialrelease","Initialrelease","Renaming","Renamed","Rename","Updated",
       "Update","Added","Removed","Changed","Editorial","Minor","Reworked","Moved",
       "Merged","Clarified","Corrected","Introduced","Specification","Document")
cands={}
for pdf in sorted(glob.glob(os.path.join(root,"*/TR/*ReleaseOverview.pdf"))):
    data=open(pdf,"rb").read()
    runs=[]
    for m in re.finditer(rb"stream\r?\n(.*?)endstream", data, re.S):
        try: dec=zlib.decompress(m.group(1).strip(b"\r\n"))
        except: continue
        runs+= [r.decode("latin-1","ignore") for r in re.findall(rb"\(((?:[^()\\]|\\.)*)\)", dec)]
    blob="".join(runs)
    for pl,cat,name,_,_ in pat.findall(blob):
        variants={name}
        # trim any glued changelog noun to recover the real (shorter) name
        for w in NOISE:
            i=name.find(w)
            if i>2: variants.add(name[:i])
        for v in variants:
            if len(v)>=2:
                cands.setdefault((pl,cat,v),None)
for (pl,cat,name) in sorted(cands):
    print(f"{pl}\t{cat}\t{name}")
PY

total=$(wc -l < "$CAND" | xargs)
echo "  $total candidate names (incl. trimmed fallbacks). Validating + downloading with $JOBS parallel workers ..."
echo

logdir="$(mktemp -d)"; trap 'rm -f "$CAND"; rm -rf "$logdir"' EXIT
export BASE ROOT logdir

dl() {
  local pl="$1" cat="$2" name="$3"
  local file="AUTOSAR_${pl}_${cat}_${name}.pdf"
  local url="${BASE}/${pl}/${file}"
  local out="${ROOT}/${pl}/${cat}/${file}"
  [ -s "$out" ] && { echo "have" >>"$logdir/have"; return; }
  local code
  code=$(curl -sS -o /dev/null -w '%{http_code}' -I --max-time 25 "$url" 2>/dev/null)
  if [ "$code" = "200" ]; then
    mkdir -p "${ROOT}/${pl}/${cat}"
    if curl -fsS --retry 3 --retry-delay 2 -C - --max-time 300 -o "$out" "$url" 2>/dev/null; then
      echo "$file" >>"$logdir/ok"
    else
      echo "$file" >>"$logdir/fail"
    fi
  fi
}
export -f dl

# feed "PLAT CAT NAME" triples to parallel workers
tr '\t' ' ' < "$CAND" | xargs -P "$JOBS" -L1 bash -c 'dl "$@"' _

ok=$(wc -l 2>/dev/null < "$logdir/ok" | xargs); ok=${ok:-0}
have=$(wc -l 2>/dev/null < "$logdir/have" | xargs); have=${have:-0}
echo "Downloaded: $ok new, $have already present."
echo
echo "Per platform/category on disk:"
find "$ROOT" -mindepth 2 -maxdepth 2 -type d 2>/dev/null | sort | while read -r d; do
  printf "   %-10s %3d\n" "${d#$ROOT/}" "$(find "$d" -name '*.pdf' | wc -l | xargs)"
done
echo
echo "Grand total: $(find "$ROOT" -name '*.pdf' | wc -l | xargs) PDFs, $(du -sh "$ROOT" | cut -f1)"
