# ADR 007: Private monorepo, pull-request workflow, secret scanning

- Status: Accepted
- Date: 2026-12-16
- Deciders: Ahmed Nasr

## Context

A solo developer with AI assistance needs the spec, content, tools and both apps to change together and stay consistent.

## Decision

- One private GitHub repository: `spec/`, `content/`, `tools/`, `ios/`, `android/`, `backend/`, `admin/`, `docs/`. Each app builds independently.
- `main` always builds. Short branches (`m00/…`, `m01a/…`), merged by pull request after CI passes. Conventional Commit messages; one logical change per commit.
- CI per area, triggered by path: tools (Linux), iOS (macOS), Android (Linux). gitleaks scans every push and pull request.
- Never committed: signing keys, provisioning profiles, keystores, real Firebase config files, `.env` files, store API keys. `.gitignore` blocks the common ones.
- Plain Git for art while files are few and small; Git LFS later if needed.

## Consequences

- Spec changes and both platforms' implementations can land in one reviewed change.
- macOS runner minutes cost ten times Linux minutes on GitHub's private-repository allowance, so the iOS workflow runs only when `ios/` or `spec/` changes.
- Branch protection rules for private repositories need a paid GitHub plan (or an organization plan); until then, the workflow is followed by convention.
