set -e
export PATH=/opt/swift/usr/bin:$PATH
cd /home/user/work/dexvm
mkdir -p /home/user/w62
swift build --swift-sdk 6.1-RELEASE-wasm32-unknown-wasip1-threads --product dexwasm -c release -Xswiftc -DDEXVM_THREADS -Xlinker --max-memory=4294967296 2>&1 | grep -E 'error|Build' | tail -3
cp .build/wasm32-unknown-wasip1-threads/release/dexwasm.wasm /home/user/w62/mt-full.wasm
echo BMTDONE
