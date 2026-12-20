# Control Centre M1-A synthetic-fixture acceptance (preliminary)

Five journeys run against the real API handler and the real application with GitHub faked and no credentials. They are preliminary acceptance evidence, not production acceptance: the preview, real data and an independent Product QA verdict remain pending. Result at the reviewed head: 5 of 5 passed. The specification below is the durable copy; run it as an untracked test file in the application repository.

```tsx
// Synthetic-fixture acceptance for Control Centre M1-A. Real API handler + real App; GitHub is faked. No credentials, no network.
import { fireEvent, render, screen, within } from "@testing-library/react";
import { afterEach, describe, expect, it, vi } from "vitest";
import handler from "../api/board";
import { App } from "../src/App";

const URL = (n: number) => `https://github.com/gnovoab/ai-task-board/issues/${n}`;
const node = (n: number, status: string, prio: string, owner: string, project: string, body: string, title = `Item ${n}`) => ({
  id: `PVTI_${n}`,
  fieldValues: { nodes: [{ name: status, field: { name: "Status" } }, { name: prio, field: { name: "Priority" } }, { text: owner, field: { name: "Owner" } }, { name: project, field: { name: "Project" } }] },
  content: { number: n, title, url: URL(n), state: "OPEN", updatedAt: "2026-12-10T00:00:00Z", repository: { nameWithOwner: "gnovoab/ai-task-board" }, labels: { nodes: [] }, assignees: { nodes: [] }, body },
});
const dep = (lines: string[]) => `## Context\nprivate text SYNTH-SECRET\n\n## Dependencies and blockers\n${lines.map((l) => `- ${l}`).join("\n")}\n\n## Links\n- Depends on: #999`;
const BOARD3 = [
  node(10, "Blocked", "P0", "backend-developer", "alpha", dep(["Blocker: waiting for #11 and PR #50", "Depends on: #11, #12, owner/other#13", "Next action: merge #11", "Human approval gate: owner approval required"]), "Blocked wallet slice"),
  node(11, "In Progress", "P1", "frontend-developer", "alpha", dep(["Depends on: #12"]), "Upstream UI"),
  node(12, "Todo", "P2", "architect", "beta", dep(["Track: planning"]), "Design"),
  node(13, "Blocked", "Unset", "qa-engineer", "beta", "no dependency section", "Bare blocker"),
  node(14, "Todo", "P1", "devops-cicd", "alpha", dep(["Depends on: #10", "Hostile: <img src=x onerror=alert(1)>"]), "Waits on blocked"),
];
function graphql(board: number, ok = true) {
  if (!ok) return new Response("down SYNTH-UPSTREAM", { status: 500 });
  return new Response(JSON.stringify({ data: { repositoryOwner: { projectV2: { title: board === 3 ? "Projects" : "workspace tasks", items: { pageInfo: { hasNextPage: false, endCursor: null }, nodes: board === 3 ? BOARD3 : [] } } } } }));
}
function serve(board4Ok = true) {
  vi.stubEnv("GITHUB_TOKEN", "synthetic-token");
  vi.spyOn(console, "info").mockImplementation(() => undefined);
  vi.spyOn(console, "error").mockImplementation(() => undefined);
  const real = vi.fn(async (_u: unknown, init?: RequestInit) => graphql((JSON.parse(String(init?.body)) as { variables: { number: number } }).variables.number, !(board4Ok === false && (JSON.parse(String(init?.body)) as { variables: { number: number } }).variables.number === 4)));
  vi.stubGlobal("fetch", real);
  const api = async () => handler.fetch(new Request("https://x/api/board"));
  const first = api();
  vi.stubGlobal("fetch", vi.fn(async (u: string) => (String(u).startsWith("/api/board") ? first.then((r) => r.clone()) : real(u))));
  return { first, real };
}

describe("M1-A synthetic acceptance", () => {
  afterEach(() => { vi.unstubAllGlobals(); vi.unstubAllEnvs(); vi.restoreAllMocks(); });

  it("J1 owner sees blocked items with reason, next step, owner, waiting-on and decision flags", async () => {
    serve(); render(<App />);
    fireEvent.click(await screen.findByRole("button", { name: /Blocked & dependencies/ }));
    const row = within(screen.getByRole("table")).getByRole("row", { name: /Blocked wallet slice/ });
    expect(within(row).getByText(/waiting for #11 and PR #50/)).toBeInTheDocument();
    expect(within(row).getByText("merge #11")).toBeInTheDocument();
    expect(within(row).getByText("backend-developer")).toBeInTheDocument();
    expect(within(row).getAllByRole("link").some((a) => a.getAttribute("href") === URL(11))).toBe(true);
    const hrefs = within(row).getAllByRole("link").map((a) => a.getAttribute("href"));
    expect(hrefs).toContain(URL(12));
    expect(hrefs).not.toContain(URL(50));
    expect(hrefs).not.toContain(URL(13));
    expect(within(row).queryByText(/not on the open boards/)).toBeNull();
    const bare = within(screen.getByRole("table")).getByRole("row", { name: /Bare blocker/ });
    expect(within(bare).getAllByText("not recorded")).toHaveLength(2);
    expect(screen.getByText(/Needs owner decision/)).toBeInTheDocument();
    expect(screen.getByText(/Waiting on open dependencies/)).toBeInTheDocument();
  });

  it("J2 filters never break dependency resolution", async () => {
    serve(); render(<App />);
    fireEvent.click(await screen.findByRole("button", { name: /Blocked & dependencies/ }));
    fireEvent.change(screen.getByRole("combobox", { name: "Project" }), { target: { value: "alpha" } });
    const row = within(screen.getByRole("table")).getByRole("row", { name: /Blocked wallet slice/ });
    expect(within(row).getAllByRole("link").map((a) => a.getAttribute("href"))).toContain(URL(11));
  });

  it("J3 content from issues is inert and bodies never reach the browser", async () => {
    const { first } = serve(); const { container } = render(<App />);
    fireEvent.click(await screen.findByRole("button", { name: /Blocked & dependencies/ }));
    expect(container.querySelector("img")).toBeNull();
    expect(await (await first).text()).not.toContain("SYNTH-SECRET");
  });

  it("J4 one board down shows partial data and unknown dependencies, not silence", async () => {
    serve(false); render(<App />);
    fireEvent.click(await screen.findByRole("button", { name: /Blocked & dependencies/ }));
    expect(screen.getAllByRole("alert")[0]).toHaveTextContent("Board #4 could not be read");
    expect(screen.getByText(/Board #4: unavailable/)).toBeInTheDocument();
  });

  it("J5 API is GET-only, no-store and fails closed without a token", async () => {
    vi.stubEnv("GITHUB_TOKEN", "synthetic-token");
    expect((await handler.fetch(new Request("https://x/api/board", { method: "POST" }))).status).toBe(405);
    vi.stubEnv("GITHUB_TOKEN", "");
    const r = await handler.fetch(new Request("https://x/api/board"));
    expect(r.status).toBe(503); expect(r.headers.get("Cache-Control")).toBe("no-store");
    expect(await r.text()).not.toMatch(/GITHUB_TOKEN|synthetic/);
  });
});
```
