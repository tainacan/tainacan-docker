# Tainacan local development stack.
#
# Every workflow lives here. There are no shell scripts at all; everything is a
# Make target.
#
# `make up` starts three containers: db, wordpress (php-fpm) and nginx. The
# `builder` service is profile-gated and only runs for assets and tests.

SHELL := /bin/bash

COMPOSE         ?= docker compose
COMPOSE_ELASTIC := -f docker-compose.yml -f docker-compose.elastic.yml

# Load .env so the Makefile and the recipes see the same values as Compose.
-include .env
export

TAINACAN_PLUGIN_PATH ?= ../tainacan

WP_SITE_URL       ?= http://localhost:8080
WP_TITLE          ?= Tainacan Dev
WP_ADMIN_USER     ?= tainacan
WP_ADMIN_PASSWORD ?= tainacan
WP_ADMIN_EMAIL    ?= tainacan@local.test
DB_NAME           ?= tainacan
DB_USER           ?= tainacan
DB_PASSWORD       ?= tainacan
DB_ROOT_PASSWORD  ?= tainacan

# Base URL the WordPress container uses to reach its own admin-ajax.php
# (the background-process loopback). The public WP_SITE_URL
# (http://localhost:8080) points at a host-published port and is not
# reachable from inside the container, so dispatches fail silently and
# background processes (imports, exports, bulk edit) stay in "waiting".
TAINACAN_BG_LOOPBACK_URL ?= http://nginx

# WP-CLI runs inside the already-running wordpress container as www-data, so
# anything it writes (wp-config.php) stays owned by the web user.
WP    := $(COMPOSE) exec -T -u 33 -e WP_CLI_CACHE_DIR=/tmp/wp-cli-cache wordpress wp
WATCH := $(COMPOSE) --profile watch

# Installable production zip. The plugin tree stays in the container at
# /tmp/tainacan-dist. Only the zip is written to the host, into a directory
# this user owns, so a later run can replace it without chown.
PACKAGE_ZIP := $(CURDIR)/dist/tainacan.zip

# PHP ZipArchive, run in the builder. Make eats single $, so PHP variables are $$.
# A rejected archive is closed and removed so dist/ is not left with a partial zip.
define PACKAGE_ZIP_PHP
$$root = '/tmp/tainacan-dist';
$$dest = '/out/tainacan.zip';
$$abandon = function () use ($$dest) {
    if (is_file($$dest)) {
        unlink($$dest);
    }
};
if (!is_file($$root . '/tainacan.php')) {
    fwrite(STDERR, "production build did not produce tainacan.php\n");
    exit(1);
}
$$zip = new ZipArchive();
if ($$zip->open($$dest, ZipArchive::CREATE | ZipArchive::OVERWRITE) !== true) {
    fwrite(STDERR, "could not create zip\n");
    $$abandon();
    exit(1);
}
$$iterator = new RecursiveIteratorIterator(
    new RecursiveDirectoryIterator($$root, FilesystemIterator::SKIP_DOTS)
);
$$sawPlugin = false;
foreach ($$iterator as $$file) {
    if (!$$file->isFile()) {
        continue;
    }
    $$rel = str_replace('\\', '/', substr($$file->getPathname(), strlen($$root) + 1));
    if (str_ends_with($$rel, '.js.map') || str_ends_with($$rel, '.vue') || str_starts_with($$rel, 'vendor/phpunit/')) {
        fwrite(STDERR, "unexpected file in package: $$rel\n");
        $$zip->close();
        $$abandon();
        exit(1);
    }
    if ($$rel === 'tainacan.php') {
        $$sawPlugin = true;
    }
    $$zip->addFile($$file->getPathname(), 'tainacan/' . $$rel);
}
if (!$$sawPlugin) {
    fwrite(STDERR, "zip is missing tainacan/tainacan.php\n");
    $$zip->close();
    $$abandon();
    exit(1);
}
$$zip->close();
echo $$dest, "\n";
endef
export PACKAGE_ZIP_PHP

