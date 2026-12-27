#!/usr/bin/env python3
"""Strict validation of the tracked OpenCode baseline.

Checks:
- every .opencode/agents/*.md frontmatter parses from a closed YAML subset (unknown
  keys, inline rules, duplicate fields and unparsed permission lines are rejected);
- the delivery-lead, requirements and requirements-reviewer permission lists
  equal their exact ordered allowlists;
- opencode.json has the exact allowlisted top-level keys, agent names, top-level
  permission rules and per-agent permission rules, with no permissions on other
  agent entries and no machine-specific or connector paths;
- workflow files cited by OpenCode agents exist.

Run: scripts/validate-opencode-baseline.py [ROOT]
     scripts/validate-opencode-baseline.py --self-test
"""
import fnmatch
import json
import os
import re
import shutil
import sys
import tempfile
import unicodedata

ALLOWED_FRONTMATTER_KEYS = {"description", "mode", "model", "color", "permissions"}
PERMISSION_FIELDS = {"action", "resource", "effect"}

EXPECTED_PERMISSIONS = {
    "delivery-lead": [
        ("*", "*", "deny"),
        ("read", "*", "allow"),
        ("read", "*.env", "deny"),
        ("read", "*.env.*", "deny"),
        ("glob", "*", "allow"),
        ("grep", "*", "allow"),
        ("subagent", "requirements-analyst", "allow"),
        ("jira-coordinator_*", "*", "allow"),
    ],
    "requirements-analyst": [
        ("*", "*", "deny"),
        ("read", "stations/requirements/snapshot", "allow"),
        ("read", "stations/requirements/snapshot/*", "allow"),
        ("read", "stations/requirements/DECISIONS.md", "allow"),
        ("read", "stations/requirements/output", "allow"),
        ("read", "stations/requirements/output/*", "allow"),
        ("glob", "*", "deny"),
        ("grep", "*", "deny"),
        ("edit", "stations/requirements/output/*", "allow"),
        ("edit", "stations/requirements/output/*/*", "deny"),
        ("subagent", "requirements-reviewer", "allow"),
        ("opencode_worktree_remove", "*", "deny"),
        ("jira-requirements_*", "*", "allow"),
    ],
    "requirements-reviewer": [
        ("*", "*", "deny"),
        ("read", "stations/requirements/snapshot", "allow"),
        ("read", "stations/requirements/snapshot/*", "allow"),
        ("read", "stations/requirements/DECISIONS.md", "allow"),
        ("read", "stations/requirements/output", "allow"),
        ("read", "stations/requirements/output/*", "allow"),
        ("glob", "*", "deny"),
        ("grep", "*", "deny"),
        ("edit", "stations/requirements/output/reviews/*", "allow"),
    ],
}

TOP_LEVEL_KEYS = {
    "$schema", "default_agent", "permissions", "model", "agents", "provider", "_meta", "compaction",
}
EXPECTED_AGENT_NAMES = {
    "title", "summary", "compaction", "architect", "security-reviewer", "engineering-assurance-lead",
    "principal-developer", "backend-developer", "frontend-developer", "qa-engineer", "code-reviewer",
    "delivery-lead", "requirements-analyst",
}
MODEL_ONLY_AGENTS = EXPECTED_AGENT_NAMES - {"delivery-lead", "requirements-analyst"}

TOP_PERMISSIONS = [
    ("jira-coordinator_*", "*", "deny"),
    ("jira-requirements_*", "*", "deny"),
]
AGENT_PERMISSIONS = {
    "delivery-lead": [("jira-coordinator_*", "*", "allow")],
    "requirements-analyst": [("jira-requirements_*", "*", "allow")],
}

MACHINE_PATH_RE = re.compile(
    r"(?:"
    r"/Users/|/home/|/private/|/var/|/tmp/|/opt/|/etc/|/usr/|/root/|"
    r"/Applications/|/Volumes/|/System/|/Library/|"
    r"~/|~\\|file://|"
    r"(?:^|[\s\"'=(:,;\[])(?:[A-Za-z]:[\\/]|/(?!/))"
    r")",
    re.IGNORECASE,
)


