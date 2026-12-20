#!/usr/bin/env bash
# Deterministic tracked-files artifact manifest builder and verifier for this repository.
# Hashes every tracked working-tree file (sorted by path) with SHA-256 and binds the
# manifest to HEAD. Manifests contain no timestamps, hostnames, or absolute paths, so
# two builds on the same commit match. Generated manifests belong under build/ (gitignored).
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
TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT

usage() {
  cat <<'EOF'
Usage:
  scripts/framework-artifacts.sh build [--root DIR] [--out-dir DIR]
      Build a deterministic SHA-256 manifest of all Git-tracked files in DIR
      (default: this repository). Default output: build/framework-artifacts.
  scripts/framework-artifacts.sh verify MANIFEST [--root DIR]
      Verify MANIFEST byte-for-byte against the tracked files and HEAD of DIR.
  scripts/framework-artifacts.sh --self-test
      Run positive, reproducibility, tamper, and working-tree-change self-tests.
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

# Write manifest content (three deterministic headers plus sorted "sha256  path" lines).
write_manifest() {
  local root="$1" out="$2" commit="$3"
  local nul="$TMP_DIR/tracked.nul" raw="$TMP_DIR/raw.tsv" body="$TMP_DIR/body.txt"
  local path digest file count

  if ! git -C "$root" ls-files -z > "$nul" 2> "$TMP_DIR/ls-files.err"; then
    fail "cannot list tracked files in $root: $(cat "$TMP_DIR/ls-files.err" 2>/dev/null || true)"
    return 1
  fi
  : > "$raw"
  while IFS= read -r -d '' path; do
    case "$path" in
      ''|*$'\t'*|*$'\n'*|*$'\r'*)
        fail "tracked path cannot be represented safely in a manifest: $(printf '%q' "$path")"
        return 1
        ;;
    esac
    file="$root/$path"
    if [[ -L "$file" || ! -f "$file" ]]; then
      fail "tracked file is missing, not regular, or a symlink: $path"
      return 1
    fi
    digest="$(hash_stdin < "$file")" || return 1
    printf '%s\t%s\n' "$path" "$digest" >> "$raw"
  done < "$nul"
  : > "$body"
  if [[ -s "$raw" ]]; then
    LC_ALL=C sort -t $'\t' -k1,1 "$raw" -o "$raw"
    while IFS=$'\t' read -r path digest; do
      printf '%s  %s\n' "$digest" "$path" >> "$body"
    done < "$raw"
  fi
  count="$(wc -l < "$body" | tr -d ' ')"
  {
    printf '# framework-artifact-manifest v1\n# commit %s\n# files %s\n' "$commit" "$count"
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
  rel="${manifest#$root/}"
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
    fail "manifest verification failed: content, headers, or file set differ from checked-out tree at $commit"
    return 1
  fi
  actually="$(hash_stdin < "$manifest")" || return 1
  rel="${manifest#$root/}"
  printf 'manifest: %s\nsha256: %s\n' "$rel" "$actually"
  pass "verified deterministic artifact manifest $rel against $commit"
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

run_self_test() {
  local repo="$TMP_DIR/repo" out1="$TMP_DIR/out1" out2="$TMP_DIR/out2"
  local commit m1 m2 zeros
  mkdir -p "$repo/dir"
  if ! git -C "$repo" init -q || ! printf 'alpha\n' > "$repo/a.txt" ||
     ! printf 'beta\n' > "$repo/dir/b.txt" || ! printf 'binary\000data' > "$repo/dir/blob.bin" ||
     ! git -C "$repo" add a.txt dir/b.txt dir/blob.bin ||
     ! git -C "$repo" -c user.name=selftest -c user.email=selftest@example.invalid commit -q -m init; then
    fail "self-test setup: could not create temporary Git repository"
    return
  fi
  commit="$(git -C "$repo" rev-parse HEAD)"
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
  run_expect pass "verify" "$SELF" verify "$m1" --root "$repo"
  printf 'untracked\n' > "$repo/untracked.tmp"
  run_expect pass "verify ignores untracked file" "$SELF" verify "$m1" --root "$repo"
  printf 'changed\n' > "$repo/a.txt"
  run_expect fail "verify rejects working-tree modification" "$SELF" verify "$m1" --root "$repo"
  printf 'alpha\n' > "$repo/a.txt"
  awk -v zeros="$zeros" 'BEGIN { done = 0 } !/^#/ && !done { path = $0; sub(/^[0-9a-f]+  /, "", path); print zeros "  " path; done = 1; next } { print }' \
    "$m1" > "$TMP_DIR/tampered.manifest"
  run_expect fail "verify rejects tampered digest" "$SELF" verify "$TMP_DIR/tampered.manifest" --root "$repo"
  sed '$d' "$m1" > "$TMP_DIR/missing.manifest"
  run_expect fail "verify rejects missing manifest entry" "$SELF" verify "$TMP_DIR/missing.manifest" --root "$repo"
  { cat "$m1"; printf '%s  extra.txt\n' "$zeros"; } > "$TMP_DIR/extra.manifest"
  run_expect fail "verify rejects extra manifest entry" "$SELF" verify "$TMP_DIR/extra.manifest" --root "$repo"
  sed '1s/v1/v2/' "$m1" > "$TMP_DIR/header.manifest"
  run_expect fail "verify rejects altered header" "$SELF" verify "$TMP_DIR/header.manifest" --root "$repo"
  run_expect fail "verify rejects missing manifest" "$SELF" verify "$TMP_DIR/absent.manifest" --root "$repo"
  printf 'staged\n' > "$repo/new.txt"
  git -C "$repo" add new.txt
  run_expect fail "verify rejects staged tracked file change" "$SELF" verify "$m1" --root "$repo"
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
