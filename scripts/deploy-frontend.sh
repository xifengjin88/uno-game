#!/usr/bin/env bash
# Build the Vite frontend against the self-hosted Convex URLs and publish it to
# S3 + CloudFront.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

pushd terraform >/dev/null
VITE_CONVEX_URL=$(terraform output -raw convex_cloud_url)
VITE_CONVEX_SITE_URL=$(terraform output -raw convex_site_url)
BUCKET=$(terraform output -raw frontend_bucket)
DIST_ID=$(terraform output -raw frontend_cloudfront_id)
FRONTEND_URL=$(terraform output -raw frontend_url)
popd >/dev/null

echo "Building with VITE_CONVEX_URL=$VITE_CONVEX_URL"
VITE_CONVEX_URL="$VITE_CONVEX_URL" \
VITE_CONVEX_SITE_URL="$VITE_CONVEX_SITE_URL" \
  npm run build

echo "Syncing dist/ to s3://$BUCKET ..."
# Long-cache hashed assets, no-cache the HTML entrypoint.
aws s3 sync dist/ "s3://$BUCKET/" --delete \
  --exclude "index.html" \
  --cache-control "public,max-age=31536000,immutable"
aws s3 cp dist/index.html "s3://$BUCKET/index.html" \
  --cache-control "no-cache"

echo "Invalidating CloudFront $DIST_ID ..."
aws cloudfront create-invalidation --distribution-id "$DIST_ID" --paths "/*" >/dev/null

echo "Done -> $FRONTEND_URL"
