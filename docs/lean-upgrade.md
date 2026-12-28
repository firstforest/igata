# Leanの更新方法

`runtime/rt.wasm` は、wasm向けのLean 4.37.1に含まれる `libleanrt.a` と `libInit.a` を、Emscriptenのlibcとリンクしたもの。Leanのバージョンを上げたら作り直す。

1. 新しいバージョンのwasm配布物から `libleanrt.a` と `libInit.a` を取り出す。
2. `embuilder build libc libdlmalloc libstubs libstandalonewasm-memgrow libc++-legacyexcept libc++abi-legacyexcept crt1_reactor`
3. `wasm-ld --import-undefined --strip-debug --export-all --export-table --growable-table -z stack-size=1048576 --initial-heap=33554432 --max-memory=2147483648 --entry=_initialize --whole-archive libleanrt.a libInit.a --no-whole-archive <libc一式>`
4. `runtime/include/lean` を新しいバージョンのものに替える。
5. `tools/Inside.lean` を確認する。Leanの非公開の部分に触れていて、壊れやすい。`unsafeCast` で読む拡張は、状態の型が `SimplePersistentEnvExtension`、`ScopedEnvExtension`、`ParametricAttribute` のものに限る。ほかの型でも型エラーにならないので注意する。
6. `node igata.mjs reload` が通ることを確認する。
