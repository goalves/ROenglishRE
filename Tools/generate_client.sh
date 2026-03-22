#!/usr/bin/env bash
#
# generate_client.sh — Cross-platform (macOS/Linux) alternative to ClientGenerator.bat
#
# Generates a translated RO client folder by layering ROenglishRE translation
# files for a given server mode and client date. The output can then be copied
# into your Ragnarok Online client directory.
#
# Usage:
#   ./generate_client.sh <mode> <client-date> [output-dir]
#
# Arguments:
#   mode         "renewal" or "pre-renewal"
#   client-date  Target ragexe date (e.g. 2021-10-28, 2025-01-22)
#   output-dir   Where to write files (default: ./Client)
#
# Examples:
#   ./generate_client.sh pre-renewal 2025-01-22
#   ./generate_client.sh renewal 2024-04-03 ~/my-ro-client/
#
# Run without arguments to see all available client dates.
#
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
TRANSLATION_DIR="$SCRIPT_DIR/../Translation"

# All supported client dates in order
DATES=(
  "2012-04-10"
  "2015-05-13"
  "2015-10-29"
  "2017-06-14"
  "2017-12-13"
  "2018-06-20"
  "2019-06-05"
  "2020-09-02"
  "2021-10-28"
  "2022-03-30"
  "2022-04-06"
  "2022-06-02"
  "2022-08-31"
  "2022-09-28"
  "2022-12-07"
  "2023-01-18"
  "2023-08-02"
  "2023-09-20"
  "2024-03-11"
  "2024-04-03"
  "2024-05-02"
  "2024-08-07"
  "2024-10-16"
  "2025-01-22"
)

# Index where cumulative patching starts (0-indexed: index 3 = 2017-06-14)
CUMULATIVE_START=3

usage() {
  echo "Usage: $0 <mode> <client-date> [output-dir]"
  echo ""
  echo "Generates a translated RO client folder from ROenglishRE translation files."
  echo ""
  echo "Modes:"
  echo "  renewal       Renewal server"
  echo "  pre-renewal   Pre-Renewal server"
  echo ""
  echo "Client dates:"
  for i in "${!DATES[@]}"; do
    marker=""
    if [[ $i -eq 0 ]]; then marker=" (Pre-Renewal only)"; fi
    if [[ $i -eq 2 ]]; then marker=" (Project Base — no compat patches)"; fi
    printf "  [%2d] %s%s\n" $((i + 1)) "${DATES[$i]}" "$marker"
  done
  echo ""
  echo "Output directory defaults to ./Client"
  echo ""
  echo "Examples:"
  echo "  $0 pre-renewal 2021-10-28"
  echo "  $0 renewal 2024-04-03 /path/to/output"
  exit 1
}

copy_compat() {
  local date="$1"
  local mode_dir="$2" # "Pre-Renewal" or "Renewal"
  local dest="$3"
  local compat_dir="$TRANSLATION_DIR/Compatibility/$date"

  if [[ -d "$compat_dir/$mode_dir" ]]; then
    echo "  Applying compatibility patch: $date ($mode_dir)"
    cp -R "$compat_dir/$mode_dir/" "$dest/"
  elif [[ -d "$compat_dir" ]]; then
    echo "  Applying compatibility patch: $date"
    cp -R "$compat_dir/" "$dest/"
  else
    echo "  Skipping $date (no compatibility folder found)"
  fi
}

# --- Parse arguments ---

if [[ $# -lt 2 ]]; then
  usage
fi

MODE_ARG="${1,,}" # lowercase
CLIENT_DATE="$2"
OUTPUT_DIR="${3:-$SCRIPT_DIR/Client}"

case "$MODE_ARG" in
  renewal)      MODE_DIR="Renewal" ;;
  pre-renewal)  MODE_DIR="Pre-Renewal" ;;
  *)            echo "Error: Unknown mode '$MODE_ARG'. Use 'renewal' or 'pre-renewal'."; exit 1 ;;
esac

# Find the index of the selected date
DATE_INDEX=-1
for i in "${!DATES[@]}"; do
  if [[ "${DATES[$i]}" == "$CLIENT_DATE" ]]; then
    DATE_INDEX=$i
    break
  fi
done

if [[ $DATE_INDEX -eq -1 ]]; then
  echo "Error: Unknown client date '$CLIENT_DATE'."
  echo "Run '$0' without arguments to see available dates."
  exit 1
fi

# 2012-04-10 is Pre-Renewal only
if [[ $DATE_INDEX -eq 0 && "$MODE_DIR" != "Pre-Renewal" ]]; then
  echo "Error: 2012-04-10 is only available for Pre-Renewal."
  exit 1
fi

echo "================================================================="
echo "  Mode:        $MODE_DIR"
echo "  Client Date: $CLIENT_DATE"
echo "  Output:      $OUTPUT_DIR"
echo "================================================================="

# --- Build the Client folder ---

# Clean output
if [[ -d "$OUTPUT_DIR" ]]; then
  echo "Removing existing output directory..."
  rm -rf "$OUTPUT_DIR"
fi
mkdir -p "$OUTPUT_DIR"

# Step 1: Copy base Renewal translation (always applied first)
echo "Copying base Renewal translation..."
cp -R "$TRANSLATION_DIR/Renewal/" "$OUTPUT_DIR/"

# Step 2: If Pre-Renewal, overlay Pre-Renewal files on top
if [[ "$MODE_DIR" == "Pre-Renewal" ]]; then
  echo "Overlaying Pre-Renewal translation..."
  cp -R "$TRANSLATION_DIR/Pre-Renewal/" "$OUTPUT_DIR/"
fi

# Step 3: Apply compatibility patches
echo "Applying compatibility patches..."

if [[ $DATE_INDEX -eq 0 ]]; then
  # 2012-04-10: single patch only
  copy_compat "2012-04-10" "$MODE_DIR" "$OUTPUT_DIR"
elif [[ $DATE_INDEX -eq 1 ]]; then
  # 2015-05-13: single patch only
  copy_compat "2015-05-13" "$MODE_DIR" "$OUTPUT_DIR"
elif [[ $DATE_INDEX -eq 2 ]]; then
  # 2015-10-29 (Project Base): no compatibility patches
  echo "  Project Base date — no compatibility patches needed."
else
  # 2017-06-14 onwards: cumulative patches from CUMULATIVE_START up to selected date
  for i in $(seq $CUMULATIVE_START $DATE_INDEX); do
    copy_compat "${DATES[$i]}" "$MODE_DIR" "$OUTPUT_DIR"
  done
fi

# Step 4: Remove hateffectinfo for dates >= 2024-03-11 (index 18)
if [[ $DATE_INDEX -ge 18 ]]; then
  HAT_DIR="$OUTPUT_DIR/data/luafiles514/lua files/hateffectinfo"
  if [[ -d "$HAT_DIR" ]]; then
    echo "Removing hateffectinfo (not needed for this client date)..."
    rm -rf "$HAT_DIR"
  fi
fi

echo "================================================================="
echo "Done! Translation files are in: $OUTPUT_DIR"
echo "Copy the contents into your RO client folder."
echo "================================================================="
