#!/usr/bin/env python3
"""Static validator for E1 workflow contract sidecars (no runtime engine; E1 limitation: free-text conditions/evidence are not semantically parsed and role parity beyond mandatory-reviewer source mentions/anchors/ownership is manual)."""
import json
import re
import sys
from pathlib import Path
ROOT = Path(__file__).resolve().parent.parent
SCHEMA_REL = "workflows/schema/workflow-contract.schema.json"
FIXTURE_DIR = "scripts/fixtures/validate-workflows/contracts"
FORBIDDEN_ALLOW = {"merge", "approve-pr", "self-approve"}
RESTRICTED_ROLES = {"product-manager", "playbook-curator", "delivery-lead", "devops-manager",
                    "requirements-analyst", "requirements-reviewer", "engineering-assurance-lead"}
RESTRICTED_DENY = {"edit", "shell", "commit", "push", "dispatch", "board-write", "merge", "approve-pr", "self-approve"}
# Delivery Lead starts specialists, so dispatch is the one capability its ceiling may allow.
DISPATCHING_ROLE = "delivery-lead"
# QA Engineer runs tests while assessing and authors tests elsewhere: shell is allowed, and edit
# only where the same workflow also gives it a stage that is not an independent review.
TESTING_REVIEWER = "qa-engineer"
HUMAN_ONLY = "human-code-owner"
def load_json(path):
    try: return json.loads(path.read_text(encoding="utf-8")), []
    except Exception as exc:  # noqa: BLE001
        return None, [f"{path}: invalid JSON: {exc}"]
def check_schema(inst, schema, root, loc="$"):
    errors = []
    if "$ref" in schema:
        target = root
        for part in schema["$ref"][2:].split("/"):
            target = target[part]
        return check_schema(inst, target, root, loc)
    expected = schema.get("type")
    types = {"object": isinstance(inst, dict), "array": isinstance(inst, list), "string": isinstance(inst, str), "boolean": isinstance(inst, bool)}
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
            if key in inst:
                errors.extend(check_schema(inst[key], subschema, root, f"{loc}.{key}"))
    if isinstance(inst, list):
        if len(inst) < schema.get("minItems", 0): errors.append(f"{loc}: fewer than minItems")
        if schema.get("uniqueItems"):
            seen = set()
            for item in inst:
                canon = json.dumps(item, sort_keys=True)
                if canon in seen:
                    errors.append(f"{loc}: duplicate array item")
                    break
                seen.add(canon)
        if "items" in schema:
            for idx, item in enumerate(inst):
                errors.extend(check_schema(item, schema["items"], root, f"{loc}[{idx}]"))
    return errors
def slugify(text):
    text = re.sub(r"[^a-z0-9 _-]", "", text.strip().lower())
    return re.sub(r"[\s_]+", "-", text).strip("-")
def markdown_headings(path):
    anchors = set()
    for line in path.read_text(encoding="utf-8").splitlines():
        match = re.match(r"^#{1,6}\s+(.+?)\s*$", line)
        if match:
            anchors.add(slugify(match.group(1)))
    return anchors
def canonical_roles(root):
    roles = {}
    for path in sorted(root.glob("agents/*/*.md")):
        title = path.stem
        for line in path.read_text(encoding="utf-8").splitlines():
            if line.startswith("# "):
                title = line[2:].strip()
                break
        roles[path.stem] = title
    return roles
def reachable(graph, start):
    stack, seen = [start], set()
    while stack:
        node = stack.pop()
        if node in seen: continue
        seen.add(node)
        stack.extend(graph.get(node, []))
    return seen
def path_exists(graph, start, goal): return goal in reachable(graph, start)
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
def bypassable(graph, stage, entry, completion):
    reduced = {k: [v for v in vals if v != stage] for k, vals in graph.items()}
    return stage != entry and path_exists(reduced, entry, completion)
