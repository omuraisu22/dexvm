// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "dexvm",
    targets: [
        // SQLite（本物。C）。ファイルはメモリの VFS（memvfs.c）
        .target(name: "CSQLite", path: "Sources/CSQLite",
                cSettings: [.define("SQLITE_OS_OTHER", to: "1"), .define("SQLITE_THREADSAFE", to: "0"),
                            .define("SQLITE_OMIT_LOAD_EXTENSION"), .define("SQLITE_TEMP_STORE", to: "3"),
                            .define("SQLITE_OMIT_SHARED_CACHE"), .define("SQLITE_DEFAULT_MEMSTATUS", to: "0"),
                            .define("SQLITE_OMIT_DEPRECATED"), .define("SQLITE_DQS", to: "0"), .define("SQLITE_ENABLE_FTS4"),
                            .unsafeFlags(["-Os", "-w"])]),
        // pthread のつなぎ（スレッドありの wasm で使う）
        .target(name: "CThreads", path: "Sources/CThreads"),
        // NEON（AdvSIMD）の命令。前のエミュレーター（android-emu）の CPU+SIMD を持ってきた物
        .target(name: "ArmSIMD", path: "Sources/ArmSIMD", swiftSettings: [.unsafeFlags(["-Ounchecked", "-wmo"])]),
        .target(name: "DexVM", dependencies: ["CSQLite", "CThreads", "ArmSIMD"], path: "Sources/DexVM",
                swiftSettings: [.unsafeFlags(["-Ounchecked", "-wmo"])]),
        .executableTarget(name: "dexrun", dependencies: ["DexVM"], path: "Sources/dexrun"),
        // Web 版（swift build --swift-sdk 6.1-RELEASE-wasm32-unknown-wasi --product dexwasm -c release）
        .executableTarget(name: "dexwasm", dependencies: ["DexVM"], path: "Sources/dexwasm",
                          swiftSettings: [.unsafeFlags(["-Ounchecked", "-wmo"]), .enableExperimentalFeature("Extern")],
                          linkerSettings: [.unsafeFlags(["-Xclang-linker", "-mexec-model=reactor",
                                                         "-Xlinker", "--import-memory", "-Xlinker", "--max-memory=4294967296",
                                                         "-Xlinker", "--initial-memory=16777216",
                                                         "-Xlinker", "-z", "-Xlinker", "stack-size=8388608",
                                                         "-Xlinker", "--export=_initialize",
                                                         // malloc の使い方を数える（Sources/CThreads/memstats.c）
                                                         "-Xlinker", "--wrap=malloc", "-Xlinker", "--wrap=free", "-Xlinker", "--wrap=calloc",
                                                         "-Xlinker", "--wrap=realloc", "-Xlinker", "--wrap=aligned_alloc", "-Xlinker", "--wrap=posix_memalign"])]),
    ]
)
