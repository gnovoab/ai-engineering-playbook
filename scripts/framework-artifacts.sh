#!/usr/bin/env bash
# Deterministic committed-content artifact manifest builder and verifier.
# The manifest describes the committed tree of HEAD: for every path in `git ls-tree -r HEAD`
# (sorted by path) it records the git file mode and the SHA-256 of the committed blob content
# (read with `git cat-file`, never from the working tree). Build and verify fail closed
# (non-zero) when any tracked file is modified or staged, so the working tree provably equals
# HEAD for tracked content; untracked and ignored files are ignored. Manifests contain no
# timestamps, hostnames, or absolute paths, so two builds on the same commit match.
# Generated manifests belong under build/ (gitignored).
#
# Usage:
#   scripts/framework-artifacts.sh build [--root DIR] [--out-dir DIR]
#   scripts/framework-artifacts.sh verify MANIFEST [--root DIR]
#   scripts/framework-artifacts.sh --self-test
#   scripts/framework-artifacts.sh --help
#
# Standard tools only: bash (3.2+), git, awk, sort, cmp, diff, and sha256sum or shasum.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SELF="$SCRIPT_DIR/framework-artifacts.sh"
ROOT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
OUT_DIR="$ROOT_DIR/build/framework-artifacts"
ERRORS=0
SELFTEST_MODE=0
SELFTEST_REPO=""
TMP_DIR="$(mktemp -d "${TMPDIR:-/tmp}/framework-artifacts.XXXXXX")"
trap 'rm -rf "$TMP_DIR"' EXIT

usage() {
  cat <<'EOF'
Usage:
  scripts/framework-artifacts.sh build [--root DIR] [--out-dir DIR]
      Build a deterministic manifest (git mode + SHA-256 of committed content) of
      the HEAD tree in DIR (default: this repository). Fails if tracked files are
      modified or staged. Default output: build/framework-artifacts.
  scripts/framework-artifacts.sh verify MANIFEST [--root DIR]
      Verify MANIFEST byte-for-byte against the committed HEAD tree of DIR. Fails
      if tracked files are modified or staged.
  scripts/framework-artifacts.sh --self-test
      Run hermetic positive, reproducibility, tamper, mode, and dirty-tree self-tests.
  scripts/framework-artifacts.sh --help
      Show this help message.
EOF
}

pass() { printf 'PASS: %s\n' "$1"; }
fail() { printf 'FAIL: %s\n' "$1" >&2; ERRORS=$((ERRORS + 1)); }

hash_stdin() {
  if command -v sha256sum >/dev/null 2>&1; then
    sha256sum | awk '{print $1}'
  elif command -v shasum >/dev/null 2>&1; then
    shasum -a 256 | awk '{print $1}'
  else
    printf 'FAIL: sha256sum or shasum is required\n' >&2
    return 1
  fi
}

head_commit() { git -C "$1" rev-parse --verify 'HEAD^{commit}' 2>/dev/null; }

# Fail closed unless tracked content (index and working tree) equals HEAD. Untracked ignored.
require_clean_tracked() {
  local root="$1" dirty
  if ! dirty="$(git -C "$root" status --porcelain --untracked-files=no 2>&1)"; then
    fail "cannot read git status in $root: $dirty"
    return 1
  fi
  if [[ -n "$dirty" ]]; then
    fail "tracked files are modified or staged; commit or revert them so the manifest describes HEAD:"
    printf '%s\n' "$dirty" | sed -n '1,20p' >&2
    return 1
  fi
}

