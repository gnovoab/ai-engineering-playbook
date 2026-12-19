#!/usr/bin/env python3
"""Static validator for the E2 reusable component index, product overlay, and effective-policy invariants (no runtime engine; Markdown remains authoritative)."""
import json, re, sys
from pathlib import Path
ROOT = Path(__file__).resolve().parent.parent
INDEX_REL = "docs/declarative/component-index.json"
INDEX_SCHEMA_REL = "docs/declarative/schema/component-index.schema.json"
OVERLAY_SCHEMA_REL = "docs/declarative/schema/component-overlay.schema.json"
OVERLAY_DIR = "docs/declarative/overlays"
FIXTURE_DIR = "scripts/fixtures/validate-workflows/components"
REQUIRED_OVERLAY = "reference-product.overlay.json"
MANDATORY_COMPONENTS = {"engineering-lifecycle", "project-coordinator", "pr-review-loop", "code-reviewer", "principal-developer", "security-reviewer", "human-merge-acceptance"}
MANDATORY_CONTROLS = {"governance", "security-review", "independent-review", "human-approval", "exclusive-coordinator-authority"}
MANDATORY_REVIEWERS = {"code-reviewer", "principal-developer", "security-reviewer"}
def load_json(path):
    try: return json.loads(path.read_text(encoding="utf-8")), []
    except Exception as exc: return None, [f"{path}: invalid JSON: {exc}"]
def check_schema(inst, schema, root, loc="$"):
    errors = []
    if "$ref" in schema:
        target = root
        for part in schema["$ref"][2:].split("/"): target = target[part]
        return check_schema(inst, target, root, loc)
    types = {"object": isinstance(inst, dict), "array": isinstance(inst, list), "string": isinstance(inst, str), "boolean": isinstance(inst, bool)}
    expected = schema.get("type")
    if expected and not types.get(expected, True): return [f"{loc}: expected {expected}"]
    if "const" in schema and inst != schema["const"]: errors.append(f"{loc}: must equal {schema['const']!r}")
    if "enum" in schema and inst not in schema["enum"]: errors.append(f"{loc}: value not in allowed enum")
    if isinstance(inst, str):
        if len(inst) < schema.get("minLength", 0): errors.append(f"{loc}: string shorter than minLength")
        if "pattern" in schema and not re.search(schema["pattern"], inst): errors.append(f"{loc}: value does not match pattern {schema['pattern']}")
    if isinstance(inst, dict):
        props = schema.get("properties", {})
        for key in schema.get("required", []):
            if key not in inst: errors.append(f"{loc}: missing required property '{key}'")
        if schema.get("additionalProperties") is False:
            for key in inst:
                if key not in props: errors.append(f"{loc}: unexpected property '{key}'")
        for key, subschema in props.items():
            if key in inst: errors.extend(check_schema(inst[key], subschema, root, f"{loc}.{key}"))
    if isinstance(inst, list):
        if len(inst) < schema.get("minItems", 0): errors.append(f"{loc}: fewer than minItems")
        if schema.get("uniqueItems"):
            seen = set()
            for item in inst:
                canon = json.dumps(item, sort_keys=True)
                if canon in seen: errors.append(f"{loc}: duplicate array item"); break
                seen.add(canon)
        if "items" in schema:
            for idx, item in enumerate(inst): errors.extend(check_schema(item, schema["items"], root, f"{loc}[{idx}]"))
    return errors
def canonical_roles(root): return {path.stem for path in sorted(root.glob("agents/*/*.md"))}
def compatible(range_text, fv):
    match = re.fullmatch(r">=([0-9]+\.[0-9]+\.[0-9]+) <([0-9]+\.[0-9]+\.[0-9]+)", range_text)
    if not match: return False
    cur = tuple(int(p) for p in fv.split("."))
    return tuple(int(p) for p in match.group(1).split(".")) <= cur < tuple(int(p) for p in match.group(2).split("."))
def has_cycle(graph):
    state = {}
    def visit(node):
        if state.get(node) == 1: return True
        if state.get(node) == 2: return False
        state[node] = 1
        if any(visit(nxt) for nxt in graph.get(node, [])): return True
        state[node] = 2
        return False
    return any(visit(node) for node in graph)
