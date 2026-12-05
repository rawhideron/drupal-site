#!/usr/bin/env bash
# Daily security update: composer update for Drupal packages, then run
# pending database updates and rebuild caches. If composer.lock changed,
# commit it (only that file) and push it, so GitHub matches what the site
# runs. Meant to be run from cron on the host (see `crontab -l`); logs
# everything to security-update.log.
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

trap 'echo "!!!!! SECURITY UPDATE FAILED at $(date -Iseconds) !!!!!"' ERR

echo "=== $(date -Iseconds) ==="

if [ -z "$(docker compose ps --status running -q web)" ]; then
    echo "web container is not running, skipping."
    exit 0
fi

docker compose exec -T web composer update "drupal/*" --with-all-dependencies --no-interaction
docker compose exec -T --user www-data web drush updatedb -y
docker compose exec -T --user www-data web drush cache:rebuild

if ! git diff --quiet HEAD -- composer.lock; then
    git commit -q -m "Nightly security update: composer.lock" -- composer.lock
    git push -q origin HEAD
    echo "Committed and pushed composer.lock ($(git rev-parse --short HEAD))."
fi

echo "Done."