# Write manifest content (three deterministic headers plus sorted "mode  sha256  path" lines).
# Content comes from committed blobs of HEAD, not from the working tree.
write_manifest() {
  local root="$1" out="$2" commit="$3"
  local nul="$TMP_DIR/tree.nul" raw="$TMP_DIR/raw.tsv" body="$TMP_DIR/body.txt"
  local meta path mode type obj digest count

  require_clean_tracked "$root" || return 1
  if ! git -C "$root" ls-tree -r -z "$commit" > "$nul" 2> "$TMP_DIR/ls-tree.err"; then
    fail "cannot list committed files in $root: $(cat "$TMP_DIR/ls-tree.err" 2>/dev/null || true)"
    return 1
  fi
  : > "$raw"
  while IFS= read -r -d '' meta; do
    path="${meta#*$'\t'}"
    meta="${meta%%$'\t'*}"
    mode="${meta%% *}"
    type="${meta#* }"; obj="${type#* }"; type="${type%% *}"
    case "$path" in
      ''|*$'\t'*|*$'\n'*|*$'\r'*)
        fail "committed path cannot be represented safely in a manifest: $(printf '%q' "$path")"
        return 1
        ;;
    esac
    if [[ "$type" != "blob" || "$mode" == "120000" ]]; then
      fail "committed entry is not a regular file blob (symlink or submodule): $path"
      return 1
    fi
    digest="$(git -C "$root" cat-file blob "$obj" | hash_stdin)" || { fail "cannot read committed blob for $path"; return 1; }
    printf '%s\t%s\t%s\n' "$path" "$mode" "$digest" >> "$raw"
  done < "$nul"
  : > "$body"
  if [[ -s "$raw" ]]; then
    LC_ALL=C sort -t $'\t' -k1,1 "$raw" -o "$raw"
    while IFS=$'\t' read -r path mode digest; do
      printf '%s  %s  %s\n' "$mode" "$digest" "$path" >> "$body"
    done < "$raw"
  fi
  count="$(wc -l < "$body" | tr -d ' ')"
  {
    printf '# framework-artifact-manifest v2\n# commit %s\n# files %s\n' "$commit" "$count"
    cat "$body"
  } > "$out"
}

build_manifest() {
  local root="$1" out_dir="$2" commit manifest digest count rel
  command -v git >/dev/null 2>&1 || { fail "git is required"; return 1; }
  if ! command -v sha256sum >/dev/null 2>&1 && ! command -v shasum >/dev/null 2>&1; then
    fail "sha256sum or shasum is required"
    return 1
  fi
  root="$(cd "$root" 2>/dev/null && pwd)" || { fail "root directory does not exist: $1"; return 1; }
  commit="$(head_commit "$root")" || { fail "cannot resolve HEAD commit in $root"; return 1; }
  mkdir -p "$out_dir" || { fail "cannot create output directory: $out_dir"; return 1; }
  manifest="$out_dir/framework-$commit.manifest"
  write_manifest "$root" "$TMP_DIR/built.manifest" "$commit" || return 1
  cp "$TMP_DIR/built.manifest" "$manifest" || return 1
  digest="$(hash_stdin < "$manifest")" || return 1
  count="$(sed -n 's/^# files //p' "$manifest")"
  rel="${manifest#"$root"/}"
  printf 'manifest: %s\ncommit: %s\nfiles: %s\nsha256: %s\n' "$rel" "$commit" "$count" "$digest"
  pass "built deterministic artifact manifest $rel"
}

verify_manifest() {
  local manifest="$1" root="$2" commit actually rel
  [[ -f "$manifest" ]] || { fail "manifest does not exist: $manifest"; return 1; }
  root="$(cd "$root" 2>/dev/null && pwd)" || { fail "root directory does not exist: $2"; return 1; }
  commit="$(head_commit "$root")" || { fail "cannot resolve HEAD commit in $root"; return 1; }
  write_manifest "$root" "$TMP_DIR/expected.manifest" "$commit" || return 1
  if ! cmp -s "$manifest" "$TMP_DIR/expected.manifest"; then
    printf 'manifest diff (expected vs actual, first 40 lines):\n' >&2
    diff -u "$TMP_DIR/expected.manifest" "$manifest" 2>/dev/null | sed -n '1,40p' >&2 || true
    fail "manifest verification failed: content, headers, or file set differ from the committed tree at $commit"
    return 1
  fi
  actually="$(hash_stdin < "$manifest")" || return 1
  rel="${manifest#"$root"/}"
  printf 'manifest: %s\nsha256: %s\n' "$rel" "$actually"
  pass "verified deterministic artifact manifest $rel against committed $commit"
}

