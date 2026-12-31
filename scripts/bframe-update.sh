#!/usr/bin/env bash
# bFrame setup + update: one idempotent command for every state of this checkout.
#
#   ./scripts/bframe setup            first clone: install everything, build, verify
#   ./scripts/bframe update           after pulling / after syncing the fork on GitHub
#   ./scripts/bframe-update.sh [...]  same thing, direct
#
# What it does, in order:
#   1. Pulls the current branch from origin (fast-forward only; skipped with
#      --no-pull, or when the tree is dirty / there is no git checkout).
#      With --upstream it first merges anomalyco/bloodshot dev into this
#      branch locally (the local equivalent of GitHub's "Sync fork"); a
#      conflict stops the script with instructions, nothing is auto-resolved.
#   2. Re-applies bFrame wiring an upstream merge may have clobbered:
#      the "bframe" workspace member, and a loud warning if the bframe_nova
#      demo registration disappeared from src/cli/bloodshot.blood.
#   3. Refreshes the pinned Blood toolchain and the gitignored pkg/ snapshot
#      when scripts/BLOOD_SHA changed since the last run (or with --force).
#      A stale pkg/ is removed first, because install-toolchain.sh otherwise
#      keeps an existing complete pkg/ even after the pin moves.
#   4. Rebuilds the bFrame layer CLI (target/bframe-layer) and regenerates
#      the directed demo film src/examples/flagship/bframe_nova.blood.
#   5. Verifies: blood check on bframe/ plus the demo registry and the
#      generated film (--quick skips, --full runs the whole engine gate).
#   6. Stamps .bframe-state (git HEAD + Blood pin) so the next run can tell
#      what changed, and prints the commands to run/test the project.
#
# Safe to run repeatedly; every step is a no-op when already current.
# Windows: run through Git Bash (scripts\bloodshot.cmd setup works too, but
# this script is the bFrame-aware path).
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

DO_PULL=1
DO_UPSTREAM=0
DO_CHECK=1
DO_FULL=0
DO_STUDIO=0
FORCE=0
SETUP_ARGS=()

usage() {
  cat <<'USAGE'
usage: ./scripts/bframe setup|update [options]
       ./scripts/bframe-update.sh [options]

One command for first setup and for every update (project pull or fork sync).

options:
  --no-pull     do not pull from origin (offline / already pulled)
  --upstream    merge anomalyco/bloodshot dev first (local "Sync fork")
  --quick       skip the verification checks
  --full        run the full engine gate (./scripts/bloodshot check) too
  --studio      also build the native studio (target/bframe-studio)
  --force       refresh toolchain + pkg/ even if the Blood pin is unchanged
  --no-oidn     pass through to engine setup (skip macOS OIDN install)
  -h, --help    this text
USAGE
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    setup|update) ;;  # accepted so `bframe setup` and `bframe update` share this path
    --no-pull) DO_PULL=0 ;;
    --upstream) DO_UPSTREAM=1 ;;
    --quick) DO_CHECK=0 ;;
    --full) DO_FULL=1 ;;
    --studio) DO_STUDIO=1 ;;
    --force) FORCE=1 ;;
    --no-oidn) SETUP_ARGS+=(--no-oidn) ;;
    -h|--help) usage; exit 0 ;;
    *) echo "bframe-update: unknown option '$1' (see --help)" >&2; exit 2 ;;
  esac
  shift
done

step() { printf '\n== bframe: %s ==\n' "$1"; }
note() { printf '   %s\n' "$1"; }
warn() { printf '   WARNING: %s\n' "$1" >&2; }

STATE_FILE="$ROOT/.bframe-state"
PIN="$(tr -d '[:space:]' < "$ROOT/scripts/BLOOD_SHA")"
OLD_PIN=""
OLD_HEAD=""
if [[ -f "$STATE_FILE" ]]; then
  OLD_PIN="$(sed -n 's/^blood_sha=//p' "$STATE_FILE" | head -1)"
  OLD_HEAD="$(sed -n 's/^git_head=//p' "$STATE_FILE" | head -1)"
fi

# ---------------------------------------------------------------- git update
IS_GIT=0
BRANCH=""
if command -v git >/dev/null 2>&1 && git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  IS_GIT=1
  BRANCH="$(git rev-parse --abbrev-ref HEAD)"
fi

tree_dirty() {
  [[ $IS_GIT == 1 ]] && [[ -n "$(git status --porcelain --untracked-files=no)" ]]
}

