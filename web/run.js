// bun web/run.js dexvm.wasm classes.dex Lpkg/Main;
const fs = require('fs');
const DexVMWeb = require('./dexvm.js');
(async () => {
  const [wasm, dex, cls] = process.argv.slice(2);
  const vm = new DexVMWeb();
  await vm.load(fs.readFileSync(wasm));
  if (!vm.addDex(fs.readFileSync(dex))) process.exit(1);
  vm.runMain(cls);
})();
