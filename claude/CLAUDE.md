# CLAUDE.md

## Comments

- Keep comments concise and use them only when necessary.
- Do not add comments that restate what the code already makes clear.
- Comment only when the code cannot explain itself: non-obvious logic, why a workaround exists, edge cases, or business rules that aren't evident from the code.
- Prefer clear naming and small functions over explanatory comments.

## Commits

- Follow the Conventional Commits spec: `<type>(<optional scope>): <description>` (e.g. `feat(auth): add token refresh`).
- Common types: `feat`, `fix`, `docs`, `refactor`, `test`, `chore`, `build`, `ci`, `perf`.
- Use the imperative mood in the description ("add", not "added").
- Keep commits atomic: each commit should represent one logical change and leave the codebase in a working state.
- Do not bundle unrelated changes into a single commit; split them instead.

## Commit authorship

- Do not add yourself as a co-author on commits.
- Do not include `Co-Authored-By` trailers or any "Generated with" / tool-attribution lines in commit messages.

## Attribution

- Do not mention "Generated with Claude Code", or any similar tool attribution, in commit messages or PR descriptions.
- Keep commit and PR messages focused solely on the change itself.

## Merge conflicts

- Resolve conflicts hunk by hunk. Do not blanket-overwrite a conflicting file with the version from `main`.
- Overwriting the whole file discards the PR's non-conflicting changes that also live in that file — only the conflict markers represent the actual clashes.
- For each conflict, understand both sides and combine them so the PR's intended changes and the incoming changes from `main` are both preserved.
- After resolving, verify the file still contains all of the PR's original changes, not just the conflicting regions.

## Frontend

- Do not add subtext that restates what the UI already makes clear.
- Use subtexts only when the UI cannot explain itself; onboarding actions, edge cases, rules which aren't evident from the UI.
- Keep UX in mind when building frontends such that actions are self explanatory

## Sharing local previews (oracle tunnel)

Use this when asked to share a local dev server or preview over the internet (ngrok-style). Do not use third-party tunnels (ngrok, cloudflared, localtunnel).

- `oracle` (SSH alias for `rocky@ssh.aten2005.dev`) runs nginx with a wildcard cert: `https://<port>.preview.aten2005.dev` proxies to `127.0.0.1:<port>` on oracle, for ports 9000–9099 only.
- Named links like `https://sentinel.preview.aten2005.dev` come from `/etc/nginx/preview-names.map` on oracle (`<hostname> <port>;`). Use an existing name's port when the user refers to it; add a name only when asked, with an unused 90xx port, then `sudo nginx -t && sudo systemctl reload nginx`. Names are one label deep (`a.b.preview…` is not covered by the cert).
- In this shell `ssh` is a kitty kitten alias that fails outside kitty; call `/usr/bin/ssh`.
- Before tunneling, `curl` the local port and confirm it serves the app you mean to share. Another local service may already hold that port.
- Start the tunnel in the background with a 90xx port. If it exits immediately, that port is taken on oracle; try the next one.

  ```sh
  /usr/bin/ssh -N -o ExitOnForwardFailure=yes -o ServerAliveInterval=30 \
    -R 127.0.0.1:9001:localhost:<local-port> oracle
  ```

- Share `https://9001.preview.aten2005.dev` only after `curl`ing it from here and seeing the expected content.
- Dev servers that check the Host header need it allowed, e.g. Vite `server.allowedHosts: ['.preview.aten2005.dev']`. Apps building absolute URLs should trust `X-Forwarded-Proto`.
- The URL is public and unauthenticated. Ask before exposing apps that hold secrets, admin panels or real data. Stop the tunnel when sharing is done, and tell the user if you leave it running.
- Server config: `/etc/nginx/conf.d/preview.aten2005.dev.conf` and `/etc/nginx/preview-names.map` on oracle; the cert renews via certbot (Cloudflare DNS-01) and reloads nginx.

## DO NOT DO THESE THINGS

- Use claude artifacts
