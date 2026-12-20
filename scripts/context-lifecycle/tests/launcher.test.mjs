import test from "node:test";
import assert from "node:assert/strict";
import { resolveExactSession, assertExactSessionID } from "../launcher/resolve-session.mjs";

const SUCC = "ses_d715c9c37ffej4GTFwY3TWv3Jh";
const PRED = "ses_d76d673f8ffek2YlhlzsncOdQk";

test("P0-4 partial fixture: resolver validates exact ID/title/agent/workspace/optional archived boolean and refuses title-only/mismatch; native attachment/time.archived/model checks unverified", () => {
  assert.throws(() => assertExactSessionID("CASINO"), /title-only resolution is refused/);
  const session = {
    id: SUCC,
    title: "CASINO",
    agent: "project-coordinator",
    location: { directory: "/workspace/projects/online-casino" },
    archived: false,
  };
  const resolved = resolveExactSession({
    session,
    expected: {
      sessionID: SUCC,
      title: "CASINO",
      agent: "project-coordinator",
      directory: "/workspace/projects/online-casino",
      archived: false,
    },
  });
  assert.equal(resolved.verified, true);
  assert.equal(resolved.attach.autoAttach, false);
  assert.deepEqual(resolved.attach.cliArgs, ["--session", SUCC]);
  assert.throws(() => resolveExactSession({ session, expected: { sessionID: PRED, title: "CASINO" } }), /mismatch/);
  assert.throws(
    () => resolveExactSession({ session, expected: { sessionID: SUCC, title: "WRONG" } }),
    /title mismatch/,
  );
  assert.throws(
    () => resolveExactSession({ session, expected: { sessionID: SUCC, title: "CASINO", agent: "platform-operator" } }),
    /agent mismatch/,
  );
});