if [[ $DO_UPSTREAM == 1 ]]; then
  step "merge upstream Bloodshot (local fork sync)"
  if [[ $IS_GIT == 0 ]]; then
    echo "bframe-update: --upstream needs a git checkout" >&2; exit 1
  fi
  if tree_dirty; then
    echo "bframe-update: working tree is dirty; commit or stash before --upstream" >&2; exit 1
  fi
  if ! git remote get-url upstream >/dev/null 2>&1; then
    git remote add upstream https://github.com/anomalyco/bloodshot.git
    note "added remote upstream -> anomalyco/bloodshot"
  fi
  git fetch upstream dev
  if git merge-base --is-ancestor upstream/dev HEAD; then
    note "already up to date with upstream/dev"
  elif ! git merge --no-edit upstream/dev; then
    cat >&2 <<'EOF'
bframe-update: upstream merge conflicted. Nothing was auto-resolved.
Conflicts are expected only in README.md, workspace.blood,
src/cli/bloodshot.blood (demo registry) and generated films; everything in
bframe/ is ours. Resolve, commit, then rerun ./scripts/bframe update.
EOF
    exit 1
  fi
fi

if [[ $DO_PULL == 1 ]]; then
  step "pull latest project changes"
  if [[ $IS_GIT == 0 ]]; then
    note "not a git checkout; skipping pull (applying setup to files as-is)"
  elif ! git remote get-url origin >/dev/null 2>&1; then
    note "no origin remote; skipping pull"
  elif tree_dirty; then
    warn "working tree is dirty; skipping pull so nothing is clobbered."
    note "commit/stash, then rerun to pull. Continuing with local files."
  else
    BEFORE="$(git rev-parse HEAD)"
    if ! git pull --ff-only origin "$BRANCH"; then
      warn "cannot fast-forward $BRANCH (local commits diverged from origin)."
      note "Merge or rebase origin/$BRANCH yourself, then rerun to pull."
      note "Continuing: setup still applies to your local files."
    fi
    AFTER="$(git rev-parse HEAD)"
    if [[ "$BEFORE" == "$AFTER" ]]; then
      note "already up to date on $BRANCH ($(git rev-parse --short HEAD))"
    else
      note "updated $BRANCH: $(git rev-parse --short "$BEFORE") -> $(git rev-parse --short "$AFTER")"
      git --no-pager log --oneline "$BEFORE..$AFTER" | head -20 | sed 's/^/   /'
    fi
    # The pin may have moved in the pull; reread it before the toolchain step.
    PIN="$(tr -d '[:space:]' < "$ROOT/scripts/BLOOD_SHA")"
  fi
fi

# ------------------------------------------------------- re-apply bFrame wiring
step "check bFrame wiring"
if grep -q '"bframe"' workspace.blood; then
  note "workspace.blood: bframe member present"
else
  warn "workspace.blood lost the bframe member (upstream merge?); re-adding it"
  awk '
    /"tools",/ && !done { print "        \"bframe\","; done = 1 }
    { print }
  ' workspace.blood > workspace.blood.tmp && mv workspace.blood.tmp workspace.blood
  grep -q '"bframe"' workspace.blood || {
    echo "bframe-update: could not re-add bframe member; add \"bframe\", to workspace.blood members by hand" >&2
    exit 1
  }
  note "workspace.blood: bframe member restored (commit this change)"
fi

if grep -q 'BframeNova' src/cli/bloodshot.blood; then
  note "demo registry: bframe_nova present"
else
  warn "src/cli/bloodshot.blood no longer registers bframe_nova (upstream merge?)."
  warn "Restore the BframeNova entries (enum, plan, parse, dispatch, help) from"
  warn "git history, e.g.: git log -S BframeNova --oneline -- src/cli/bloodshot.blood"
  warn "Continuing: layer, toolchain and generated film still update."
fi

# ------------------------------------------------------------- toolchain + pkg
step "toolchain and packages"
PIN_CHANGED=0
[[ -n "$OLD_PIN" && "$OLD_PIN" != "$PIN" ]] && PIN_CHANGED=1
if [[ $FORCE == 1 || $PIN_CHANGED == 1 ]]; then
  if [[ $PIN_CHANGED == 1 ]]; then
    note "Blood pin changed: ${OLD_PIN:0:9} -> ${PIN:0:9}; refreshing pkg/ snapshot"
  else
    note "--force: refreshing pkg/ snapshot"
  fi
  # pkg/ and .blood/ are gitignored snapshots; removing them is the only way
  # setup re-stages packages for a new pin.
  chmod -R u+w pkg .blood 2>/dev/null || true
  rm -rf pkg .blood
