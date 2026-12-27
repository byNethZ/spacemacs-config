# OpenCode MCP and skills setup
Objective: apply the approved global configuration and make it reproducible from dotfiles.
Branch: current checkout; no commits or push as approved. Runner: Bash and Node.

## Specs
- S1. Apply “Diff exacto de `opencode.json`”; keep “`memory` queda desactivado” and keep read-only DBHub templates disabled until credentials are supplied.
- S2. Install the four missing global skills; “Netlify se queda con sus 3 skills actuales y no actualizo las 4 que tienen versión nueva.”
- S3. Make setup reproducible via `./setup_opencode.sh` and `./setup_opencode.sh --check`, without tracked secrets. Preserve existing Gentle AI configuration.
- S4. Verify skills and MCPs after installation; report browser and database checks that cannot run.

## Tasks
- T1 | S3 | inline | verified | credential relocated to an ignored file with mode 0600
- T2 | S1–S4 | inline | partial | bootstrap applied and recognized; browser and live DB checks not run

## Log
- L1: “Sí” — approval of the immediately preceding plan, with no commit or push.
- L2: The baseline fixture failed because the installer did not exist. The completed installer succeeded twice on an existing-home fixture without producing a second backup, and installed 27 skills into a clean-home fixture.
- L3: Global JSON matches the approved candidate byte for byte. OpenCode returned all 27 locked skill IDs in the repository workspace. `./setup_opencode.sh --check` exited 0 with eight MCPs connected and four disabled. Serena connected in the repository workspace but not in the default home location.
- L4: Three separate DBHub templates returned their tool catalogs using loopback fixture DSNs; no real database was contacted. Chromium and `gh` require the agreed user-run package installation; no browser navigation was verified. Gentle AI doctor retained its two baseline warnings.
- L5: Native assessment could not assess the untracked candidate. The worktree also contains pre-existing edits outside the setup; no native review was started over those edits.
- L6: Independent verification found that a conflicting DBHub template caused partial writes. The regression test observed RED (exit 1) before the fix and GREEN (exit 0) after moving validation before writes. A targeted independent recheck passed.
