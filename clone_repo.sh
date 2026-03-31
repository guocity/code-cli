#!/usr/bin/env bash

REPOS=(
  "https://github.com/Kuberwastaken/claude-code"
  "https://github.com/openai/codex"
  "https://github.com/github/copilot-cli"
  "https://github.com/google-gemini/gemini-cli"
)

PROJECT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
echo "Project root: $PROJECT_ROOT"
echo ""

for REPO_URL in "${REPOS[@]}"; do
  REPO_NAME="$(basename "$REPO_URL")"
  TARGET_DIR="$PROJECT_ROOT/$REPO_NAME"

  if [ -d "$TARGET_DIR/.git" ]; then
    echo "[SKIP] $REPO_NAME already exists — skipping"
  else
    echo "[CLONE] $REPO_NAME ..."
    git clone "$REPO_URL" "$TARGET_DIR" && echo "[OK] $REPO_NAME" || echo "[ERROR] $REPO_NAME failed"
  fi
  echo ""
done