# Runs in the builder (workdir /repo). build.sh skips a step when its checksum
# file matches, and that checksum ignores --prod, so a development build would
# be packaged and the next `make assets` would not rebuild it. Empty the
# composer, Sass and JavaScript checksums before the production build. Leave
# the npm checksum alone. After the build, copy the previous src/vendor aside
# and run `composer install`; if that fails, put the copy back so the checkout
# is not left on --no-dev. Then empty the Sass and JavaScript checksums again
# so the next development build is not skipped.
define PACKAGE_BUILD_SH
set -eu
rm -rf /out/tainacan
rm -f /out/tainacan.zip
rm -rf /tmp/vendor-dev
if [ -d src/vendor ]; then
    cp -a src/vendor /tmp/vendor-dev
fi
: > last-composer-build.md5
: > last-js-build.md5
: > last-sass-build.md5
set +e
./build.sh --prod && php -r "$$PACKAGE_ZIP_PHP"
status=$$?
set -e
echo ">> Restoring development Composer dependencies"
restore_failed=0
if ! composer install; then
    restore_failed=1
    echo ">> composer install failed while restoring development dependencies." >&2
    if [ -d /tmp/vendor-dev ]; then
        rm -rf src/vendor
        if ! cp -a /tmp/vendor-dev src/vendor; then
            echo ">> Could not put the previous src/vendor back. It may be a production install." >&2
        else
            echo ">> Put the previous src/vendor back." >&2
        fi
    else
        echo ">> src/vendor has no development packages. In the plugin checkout, run composer install." >&2
        echo ">> make vendor will not reinstall while src/vendor/autoload.php exists." >&2
    fi
    if [ -f /out/tainacan.zip ]; then
        echo ">> dist/tainacan.zip was written, but this command failed because development dependencies were not restored." >&2
    fi
fi
: > last-js-build.md5
: > last-sass-build.md5
if [ "$$restore_failed" -ne 0 ]; then
    exit 1
fi
if [ "$$status" -ne 0 ]; then
    exit "$$status"
fi
endef
export PACKAGE_BUILD_SH

.DEFAULT_GOAL := help

.PHONY: help env config vendor ps up up-elastic down reset restart logs \
        shell db-shell wp assets assets-prod package watch setup harden \
        bg-loopback cron test test-private-files guard docs-serve docs-build

help: ## Show this help
	@grep -hE '^[a-zA-Z_-]+:.*?## ' $(MAKEFILE_LIST) | sort | awk 'BEGIN {FS = ":.*?## "}; {printf "  \033[36m%-14s\033[0m %s\n", $$1, $$2}'

env: ## Create .env from .env.example when missing
	@test -f .env || (cp .env.example .env && echo "Created .env from .env.example")

config: env ## Generate the plugin build-config.cfg (gitignored upstream)
	@printf 'wp_base_dir=/var/www/html\nwp_url=%s\nwp_plugin_dir=/tmp/tainacan-dist\n' "$(WP_SITE_URL)" > $(TAINACAN_PLUGIN_PATH)/build-config.cfg

vendor: config ## Install plugin PHP dependencies when src/vendor is missing
	@if [ ! -f $(TAINACAN_PLUGIN_PATH)/src/vendor/autoload.php ]; then \
		echo ">> Installing Composer dependencies (src/vendor is missing)"; \
		$(WATCH) build builder; \
		$(WATCH) run --rm --no-deps builder composer install; \
	fi

ps: ## Show container status
	$(COMPOSE) ps

up: env ## Start the database, WordPress and nginx
	$(COMPOSE) up -d db wordpress nginx

up-elastic: env ## Start database, WordPress, nginx and Elasticsearch
	@echo "Elasticsearch needs vm.max_map_count >= 262144 on the Docker host."
	@echo "On Linux: sudo sysctl -w vm.max_map_count=262144"
	$(COMPOSE) $(COMPOSE_ELASTIC) up -d db wordpress nginx elasticsearch

