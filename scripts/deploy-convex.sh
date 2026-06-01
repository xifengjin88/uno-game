#!/usr/bin/env bash
# Push the Convex functions (convex/) to the self-hosted backend running on AWS.
#
# Usage:
#   CONVEX_SELF_HOSTED_ADMIN_KEY=<key> ./scripts/deploy-convex.sh
#
# Get the admin key once with: ./scripts/convex-admin-key.sh
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

CONVEX_SELF_HOSTED_URL=$(cd terraform && terraform output -raw convex_cloud_url)
: "${CONVEX_SELF_HOSTED_ADMIN_KEY:?Set CONVEX_SELF_HOSTED_ADMIN_KEY (run scripts/convex-admin-key.sh)}"

export CONVEX_SELF_HOSTED_URL
export CONVEX_SELF_HOSTED_ADMIN_KEY

echo "Deploying convex/ to $CONVEX_SELF_HOSTED_URL ..."
npx convex deploy -y