def parse_scalar(raw, where):
    raw = raw.strip()
    if not raw:
        raise ValueError("%s: missing value" % where)
    if raw.startswith('"'):
        try:
            value, end = json.JSONDecoder().raw_decode(raw)
        except ValueError as exc:
            raise ValueError("%s: malformed quoted string" % where) from exc
        if not isinstance(value, str) or raw[end:].strip():
            raise ValueError("%s: malformed quoted string" % where)
        return value
    if raw.startswith("'"):
        out = []
        i = 1
        while i < len(raw):
            ch = raw[i]
            if ch == "'":
                if i + 1 < len(raw) and raw[i + 1] == "'":
                    out.append("'")
                    i += 2
                    continue
                if raw[i + 1:].strip():
                    raise ValueError("%s: malformed quoted string" % where)
                return "".join(out)
            out.append(ch)
            i += 1
        raise ValueError("%s: malformed quoted string" % where)
    if re.fullmatch(r"[A-Za-z0-9_.*+@:/-]+", raw):
        return raw
    raise ValueError("%s: unsupported scalar syntax" % where)


def reject_control_characters(text, label):
    for char in text:
        if char == "\n":
            continue
        if unicodedata.category(char) in ("Cc", "Cf", "Cs", "Zl", "Zp"):
            raise ValueError(
                "%s: control or line-separator character U+%04X is not allowed" % (label, ord(char))
            )


def glob_tokens(pattern):
    tokens = []
    index = 0
    length = len(pattern)
    while index < length:
        char = pattern[index]
        if char == "*":
            if not tokens or tokens[-1] != ("star",):
                tokens.append(("star",))
            index += 1
        elif char == "?":
            tokens.append(("any",))
            index += 1
        elif char == "[":
            end = index + 1
            if end < length and pattern[end] in ("!", "^"):
                end += 1
            if end < length and pattern[end] == "]":
                end += 1
            while end < length and pattern[end] != "]":
                end += 1
            if end >= length:
                tokens.append(("literal", "["))
                index += 1
            else:
                tokens.append(("class", pattern[index:end + 1]))
                index = end + 1
        else:
            tokens.append(("literal", char))
            index += 1
    return tokens


def pattern_can_match_jira_tool(pattern):
    """Return True if a glob action pattern can match a tool name starting with jira, case-insensitively."""
    tokens = glob_tokens(pattern.lower())

    def closure(states):
        result = set(states)
        pending = list(states)
        while pending:
            index = pending.pop()
            if index < len(tokens) and tokens[index] == ("star",):
                following = index + 1
                if following not in result:
                    result.add(following)
                    pending.append(following)
        return result

    states = closure({0})
    for char in "jira":
        following_states = set()
        for index in states:
            if index >= len(tokens):
                continue
            token = tokens[index]
            if token == ("star",):
                following_states.add(index)
            elif token == ("any",):
                following_states.add(index + 1)
            elif token[0] == "literal":
                if token[1] == char:
                    following_states.add(index + 1)
            elif token[0] == "class" and fnmatch.fnmatchcase(char, token[1]):
                following_states.add(index + 1)
        states = closure(following_states)
        if not states:
            return False
    return bool(states)


