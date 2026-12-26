# Leanの版を上げる

`runtime/rt.wasm` は、Lean 4.37.1のwasm版の `libleanrt.a` と `libInit.a` を、Emscriptenのlibcとリンクした物。版を上げたら作り直す。

1. 新しい版のwasm配布物から `libleanrt.a` と `libInit.a` を取り出す。
2. `embuilder build libc libdlmalloc libstubs libstandalonewasm-memgrow libc++-legacyexcept libc++abi-legacyexcept crt1_reactor`
3. `wasm-ld --import-undefined --strip-debug --export-all --export-table --growable-table -z stack-size=1048576 --initial-heap=33554432 --max-memory=2147483648 --entry=_initialize --whole-archive libleanrt.a libInit.a --no-whole-archive <libc一式>`
4. `runtime/include/lean` を新しい版の物に替える。
5. `tools/Inside.lean` を確かめる。Leanの非公開の部分に触れていて、壊れやすい。`unsafeCast` で読む拡張は、状態の型が `SimplePersistentEnvExtension`、`ScopedEnvExtension`、`ParametricAttribute` の物に限る。違っても型エラーにならない。
6. `node igata.mjs reload` を通す。
