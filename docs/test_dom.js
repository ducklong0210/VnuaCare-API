const fs = require('fs');
const html = fs.readFileSync('Docs/index.html', 'utf8');
const js = fs.readFileSync('Docs/app.js', 'utf8');

const idRegex = /document\.getElementById\(['"]([^'"]+)['"]\)/g;
const ids = [];
let match;
while ((match = idRegex.exec(js)) !== null) {
  ids.push(match[1]);
}
const uniqueIds = [...new Set(ids)];

console.log('Total unique IDs in app.js:', uniqueIds.length);
const missing = uniqueIds.filter(id => !html.includes(`id="${id}"`) && !html.includes(`id='${id}'`));
console.log('Missing IDs in index.html:', missing);

// Check addEventListener on elements that might be null
const eventMatches = js.matchAll(/document\.getElementById\(['"]([^'"]+)['"]\)\.addEventListener/g);
for (const m of eventMatches) {
  if (missing.includes(m[1])) {
    console.error('ERROR: Adding event listener to missing ID:', m[1]);
  }
}

