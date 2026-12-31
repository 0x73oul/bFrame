#!/usr/bin/env bash
# bFrame render queue: generate every variant film, render them one by
# one (sequential — one GPU, no thermal pile-up), and build a contact
# sheet so all variants can be judged at a glance.
#
#   ./scripts/bframe queue "Time, perfected" "Nova Watch"
#   ./scripts/bframe queue "Brief" "Product" --quality preview --out renders/nova
#   ./scripts/bframe queue "Brief" "Product" --quality final --force
#
# Qualities: still (default; fast sheet stills), preview (960x540@30
# spp8 films + sheet), final (full-quality films + sheet).
# Existing outputs are skipped (resume); --force re-renders everything.
# --dry-run prints the plan without building or rendering.
set -uo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

BRIEF="${1:-}"; PRODUCT="${2:-}"; shift 2 2>/dev/null || true
OUT="renders/queue"; QUALITY="still"; FORCE=0; DRY=0
while [[ $# -gt 0 ]]; do
  case "$1" in
    --out) OUT="$2"; shift 2 ;;
    --quality) QUALITY="$2"; shift 2 ;;
    --force) FORCE=1; shift ;;
    --dry-run) DRY=1; shift ;;
    *) echo "bframe queue: unknown option $1" >&2; exit 2 ;;
  esac
done
if [[ -z "$BRIEF" || -z "$PRODUCT" ]]; then
  echo 'usage: ./scripts/bframe queue "brief" "Product" [--quality still|preview|final] [--out DIR] [--force]' >&2
  exit 2
fi
case "$QUALITY" in still|preview|final) ;; *) echo "bframe queue: bad --quality $QUALITY" >&2; exit 2 ;; esac

run() { if [[ $DRY -eq 1 ]]; then echo "  + $*"; else "$@"; fi; }

PIN="$(tr -d '[:space:]' < scripts/BLOOD_SHA)"
BLOOD=""
for cand in .toolchain/blood-*-"${PIN:0:9}"/bin/blood .toolchain/blood-*-"${PIN:0:9}"/bin/blood.exe; do
  [[ -x "$cand" ]] && BLOOD="$cand" && break
done
[[ -n "$BLOOD" ]] || { echo "bframe queue: toolchain missing; run ./scripts/bframe setup" >&2; exit 1; }

mkdir -p "$OUT/films" "$OUT/stills" target
echo "bframe queue: $PRODUCT — \"$BRIEF\" ($QUALITY) -> $OUT"
run "$BLOOD" build bloodframe.main.main --release --opt 2 -o target/bframe-layer
run ./target/bframe-layer --variants "$BRIEF" "$PRODUCT" "$OUT/films"

MANIFEST="$OUT/films/manifest.tsv"
if [[ $DRY -eq 1 && ! -f "$MANIFEST" ]]; then
  echo "  (dry run: manifest would be generated; 12 variants by default)"
  exit 0
fi
[[ -f "$MANIFEST" ]] || { echo "bframe queue: no manifest at $MANIFEST" >&2; exit 1; }

cleanup() { rm -f src/examples/flagship/bframe_variant_*.blood; }
trap cleanup EXIT

done_count=0; skip_count=0; fail_count=0
while IFS=$'\t' read -r ix headline format offer; do
  [[ "$ix" == "variant" ]] && continue
  name="bframe_variant_$ix"
  still="$OUT/stills/variant-$ix.png"
  case "$QUALITY" in
    still)   film_out="" ;;
    preview) film_out="$OUT/preview-$ix.mp4" ;;
    final)   film_out="$OUT/final-$ix.mp4" ;;
  esac
  if [[ $FORCE -eq 0 && -f "$still" && ( -z "$film_out" || -f "$film_out" ) ]]; then
    echo "[$ix] skip (done): $headline · $format · $offer"
    skip_count=$((skip_count+1)); continue
  fi
  echo "[$ix] render: $headline · $format · $offer"
  run cp "$OUT/films/variant-$ix.blood" "src/examples/flagship/$name.blood"
  if ! run ./scripts/bloodshot build "$name"; then
    echo "[$ix] BUILD FAILED"; fail_count=$((fail_count+1)); continue
  fi
  ok=1
  run "./target/$name" --still "$still" --at f180 --set spp=8 --set bounces=3 --set denoise=1 || ok=0
  if [[ -n "$film_out" ]]; then
    if [[ "$QUALITY" == "preview" ]]; then
      run "./target/$name" -o "$film_out" --layout-size --fps 30 --set spp=8 --set bounces=3 --set denoise=1 || ok=0
    else
      run "./target/$name" -o "$film_out" || ok=0
    fi
  fi
  rm -f "src/examples/flagship/$name.blood"
  if [[ $ok -eq 1 ]]; then done_count=$((done_count+1)); else
    echo "[$ix] RENDER FAILED"; fail_count=$((fail_count+1))
  fi
done < "$MANIFEST"

# Contact sheet (HTML always; PNG montage when ffmpeg is available).
SHEET="$OUT/contact-sheet.html"
if [[ $DRY -eq 0 ]]; then
  {
    echo '<!doctype html><meta charset="utf-8"><title>bFrame contact sheet</title>'
    echo '<style>body{background:#0d0f14;color:#f2f4f8;font-family:-apple-system,sans-serif;margin:24px}'
    echo '.grid{display:grid;grid-template-columns:repeat(auto-fill,minmax(320px,1fr));gap:16px}'
    echo '.card{background:#181c26;border:1px solid #303748;border-radius:12px;padding:12px}'
    echo '.card img{width:100%;border-radius:8px;background:#000}.meta{color:#9aa7bd;font-size:13px;margin-top:8px}</style>'
    echo "<h1>$PRODUCT — contact sheet</h1><p>\"$BRIEF\" · $QUALITY</p><div class=\"grid\">"
    while IFS=$'\t' read -r ix headline format offer; do
      [[ "$ix" == "variant" ]] && continue
      echo "<div class=\"card\"><img src=\"stills/variant-$ix.png\"><div class=\"meta\">#$ix · $headline · $format · $offer</div></div>"
    done < "$MANIFEST"
    echo '</div>'
  } > "$SHEET"
  echo "contact sheet: $SHEET"
  if command -v ffmpeg >/dev/null 2>&1; then
    inputs=(); filters=""; labels=""
    n=0
    while IFS=$'\t' read -r ix headline format offer; do
      [[ "$ix" == "variant" ]] && continue
      [[ -f "$OUT/stills/variant-$ix.png" ]] || continue
      inputs+=(-i "$OUT/stills/variant-$ix.png")
      filters+="[$n:v]scale=480:480:force_original_aspect_ratio=decrease,pad=480:480:(ow-iw)/2:(oh-ih)/2[v$n];"
      labels+="[v$n]"; n=$((n+1))
    done < "$MANIFEST"
    if [[ $n -gt 0 ]]; then
      cols=4; rows=$(( (n + cols - 1) / cols ))
      if ffmpeg -y -loglevel error "${inputs[@]}" -filter_complex "${filters}${labels}xstack=inputs=$n:layout=$(for ((r=0;r<rows;r++)); do for ((c=0;c<cols;c++)); do i=$((r*cols+c)); [[ $i -lt $n ]] && printf '%s_%s|' $((c*480)) $((r*480)); done; done | sed 's/|$//')" "$OUT/contact-sheet.png" 2>/dev/null; then
        echo "contact sheet: $OUT/contact-sheet.png"
      fi
    fi
  fi
fi

echo "queue done: $done_count rendered, $skip_count skipped, $fail_count failed"
[[ $fail_count -eq 0 ]]
