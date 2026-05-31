#!/usr/bin/env bash
# Generate (or print) a Convex admin key by running generate_admin_key.sh inside
# the running ECS task via ECS Exec. The key is deterministic from
# INSTANCE_NAME + INSTANCE_SECRET, so it's stable across restarts.
#
# Requires: awscli v2 + the Session Manager plugin
#   https://docs.aws.amazon.com/systems-manager/latest/userguide/session-manager-working-with-install-plugin.html
set -euo pipefail

cd "$(dirname "$0")/../terraform"

CLUSTER=$(terraform output -raw ecs_cluster)
SERVICE=$(terraform output -raw ecs_service)

TASK_ARN=$(aws ecs list-tasks \
  --cluster "$CLUSTER" \
  --service-name "$SERVICE" \
  --desired-status RUNNING \
  --query 'taskArns[0]' --output text)

if [[ "$TASK_ARN" == "None" || -z "$TASK_ARN" ]]; then
  echo "No running task found for service $SERVICE in cluster $CLUSTER" >&2
  exit 1
fi

echo "Running generate_admin_key.sh in task ${TASK_ARN##*/} ..." >&2
aws ecs execute-command \
  --cluster "$CLUSTER" \
  --task "$TASK_ARN" \
  --container convex-backend \
  --interactive \
  --command "./generate_admin_key.sh"