down: ## Stop all containers for this project
	$(COMPOSE) down --remove-orphans

reset: ## Stop containers and delete the database and WordPress volumes
	$(COMPOSE) down -v --remove-orphans

restart: ## Restart the WordPress and nginx containers
	$(COMPOSE) restart wordpress nginx

logs: ## Follow the WordPress and nginx logs
	$(COMPOSE) logs -f wordpress nginx

shell: ## Open a shell in the WordPress container
	$(COMPOSE) exec wordpress bash

db-shell: ## Open a MariaDB shell on the application database
	$(COMPOSE) exec db mariadb -u"$(DB_USER)" -p"$(DB_PASSWORD)" "$(DB_NAME)"

wp: ## Run a wp-cli command, e.g. make wp ARGS="plugin list"
	$(WP) $(ARGS)

assets: vendor ## Compile plugin assets once (development)
	@$(WATCH) build builder
	@$(WATCH) run --rm --no-deps builder ./build.sh

assets-prod: vendor ## Compile plugin assets once (production)
	@$(WATCH) build builder
	@$(WATCH) run --rm --no-deps builder ./build.sh --prod

package: config ## Write dist/tainacan.zip for upload to another WordPress site
	@echo ">> Building a production package (a few minutes)"
	@mkdir -p "$(CURDIR)/dist"
	@$(WATCH) build builder
	@$(WATCH) run --rm --no-deps -v "$(CURDIR)/dist:/out" \
		-e PACKAGE_ZIP_PHP -e PACKAGE_BUILD_SH \
		builder sh -lc 'eval "$$PACKAGE_BUILD_SH"'
	@echo ">> Wrote $(PACKAGE_ZIP)"
	@echo ">> Compiled assets in $(TAINACAN_PLUGIN_PATH)/src are production files. Run 'make assets' to build development assets again."

watch: config ## Rebuild plugin assets when sources change (polling, macOS-safe)
	$(WATCH) up builder

setup: env config assets up ## First run: build assets, start the stack, install WordPress
	@echo ">> Waiting for WordPress to be ready..."
	@until $(WP) core version >/dev/null 2>&1; do sleep 2; done
	@if $(WP) core is-installed >/dev/null 2>&1; then \
		echo ">> WordPress already installed"; \
	else \
		echo ">> Installing WordPress"; \
		$(WP) core install \
			--url="$(WP_SITE_URL)" \
			--title="$(WP_TITLE)" \
			--admin_user="$(WP_ADMIN_USER)" \
			--admin_password="$(WP_ADMIN_PASSWORD)" \
			--admin_email="$(WP_ADMIN_EMAIL)"; \
	fi
	@$(WP) config set WP_HOME "$(WP_SITE_URL)"
	@$(WP) config set WP_SITEURL "$(WP_SITE_URL)"
	@echo ">> Updating WordPress core to the latest release"
	@$(WP) core update
	@$(WP) core update-db
	@$(WP) plugin is-active tainacan >/dev/null 2>&1 || $(WP) plugin activate tainacan
	@$(WP) rewrite structure '/%postname%/'
	@$(WP) rewrite flush
	@$(WP) config set AUTOMATIC_UPDATER_DISABLED true --raw
	@$(WP) config set WP_AUTO_UPDATE_CORE false --raw
	@$(WP) config set DISALLOW_FILE_EDIT true --raw
	@$(WP) config set TAINACAN_BG_PROCESS_LOOPBACK_URL "$(TAINACAN_BG_LOOPBACK_URL)" --type=constant

harden: env ## Also block every plugin/theme install from inside WordPress
	$(WP) config set DISALLOW_FILE_MODS true --raw

bg-loopback: env ## Point background-process loopback at internal nginx (fixes processes stuck in "waiting")
	$(WP) config set TAINACAN_BG_PROCESS_LOOPBACK_URL "$(TAINACAN_BG_LOOPBACK_URL)" --type=constant

