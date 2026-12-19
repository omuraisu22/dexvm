set -e
export PATH=/opt/swift/usr/bin:$PATH
cd /home/user/work/dexvm
mkdir -p /home/user/w64
swift build --product dexrun -c release 2>&1 | grep -E "error|Build" | tail -3
cp .build/release/dexrun /home/user/dexrun-64
swift build --swift-sdk 6.1-RELEASE-wasm32-unknown-wasip1-threads --product dexwasm -c release -Xswiftc -DDEXVM_THREADS -Xlinker --max-memory=4294967296 2>&1 | grep -E 'error|Build' | tail -3
cp .build/wasm32-unknown-wasip1-threads/release/dexwasm.wasm /home/user/w64/mt-full.wasm
swift build --swift-sdk 6.1-RELEASE-wasm32-unknown-wasi --product dexwasm -c release 2>&1 | grep -E 'error|Build' | tail -3
cp .build/wasm32-unknown-wasi/release/dexwasm.wasm /home/user/w64/st-full.wasm
python3 -I /home/user/scripts/wasmstrip.py /home/user/w64/mt-full.wasm /home/user/w64/dexvm-mt.wasm
python3 -I /home/user/scripts/wasmstrip.py /home/user/w64/st-full.wasm /home/user/w64/dexvm.wasm
swift build --product dexrun -c release 2>&1 | grep -E 'error|Build' | tail -3
cp .build/release/dexrun /home/user/dexrun-64
echo BWDONE