def source_mentions(source_text, role, roles): return role in source_text or roles.get(role, "").lower() in source_text.lower()
def validate_contract(root, contract_path, check_filename=True):
    schema, errs = load_json(root / SCHEMA_REL)
    if errs: return errs
    if schema.get("$schema") != "https://json-schema.org/draft/2020-12/schema": return [f"{SCHEMA_REL}: schema must declare JSON Schema 2020-12"]
    data, errs = load_json(contract_path)
    if errs: return errs
    errs = check_schema(data, schema, schema)
    if errs: return errs
    label, workflow_id = str(contract_path), data["workflowId"]
    if check_filename and contract_path.name != f"{workflow_id}.contract.json": errs.append(f"{label}: filename must match {workflow_id}.contract.json")
    source_rel = data["source"]["path"]
    if source_rel != f"workflows/{workflow_id}.md": errs.append(f"{label}: source.path must equal workflows/{workflow_id}.md")
    source_path = root / source_rel
    source_text, headings = "", set()
    if not source_path.is_file(): errs.append(f"{label}: source Markdown does not exist: {source_rel}")
    else:
        source_text = source_path.read_text(encoding="utf-8")
        headings = markdown_headings(source_path)
        for anchor in data["source"]["anchors"]:
            if anchor not in headings: errs.append(f"{label}: source anchor '#{anchor}' missing from {source_rel}")
        if f"workflows/{workflow_id}.contract.json" not in source_text: errs.append(f"{label}: source Markdown must reference workflows/{workflow_id}.contract.json")
    roles = canonical_roles(root)
    stage_ids = [s["id"] for s in data["stages"]]
    if len(stage_ids) != len(set(stage_ids)): errs.append(f"{label}: duplicate stage id")
    stages = {s["id"]: s for s in data["stages"]}
    graph = {sid: [] for sid in stage_ids}
    edges = set()
    for tr in data["transitions"]:
        src, dst = tr["from"], tr["to"]
        if src not in stages or dst not in stages:
            errs.append(f"{label}: transition references unknown stage {src}->{dst}")
            continue
        if src == dst: errs.append(f"{label}: self transition {src}->{dst}")
        if (src, dst) in edges: errs.append(f"{label}: duplicate transition {src}->{dst}")
        edges.add((src, dst))
        graph[src].append(dst)
    if has_cycle(graph): errs.append(f"{label}: transition cycle detected"); return errs
    deps = {sid: list(stages[sid]["dependsOn"]) for sid in stage_ids}
    if has_cycle(deps): errs.append(f"{label}: dependency cycle detected")
    incoming = {sid: 0 for sid in stage_ids}
    outgoing = {sid: 0 for sid in stage_ids}
    for src, dests in graph.items():
        outgoing[src] += len(dests)
        for dst in dests: incoming[dst] += 1
    entries = [sid for sid in stage_ids if incoming[sid] == 0 and not stages[sid]["dependsOn"]]
    sinks = [sid for sid in stage_ids if outgoing[sid] == 0]
    if len(entries) != 1 or len(sinks) != 1:
        errs.append(f"{label}: expected one entry and one completion stage")
        return errs
    entry, completion = entries[0], sinks[0]
    reached = reachable(graph, entry)
    for sid in stage_ids:
        if sid not in reached: errs.append(f"{label}: unreachable stage '{sid}'")
        if not path_exists(graph, sid, completion): errs.append(f"{label}: stage '{sid}' cannot reach completion '{completion}'")
    if any("unreachable stage" in err for err in errs): return errs
    for sid, stage in stages.items():
        for dep in stage["dependsOn"]:
            if dep not in stages: errs.append(f"{label}: stage '{sid}' depends on unknown stage '{dep}'")
            elif dep == sid: errs.append(f"{label}: stage '{sid}' depends on itself")
            elif not path_exists(graph, dep, sid): errs.append(f"{label}: dependency path missing {dep}->{sid}")
        for role in stage["roles"]:
            if role not in roles: errs.append(f"{label}: stage '{sid}' references unknown role '{role}'")
    ceilings = {}
    for ceiling in data["permissionCeilings"]:
        allow, deny = set(ceiling["allow"]), set(ceiling["deny"])
        if allow & deny: errs.append(f"{label}: permission ceiling allow/deny overlap")
        if allow & FORBIDDEN_ALLOW: errs.append(f"{label}: forbidden approval bypass capability allowed: {sorted(allow & FORBIDDEN_ALLOW)}")
        for role in ceiling["roles"]:
            if role not in roles: errs.append(f"{label}: permission ceiling references unknown role '{role}'")
            if role in ceilings: errs.append(f"{label}: duplicate permission ceiling for role '{role}'")
            required = RESTRICTED_DENY - ({"dispatch"} if role == DISPATCHING_ROLE else set())
            if role in RESTRICTED_ROLES and (not required <= deny or allow & required):
                errs.append(f"{label}: restricted role '{role}' must deny edit/shell/commit/push/dispatch/board-write/approval capabilities")
            ceilings[role] = ceiling
    for stage in data["stages"]:
        for role in stage["roles"]:
            if role in roles and role not in ceilings: errs.append(f"{label}: missing permission ceiling for role '{role}'")
    gate_ids = set()
    for gate in data["humanApprovalGates"]:
        if gate["id"] in gate_ids: errs.append(f"{label}: duplicate human gate id '{gate['id']}'")
        gate_ids.add(gate["id"])
        if gate["approver"] in roles: errs.append(f"{label}: human gate '{gate['id']}' approver must not be an agent role")
        if gate["stage"] not in stages:
            errs.append(f"{label}: human gate '{gate['id']}' references unknown stage '{gate['stage']}'")
            continue
        if bypassable(graph, gate["stage"], entry, completion): errs.append(f"{label}: human approval gate '{gate['id']}' can be bypassed")
    if not any(gate["stage"] == completion for gate in data["humanApprovalGates"]):
        errs.append(f"{label}: human approval gate required at completion stage '{completion}'")
    unconditional_stages = {r["stage"] for r in data["mandatoryIndependentReviews"] if "condition" not in r}
    review_ids = set()
    for review in data["mandatoryIndependentReviews"]:
        if review["id"] in review_ids: errs.append(f"{label}: duplicate mandatory review id '{review['id']}'")
        review_ids.add(review["id"])
        role = review["role"]
        if role not in roles: errs.append(f"{label}: mandatory review references unknown role '{role}'")
        if review["stage"] not in stages:
            errs.append(f"{label}: mandatory review '{review['id']}' references unknown stage '{review['stage']}'")
            continue
        if role not in stages[review["stage"]]["roles"]: errs.append(f"{label}: mandatory review '{review['id']}' stage '{review['stage']}' lacks role '{role}'")
        ceiling = ceilings.get(role)
        if ceiling:
            allow, deny = set(ceiling["allow"]), set(ceiling["deny"])
            if role == TESTING_REVIEWER:
                review_stages = {r["stage"] for r in data["mandatoryIndependentReviews"]}
                authors = any(role in s["roles"] for sid, s in stages.items() if sid not in review_stages)
                if not authors and ("edit" not in deny or "edit" in allow): errs.append(f"{label}: mandatory independent reviewer '{role}' must deny edit")
            elif not {"edit", "shell"} <= deny or allow & {"edit", "shell"}: errs.append(f"{label}: mandatory independent reviewer '{role}' must deny edit and shell")
        if not source_mentions(source_text, role, roles): errs.append(f"{label}: mandatory review role '{role}' missing from source Markdown")
        conditional, bypass = "condition" in review, bypassable(graph, review["stage"], entry, completion)
        if conditional and not bypass and review["stage"] not in unconditional_stages:
            errs.append(f"{label}: conditional review '{review['id']}' must allow a bypass route or share an unconditional review stage")
        if not conditional and bypass: errs.append(f"{label}: mandatory independent review '{review['id']}' can be bypassed")
    recovery_ids = set()
    for recovery in data["failureRecovery"]:
        if recovery["id"] in recovery_ids: errs.append(f"{label}: duplicate failure recovery id '{recovery['id']}'")
        recovery_ids.add(recovery["id"])
        target = recovery.get("targetStage")
        if target is not None and target not in stages: errs.append(f"{label}: failure recovery '{recovery['id']}' target stage unknown '{target}'")
        escalate = recovery.get("escalateTo")
        if escalate is not None and escalate not in roles and escalate != HUMAN_ONLY: errs.append(f"{label}: failure recovery '{recovery['id']}' unknown escalation role '{escalate}'")
    return errs