def validate_index(root, index_path, check_filename=True):
    schema, errs = load_json(root / INDEX_SCHEMA_REL)
    if errs: return None, errs
    data, errs = load_json(index_path)
    if errs: return None, errs
    errs = check_schema(data, schema, schema)
    if errs: return None, errs
    label, fv, comps, roles = str(index_path), data["frameworkVersion"], {}, canonical_roles(root)
    for comp in data["components"]:
        cid, source, kind = comp["id"], comp["source"], comp["kind"]
        if cid in comps: errs.append(f"{label}: duplicate component id '{cid}'")
        comps[cid] = comp
        if not (root / source).is_file(): errs.append(f"{label}: component '{cid}' source does not exist: {source}")
        if kind in {"workflow", "role", "skill"} and Path(source).stem != cid: errs.append(f"{label}: component '{cid}' must reuse canonical source id '{cid}'")
        if kind == "role" and cid not in roles: errs.append(f"{label}: component '{cid}' is not a canonical role")
        if kind == "workflow" and source != f"workflows/{cid}.md": errs.append(f"{label}: workflow component '{cid}' source must be workflows/{cid}.md")
        if not compatible(comp["compatibility"], fv): errs.append(f"{label}: component '{cid}' incompatible with framework version {fv}")
    graph = {cid: comp["dependsOn"] for cid, comp in comps.items()}
    for cid, deps in graph.items():
        for dep in deps:
            if dep not in comps: errs.append(f"{label}: component '{cid}' has unknown dependency '{dep}'")
            elif dep == cid: errs.append(f"{label}: component '{cid}' depends on itself")
    if has_cycle(graph): errs.append(f"{label}: dependency cycle detected")
    mandatory_ids = {cid for cid, comp in comps.items() if comp["mandatory"]}
    for cid in sorted(MANDATORY_COMPONENTS - mandatory_ids): errs.append(f"{label}: mandatory component '{cid}' must be present, active, and marked mandatory")
    for cid in sorted(MANDATORY_COMPONENTS & set(comps)):
        if comps[cid]["status"] != "active": errs.append(f"{label}: mandatory component '{cid}' must be active")
    for contract_path in sorted(root.glob("workflows/*.contract.json")):
        contract, cerrs = load_json(contract_path)
        if cerrs: errs.extend(cerrs); continue
        wid, comp = contract.get("workflowId"), comps.get(contract.get("workflowId"))
        if not comp or comp["kind"] != "workflow": errs.append(f"{label}: contract drift: missing workflow component '{wid}'")
        elif comp["version"] != contract.get("workflowVersion") or comp["source"] != contract.get("source", {}).get("path"):
            errs.append(f"{label}: contract drift: component '{wid}' version/source does not match workflows/{wid}.contract.json")
    return data, errs
