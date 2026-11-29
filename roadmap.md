# Whiterchat upgrade
- [ ] Community feed: publish public text/image posts and vertical video reels.
- [ ] Community interactions: likes, comments, sharing, and owner-only deletion.
- [ ] Verify posting, media upload, reels playback, interactions, and signed-out access.
- [x] Community: search public user profiles without exposing private account fields.
- [x] Public profile pages with safe profile details and public project counts.
- [x] Per-project privacy controls; private by default, public only when the owner publishes.
- [x] Read-only public project pages with a live preview and source files.
- [x] Verify search, profile, privacy and public project flows in the browser.
- [x] Replace inline Build/Plan/Design controls with a current-mode dropdown and verify selection.
- [x] Import project from GitHub and create database tables on the connected Supabase.
- [x] Connect Daytona, generate the project-key encryption secret, delete old stopped sandboxes.
- [x] Daytona terminal wired into the workbench (verified against a real sandbox).
- [x] Live streamed code in the editor while the AI writes.
- [x] Plan mode: questions sheet rising from the prompt box, then a polished plan card.
- [x] Project API keys modal when the AI requests secrets.
- [x] Professional preview (browser frame, devices, console, new tab, full screen).
- [x] Restyle landing, auth and workspace.
- [x] Verify the signed-in flow in the browser (done with a temporary account, removed afterwards).
- [ ] Google sign-in — blocked: user must enable the Google provider in their Supabase dashboard.
- [ ] Import legacy records — blocked: waiting for Firestore/Auth exports from the user.

# Cloud Codzer
- [x] Cloud Codzer backend: per-project tables, rows, app users, file storage (inside the connected Supabase).
- [x] Cloud tab in the workbench (tables, rows, users, files, access rules).
- [x] `codzer` client available to generated apps in the preview; AI defines tables automatically.
- [x] Let a user connect their own Supabase to a project instead of Cloud Codzer.
- [ ] Cloud Codzer in downloaded ZIP apps (today the `codzer` client works inside the workbench preview only).
- [ ] Server-side functions for built apps (private API calls with project keys from the app itself).

# Lovable import
- [x] Connected to the user's own Supabase (tables already present).
- [x] Fix with AI button in the preview console.
- [x] Connect Supabase via Supabase sign-in, then pick organization and project.
- [ ] Supabase OAuth App credentials — waiting for the user to create the OAuth App.
- [ ] Terminal (Daytona) — waiting for the user to connect Daytona.

# Codzer upgrade (Nov 2026)
- [ ] Skills: user-defined instructions applied to every AI request
- [ ] Voice input: speak into the prompt box
- [ ] GitHub in Connect: push project files to a repository
- [ ] Professional profile redesign
- [ ] Design mode: visual edits in preview + a Design chat mode

# Design workspace
- [ ] Focus Design AI on visual changes and connect mode selection to design tools.
- [ ] Verify element editing, reset, and saving through the signed-in workspace.

# Lovable import #2 (Nov 28 2026)
- [x] Copied the code from GitHub and recreated the database in this project's Lovable Cloud.
- [x] Agent mode: plans, builds, reviews and fixes over several steps on its own.
- [x] Design tools: quick styles, gradients, fonts, size, borders, shadows, opacity, hide/copy/delete.
- [ ] Existing users and records — waiting for exports from the old project.
- [ ] Optional provider keys (Daytona, OpenRouter, Groq, Gemini, Supabase OAuth, Cloudinary) — waiting for the user.
