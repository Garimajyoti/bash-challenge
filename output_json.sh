#!/usr/bin/env bash

set -euo pipefail

# -------------------------
# Helper function for errors
# -------------------------
error_exit() {
  echo "ERROR: $1" >&2
  exit 1
}

# -------------------------
# Validate dependencies
# -------------------------
check_dependencies() {
  command -v jq >/dev/null 2>&1 || error_exit "jq is not installed."
  command -v envsubst >/dev/null 2>&1 || error_exit "envsubst is not installed."
}

# -------------------------
# Validate arguments
# -------------------------
if [ "$#" -ne 3 ]; then
  error_exit "Usage: $0 <unique_name> <region> <json_template_path>"
fi

UNIQUE_NAME="$1"
INPUT_REGION="$2"
TEMPLATE_FILE="$3"

# -------------------------
# Start validations
# -------------------------

check_dependencies

[ -f "$TEMPLATE_FILE" ] || error_exit "File does not exist: $TEMPLATE_FILE"

# Validate template JSON syntax
jq empty "$TEMPLATE_FILE" >/dev/null 2>&1 || error_exit "Invalid JSON in template file."

# -------------------------
# Replace placeholders
# -------------------------

export ENV="$UNIQUE_NAME"
export REGION="$INPUT_REGION"

TEMP_FILE="$(mktemp)"

envsubst < "$TEMPLATE_FILE" > "$TEMP_FILE"

# -------------------------
# Validate generated JSON
# -------------------------

jq empty "$TEMP_FILE" >/dev/null 2>&1 || error_exit "Generated JSON is invalid."

# -------------------------
# Validate structure & types
# -------------------------

# Check required fields exist
jq -e '
  has("name") and
  has("region") and
  has("instances")
' "$TEMP_FILE" >/dev/null 2>&1 || error_exit "Missing required fields (name, region, instances)."

# Validate types
jq -e '
  (.name | type == "string") and
  (.region | type == "string") and
  (.instances | type == "number")
' "$TEMP_FILE" >/dev/null 2>&1 || error_exit "Invalid field types."

# Validate instances > 0
jq -e '
  .instances > 0
' "$TEMP_FILE" >/dev/null 2>&1 || error_exit "instances must be greater than 0."

# -------------------------
# Write final output
# -------------------------

OUTPUT_FILE="${UNIQUE_NAME}_output.json"

mv "$TEMP_FILE" "$OUTPUT_FILE"

echo "Successfully generated valid JSON: $OUTPUT_FILE"
exit 0