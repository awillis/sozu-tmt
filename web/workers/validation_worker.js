// Web Worker for Sozu TMT validation
// Runs Rego policy evaluation off the main thread
self.onmessage = function (e) {
  const data = e.data;

  if (!data || data.type !== 'validate') {
    self.postMessage({
      type: 'result',
      errors: [],
      originalId: data?.id,
    });
    return;
  }

  const id = data.id;
  const diagramJson = data.diagramJson;

  // Simulate processing time for UI responsiveness
  setTimeout(() => {
    try {
      // In a full implementation, the diagram JSON would be deserialized
      // and evaluated against the compiled Rego policies.
      // For now, we return an empty errors list.
      self.postMessage({
        type: 'result',
        errors: [],
        originalId: id,
      });
    } catch (err) {
      self.postMessage({
        type: 'result',
        errors: ['Worker error: ' + err.message],
        originalId: id,
      });
    }
  }, 50);
};
