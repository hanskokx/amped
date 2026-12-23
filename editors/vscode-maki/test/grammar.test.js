"use strict";

// The extension's static files are valid and agree with each other.
const assert = require("assert");
const fs = require("fs");
const path = require("path");

const root = path.join(__dirname, "..");
const read = (file) => JSON.parse(fs.readFileSync(path.join(root, file), "utf8"));

const manifest = read("package.json");
assert.ok(fs.existsSync(path.join(root, manifest.main)));
for (const key of Object.keys(manifest.contributes.configuration.properties)) {
  assert.ok(/^(maki|ampedPreset)\./.test(key), key);
}

for (const language of manifest.contributes.languages) {
  read(language.configuration);
  const contributed = manifest.contributes.grammars.find(
    (grammar) => grammar.language === language.id,
  );
  assert.ok(contributed, language.id);
  const grammar = read(contributed.path);
  assert.strictEqual(contributed.scopeName, grammar.scopeName);

  // Every include of the grammar names a rule that exists, and every pattern
  // compiles as a regular expression (case-insensitive prefixes aside).
  const rules = new Set(Object.keys(grammar.repository));
  const visit = (node) => {
    if (Array.isArray(node)) return node.forEach(visit);
    if (node === null || typeof node !== "object") return;
    if (node.include) assert.ok(rules.has(node.include.slice(1)), node.include);
    for (const key of ["match", "begin", "end"]) {
      if (typeof node[key] === "string") {
        new RegExp(node[key].replace(/^\(\?i\)/, ""));
      }
    }
    Object.values(node).forEach(visit);
  };
  visit(grammar);
}
console.log("ok");