def parse_frontmatter(text, label):
    reject_control_characters(text, label)
    lines = text.split("\n")
    if not lines or lines[0] != "---":
        raise ValueError("%s: opening frontmatter delimiter must be exactly --- at column 0" % label)
    try:
        end = next(i for i in range(1, len(lines)) if lines[i] == "---")
    except StopIteration as exc:
        raise ValueError("%s: closing frontmatter delimiter must be exactly --- at column 0" % label) from exc

    meta = {}
    state = None
    current_rule = None
    rules = []

    def finish_rule(where):
        nonlocal current_rule
        if current_rule is None:
            return
        missing = PERMISSION_FIELDS - set(current_rule)
        if missing:
            raise ValueError("%s: permission rule missing %s" % (where, ", ".join(sorted(missing))))
        rules.append((current_rule["action"], current_rule["resource"], current_rule["effect"]))
        current_rule = None

    for index, rawline in enumerate(lines[1:end], start=2):
        where = "%s:%d" % (label, index)
        if "\t" in rawline:
            raise ValueError("%s: tab is not allowed in frontmatter" % where)
        line = rawline
        stripped = line.strip()
        if not stripped or stripped.startswith("#"):
            continue
        if stripped == "---":
            raise ValueError("%s: frontmatter delimiter must be exactly --- at column 0" % where)
        indent = len(line) - len(line.lstrip(" "))
        if indent == 0:
            if state == "permissions":
                finish_rule(where)
            match = re.fullmatch(r"([A-Za-z_][A-Za-z0-9_]*):(?:[ ](.*))?", line)
            if not match:
                raise ValueError("%s: unparsed frontmatter line" % where)
            key, value = match.group(1), match.group(2)
            if key not in ALLOWED_FRONTMATTER_KEYS:
                raise ValueError("%s: unknown frontmatter key '%s'" % (where, key))
            if key in meta:
                raise ValueError("%s: duplicate frontmatter key '%s'" % (where, key))
            if key == "permissions":
                if value is not None:
                    raise ValueError("%s: inline permissions value is not allowed" % where)
                meta[key] = []
                state = "permissions"
            else:
                if value is None or not value.strip():
                    raise ValueError("%s: missing value for '%s'" % (where, key))
                meta[key] = parse_scalar(value, where)
                state = key
            continue
        if state != "permissions":
            raise ValueError("%s: unexpected indented line outside permissions" % where)
        if indent == 2 and line.startswith("  - "):
            finish_rule(where)
            match = re.fullmatch(r"([a-z_]+):[ ](.*)", line[4:])
            if not match:
                raise ValueError("%s: unparsed permission line" % where)
            key, value = match.group(1), match.group(2)
            if key not in PERMISSION_FIELDS:
                raise ValueError("%s: unknown permission field '%s'" % (where, key))
            current_rule = {key: parse_scalar(value, where)}
        elif indent == 4:
            if current_rule is None:
                raise ValueError("%s: unparsed permission line" % where)
            match = re.fullmatch(r"([a-z_]+):[ ](.*)", line[4:])
            if not match:
                raise ValueError("%s: unparsed permission line" % where)
            key, value = match.group(1), match.group(2)
            if key not in PERMISSION_FIELDS:
                raise ValueError("%s: unknown permission field '%s'" % (where, key))
            if key in current_rule:
                raise ValueError("%s: duplicate permission field '%s'" % (where, key))
            current_rule[key] = parse_scalar(value, where)
        else:
            raise ValueError("%s: unparsed permission line" % where)
    if state == "permissions":
        finish_rule(label)
    if "permissions" in meta:
        meta["permissions"] = rules
    return meta, "\n".join(lines[end + 1:])


def validate_agents(root):
    errors = []
    agent_dir = os.path.join(root, ".opencode", "agents")
    if not os.path.isdir(agent_dir):
        return [".opencode/agents directory is missing"]
    names = sorted(name for name in os.listdir(agent_dir) if name.endswith(".md"))
    for role in EXPECTED_PERMISSIONS:
        if role + ".md" not in names:
            errors.append(".opencode/agents/%s.md is missing" % role)
    for name in names:
        rel = ".opencode/agents/" + name
        path = os.path.join(agent_dir, name)
        try:
            with open(path, encoding="utf-8", newline="") as handle:
                text = handle.read()
        except (OSError, UnicodeDecodeError) as exc:
            errors.append("%s: cannot read file: %s" % (rel, exc))
            continue
        try:
            meta, body = parse_frontmatter(text, rel)
        except ValueError as exc:
            errors.append(str(exc))
            continue
        role = name[:-3]
        description = meta.get("description")
        if not isinstance(description, str) or not description.strip():
            errors.append("%s: description must be a non-empty string" % rel)
        mode = meta.get("mode")
        expected_mode = "primary" if role == "delivery-lead" else "subagent"
        if mode != expected_mode:
            errors.append("%s: mode must be exactly '%s'" % (rel, expected_mode))
        if role in EXPECTED_PERMISSIONS:
            if meta.get("permissions") != EXPECTED_PERMISSIONS[role]:
                errors.append(
                    "%s: permissions must equal the exact ordered allowlist for %s" % (rel, role)
                )
        elif isinstance(meta.get("permissions"), list):
            for action, _resource, effect in meta["permissions"]:
                if effect.lower() in ("allow", "ask") and pattern_can_match_jira_tool(action):
                    errors.append(
                        "%s: other agent shims must not allow or ask jira permissions" % rel
                    )
        for ref in sorted(set(re.findall(r"(?<![A-Za-z0-9_./-])workflows/[A-Za-z0-9][A-Za-z0-9._/-]*\.md", body))):
            if ".." in ref.split("/") or not os.path.isfile(os.path.join(root, *ref.split("/"))):
                errors.append("%s: referenced workflow does not exist: %s" % (rel, ref))
    if not os.path.isfile(os.path.join(root, "workflows", "software-factory.md")):
        errors.append("workflows/software-factory.md is required by the OpenCode agents")
    return errors


class DuplicateKeyError(ValueError):
    pass


def reject_dups(pairs):
    obj = {}
    for key, value in pairs:
        if key in obj:
            raise DuplicateKeyError(key)
        obj[key] = value
    return obj


