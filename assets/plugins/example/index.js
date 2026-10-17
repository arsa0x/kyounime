// Plugin API v1 is a classic script, not an ES module.
globalThis.getCatalog = function getCatalog() {
  return [
    { id: "sample-001", title: "Frieren: Beyond Journey's End", description: "Sample catalog data from the embedded JavaScript runtime." },
    { id: "sample-002", title: "Dungeon Meshi", description: "No external website or scraper is involved." },
    { id: "sample-003", title: "Violet Evergarden", description: "Demonstrates JSON-compatible plugin output." }
  ];
};
