# Declarative Component Index and Product Overlay

This document is authoritative for the E2 reusable component index, reference product overlay, and effective-policy validation. Markdown remains authoritative for rationale and procedures; the JSON files hold machine-checkable facts only. No canonical content is copied, and there is no parallel component DSL, execution engine, Warp/OFS adoption, runtime/service, board, permission, or credential change.

## Files and ownership

- `component-index.json` — versioned reusable component index (`schema/component-index.schema.json`). Each component reuses an existing canonical ID and source path (`workflow`, `role`, `skill`, `procedure`, or `guide`) with `version`, `dependsOn`, `compatibility`, `status`, and `mandatory`; `source` points at the canonical file rather than duplicating it. Owned by `playbook-curator`; each canonical source keeps its own owner.
- `overlays/reference-product.overlay.json` — one reference product overlay (`schema/component-overlay.schema.json`) pinned to exact `frameworkVersion` and component IDs/versions. It selects relevant components and supplies only product-specific `productConfig` (paths, commands, modelRouting), justified additive `technologyExtensions`, and additive `implementation-only` overrides targeting non-mandatory selected components.
- `scripts/validate-component-overlays.py` — invoked by `scripts/validate-workflows.sh` in default and `--self-test` mode; negative fixtures live under `scripts/fixtures/validate-workflows/components/`.

## Mandatory inheritance and effective policy

- Mandatory components (`engineering-lifecycle`, `pr-review-loop`, `project-coordinator`, `code-reviewer`, `principal-developer`, `security-reviewer`, `human-merge-acceptance`) and mandatory controls (`governance`, `security-review`, `independent-review`, `human-approval`, `exclusive-coordinator-authority`) are always inherited and cannot be omitted, disabled, weakened, or overridden. The effective policy is the mandatory component set plus the overlay's selected components and additive product extensions; human merge/release authority, SHA-bound independent reviews, security review, and exclusive coordinator authority remain unchanged.
- Validation deterministically checks schemas, missing/unknown component IDs, version mismatches, dependency cycles, compatibility, drift against `workflows/*.contract.json`, invalid overrides, and attempted weakening. Static validation supports the existing review, security, and human gates; it is not runtime enforcement and does not replace them.