def walk_strings(value, path="$"):
    if isinstance(value, str):
        yield path, value
    elif isinstance(value, dict):
        for key, item in value.items():
            if isinstance(key, str):
                yield path + ".<key>", key
            yield from walk_strings(item, "%s.%s" % (path, key))
    elif isinstance(value, list):
        for index, item in enumerate(value):
            yield from walk_strings(item, "%s[%d]" % (path, index))


def check_rules(value, expected, label, errors):
    if not isinstance(value, list):
        errors.append("opencode.json: %s must be a list of permission rules" % label)
        return
    normalized = []
    for index, rule in enumerate(value):
        rule_ok = True
        if not isinstance(rule, dict):
            errors.append("opencode.json: %s[%d] must be an object" % (label, index))
            normalized.append(None)
            continue
        if set(rule) != PERMISSION_FIELDS:
            errors.append(
                "opencode.json: %s[%d] must have exactly action, resource and effect" % (label, index)
            )
            rule_ok = False
        if any(not isinstance(rule.get(field), str) for field in PERMISSION_FIELDS):
            errors.append("opencode.json: %s[%d] fields must be strings" % (label, index))
            rule_ok = False
        if rule_ok:
            normalized.append((rule["action"], rule["resource"], rule["effect"]))
        else:
            normalized.append(None)
    if normalized != expected:
        errors.append(
            "opencode.json: %s must equal the exact ordered permission allowlist (%s)"
            % (label, expected)
        )


def load_mode_models(root, errors):
    modes_dir = os.path.join(root, ".opencode", "modes")
    models = set()
    try:
        names = sorted(name for name in os.listdir(modes_dir) if name.endswith(".json"))
    except OSError as exc:
        errors.append("opencode.json: cannot read tracked mode files: %s" % exc)
        return models
    if not names:
        errors.append("opencode.json: no tracked mode files found under .opencode/modes/")
        return models
    for name in names:
        path = os.path.join(modes_dir, name)
        try:
            with open(path, encoding="utf-8") as handle:
                mode = json.load(handle, object_pairs_hook=reject_dups)
        except (OSError, ValueError, UnicodeDecodeError) as exc:
            errors.append("opencode.json: .opencode/modes/%s is not valid JSON: %s" % (name, exc))
            continue
        model = mode.get("model") if isinstance(mode, dict) else None
        if isinstance(model, str) and model:
            models.add(model)
        else:
            errors.append("opencode.json: .opencode/modes/%s must define a top-level model string" % name)
    return models


def validate_json(root):
    errors = []
    path = os.path.join(root, "opencode.json")
    try:
        with open(path, encoding="utf-8") as handle:
            doc = json.load(handle, object_pairs_hook=reject_dups)
    except DuplicateKeyError as exc:
        return ["opencode.json: duplicate JSON key '%s'" % exc]
    except (OSError, ValueError, UnicodeDecodeError) as exc:
        return ["opencode.json: must be valid JSON without duplicate keys: %s" % exc]
    if not isinstance(doc, dict):
        return ["opencode.json: top level must be an object"]

    mode_models = load_mode_models(root, errors)
    keys = set(doc)
    if keys != TOP_LEVEL_KEYS:
        errors.append(
            "opencode.json: top-level keys must be exactly %s (extra: %s; missing: %s)"
            % (sorted(TOP_LEVEL_KEYS), sorted(keys - TOP_LEVEL_KEYS), sorted(TOP_LEVEL_KEYS - keys))
        )
    if doc.get("$schema") != "https://opencode.ai/config.json":
        errors.append("opencode.json: $schema must be exactly https://opencode.ai/config.json")
    if doc.get("default_agent") != "delivery-lead":
        errors.append("opencode.json: default_agent must be exactly delivery-lead")
    if not isinstance(doc.get("model"), str) or doc.get("model") not in mode_models:
        errors.append(
            "opencode.json: model must be one of the models defined by the tracked mode files"
        )
    if doc.get("compaction") != {"background": False}:
        errors.append("opencode.json: compaction must be exactly {\"background\": false}")
    check_rules(doc.get("permissions"), TOP_PERMISSIONS, "permissions", errors)

    agents = doc.get("agents")
    if not isinstance(agents, dict):
        errors.append("opencode.json: agents must be an object")
        agents = {}
    elif set(agents) != EXPECTED_AGENT_NAMES:
        errors.append(
            "opencode.json: agents must contain exactly the allowlisted agent names (extra: %s; missing: %s)"
            % (sorted(set(agents) - EXPECTED_AGENT_NAMES), sorted(EXPECTED_AGENT_NAMES - set(agents)))
        )
    for name in sorted(MODEL_ONLY_AGENTS):
        entry = agents.get(name)
        if not isinstance(entry, dict):
            errors.append("opencode.json: agents.%s must be an object" % name)
            continue
        if "permissions" in entry:
            errors.append("opencode.json: agents.%s must not define permissions" % name)
        if set(entry) != {"model"} or not isinstance(entry.get("model"), str) or not entry["model"]:
            errors.append("opencode.json: agents.%s must contain only a non-empty model string" % name)
    for name, expected in AGENT_PERMISSIONS.items():
        entry = agents.get(name)
        if not isinstance(entry, dict):
            errors.append("opencode.json: agents.%s must be an object" % name)
            continue
        if set(entry) != {"permissions"}:
            errors.append("opencode.json: agents.%s must contain only permissions" % name)
        check_rules(entry.get("permissions"), expected, "agents.%s.permissions" % name, errors)

    for where, text in walk_strings(doc):
        if (
            text.startswith("/")
            or MACHINE_PATH_RE.search(text)
            or "jira-connector" in text.lower()
            or "__FRAMEWORK_ROOT__" in text
        ):
            errors.append(
                "opencode.json: machine-specific path, placeholder or connector reference is not allowed at %s"
                % where
            )
    return errors


