# Skill: Secure Backend Engineering

**Owners:** Backend Developer; Security Reviewer (review)

## Purpose

Build server code that stays safe when the caller, the input and the network are hostile. This skill is for building; it does not replace security review.

## When to Use

- Handling identity, access, input, files, outbound requests, secrets, personal data or dependencies.

## Standards

- **Trust boundaries:** everything from outside is untrusted, including other services, queues, stored user content and model output.
- **Authentication:** use an established identity provider or maintained library; never invent protocols or cryptography. New password storage uses a current adaptive algorithm with parameters from a maintained source such as the [OWASP Password Storage Cheat Sheet](https://cheatsheetseries.owasp.org/cheatsheets/Password_Storage_Cheat_Sheet.html).
- **Hardening detail** (timing parity, renewal parity, trusted client address, injection handling, database privilege, key fail-fast and its development-only exception): [concurrency-and-security-hardening](concurrency-and-security-hardening.md).
- **Authorisation:** deny by default, on the server, for every operation and every object: check that this caller may act on this record, and on this field where it matters. Never trust identifiers, roles, prices or totals sent by the client.
- **Input and output:** validate type, range, length, count and size; bind only expected fields; parameterise queries and commands; encode for the destination. Restrict file paths, uploads and deserialisation. For outbound URLs (server-side request forgery): allow-list destinations, require HTTPS, block private and metadata addresses after name resolution, and do not follow redirects unless each is checked again.
- **Abuse:** limit what is expensive, unauthenticated or able to move money or send messages.
- **Secrets:** from a secret store or environment, never in code, images, logs or errors; scoped, rotatable and least privilege. Outside development, a missing secret stops start-up.
- **Sensitive data:** collect the minimum, classify it, protect it in transit and at rest, define retention and deletion, and use synthetic data outside production.
- **Least privilege:** the service and its database account get only what they need.
- **Errors and logs:** safe messages outward; no secrets or personal data in logs; record security-relevant actions.
- **Dependencies and supply chain:** add only what is needed, from a trusted source, pinned or locked; act on known vulnerabilities; do not run unreviewed install scripts.

Reference lists, not copied here: [OWASP ASVS](https://asvs.owasp.org/) and [OWASP API Security Top 10](https://api-security.owasp.org/).

## Steps

1. Draw the boundaries of the change and list who could abuse each.
2. Apply the controls above on the trusted side.
3. Write negative tests: unauthenticated, another user's object, oversized and malformed input, repeated requests.
4. Ask for security review for authentication, dependencies, exposed endpoints, secrets configuration, outbound clients and AI tools that can act.

## Common Failure Modes

- Checking the role but not the object.
- Validation only in the client.
- Secrets or tokens in logs, test fixtures or error messages.

## Definition of Done

- [ ] Each operation has a server-side authorisation rule with a test that denies.
- [ ] Inputs are bounded and negative paths tested.
- [ ] No secrets in code, logs, errors or responses. No personal data in code or logs; responses return only what the caller is authorised to see and needs.
