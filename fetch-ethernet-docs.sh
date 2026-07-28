#!/usr/bin/env bash
# Fetch the Ethernet-relevant AUTOSAR R25-11 specification PDFs, organized into
# a clean tree:  <DEST>/<RELEASE>/<PLATFORM>/<CATEGORY>/AUTOSAR_..._<Name>.pdf
#
# Usage:   ./fetch-ethernet-docs.sh [DEST_DIR]
#   DEST_DIR defaults to the directory this script lives in.
#   Override release with:  AUTOSAR_RELEASE=R24-11 ./fetch-ethernet-docs.sh /path
#
# Notes:
#  * autosar.org serves individual PDFs at a predictable path, no login needed.
#  * WebFetch/some libs choke on their cert chain; macOS `curl` is fine.
#  * Each entry is existence-probed first; missing names are reported, not fatal
#    (filenames occasionally shift release-to-release).

set -uo pipefail

REL="${AUTOSAR_RELEASE:-R25-11}"
BASE="https://www.autosar.org/fileadmin/standards/${REL}"
DEST="${1:-$(cd "$(dirname "$0")" && pwd)}"
ROOT="${DEST%/}/${REL}"

# Curated Ethernet shortlist for the GM Ethernet Systems Architect role.
# Columns: PLATFORM  CATEGORY  BaseName   (file = AUTOSAR_<PLATFORM>_<CAT>_<Base>.pdf)
read -r -d '' DOCS <<'EOF'
# --- Classic Platform: Ethernet lower stack (data-link / driver) ---
CP SWS EthernetDriver
CP SWS EthernetInterface
CP SWS EthernetSwitchDriver
CP SWS EthernetTransceiverDriver
CP SWS EthernetStateManager
# --- Classic Platform: TCP/IP + sockets + NM + DoIP ---
CP SWS TcpIp
CP SWS SocketAdaptor
CP SWS UDPNetworkManagement
CP SWS DiagnosticOverIP
# Note: LdCom/LargeDataCOM was merged into COM in R25-11 (no standalone doc).
# --- Classic Platform: SOME/IP + time sync ---
CP SWS SOMEIPTransformer
CP SWS TimeSyncOverEthernet
CP SWS SynchronizedTimeBaseManager
CP TR  ReleaseOverview
# --- Foundation: cross-platform protocol specs (the important ones) ---
FO PRS SOMEIPProtocol
FO PRS SOMEIPServiceDiscoveryProtocol
FO PRS TimeSyncOverEthernetProtocol
FO RS  TimeSync
FO EXP SWArchitecturalDecisions
FO TR  ReleaseOverview
# --- Adaptive Platform: ara::com + time sync ---
AP SWS CommunicationManagement
AP SWS TimeSynchronization
AP TR  ReleaseOverview
EOF

echo "AUTOSAR ${REL}  ->  ${ROOT}"
echo "Source: ${BASE}"
echo

ok=0; miss=0; skip=0
missing=()

while IFS= read -r line; do
  line="${line%%#*}"; line="$(echo "$line" | xargs)"   # strip comments/space
  [ -z "$line" ] && continue
  set -- $line; PLAT="$1"; CAT="$2"; NAME="$3"
  file="AUTOSAR_${PLAT}_${CAT}_${NAME}.pdf"
  url="${BASE}/${PLAT}/${file}"
  outdir="${ROOT}/${PLAT}/${CAT}"
  out="${outdir}/${file}"

  if [ -s "$out" ]; then
    echo "  = have   ${PLAT}/${CAT}/${NAME}"; skip=$((skip+1)); continue
  fi
  mkdir -p "$outdir"
  # HEAD probe, then download with resume + retry.
  code="$(curl -sS -o /dev/null -w '%{http_code}' -I --max-time 30 "$url" 2>/dev/null)"
  if [ "$code" = "200" ]; then
    if curl -fsS --retry 3 --retry-delay 2 -C - --max-time 300 -o "$out" "$url"; then
      kb=$(( $(wc -c < "$out") / 1024 ))
      printf "  + %-4s %-4s %-34s %6s KB\n" "$PLAT" "$CAT" "$NAME" "$kb"; ok=$((ok+1))
    else
      echo "  ! download failed: $file"; rm -f "$out"; missing+=("$file"); miss=$((miss+1))
    fi
  else
    echo "  ? not found ($code): $file"; rmdir "$outdir" 2>/dev/null
    missing+=("$file"); miss=$((miss+1))
  fi
done <<< "$DOCS"

echo
echo "Done: ${ok} downloaded, ${skip} already present, ${miss} missing."
if [ "${#missing[@]}" -gt 0 ]; then
  echo "Missing (name may have changed this release — check the CP/AP/FO ReleaseOverview PDF):"
  printf '   - %s\n' "${missing[@]}"
fi
echo
echo "Tree:"
find "$ROOT" -name '*.pdf' 2>/dev/null | sed "s|${ROOT}/|   |" | sort
