# Skill: OpenAPI 3.1 Documentation

**Owners:** Architect (contract and specification), Backend Developer (annotations and implementation), QA Engineer (contract verification), Code Reviewer (consistency review)

## Purpose
Keep the API contract, implementation, and Swagger UI in sync using OpenAPI 3.1, generated from code with `springdoc-openapi`.

## When to Use
- Adding or changing any REST endpoint, request model, or response model.
- Adding or changing error responses or security requirements.
- Verifying that the Swagger endpoint works for a newly implemented feature.

## Standards
- **Spec version:** OpenAPI 3.1 (`springdoc-openapi` 3.x for Spring Boot 4, 2.x for Spring Boot 3; [compatibility table](https://github.com/springdoc/springdoc-openapi), checked 27 December 2026).
- **Contract first:** The Architect's approved contract is the source of truth. Code annotations must match it.
- **Naming:** Follow the naming conventions in the [API design skill](api-design.md).
- **Completeness:** Every operation has a summary, description, documented success and error responses, and at least one realistic example.
- **Security:** Every protected operation references a declared security scheme. Public operations are explicitly marked as such.
- **Production exposure:** Swagger UI and `/v3/api-docs` are disabled or restricted in production unless the Security Reviewer approves.

## Steps
1. **Add the dependency** (`springdoc-openapi-starter-webmvc-ui` or the WebFlux variant) and configure the `OpenAPI` bean with title, version, servers, and security schemes.
2. **Annotate controllers:**
   - `@Tag` for grouping.
   - `@Operation` with `operationId`, `summary`, and `description`.
   - `@ApiResponse` for each success and error status code.
3. **Annotate models** (Java `record`s) with `@Schema` for descriptions, examples, and constraints. Align constraints with Bean Validation annotations.
4. **Document errors** using the shared `ProblemDetail` schema, including validation error details and the standard error codes.
5. **Document security** with `@SecurityRequirement` on each protected operation.
6. **Verify the endpoints:**
   - `GET /v3/api-docs` returns valid OpenAPI 3.1 JSON.
   - Swagger UI loads and shows the new operations.
   - Try-it-out calls return the documented status codes and payloads.
7. **Validate the spec** with a linter such as Spectral or the OpenAPI validator in CI, and fail the build on errors.
8. **Compare against the contract:** Diff the generated spec against the Architect's approved spec and resolve any difference before merge.
9. **Record the spec** as a build artifact so consumers and QA can review it.

## Definition of Done
- [ ] Generated spec is valid OpenAPI 3.1.
- [ ] Every new or changed operation is documented with success, error, and security responses.
- [ ] Swagger UI and `/v3/api-docs` load and show the new feature.
- [ ] Generated spec matches the approved contract.
- [ ] Production exposure follows the security policy.
