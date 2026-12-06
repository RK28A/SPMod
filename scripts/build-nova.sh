#!/bin/bash
# Builds llama.cpp for the iPhone into vendor/nova: libnova.a and the headers NOVA's engine reads
# (tweak/Sources/Shared/NOVA/NOVAEngine.mm). tweak/Makefile links it when it is there and leaves NOVA out of
# the tweak when it is not, so a failure here costs NOVA and nothing else.
#
# The commit is pinned: NOVAEngine.mm is written against this llama.h, and llama.cpp renames its API often.
# CPU only, no Metal: the engine keeps the model off the GPU, and Metal would only add memory.
set -euo pipefail

SHA="845648f8a0a74c018feeb2209df046b16cb7522a"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OUT="$ROOT/vendor/nova"

if [ -s "$OUT/libnova.a" ] && [ "$(cat "$OUT/.commit" 2>/dev/null || true)" = "$SHA" ]; then
    echo "nova: libnova.a of $SHA is already there"
    exit 0
fi

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
git init -q "$WORK/llama.cpp"
cd "$WORK/llama.cpp"
git remote add origin https://github.com/ggml-org/llama.cpp.git
git fetch -q --depth 1 origin "$SHA"
git checkout -q FETCH_HEAD

FLAGS="-Wno-macro-redefined -Wno-shorten-64-to-32 -Wno-unused-command-line-argument"
cmake -B build -G Xcode \
    -DCMAKE_XCODE_ATTRIBUTE_CODE_SIGNING_REQUIRED=NO \
    -DCMAKE_XCODE_ATTRIBUTE_CODE_SIGN_IDENTITY="" \
    -DCMAKE_XCODE_ATTRIBUTE_CODE_SIGNING_ALLOWED=NO \
    -DCMAKE_XCODE_ATTRIBUTE_DEVELOPMENT_TEAM=ggml \
    -DCMAKE_XCODE_ATTRIBUTE_SUPPORTED_PLATFORMS=iphoneos \
    -DCMAKE_SYSTEM_NAME=iOS \
    -DCMAKE_OSX_SYSROOT=iphoneos \
    -DCMAKE_OSX_ARCHITECTURES=arm64 \
    -DCMAKE_OSX_DEPLOYMENT_TARGET=16.0 \
    -DCMAKE_C_FLAGS="$FLAGS" \
    -DCMAKE_CXX_FLAGS="$FLAGS" \
    -DBUILD_SHARED_LIBS=OFF \
    -DLLAMA_BUILD_APP=OFF \
    -DLLAMA_BUILD_COMMON=OFF \
    -DLLAMA_BUILD_EXAMPLES=OFF \
    -DLLAMA_BUILD_TOOLS=OFF \
    -DLLAMA_BUILD_TESTS=OFF \
    -DLLAMA_BUILD_SERVER=OFF \
    -DLLAMA_BUILD_MTMD=OFF \
    -DLLAMA_OPENSSL=OFF \
    -DGGML_METAL=OFF \
    -DGGML_BLAS_DEFAULT=ON \
    -DGGML_NATIVE=OFF \
    -DGGML_OPENMP=OFF \
    -S .
cmake --build build --config Release -j "$(sysctl -n hw.logicalcpu)" -- -quiet

LIBS=()
while IFS= read -r lib; do LIBS+=("$lib"); done < <(find build -name '*.a' -path '*Release-iphoneos*' | sort)
echo "nova: ${#LIBS[@]} libraries: ${LIBS[*]}"
[ "${#LIBS[@]}" -ge 3 ]

rm -rf "$OUT"
mkdir -p "$OUT/include"
xcrun libtool -static -o "$OUT/libnova.a" "${LIBS[@]}"
cp include/llama.h ggml/include/ggml.h ggml/include/ggml-cpu.h ggml/include/ggml-backend.h ggml/include/ggml-opt.h \
    ggml/include/ggml-alloc.h ggml/include/gguf.h "$OUT/include/"
cp LICENSE "$OUT/LICENSE.llama.cpp"
echo "$SHA" > "$OUT/.commit"
test -s "$OUT/libnova.a"
ls -la "$OUT"
