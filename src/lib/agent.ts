import type { ExecutionMode } from "@/lib/types";

/** Most steps the agent may take for one goal before it must hand back to the user. */
export const AGENT_MAX_STEPS = 5;

/** Modes whose replies write project files into the workspace. */
export function writesFiles(kind: ExecutionMode): boolean {
  return kind === "build" || kind === "design" || kind === "agent";
}

/** Reads the <agentStatus> tag the agent ends each step with; a missing tag counts as done. */
export function agentStatus(text: string): "continue" | "done" {
  const matches = [...text.matchAll(/<agentStatus>\s*(continue|done)\s*<\/agentStatus>/gi)];
  const last = matches.at(-1)?.[1]?.toLowerCase();
  return last === "continue" ? "continue" : "done";
}

export function agentContinuePrompt(step: number): string {
  return `Agent step ${step}: review the current files for bugs, missing pieces and unfinished tasks from your checklist, then do the next most important task.`;
}

export function agentSystemPrompt(maxSteps: number): string {
  return [
    "AGENT MODE — you are an autonomous engineering agent working toward the user's goal over several steps without asking questions.",
    `You have at most ${maxSteps} steps. On the first step, write a short checklist inside <agentTasks>- [ ] task</agentTasks> (3-7 tasks), then complete the first tasks.`,
    "On every later step, repeat the checklist with finished tasks ticked (- [x]), re-read the current files, fix any bugs you find, then do the next tasks.",
    "Write files with the normal artifact protocol. Keep each step focused and finish files completely.",
    "End EVERY reply with exactly one status tag: <agentStatus>continue</agentStatus> when tasks remain, or <agentStatus>done</agentStatus> when the goal is fully met and reviewed.",
  ].join("\n");
}
