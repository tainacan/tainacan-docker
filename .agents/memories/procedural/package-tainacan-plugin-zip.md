---
type: procedural
tags: [build, package, zip, wordpress, make]
created: 2026-10-15
updated: 2026-11-28
source: investigation
confidence: high
status: active
related: [semantic/tainacan-plugin-lives-in-src]
---

# Package an installable Tainacan zip

**When:** a production plugin zip is needed for another WordPress site or a release check.

```sh
make package
```

**Expected:** `dist/tainacan.zip` (gitignored), with `tainacan/tainacan.php` at the archive root, no `.vue` files, no `.js.map` files, and no `vendor/phpunit`. The plugin tree is not left on the host.

**Gotchas:**

- `make assets-prod` does not keep this tree. `build.sh` rsyncs to `/tmp/tainacan-dist` inside a container that `--rm` deletes. `make package` zips that path before the container exits and writes only `dist/tainacan.zip`.
- Do not bind-mount the package tree onto the host. The builder runs as root, so every directory it creates is root-owned and the host user cannot `rm -rf` it. A different host folder has the same problem. `dist/` itself stays owned by the user, so replacing the zip does not need `chown`.
- Zipping an absolute path stores `home/.../tainacan.php`. WordPress then reports that it found no valid plugin file.
- The target empties `last-composer-build.md5`, `last-js-build.md5` and `last-sass-build.md5` (not `last-package-build.md5`) so `./build.sh --prod` runs `composer install --no-dev` and the production Sass and webpack steps. `build.sh` checksums ignore `--prod`, so a matching development checksum would skip those steps. It copies `src/vendor` aside first, runs `composer install` afterwards, and puts that copy back if the install fails. It then empties the Sass and JavaScript checksums again so the next `make assets` is not skipped. A rejected zip is deleted inside the builder before the container exits.
- Compiled files left in the plugin checkout's `src/assets` (`TAINACAN_PLUGIN_PATH`) are the production build. `make assets` restores a development build.