fi
if ! "$ROOT/scripts/bloodshot" setup ${SETUP_ARGS[@]+"${SETUP_ARGS[@]}"}; then
  # Engine setup also checks native build deps (ffmpeg dev libs on Linux);
  # the toolchain itself may be fine. Continue if a compiler is present,
  # so layer build/verify still run; rendering needs those deps fixed.
  if ls "$ROOT"/.toolchain/blood-*/bin/blood* >/dev/null 2>&1; then
    warn "engine setup reported missing native build deps (see above)."
    warn "Toolchain is installed; continuing. Fix deps before rendering."
  else
    echo "bframe-update: toolchain setup failed; see docs/setup.md" >&2
    exit 1
  fi
fi

# Resolve the pinned compiler the setup just installed.
BLOOD=""
for cand in "$ROOT"/.toolchain/blood-*-"${PIN:0:9}"/bin/blood "$ROOT"/.toolchain/blood-*-"${PIN:0:9}"/bin/blood.exe; do
  [[ -x "$cand" ]] && BLOOD="$cand" && break
done
if [[ -z "$BLOOD" ]]; then
  for cand in "$ROOT"/.toolchain/blood-*/bin/blood "$ROOT"/.toolchain/blood-*/bin/blood.exe; do
    [[ -x "$cand" ]] && BLOOD="$cand" && break
  done
fi
[[ -n "$BLOOD" ]] || BLOOD="${BLOOD_BIN:-blood}"
note "compiler: $BLOOD"

# ------------------------------------------------------------ build bFrame layer
step "build bFrame layer CLI"
mkdir -p target
"$BLOOD" build bloodframe.main.main --release --opt 2 -o target/bframe-layer
note "target/bframe-layer (--bridge / --variants / --loop / --mcp)"

step "regenerate directed demo film"
BEFORE_HASH=""
[[ -f src/examples/flagship/bframe_nova.blood ]] && \
  BEFORE_HASH="$(cksum < src/examples/flagship/bframe_nova.blood)"
mkdir -p src/examples/flagship
./target/bframe-layer --bridge "Time, perfected" "Nova Watch" \
  src/examples/flagship/bframe_nova.blood
AFTER_HASH="$(cksum < src/examples/flagship/bframe_nova.blood)"
if [[ "$BEFORE_HASH" == "$AFTER_HASH" ]]; then
  note "bframe_nova.blood unchanged"
else
  note "bframe_nova.blood regenerated (commit it if this was a bridge change)"
fi

if [[ $DO_STUDIO == 1 ]]; then
  step "build native studio"
  "$BLOOD" build bloodframe.studio.main --release --opt 2 -o target/bframe-studio
  note "target/bframe-studio"
fi

# ------------------------------------------------------------------ verify
if [[ $DO_CHECK == 1 ]]; then
  step "verify (blood check: layer + demo registry + generated film)"
  "$BLOOD" check bframe/
  "$BLOOD" check src/cli/bloodshot.blood src/examples/flagship/bframe_nova.blood
  note "checks clean"
else
  note "skipping verification (--quick)"
fi

if [[ $DO_FULL == 1 ]]; then
  step "full engine gate"
  "$ROOT/scripts/bloodshot" check
fi

# -------------------------------------------------------------------- stamp
HEAD_NOW="none"
[[ $IS_GIT == 1 ]] && HEAD_NOW="$(git rev-parse HEAD)"
{
  printf 'blood_sha=%s\n' "$PIN"
  printf 'git_head=%s\n' "$HEAD_NOW"
  printf 'branch=%s\n' "${BRANCH:-none}"
  printf 'updated=%s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)"
} > "$STATE_FILE"

step "done"
if [[ -n "$OLD_HEAD" && "$OLD_HEAD" != "$HEAD_NOW" && "$HEAD_NOW" != "none" ]]; then
  note "project: ${OLD_HEAD:0:7} -> ${HEAD_NOW:0:7} on ${BRANCH:-?}"
fi
note "Blood pin: ${PIN:0:9}"
cat <<'EOF'

Run and test:
  ./scripts/bframe demo bframe_nova            directed demo still (f180)
  ./scripts/bframe demo bframe_nova -o nova.mp4   full film
  ./scripts/bframe verify copper_relay         engine verifier (expect CLEAN)
  ./target/bframe-layer --loop "Time, perfected" "Nova Watch"
  ./target/bframe-layer --variants "Time, perfected" "Nova Watch" target/variants/
  ./scripts/bframe update                      next time: pull + re-apply + verify
EOF
