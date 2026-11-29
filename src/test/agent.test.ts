import { describe, expect, it } from "vitest";
import { agentStatus, writesFiles } from "@/lib/agent";

describe("agent", () => {
  it("continues only when the last status says continue", () => {
    expect(agentStatus("x <agentStatus>continue</agentStatus>")).toBe("continue");
    expect(agentStatus("<agentStatus>continue</agentStatus> then <agentStatus>done</agentStatus>")).toBe("done");
    expect(agentStatus("no tag")).toBe("done");
  });
  it("design and agent replies write files, plan does not", () => {
    expect(writesFiles("design")).toBe(true);
    expect(writesFiles("agent")).toBe(true);
    expect(writesFiles("plan")).toBe(false);
  });
});