def validate(root):
    return validate_json(root) + validate_agents(root)


def self_test(root):
    failures = []
    checks = 0

    def expect(condition, message):
        nonlocal checks
        checks += 1
        if not condition:
            failures.append(message)

    baseline = validate(root)
    expect(not baseline, "repository baseline rejected: %s" % baseline)

    def copy_base():
        tmp = tempfile.mkdtemp(prefix="opencode-baseline-fixture.")
        shutil.copy2(os.path.join(root, "opencode.json"), os.path.join(tmp, "opencode.json"))
        shutil.copytree(os.path.join(root, ".opencode", "agents"), os.path.join(tmp, ".opencode", "agents"))
        shutil.copytree(os.path.join(root, ".opencode", "modes"), os.path.join(tmp, ".opencode", "modes"))
        os.makedirs(os.path.join(tmp, "workflows"))
        shutil.copy2(
            os.path.join(root, "workflows", "software-factory.md"),
            os.path.join(tmp, "workflows", "software-factory.md"),
        )
        return tmp

    tmp = copy_base()
    try:
        expect(not validate(tmp), "copied baseline fixture rejected")
    finally:
        shutil.rmtree(tmp)

    def edit_text(rel, old, new):
        def mutate(tmp):
            path = os.path.join(tmp, rel)
            with open(path, encoding="utf-8") as handle:
                text = handle.read()
            if old not in text:
                raise AssertionError("fixture text missing in %s: %r" % (rel, old))
            with open(path, "w", encoding="utf-8") as handle:
                handle.write(text.replace(old, new, 1))
        return mutate

    def insert_before_close(rel, extra):
        def mutate(tmp):
            path = os.path.join(tmp, rel)
            with open(path, encoding="utf-8") as handle:
                lines = handle.read().splitlines()
            end = next(i for i in range(1, len(lines)) if lines[i] == "---")
            lines[end:end] = extra.splitlines()
            with open(path, "w", encoding="utf-8") as handle:
                handle.write("\n".join(lines) + "\n")
        return mutate

    def replace_closing_with_indented_delimiter(rel):
        def mutate(tmp):
            path = os.path.join(tmp, rel)
            with open(path, encoding="utf-8") as handle:
                lines = handle.read().split("\n")
            end = next(i for i in range(1, len(lines)) if lines[i] == "---")
            lines[end:end + 1] = [
                "  ---",
                '  - { action: edit, resource: "*", effect: allow }',
                "---",
            ]
            with open(path, "w", encoding="utf-8") as handle:
                handle.write("\n".join(lines))
        return mutate

    def crlf_file(rel):
        def mutate(tmp):
            path = os.path.join(tmp, rel)
            with open(path, encoding="utf-8") as handle:
                text = handle.read()
            with open(path, "w", encoding="utf-8", newline="") as handle:
                handle.write(text.replace("\n", "\r\n"))
        return mutate

    def lone_cr_in_comment(rel):
        def mutate(tmp):
            path = os.path.join(tmp, rel)
            with open(path, encoding="utf-8", newline="") as handle:
                text = handle.read()
            needle = "# Bootstrap restriction"
            if needle not in text:
                raise AssertionError("fixture comment missing in %s" % rel)
            text = text.replace(needle, "# lone CR\rinside comment " + needle, 1)
            with open(path, "w", encoding="utf-8", newline="") as handle:
                handle.write(text)
        return mutate

    def edit_json(mutate):
        def change(tmp):
            path = os.path.join(tmp, "opencode.json")
            with open(path, encoding="utf-8") as handle:
                doc = json.load(handle)
            mutate(doc)
            with open(path, "w", encoding="utf-8") as handle:
                json.dump(doc, handle, ensure_ascii=False, indent=2)
                handle.write("\n")
        return change

    def accept(name, mutate):
        work = copy_base()
        try:
            try:
                mutate(work)
            except Exception as exc:
                expect(False, "%s: fixture construction failed: %s" % (name, exc))
                return
            errs = validate(work)
            expect(not errs, "%s: expected PASS, got %s" % (name, errs))
        finally:
            shutil.rmtree(work)

    def reject(name, mutate, expected):
        work = copy_base()
        try:
            try:
                mutate(work)
            except Exception as exc:  # fixture construction errors must fail the self-test
                expect(False, "%s: fixture construction failed: %s" % (name, exc))
                return
            errs = validate(work)
            text = "\n".join(errs)
            expect(bool(errs) and expected in text, "%s: expected failure containing %r, got %s" % (name, expected, errs))
        finally:
            shutil.rmtree(work)

    coordinator = ".opencode/agents/delivery-lead.md"
    requirements = ".opencode/agents/requirements-analyst.md"
    reviewer = ".opencode/agents/requirements-reviewer.md"

    reject(
        "indented-opening-delimiter",
        edit_text(coordinator, "---\n", " ---\n"),
        "opening frontmatter delimiter must be exactly --- at column 0",
    )
    reject(
        "opening-delimiter-trailing-space",
        edit_text(coordinator, "---\n", "--- \n"),
        "opening frontmatter delimiter must be exactly --- at column 0",
    )
    reject(
        "crlf-frontmatter-delimiters",
        crlf_file(coordinator),
        "control or line-separator character U+000D",
    )
    reject(
        "indented-closing-delimiter-with-flow-rule",
        replace_closing_with_indented_delimiter(coordinator),
        "frontmatter delimiter must be exactly --- at column 0",
    )
    reject(
        "lone-cr-in-comment",
        lone_cr_in_comment(coordinator),
        "control or line-separator character U+000D",
    )

    modes_dir = os.path.join(root, ".opencode", "modes")
    for mode_name in sorted(name for name in os.listdir(modes_dir) if name.endswith(".json")):
        with open(os.path.join(modes_dir, mode_name), encoding="utf-8") as handle:
            allowed_model = json.load(handle)["model"]
        accept(
            "mode-model-%s" % mode_name,
            edit_json(lambda d, m=allowed_model: d.__setitem__("model", m)),
        )

    reject(
        "coordinator-permission-order",
        edit_text(
            coordinator,
            'permissions:\n  - action: "*"\n    resource: "*"\n    effect: deny\n'
            '  - action: read\n    resource: "*"\n    effect: allow',
            'permissions:\n  - action: read\n    resource: "*"\n    effect: allow\n'
            '  - action: "*"\n    resource: "*"\n    effect: deny',
        ),
        "exact ordered allowlist for delivery-lead",
    )
    reject(
        "coordinator-extra-shell-permission",
        insert_before_close(coordinator, '  - action: shell\n    resource: "*"\n    effect: allow'),
        "exact ordered allowlist for delivery-lead",
    )
    reject(
        "coordinator-extra-subagent-permission",
        insert_before_close(coordinator, '  - action: subagent\n    resource: code-reviewer\n    effect: allow'),
        "exact ordered allowlist for delivery-lead",
    )
    reject(
        "coordinator-unknown-shell-key",
        insert_before_close(coordinator, 'shell: "git *"'),
        "unknown frontmatter key 'shell'",
    )
    reject(
        "coordinator-unknown-edit-key",
        insert_before_close(coordinator, 'edit: ".opencode/*"'),
        "unknown frontmatter key 'edit'",
    )
    reject(
        "requirements-permission-order",
        edit_text(
            requirements,
            'permissions:\n  - action: "*"\n    resource: "*"\n    effect: deny\n'
            '  - action: "read"\n    resource: "stations/requirements/snapshot"\n    effect: allow',
            'permissions:\n  - action: "read"\n    resource: "stations/requirements/snapshot"\n    effect: allow\n'
            '  - action: "*"\n    resource: "*"\n    effect: deny',
        ),
        "exact ordered allowlist for requirements-analyst",
    )
    reject(
        "requirements-extra-edit-permission",
        insert_before_close(requirements, '  - action: "edit"\n    resource: ".opencode/*"\n    effect: allow'),
        "exact ordered allowlist for requirements-analyst",
    )
    reject(
        "requirements-extra-subagent-permission",
        insert_before_close(requirements, '  - action: subagent\n    resource: code-reviewer\n    effect: allow'),
        "exact ordered allowlist for requirements-analyst",
    )
    reject(
        "requirements-inline-yaml-rule",
        insert_before_close(requirements, '  - { action: shell, resource: "*", effect: allow }'),
        "unparsed permission line",
    )
    reject(
        "requirements-inline-permissions-value",
        edit_text(requirements, "permissions:\n", 'permissions: [{ action: read, resource: "*", effect: allow }]\n'),
        "inline permissions value is not allowed",
    )
    reject(
        "requirements-malformed-permission-line",
        insert_before_close(requirements, "  - action shell * allow"),
        "unparsed permission line",
    )
    reject(
        "requirements-extra-permission-field",
        insert_before_close(requirements, '    shell: "git *"'),
        "unknown permission field 'shell'",
    )
    reject(
        "requirements-unknown-frontmatter-key",
        insert_before_close(requirements, 'danger: "true"'),
        "unknown frontmatter key 'danger'",
    )
    reject(
        "requirements-reviewer-permission-order",
        edit_text(
            reviewer,
            'permissions:\n  - action: "*"\n    resource: "*"\n    effect: deny\n'
            '  - action: "read"\n    resource: "stations/requirements/snapshot"\n    effect: allow',
            'permissions:\n  - action: "read"\n    resource: "stations/requirements/snapshot"\n    effect: allow\n'
            '  - action: "*"\n    resource: "*"\n    effect: deny',
        ),
        "exact ordered allowlist for requirements-reviewer",
    )
    reject(
        "requirements-reviewer-extra-edit-permission",
        insert_before_close(reviewer, '  - action: "edit"\n    resource: "stations/requirements/output/*"\n    effect: allow'),
        "exact ordered allowlist for requirements-reviewer",
    )
    reject(
        "other-agent-jira-allow",
        insert_before_close(".opencode/agents/code-reviewer.md", '  - action: "jira-requirements_*"\n    resource: "*"\n    effect: allow'),
        "other agent shims must not allow or ask jira permissions",
    )
    reject(
        "other-agent-jira-wildcard-allow",
        insert_before_close(".opencode/agents/code-reviewer.md", '  - action: "*"\n    resource: "*"\n    effect: allow'),
        "other agent shims must not allow or ask jira permissions",
    )
    reject(
        "other-agent-jira-partial-wildcard-allow",
        insert_before_close(".opencode/agents/code-reviewer.md", '  - action: "j*"\n    resource: "*"\n    effect: allow'),
        "other agent shims must not allow or ask jira permissions",
    )
    reject(
        "other-agent-jira-ask",
        insert_before_close(".opencode/agents/code-reviewer.md", '  - action: "jira-coordinator_*"\n    resource: "*"\n    effect: ask'),
        "other agent shims must not allow or ask jira permissions",
    )
    reject(
        "other-agent-jira-case-insensitive-allow",
        insert_before_close(".opencode/agents/code-reviewer.md", '  - action: "JIRA-requirements_*"\n    resource: "*"\n    effect: allow'),
        "other agent shims must not allow or ask jira permissions",
    )
    reject(
        "other-agent-jira-prefix-without-hyphen-allow",
        insert_before_close(".opencode/agents/code-reviewer.md", '  - action: "jira_requirements_*"\n    resource: "*"\n    effect: allow'),
        "other agent shims must not allow or ask jira permissions",
    )
    reject(
        "json-extra-agent",
        edit_json(lambda d: d["agents"].__setitem__("extra-agent", {"model": "x"})),
        "agents must contain exactly the allowlisted agent names",
    )
    reject(
        "json-missing-agent",
        edit_json(lambda d: d["agents"].pop("requirements-analyst")),
        "agents must contain exactly the allowlisted agent names",
    )
    reject(
        "json-extra-top-level-key",
        edit_json(lambda d: d.__setitem__("mcp", {})),
        "top-level keys must be exactly",
    )
    reject(
        "json-unknown-top-level-key",
        edit_json(lambda d: d.__setitem__("unknown", True)),
        "top-level keys must be exactly",
    )
    reject(
        "json-unknown-model",
        edit_json(lambda d: d.__setitem__("model", "unknown/model")),
        "model must be one of the models defined by the tracked mode files",
    )
    reject(
        "json-top-permissions-order",
        edit_json(lambda d: d["permissions"].reverse()),
        "permissions must equal the exact ordered permission allowlist",
    )
    reject(
        "json-top-permissions-extra",
        edit_json(lambda d: d["permissions"].append({"action": "jira-coordinator_*", "resource": "*", "effect": "deny"})),
        "permissions must equal the exact ordered permission allowlist",
    )
    reject(
        "json-top-permissions-effect",
        edit_json(lambda d: d["permissions"][0].__setitem__("effect", "ask")),
        "permissions must equal the exact ordered permission allowlist",
    )
    reject(
        "json-rule-extra-key",
        edit_json(lambda d: d["permissions"][0].__setitem__("note", "x")),
        "must have exactly action, resource and effect",
    )
    reject(
        "json-rule-missing-key",
        edit_json(lambda d: d["permissions"][0].pop("effect")),
        "must have exactly action, resource and effect",
    )
    reject(
        "json-coordinator-agent-permission-effect",
        edit_json(lambda d: d["agents"]["delivery-lead"]["permissions"][0].__setitem__("effect", "deny")),
        "agents.delivery-lead.permissions must equal the exact ordered permission allowlist",
    )
    reject(
        "json-coordinator-agent-permission-extra",
        edit_json(lambda d: d["agents"]["delivery-lead"]["permissions"].append(
            {"action": "jira-requirements_*", "resource": "*", "effect": "allow"})),
        "agents.delivery-lead.permissions must equal the exact ordered permission allowlist",
    )
    reject(
        "json-requirements-agent-permission-extra",
        edit_json(lambda d: d["agents"]["requirements-analyst"]["permissions"].append(
            {"action": "jira-coordinator_*", "resource": "*", "effect": "allow"})),
        "agents.requirements-analyst.permissions must equal the exact ordered permission allowlist",
    )
    reject(
        "json-other-agent-permissions",
        edit_json(lambda d: d["agents"]["code-reviewer"].__setitem__(
            "permissions", [{"action": "edit", "resource": "*", "effect": "allow"}])),
        "agents.code-reviewer must not define permissions",
    )
    reject(
        "json-embedded-user-path",
        edit_json(lambda d: d["_meta"].__setitem__("description", "uses /Users/alice/private/file")),
        "machine-specific path",
    )
    reject(
        "json-embedded-user-path-after-slash",
        edit_json(lambda d: d["_meta"].__setitem__("description", "prefix/Users/alice/private/file")),
        "machine-specific path",
    )
    reject(
        "json-embedded-home-path",
        edit_json(lambda d: d["_meta"].__setitem__("name", "prefix ~/.ssh/config")),
        "machine-specific path",
    )
    reject(
        "json-connector-path",
        edit_json(lambda d: d["_meta"].__setitem__("name", "scripts/jira-connector/bin/jira-connector")),
        "machine-specific path",
    )
    reject(
        "json-leading-absolute-path",
        edit_json(lambda d: d["_meta"].__setitem__("name", "/tmp/model")),
        "machine-specific path",
    )

    work = copy_base()
    try:
        os.unlink(os.path.join(work, "workflows", "software-factory.md"))
        errs = validate(work)
        expect("workflows/software-factory.md" in "\n".join(errs), "missing workflow reference accepted: %s" % errs)
        checks += 1
    finally:
        shutil.rmtree(work)

    if failures:
        for failure in failures:
            print("  - " + failure, file=sys.stderr)
        return 1
    print("PASS: opencode baseline validation self-tests (%d checks)" % checks)
    return 0


def main(argv):
    if argv == ["--self-test"]:
        root = os.path.realpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
        return self_test(root)
    if len(argv) == 1 and not argv[0].startswith("-"):
        root = os.path.abspath(argv[0])
        errors = validate(root)
        if errors:
            for error in errors:
                print("  - " + error, file=sys.stderr)
            return 1
        print("PASS: OpenCode baseline strict validation")
        return 0
    print("Usage: scripts/validate-opencode-baseline.py [ROOT] | --self-test", file=sys.stderr)
    return 2


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
