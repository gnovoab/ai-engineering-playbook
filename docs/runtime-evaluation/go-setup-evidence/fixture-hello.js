// Harmless evaluation fixture used by local Claude Code specialist agents.
export function normalizeName(input) {
  if (typeof input !== "string") {
    throw new TypeError("name must be a string");
  }
  return input.trim().replace(/\s+/g, " ").toLowerCase();
}

export function add(a, b) {
  return a + b;
}