def validate_overlay(root, overlay_path, index, check_filename=True):
    schema, errs = load_json(root / OVERLAY_SCHEMA_REL)
    if errs: return errs
    data, errs = load_json(overlay_path)
    if errs: return errs
    errs = check_schema(data, schema, schema)
    if errs: return errs
    label = str(overlay_path)
    if check_filename and overlay_path.name != f"{data['overlayId']}.overlay.json": errs.append(f"{label}: filename must match {data['overlayId']}.overlay.json")
    if data["frameworkVersion"] != index["frameworkVersion"]: errs.append(f"{label}: framework version mismatch: {data['frameworkVersion']} != {index['frameworkVersion']}")
    comps = {comp["id"]: comp for comp in index["components"]}
    mandatory_ids = {cid for cid, comp in comps.items() if comp["mandatory"]}
    inheritance = data["mandatoryInheritance"]
    if inheritance["mode"] != "always": errs.append(f"{label}: mandatory inheritance mode must be always")
    missing_controls = sorted(MANDATORY_CONTROLS - set(inheritance["controls"]))
    if missing_controls: errs.append(f"{label}: mandatory inheritance missing control(s): {', '.join(missing_controls)}")
    selected_ids = set()
    for entry in data["components"]:
        cid, version = entry["id"], entry["version"]
        if cid in selected_ids: errs.append(f"{label}: duplicate selected component '{cid}'")
        selected_ids.add(cid)
        comp = comps.get(cid)
        if not comp: errs.append(f"{label}: unknown component id '{cid}'")
        elif version != comp["version"]: errs.append(f"{label}: component '{cid}' version mismatch: {version} != {comp['version']}")
        elif comp["status"] != "active": errs.append(f"{label}: component '{cid}' is not active")
    for cid in sorted(mandatory_ids - selected_ids): errs.append(f"{label}: mandatory component '{cid}' must be selected and cannot be removed")
    effective, roles = mandatory_ids | selected_ids, canonical_roles(root)
    pc = data["productConfig"]
    for path in pc["paths"]:
        if path.startswith("/") or ".." in path.split("/"): errs.append(f"{label}: invalid product path '{path}'")
    if not pc["commands"]: errs.append(f"{label}: product commands must not be empty")
    for name, command in pc["commands"].items():
        if not isinstance(command, str) or not command.strip(): errs.append(f"{label}: invalid product command '{name}'")
    routed = set(pc["modelRouting"]["frontier"]) | set(pc["modelRouting"]["standard"])
    for role in sorted(routed):
        if role not in roles: errs.append(f"{label}: unknown role '{role}' in model routing")
    for role in sorted(MANDATORY_REVIEWERS - routed): errs.append(f"{label}: mandatory reviewer '{role}' missing from model routing")
    extension_ids = set()
    for ext in data["technologyExtensions"]:
        eid, target = ext["id"], ext["componentId"]
        if eid in extension_ids: errs.append(f"{label}: duplicate technology extension id '{eid}'")
        extension_ids.add(eid)
        if target not in comps: errs.append(f"{label}: technology extension '{eid}' unknown component '{target}'")
        elif target in mandatory_ids: errs.append(f"{label}: technology extension '{eid}' cannot modify mandatory component '{target}'")
        elif target not in effective: errs.append(f"{label}: technology extension '{eid}' target '{target}' is not selected")
    for override in data["overrides"]:
        target = override["targetComponentId"]
        if target not in comps: errs.append(f"{label}: unknown override target '{target}'")
        elif target not in selected_ids: errs.append(f"{label}: override target '{target}' is not selected")
        elif target in mandatory_ids: errs.append(f"{label}: mandatory component '{target}' cannot be disabled or weakened")
        elif override["operation"] != "add" or override["scope"] != "implementation-only": errs.append(f"{label}: override on '{target}' must be additive implementation-only")
    return errs
