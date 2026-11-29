# SPDX-License-Identifier: MIT
{ pkgs, app }:
let
  projection = app.projections.native;
  native = app.packages.native-library;
in
pkgs.runCommandCC "julia-native-bridge-consumers"
  {
    nativeBuildInputs = [
      (pkgs.python3.withPackages (ps: [ ps.cffi ]))
      pkgs.jdk21
    ];
  }
  ''
    export HOME="$TMPDIR"
    target=$(python -c 'import json, sys; print(json.load(open(sys.argv[1]))["libraries"]["application"])' ${projection.catalog})
    runner=$(python -c 'import json, sys; print(json.load(open(sys.argv[1]))["targets"]["application"]["runner"])' ${projection.catalog})
    include=$(python -c 'import json, sys; print(json.load(open(sys.argv[1]))["includeDirectories"][0])' ${projection.catalog})
    test ${app.projections.python-ffi} = ${app.projections.java-ffi}
    test "$target" = ${native}/lib/libapplication.so
    test "$runner" = ${native.runner}/bin/julia-native-run
    cmp ${./bridge.h} "$include/bridge.h"
    "$CC" -I"$include" ${./consumer.c} "$target" -Wl,-rpath,"$(dirname "$target")" -o consumer
    export JULIA_PROJECT="$TMPDIR/unowned"
    export JULIA_DEPOT_PATH="$TMPDIR/unowned"
    export JULIA_LOAD_PATH="$TMPDIR/unowned"
    "$runner" "$PWD/consumer"
    "$runner" python ${./consumer.py} "$target" ${native.julia} ctypes
    "$runner" python ${./consumer.py} "$target" ${native.julia} cffi
    cp ${./Consumer.java} Consumer.java
    "$runner" env LD_PRELOAD=${pkgs.jdk21}/lib/openjdk/lib/libjsig.so \
      java -Xrs -Xcheck:jni --enable-preview --source 21 --enable-native-access=ALL-UNNAMED \
      Consumer.java "$target" > java.log 2>&1 || { cat java.log >&2; exit 1; }
    cat java.log
    if grep -q 'handler modified' java.log; then
      echo "a Julia signal handler displaced a JVM handler" >&2
      exit 1
    fi
    touch "$out"
  ''