cron: env ## Run all due WP-Cron events once (the stack has no real cron daemon)
	$(WP) cron event run --due-now

test: config assets up ## Run the plugin PHPUnit suite in the builder image
	@test -f $(TAINACAN_PLUGIN_PATH)/tests/bootstrap-config.php || cp $(TAINACAN_PLUGIN_PATH)/tests/bootstrap-config-sample.php $(TAINACAN_PLUGIN_PATH)/tests/bootstrap-config.php
	$(WATCH) run --rm --no-deps \
		-e WP_TESTS_DIR=/tmp/wp-tests/wordpress-tests-lib \
		builder sh -lc './tests/bin/install-wp-tests.sh tainacan_test root "$(DB_ROOT_PASSWORD)" /tmp/wp-tests db:3306 latest && src/vendor/bin/phpunit'

# Use a disposable web root. A 204 from /index.php proves the request reached WordPress routing.
test-private-files: ## Check public, protected and missing item paths in isolated nginx
	@docker run --rm --network none --add-host wordpress:127.0.0.1 \
		-v "$(CURDIR)/dockerfiles/nginx/default.conf:/tmp/site.conf:ro" nginx:1.27-alpine sh -ec '\
		sed "/^server {/a\\    location = /index.php { return 204; }" /tmp/site.conf > /etc/nginx/conf.d/default.conf; \
		root=/wp-content/uploads/tainacan-items; \
		for path in 1/2 1/_x_3 _x_4/2 _x_4/_x_3; do \
			mkdir -p "/var/www/html$$root/$$path"; \
			echo fixture > "/var/www/html$$root/$$path/photo.jpg"; \
		done; \
		nginx -t; nginx; \
		check() { \
			status=$$(curl -sS -o /dev/null -w "%{http_code}" "http://127.0.0.1$$root/$$1"); \
			echo "$$1 returned $$status (expected $$2)"; \
			test "$$status" = "$$2"; \
		}; \
		check 1/2/photo.jpg 200; \
		check 1/_x_3/photo.jpg 403; \
		check _x_4/2/photo.jpg 403; \
		check _x_4/_x_3/photo.jpg 403; \
		check _x_0000/0000/test.jpg 403; \
		check 1/_x_3/document.pdf 403; \
		check 1/3/photo.jpg 204; \
		check 1/3/document.pdf 204; \
		check 1/2/file.php 403; \
		check .htaccess 403'

guard: ## Fail when WordPress core files appear inside the Tainacan checkout
	@status=0; \
	for artifact in wp-admin wp-includes wp-content wp-config.php wp-settings.php wp-login.php wp-cron.php xmlrpc.php uploads debug.log .htaccess index.php; do \
		if [ -e "$(TAINACAN_PLUGIN_PATH)/$$artifact" ] && ! git -C "$(TAINACAN_PLUGIN_PATH)" ls-files --error-unmatch "$$artifact" >/dev/null 2>&1; then \
			echo "GUARD: unexpected WordPress artifact: $(TAINACAN_PLUGIN_PATH)/$$artifact"; \
			status=1; \
		fi; \
	done; \
	if [ $$status -ne 0 ]; then \
		echo "GUARD FAILED: WordPress files must never land in the Tainacan repository."; \
		exit 1; \
	fi; \
	echo "GUARD OK: no WordPress core artifacts found."

docs-serve: ## Serve the documentation site at http://localhost:8000
	docker run --rm -it -p 8000:8000 -v "$(CURDIR):/docs" squidfunk/mkdocs-material:9 serve --dev-addr=0.0.0.0:8000

docs-build: ## Validate the documentation build (strict, output is not kept)
	@docker run --rm -v "$(CURDIR):/docs" squidfunk/mkdocs-material:9 build --strict --site-dir /tmp/mkdocs-site
	@echo "Docs build OK. Use 'make docs-serve' to preview."
