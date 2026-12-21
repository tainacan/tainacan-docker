---
type: episodic
tags: [docker, wordpress, debugging]
created: 2026-12-20
updated: 2026-12-20
source: user
confidence: high
status: active
related: [episodic/2026-10-03-stack-rewrite.md]
---

# 2026-12-20 WordPress debug log

[Issue #34](https://github.com/tainacan/tainacan-docker/issues/34) added an
opt-in WordPress debug log controlled by `.env`. The official image's config
hook resolves the toggle when WordPress starts, including on an existing
WordPress volume. The user chose to keep nginx serving the log over HTTP for
easy access in the development stack. Follow the README when migrating a
previous manual definition in `wp-config.php`.