def self_test(root):
    fixtures = root / FIXTURE_DIR
    if not fixtures.is_dir():
        print(f"FAIL: fixture directory missing: {FIXTURE_DIR}", file=sys.stderr)
        return 1
    failures = 0
    index, index_errs = validate_index(root, root / INDEX_REL)
    if index_errs:
        print(f"FAIL: self-test live index: {index_errs}", file=sys.stderr)
        failures += 1
    else: print("PASS: self-test live index (accepted)")
    live_overlays = sorted((root / OVERLAY_DIR).glob("*.overlay.json"))
    if not live_overlays:
        print(f"FAIL: self-test live overlay: no overlays under {OVERLAY_DIR}", file=sys.stderr)
        failures += 1
    for path in live_overlays:
        overlay_errs = validate_overlay(root, path, index) if index else ["live index invalid"]
        if overlay_errs:
            print(f"FAIL: self-test live overlay {path.name}: {overlay_errs}", file=sys.stderr)
            failures += 1
        else: print(f"PASS: self-test live overlay {path.name} (accepted)")
    index_cases = [
        ("index-unknown-dependency.fixture", "unknown dependency"), ("index-cycle.fixture", "dependency cycle"),
        ("index-missing-source.fixture", "source does not exist"), ("index-contract-drift.fixture", "contract drift"),
        ("index-mandatory-removed.fixture", "mandatory component 'security-reviewer'"), ("index-incompatible.fixture", "incompatible with framework version"),
    ]
    overlay_cases = [
        ("overlay-unknown-component.fixture", "unknown component id"), ("overlay-wrong-version.fixture", "version mismatch"),
        ("overlay-wrong-framework-version.fixture", "framework version mismatch"),
        ("overlay-missing-mandatory-gate.fixture", "mandatory component 'engineering-lifecycle' must be selected"),
        ("overlay-missing-mandatory-review.fixture", "mandatory component 'code-reviewer' must be selected"),
        ("overlay-missing-mandatory-security.fixture", "mandatory component 'security-reviewer' must be selected"),
        ("overlay-missing-mandatory-coordinator.fixture", "mandatory component 'project-coordinator' must be selected"),
        ("overlay-missing-mandatory-human.fixture", "mandatory component 'human-merge-acceptance' must be selected"),
        ("overlay-remove-mandatory-gate.fixture", "mandatory component 'engineering-lifecycle' cannot be disabled or weakened"),
        ("overlay-override-review.fixture", "mandatory component 'code-reviewer' cannot be disabled or weakened"),
        ("overlay-override-security.fixture", "mandatory component 'security-reviewer' cannot be disabled or weakened"),
        ("overlay-override-coordinator.fixture", "mandatory component 'project-coordinator' cannot be disabled or weakened"),
        ("overlay-override-human.fixture", "mandatory component 'human-merge-acceptance' cannot be disabled or weakened"),
        ("overlay-mandatory-control-removed.fixture", "mandatory inheritance missing control"),
        ("overlay-mandatory-mode-disabled.fixture", "mandatory inheritance mode must be always"),
        ("overlay-invalid-override-operation.fixture", "must be additive implementation-only"),
        ("overlay-invalid-override-scope.fixture", "must be additive implementation-only"),
        ("overlay-invalid-override-unknown-target.fixture", "unknown override target"),
        ("overlay-extra-disabled-field.fixture", "unexpected property 'disabledComponents'"),
        ("overlay-model-role-unknown.fixture", "unknown role 'ghost-role' in model routing"),
        ("overlay-technology-extension-unjustified.fixture", "string shorter than minLength"),
        ("overlay-technology-extension-mandatory.fixture", "cannot modify mandatory component 'security-reviewer'"),
    ]
    for kind, cases in (("index", index_cases), ("overlay", overlay_cases)):
        for name, expected in cases:
            path = fixtures / name
            if not path.is_file():
                print(f"FAIL: self-test {name}: fixture missing", file=sys.stderr); failures += 1; continue
            if kind == "index": _, errs = validate_index(root, path, check_filename=False)
            else: errs = validate_overlay(root, path, index, check_filename=False) if index else ["live index invalid"]
            if len(errs) == 1 and expected in errs[0]: print(f"PASS: self-test {name} (rejected: {expected})")
            else:
                print(f"FAIL: self-test {name}: expected {expected}, got {errs}", file=sys.stderr); failures += 1
    return 1 if failures else 0
def main():
    if len(sys.argv) > 2 or (len(sys.argv) == 2 and sys.argv[1] != "--self-test"):
        print("Usage: validate-component-overlays.py [--self-test]", file=sys.stderr)
        return 2
    if len(sys.argv) == 2: return self_test(ROOT)
    failures = 0
    index, index_errs = validate_index(ROOT, ROOT / INDEX_REL)
    for err in index_errs: print(f"FAIL: {err}", file=sys.stderr)
    if index_errs: failures += 1
    else: print(f"PASS: validated {INDEX_REL}")
    overlay_dir = ROOT / OVERLAY_DIR
    overlays = sorted(overlay_dir.glob("*.overlay.json")) if overlay_dir.is_dir() else []
    if not any(path.name == REQUIRED_OVERLAY for path in overlays):
        print(f"FAIL: missing {OVERLAY_DIR}/{REQUIRED_OVERLAY}", file=sys.stderr); failures += 1
    if index:
        for path in overlays:
            errs = validate_overlay(ROOT, path, index)
            for err in errs: print(f"FAIL: {err}", file=sys.stderr)
            if errs: failures += 1
            else: print(f"PASS: validated {path.relative_to(ROOT)}")
    return 1 if failures else 0
if __name__ == "__main__": sys.exit(main())
