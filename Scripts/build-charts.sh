#!/bin/sh
# Type-checks the chart TypeScript, bundles it with Rolldown, and copies it and charts.html into the app's Resources.
# Run by the "Build Charts" script phase. The script sandbox denies writes to SRCROOT, so npm and Rolldown
# run on a copy in TARGET_TEMP_DIR. A file under Charts/ that is not a declared input is not copied.
set -eu

: "${SRCROOT:?}" "${TARGET_TEMP_DIR:?}" "${TARGET_BUILD_DIR:?}" "${UNLOCALIZED_RESOURCES_FOLDER_PATH:?}" "${SCRIPT_INPUT_FILE_COUNT:?}"

SRC="$SRCROOT/Charts"
WORK="$TARGET_TEMP_DIR/charts"
RES="$TARGET_BUILD_DIR/$UNLOCALIZED_RESOURCES_FOLDER_PATH"

mkdir -p "$WORK"
cd "$WORK"

# Xcode does not pass the shell's PATH, so fall back to nvm's default version.
if ! command -v node >/dev/null 2>&1; then
  NVM_DIR=${NVM_DIR:-$HOME/.nvm}
  if [ -s "$NVM_DIR/nvm.sh" ]; then
    set +u
    . "$NVM_DIR/nvm.sh"
    set -u
  fi
fi
command -v node >/dev/null 2>&1 ||
  { echo "error: node not found. Add it to PATH, or install it with nvm and run 'nvm alias default <version>'." >&2; exit 1; }

# Copy only the declared inputs under Charts/; the sandbox denies reading anything else there (such as .DS_Store).
rm -rf src
i=0
while [ "$i" -lt "$SCRIPT_INPUT_FILE_COUNT" ]; do
  eval "path=\$SCRIPT_INPUT_FILE_$i"
  case $path in
    "$SRC"/*) rel=${path#"$SRC"/}; mkdir -p "$(dirname "$rel")"; cp "$path" "$rel" ;;
  esac
  i=$((i + 1))
done

# Reinstall only when the package files changed since the last install.
if ! cat package.json package-lock.json | cmp -s - .installed; then
  npm ci --ignore-scripts --no-audit --no-fund
  cat package.json package-lock.json > .installed
fi

npm run typecheck
npm run build
cp dist/charts.js "$RES/charts.js"
cp "$SRC/charts.html" "$RES/charts.html"

# The license texts of the packages bundled into charts.js.
mkdir -p "$RES/Licenses"
cp node_modules/chart.js/LICENSE.md "$RES/Licenses/Chart.js.txt"
cp node_modules/@kurkle/color/LICENSE "$RES/Licenses/kurkle-color.txt"
cp node_modules/chartjs-adapter-date-fns/LICENSE.md "$RES/Licenses/chartjs-adapter-date-fns.txt"
cp node_modules/date-fns/LICENSE.md "$RES/Licenses/date-fns.txt"
