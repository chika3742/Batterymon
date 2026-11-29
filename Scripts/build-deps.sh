#!/bin/sh
# Downloads, verifies and builds the C libraries listed in deps.tsv as static arm64 libraries.
# Run by the "Build C Libraries" script phase. Xcode skips the phase while its inputs and outputs are unchanged.
set -eu

: "${SRCROOT:?}" "${TARGET_TEMP_DIR:?}" "${SDKROOT:?}" "${MACOSX_DEPLOYMENT_TARGET:?}" "${SCRIPT_OUTPUT_FILE_COUNT:?}"
[ "${ARCHS:-arm64}" = arm64 ] || { echo "error: only arm64 is supported (ARCHS=$ARCHS)" >&2; exit 1; }

DEPS="$TARGET_TEMP_DIR/deps"

# Xcode also reruns this phase when only its environment changed (seen on test builds), and a full
# build takes minutes. Skip it when the last build used the same inputs and every output is there.
STAMP="$DEPS/inputs.sha256"
key=$({ cat "$SRCROOT/Scripts/deps.tsv" "$SRCROOT/Scripts/build-deps.sh"; echo "$SDKROOT $MACOSX_DEPLOYMENT_TARGET"; } |
  shasum -a 256 | cut -d ' ' -f 1)
up_to_date() {
  [ "$(cat "$STAMP" 2>/dev/null)" = "$key" ] || return 1
  i=0
  while [ "$i" -lt "$SCRIPT_OUTPUT_FILE_COUNT" ]; do
    eval "out=\$SCRIPT_OUTPUT_FILE_$i"
    [ -f "$out" ] || return 1
    i=$((i + 1))
  done
}
if up_to_date; then
  echo "C libraries are already built from these inputs; skipping."
  exit 0
fi

DOWNLOADS="$DEPS/downloads"
WORK="$DEPS/build"
# Configured for /usr/local and installed with DESTDIR, so no build-machine path ends up in the libraries.
PREFIX=/usr/local
STAGE="$DEPS$PREFIX"
JOBS=$(getconf _NPROCESSORS_ONLN)

# Set every variable configure and make read, so nothing from Xcode's environment leaks in.
export CC=/usr/bin/clang CXX=/usr/bin/clang++ AR=/usr/bin/ar RANLIB=/usr/bin/ranlib
export CFLAGS="-arch arm64 -isysroot $SDKROOT -mmacosx-version-min=$MACOSX_DEPLOYMENT_TARGET -O2"
export CXXFLAGS="$CFLAGS" CPPFLAGS="" LDFLAGS="" LIBS=""
unset CPP CXXCPP LD

rm -rf "$WORK" "$DEPS/usr" "$DEPS/licenses" "$STAMP"
mkdir -p "$DOWNLOADS" "$WORK"

tab=$(printf '\t')
{
  read -r _ # header line
  while IFS=$tab read -r lib tag url sha256; do
    file="$DOWNLOADS/${url##*/}"
    if ! echo "$sha256  $file" | shasum -a 256 -c - >/dev/null 2>&1; then
      echo "Downloading $lib $tag"
      curl -fsSL --retry 3 -o "$file.part" "$url"
      echo "$sha256  $file.part" | shasum -a 256 -c - >/dev/null ||
        { echo "error: SHA-256 mismatch for $url" >&2; rm -f "$file.part"; exit 1; }
      mv "$file.part" "$file"
    fi
    tar xf "$file" -C "$WORK"
  done
} < "$SRCROOT/Scripts/deps.tsv"

# The license texts of what is linked into the app; the Copy Licenses phase puts them into it.
# libplist and libimobiledevice carry the GPL for their tools as COPYING; the libraries are under COPYING.LESSER.
mkdir -p "$DEPS/licenses"
cp "$WORK"/openssl-[0-9]*/LICENSE.txt "$DEPS/licenses/OpenSSL.txt"
cp "$WORK"/libplist-[0-9]*/COPYING.LESSER "$DEPS/licenses/libplist.txt"
cp "$WORK"/libimobiledevice-glue-[0-9]*/COPYING "$DEPS/licenses/libimobiledevice-glue.txt"
cp "$WORK"/libusbmuxd-[0-9]*/COPYING "$DEPS/licenses/libusbmuxd.txt"
cp "$WORK"/libimobiledevice-[0-9]*/COPYING.LESSER "$DEPS/licenses/libimobiledevice.txt"

# pkg-config is not used; each dependency is passed through configure's <name>_CFLAGS and <name>_LIBS.
inc="-I$STAGE/include"
lib="-L$STAGE/lib"
common="--prefix=$PREFIX --disable-shared --enable-static"
# Installed .la files name /usr/local without DESTDIR and break later links, so each install removes them.

cd "$WORK"/openssl-[0-9]*/
./Configure darwin64-arm64 no-shared no-module no-autoload-config --prefix=$PREFIX --libdir=lib
make -j"$JOBS" build_libs
make install_dev DESTDIR="$DEPS"

cd "$WORK"/libplist-[0-9]*/
./configure $common --without-cython --without-tools
make -j"$JOBS"
make install DESTDIR="$DEPS"
rm -f "$STAGE"/lib/*.la

cd "$WORK"/libimobiledevice-glue-[0-9]*/
libplist_CFLAGS=$inc libplist_LIBS="$lib -lplist-2.0" \
  ./configure $common
make -j"$JOBS"
make install DESTDIR="$DEPS"
rm -f "$STAGE"/lib/*.la

cd "$WORK"/libusbmuxd-[0-9]*/
libplist_CFLAGS=$inc libplist_LIBS="$lib -lplist-2.0" \
  limd_glue_CFLAGS=$inc limd_glue_LIBS="$lib -limobiledevice-glue-1.0" \
  ./configure $common
make -j"$JOBS" -C src
make -C src install DESTDIR="$DEPS"
make -C include install DESTDIR="$DEPS"
rm -f "$STAGE"/lib/*.la

# configure requires libtatsu, but only the ideviceimagemounter tool uses it, and the tools are not built.
cd "$WORK"/libimobiledevice-[0-9]*/
libplist_CFLAGS=$inc libplist_LIBS="$lib -lplist-2.0" \
  limd_glue_CFLAGS=$inc limd_glue_LIBS="$lib -limobiledevice-glue-1.0" \
  libusbmuxd_CFLAGS=$inc libusbmuxd_LIBS="$lib -lusbmuxd-2.0" \
  openssl_CFLAGS=$inc openssl_LIBS="$lib -lssl -lcrypto" \
  libtatsu_CFLAGS=" " libtatsu_LIBS=" " \
  ./configure $common --without-cython
for dir in 3rd_party common src; do make -j"$JOBS" -C $dir; done
make -C src install DESTDIR="$DEPS"
make -C include install DESTDIR="$DEPS"

cd "$DEPS"
rm -rf "$WORK"
echo "$key" > "$STAMP"
