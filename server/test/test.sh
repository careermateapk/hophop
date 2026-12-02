#!/usr/bin/env bash
# Builds the server to plain JS and runs the API tests on SQLite (Node 22+).
set -euo pipefail
cd "$(dirname "$0")/.."
rm -rf .build
tsc -p tsconfig.json --noEmit false --outDir .build --rootDir src
# Node needs ".js" on relative imports
sed -i -E "s#(from '\./[a-z]+)'#\1.js'#g" .build/*.js
node --no-warnings test/run.mjs