def self_test(root):
    fixture_dir = root / FIXTURE_DIR
    if not fixture_dir.is_dir():
        print(f"FAIL: fixture directory missing: {FIXTURE_DIR}", file=sys.stderr)
        return 1
    cases = [
        ("contract-valid.fixture", None),
        ("contract-restricted-delivery-grant.fixture", "restricted role 'delivery-lead'"),
        ("contract-tier-routes.fixture", None),
        ("contract-duplicate-id.fixture", "duplicate stage id"),
        ("contract-unknown-stage.fixture", "unknown stage"),
        ("contract-unknown-role.fixture", "unknown role"),
        ("contract-cycle.fixture", "cycle"),
        ("contract-unreachable.fixture", "unreachable stage"),
        ("contract-approval-bypass.fixture", "can be bypassed"),
        ("contract-bypass-permission.fixture", "forbidden approval bypass"),
        ("contract-agent-approver.fixture", "human-code-owner"),
        ("contract-missing-review.fixture", "mandatory review"),
        ("contract-missing-anchor.fixture", "source anchor"),
        ("contract-missing-evidence.fixture", "minItems"),
        ("contract-restricted-role-grant.fixture", "restricted role"),
        ("contract-missing-completion-gate.fixture", "completion stage"),
        ("contract-conditional-review-unconditional.fixture", "conditional review"),
        ("contract-dispatching-lead.fixture", None),
        ("contract-qa-reviewer-edit-grant.fixture", "must deny edit"),
    ]
    failures = 0
    for name, expected in cases:
        path = fixture_dir / name
        if not path.is_file():
            print(f"FAIL: self-test {name}: fixture missing", file=sys.stderr)
            failures += 1
            continue
        errs = validate_contract(root, path, check_filename=False)
        if expected is None and not errs:
            print(f"PASS: self-test {name} (accepted)")
        elif expected is not None and len(errs) == 1 and expected in errs[0]:
            print(f"PASS: self-test {name} (rejected: {expected})")
        else:
            print(f"FAIL: self-test {name}: expected {expected or 'PASS'}, got {errs}", file=sys.stderr)
            failures += 1
    return 1 if failures else 0
def main():
    if len(sys.argv) > 2 or (len(sys.argv) == 2 and sys.argv[1] != "--self-test"):
        print("Usage: validate-workflow-contracts.py [--self-test]", file=sys.stderr)
        return 2
    if len(sys.argv) == 2: return self_test(ROOT)
    contracts = sorted(ROOT.glob("workflows/*.contract.json"))
    present = {p.name for p in contracts}
    failures = 0
    for pilot in ("engineering-lifecycle", "pr-review-loop"):
        if f"{pilot}.contract.json" not in present:
            print(f"FAIL: missing workflows/{pilot}.contract.json", file=sys.stderr)
            failures += 1
    for path in contracts:
        errs = validate_contract(ROOT, path, check_filename=True)
        for err in errs:
            print(f"FAIL: {err}", file=sys.stderr)
        if errs:
            failures += 1
        else:
            print(f"PASS: validated {path.relative_to(ROOT)}")
    return 1 if failures else 0
if __name__ == "__main__":
    sys.exit(main())
