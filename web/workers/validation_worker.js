// Web Worker for Sozu TMT validation powered by `sozu-wasm` (`crates/sozu-wasm`).
// Build the WASM bundle into `web/wasm/` via:
//   wasm-pack build ../sozu-core/crates/sozu-wasm --target web --out-dir ../../sozu-tmt/web/wasm

let wasmReadyPromise = null;
let wasmModule = null;

async function ensureWasm() {
  if (wasmModule) return wasmModule;
  if (!wasmReadyPromise) {
    wasmReadyPromise = (async () => {
      const mod = await import('../wasm/sozu_wasm.js');
      await mod.default();
      wasmModule = mod;
      return mod;
    })();
  }
  return wasmReadyPromise;
}

self.onmessage = async function (e) {
  const data = e.data;

  if (!data || data.type !== 'validate') {
    self.postMessage({
      type: 'result',
      errors: [],
      violations: [],
      issues: [],
      originalId: data?.id,
    });
    return;
  }

  const id = data.id;
  const diagramJson =
    typeof data.diagramJson === 'string'
      ? data.diagramJson
      : JSON.stringify(data.diagramJson);
  const includeBuiltins = data.includeBuiltins ?? true;
  const extraPoliciesJson = data.extraPoliciesJson ?? null;

  try {
    const wasm = await ensureWasm();
    const issues = JSON.parse(wasm.validate_diagram_json(diagramJson));
    const violations = JSON.parse(
      wasm.evaluate_diagram_json(diagramJson, includeBuiltins, extraPoliciesJson)
    );

    const errorSet = new Set([
      ...issues.map((i) => i.message),
      ...violations.map((v) => v.message),
    ]);

    self.postMessage({
      type: 'result',
      errors: Array.from(errorSet),
      violations,
      issues,
      originalId: id,
    });
  } catch (err) {
    self.postMessage({
      type: 'result',
      errors: ['WASM validation error: ' + (err?.message || String(err))],
      violations: [],
      issues: [],
      originalId: id,
    });
  }
};