run_expect() {
  local expectation="$1" name="$2" output status
  shift 2
  if output="$("$@" 2>&1)"; then status=0; else status=$?; fi
  if [[ "$expectation" == "pass" ]]; then
    if [[ "$status" -eq 0 ]]; then pass "self-test $name (accepted)"; else fail "self-test $name: expected PASS but failed: $output"; fi
  elif [[ "$status" -eq 0 ]]; then
    fail "self-test $name: expected FAIL but accepted"
  else
    pass "self-test $name (rejected)"
  fi
}

# Hermetic git for the self-test: no user/system config, hooks, templates, or signing.
selftest_git() {
  git -C "$SELFTEST_REPO" -c commit.gpgsign=false -c core.hooksPath=/dev/null \
    -c user.name=selftest -c user.email=selftest@example.invalid -c core.fileMode=true "$@"
}

run_self_test() {
  local repo="$TMP_DIR/repo" out1="$TMP_DIR/out1" out2="$TMP_DIR/out2" out3="$TMP_DIR/out3"
  local commit m1 m2 m3 zeros v
  SELFTEST_REPO="$repo"
  mkdir -p "$TMP_DIR/home"
  export HOME="$TMP_DIR/home" GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null GIT_CONFIG_NOSYSTEM=1
  for v in GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_OBJECT_DIRECTORY GIT_COMMON_DIR GIT_NAMESPACE; do
    unset "$v"
  done
  mkdir -p "$repo/dir"
  if ! git -C "$repo" init -q --template= ||
     ! printf 'alpha\n' > "$repo/a.txt" ||
     ! printf 'beta\n' > "$repo/dir/b.txt" || ! printf 'binary\000data' > "$repo/dir/blob.bin" ||
     ! selftest_git add a.txt dir/b.txt dir/blob.bin ||
     ! selftest_git commit -q -m init; then
    fail "self-test setup: could not create temporary Git repository"
    return
  fi
  commit="$(selftest_git rev-parse HEAD)"
  zeros="$(printf '%064d' 0)"
  run_expect pass "build" "$SELF" build --root "$repo" --out-dir "$out1"
  run_expect pass "build second run" "$SELF" build --root "$repo" --out-dir "$out2"
  m1="$out1/framework-$commit.manifest"
  m2="$out2/framework-$commit.manifest"
  if [[ -f "$m1" && -f "$m2" ]] && cmp -s "$m1" "$m2"; then
    pass "self-test consecutive builds are byte-identical"
  else
    fail "self-test consecutive builds differ or manifests are missing"
  fi
  if grep -q '^100644  [0-9a-f]\{64\}  a.txt$' "$m1"; then
    pass "self-test manifest records git mode and committed content digest"
  else
    fail "self-test manifest lacks mode/digest line for a.txt"
  fi
  run_expect pass "verify" "$SELF" verify "$m1" --root "$repo"
  printf 'untracked\n' > "$repo/untracked.tmp"
  run_expect pass "verify ignores untracked file" "$SELF" verify "$m1" --root "$repo"
  run_expect pass "build ignores untracked file" "$SELF" build --root "$repo" --out-dir "$out3"
  printf 'changed\n' > "$repo/a.txt"
  run_expect fail "verify rejects modified tracked file" "$SELF" verify "$m1" --root "$repo"
  run_expect fail "build rejects modified tracked file" "$SELF" build --root "$repo" --out-dir "$TMP_DIR/out-dirty"
  selftest_git add a.txt
  run_expect fail "verify rejects staged tracked modification" "$SELF" verify "$m1" --root "$repo"
  selftest_git reset -q --hard HEAD
  run_expect pass "verify accepts restored tracked file" "$SELF" verify "$m1" --root "$repo"
  chmod +x "$repo/a.txt"
  run_expect fail "verify rejects uncommitted file-mode change" "$SELF" verify "$m1" --root "$repo"
  selftest_git add a.txt
  selftest_git commit -q -m mode
  run_expect fail "verify rejects stale manifest after mode-only commit" "$SELF" verify "$m1" --root "$repo"
  run_expect pass "build after mode-only commit" "$SELF" build --root "$repo" --out-dir "$out3"
  m3="$out3/framework-$(selftest_git rev-parse HEAD).manifest"
  if [[ -f "$m3" ]] && grep -q '^100755  [0-9a-f]\{64\}  a.txt$' "$m3"; then
    pass "self-test manifest records executable mode 100755"
  else
    fail "self-test manifest does not record mode 100755 for a.txt"
  fi
  sed 's/^100755  /100644  /' "$m3" > "$TMP_DIR/mode.manifest"
  run_expect fail "verify rejects manifest with altered file mode" "$SELF" verify "$TMP_DIR/mode.manifest" --root "$repo"
  m1="$m3"
  awk -v zeros="$zeros" 'BEGIN { done = 0 } !/^#/ && !done { print $1 "  " zeros "  " $3; done = 1; next } { print }' \
    "$m1" > "$TMP_DIR/tampered.manifest"
  run_expect fail "verify rejects tampered digest" "$SELF" verify "$TMP_DIR/tampered.manifest" --root "$repo"
  sed '$d' "$m1" > "$TMP_DIR/missing.manifest"
  run_expect fail "verify rejects missing manifest entry" "$SELF" verify "$TMP_DIR/missing.manifest" --root "$repo"
  { cat "$m1"; printf '100644  %s  extra.txt\n' "$zeros"; } > "$TMP_DIR/extra.manifest"
  run_expect fail "verify rejects extra manifest entry" "$SELF" verify "$TMP_DIR/extra.manifest" --root "$repo"
  sed '1s/v2/v1/' "$m1" > "$TMP_DIR/header.manifest"
  run_expect fail "verify rejects altered header" "$SELF" verify "$TMP_DIR/header.manifest" --root "$repo"
  run_expect fail "verify rejects missing manifest" "$SELF" verify "$TMP_DIR/absent.manifest" --root "$repo"
  printf 'staged\n' > "$repo/new.txt"
  selftest_git add new.txt
  run_expect fail "verify rejects staged new tracked file" "$SELF" verify "$m1" --root "$repo"
  if [[ "$ERRORS" -eq 0 ]]; then printf '\nFramework artifact self-test PASSED.\n'; fi
}

