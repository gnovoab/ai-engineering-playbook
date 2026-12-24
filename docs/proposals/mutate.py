import pathlib
import subprocess
import sys

clone = pathlib.Path(sys.argv[1])
work = pathlib.Path(sys.argv[2])
SORT = "done < <(find \"$BACKUP_ROOT\" -mindepth 1 -maxdepth 1 -type d | sort -r)\n      ;;\n    *)"
MUTANTS = {
    "no-runtime-in-target": ("&& ! statusline_present && board_runtime_matches", "&& ! statusline_present"),
    "bad-runtime-backup": ('cp "$BOARD_DIR/$f" "$dir/runtime/$f" || return 1', 'printf x > "$dir/runtime/$f" || return 1'),
    "no-runtime-restore": ('restore_runtime_files "$target" || die', 'true || die'),
    "latest-picks-oldest": (SORT, SORT.replace("sort -r", "sort")),
}
for name, (old, new) in MUTANTS.items():
    target = work / ("mut-" + name)
    subprocess.run(["git", "clone", "-q", "--no-hardlinks", str(clone), str(target)], check=True)
    script = target / "scripts" / "terminal-setup.sh"
    text = script.read_text()
    assert text.count(old) == 1, name
    script.write_text(text.replace(old, new))
    result = subprocess.run(["bash", str(target / "scripts" / "test-terminal-setup.sh")], capture_output=True, text=True)
    print("== mutant", name, "rc", result.returncode)
    print("\n".join(l for l in (result.stdout + result.stderr).splitlines() if "FAIL" in l or "failure" in l))
