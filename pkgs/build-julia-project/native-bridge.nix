# SPDX-License-Identifier: MIT
{ lib, stdenv }:
{ package, specification }:
let
  inherit (specification) source header exports;
  headerName = builtins.baseNameOf (toString header);
in
assert
  exports != [ ]
  && lib.unique exports == exports
  && lib.all (name: builtins.match "[A-Za-z_][A-Za-z0-9_]*" name != null) exports
  || throw "julia-purifier: nativeBridge.exports must be unique C identifiers.";
stdenv.mkDerivation {
  name = "julia-native-bridge";
  dontUnpack = true;
  strictDeps = true;
  inherit source header headerName;
  inherit (package) project;
  sdk = toString package.julia;
  expectedExports = lib.concatStringsSep "\n" exports;
  buildPhase = ''
    runHook preBuild
    include=$(realpath -e "$sdk/include/julia")
    runtime=$(realpath -e "$sdk/lib/libjulia.so")
    for path in "$include" "$runtime"; do
      case "$path" in
        "$sdk"/*) ;;
        *) echo "nativeBridge: Julia SDK returned an unowned path: $path" >&2; exit 1 ;;
      esac
    done
    test -f "$include/julia.h"
    mkdir include
    cp "$header" "include/$headerName"
    "$CC" -shared -fPIC -pthread -Wl,-z,defs -Wl,-z,nodelete \
      -Iinclude -I"$include" -x c "$source" -x none "$runtime" \
      -Wl,-rpath,"$(dirname "$runtime")" -ldl -o libapplication.so
    nm -D --defined-only --format=posix libapplication.so | cut -d' ' -f1 | sort > actual-exports
    printf '%s\n' "$expectedExports" | sort | diff -u - actual-exports
    runHook postBuild
  '';
  installPhase = ''
    runHook preInstall
    mkdir -p "$out/lib" "$out/include"
    cp libapplication.so "$out/lib/"
    cp "include/$headerName" "$out/include/"
    runHook postInstall
  '';
  passthru = { inherit (package) julia; };
}