if [[ $# -eq 0 ]]; then
  usage >&2
  exit 2
fi

case "$1" in
  --help|-h)
    usage
    exit 0
    ;;
  --self-test)
    if [[ $# -ne 1 ]]; then usage >&2; exit 2; fi
    SELFTEST_MODE=1
    run_self_test
    ;;
  build|verify)
    COMMAND="$1"
    shift
    ROOT_ARG="$ROOT_DIR"
    OUT_ARG="$OUT_DIR"
    MANIFEST_ARG=""
    while [[ $# -gt 0 ]]; do
      case "$1" in
        --root)
          [[ $# -ge 2 ]] || { printf 'Missing value for --root\n' >&2; exit 2; }
          ROOT_ARG="$2"
          shift 2
          ;;
        --out-dir)
          if [[ "$COMMAND" != "build" ]]; then printf -- '--out-dir is only valid with build\n' >&2; exit 2; fi
          [[ $# -ge 2 ]] || { printf 'Missing value for --out-dir\n' >&2; exit 2; }
          OUT_ARG="$2"
          shift 2
          ;;
        --help|-h)
          usage
          exit 0
          ;;
        -*)
          printf 'Unknown option: %s\n' "$1" >&2
          exit 2
          ;;
        *)
          if [[ "$COMMAND" == "verify" && -z "$MANIFEST_ARG" ]]; then
            MANIFEST_ARG="$1"
            shift
          else
            printf 'Unexpected argument: %s\n' "$1" >&2
            exit 2
          fi
          ;;
      esac
    done
    if [[ "$COMMAND" == "build" ]]; then
      build_manifest "$ROOT_ARG" "$OUT_ARG"
    else
      if [[ -z "$MANIFEST_ARG" ]]; then
        printf 'verify requires a manifest path\n' >&2
        usage >&2
        exit 2
      fi
      verify_manifest "$MANIFEST_ARG" "$ROOT_ARG"
    fi
    ;;
  *)
    printf 'Unknown command: %s\n\n' "$1" >&2
    usage >&2
    exit 2
    ;;
esac

if [[ "$ERRORS" -gt 0 ]]; then
  printf '\nFramework artifact validation FAILED with %d error(s).\n' "$ERRORS" >&2
  exit 1
fi
if [[ "$SELFTEST_MODE" -eq 0 ]]; then
  printf '\nFramework artifact validation PASSED.\n'
fi
