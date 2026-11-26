#!/bin/bash
# Stage the pslibrary 1.0.0 PBE PAW UPFs the W-alloy campaign needs into a Lux project-space directory.
# Run on a LOGIN node (compute nodes have no internet). Downloads only files that are missing; never overwrites.
# usage: MATSIM_PSEUDO_DIR=<target dir on the Lux project space> stage-pseudopotentials-lux.sh
# After downloading it writes SHA256SUMS and SOURCE.txt next to the files. COMPARE the hashes with the
# Frontier copy's SHA256SUMS (same 2026-11-24 download) before trusting the Lux copy: the checked-in
# campaign.yaml says the files are the pslibrary 1.0.0 set, so hashes must agree.
set -euo pipefail
DEST="${MATSIM_PSEUDO_DIR:?set MATSIM_PSEUDO_DIR}"
BASE="${PSEUDO_BASE_URL:-https://pseudopotentials.quantum-espresso.org/upf_files}"
FILES=(
  W.pbe-spn-kjpaw_psl.1.0.0.UPF Ta.pbe-spn-kjpaw_psl.1.0.0.UPF Cr.pbe-spn-kjpaw_psl.1.0.0.UPF
  V.pbe-spnl-kjpaw_psl.1.0.0.UPF Hf.pbe-spn-kjpaw_psl.1.0.0.UPF Mo.pbe-spn-kjpaw_psl.1.0.0.UPF
  Re.pbe-spn-kjpaw_psl.1.0.0.UPF Os.pbe-spn-kjpaw_psl.1.0.0.UPF
  H.pbe-kjpaw_psl.1.0.0.UPF He.pbe-kjpaw_psl.1.0.0.UPF
)
mkdir -p "${DEST}"
cd "${DEST}"
for f in "${FILES[@]}"; do
  if [[ -s "${f}" ]]; then echo "have ${f}"; continue; fi
  curl -sfS --retry 3 -o "${f}.part" "${BASE}/${f}" && mv "${f}.part" "${f}"
  echo "fetched ${f}"
done
sha256sum "${FILES[@]}" > SHA256SUMS
printf 'pslibrary 1.0.0 PBE PAW from %s\nstaged %s on %s\n' "${BASE}" "$(date -u +%FT%TZ)" "$(hostname)" > SOURCE.txt
echo "wrote ${DEST}/SHA256SUMS; compare with the Frontier copy before use"
