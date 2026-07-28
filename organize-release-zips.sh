#!/usr/bin/env bash
# Organize a flat dump of AUTOSAR PDFs (e.g. from the full CP/AP/FO release ZIPs)
# into  <DEST>/<PLATFORM>/<CATEGORY>/  by parsing each filename, and build an
# _ethernet-shortlist/ of symlinks to the docs that matter for the GM role.
#
# Usage:  ./organize-release-zips.sh SRC_DIR [DEST_DIR]
#   SRC_DIR  = folder containing extracted AUTOSAR_*.pdf (searched recursively)
#   DEST_DIR = output tree root (default: ./organized)
#
# Filename convention:  AUTOSAR_<PLAT>_<CAT>_<Name>.pdf
#   PLAT in {CP, AP, FO}, CAT in {SWS, PRS, TPS, RS, EXP, TR, MMOD, ...}
# Uses copy (safe). Set MOVE=1 to move instead.

set -uo pipefail

SRC="${1:?usage: organize-release-zips.sh SRC_DIR [DEST_DIR]}"
DEST="${2:-$(pwd)/organized}"
MOVE="${MOVE:-0}"
op="cp -n"; [ "$MOVE" = "1" ] && op="mv -n"

# Ethernet shortlist: base-name fragments that get symlinked into _ethernet-shortlist/
SHORT='EthernetDriver EthernetInterface EthernetSwitchDriver EthernetTransceiverDriver
EthernetStateManager TcpIp SocketAdaptor UDPNetworkManagement DiagnosticOverIP
LargeDataCOMProtocol SOMEIPTransformer TimeSyncOverEthernet SynchronizedTimeBaseManager
SOMEIPProtocol SOMEIPServiceDiscoveryProtocol TimeSyncProtocol
CommunicationManagement TimeSynchronization'

n=0; short=0
mkdir -p "$DEST/_ethernet-shortlist"

while IFS= read -r -d '' f; do
  bn="$(basename "$f")"
  # expect AUTOSAR_<PLAT>_<CAT>_...
  [[ "$bn" == AUTOSAR_* ]] || continue
  IFS='_' read -r _ plat cat _rest <<< "$bn"
  [ -z "${cat:-}" ] && continue
  outdir="$DEST/$plat/$cat"; mkdir -p "$outdir"
  $op "$f" "$outdir/$bn" 2>/dev/null && n=$((n+1))

  for frag in $SHORT; do
    if [[ "$bn" == *"$frag"* ]]; then
      ln -sf "../$plat/$cat/$bn" "$DEST/_ethernet-shortlist/$bn"
      short=$((short+1)); break
    fi
  done
done < <(find "$SRC" -type f -iname 'AUTOSAR_*.pdf' -print0)

echo "Organized $n PDFs into $DEST"
echo "Ethernet shortlist: $short symlinks in $DEST/_ethernet-shortlist/"
echo
echo "By platform/category:"
find "$DEST" -mindepth 2 -maxdepth 2 -type d 2>/dev/null | while read -r d; do
  printf "   %-14s %3d\n" "${d#$DEST/}" "$(find "$d" -name '*.pdf' | wc -l | xargs)"
done | sort
