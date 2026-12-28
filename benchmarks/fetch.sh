#!/bin/sh
# Downloads the other libraries for benchmarks/compare.luau into benchmarks/libs.
# Each one is fetched at a fixed commit, so everyone measures the same code.
set -eu

cd "$(dirname "$0")"
rm -rf libs
mkdir libs

fetch() {
	git init --quiet "libs/$1"
	git -C "libs/$1" fetch --quiet --depth 1 "$2" "$3"
	git -C "libs/$1" checkout --quiet FETCH_HEAD
}

fetch serikanum https://github.com/evilbocchi/serikanum e8a3d82ed1e8825e93b9f43554064881ff9f09e3
# AlyaNum's repository also holds the copy of EternityNum 2 that its own benchmark uses.
fetch alyanum https://github.com/evilbocchi/alyanum 2643fcd27f3cb86a6c582eee29461c40caecc0e3
fetch infinitemath https://github.com/KdudeDev/InfiniteMath a2bbbabf5f51bfaaf2baa426e84993e00c3c7cbe
fetch infinitemath-revised https://github.com/imezx/InfiniteMath 7a846efdd1f63c6f38ccf2cbd0afda382ffc5ccf

# InfiniteMath finds its two data modules through Roblox's `script`, which does not exist
# outside Roblox. Only those three lines change.
file=libs/infinitemath/src/InfiniteMath/init.lua
sed -e 's|^local values = script.Values$|local values = nil|' \
	-e 's|require(values.Suffixes)|require("@self/Values/Suffixes")|' \
	-e 's|require(values.FullNames)|require("@self/Values/FullNames")|' \
	"$file" > "$file.tmp"
mv "$file.tmp" "$file"

echo "Done. Now run: luau -O2 --codegen benchmarks/compare.luau"
