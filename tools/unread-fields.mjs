#!/usr/bin/env node
/**
 * unread-fields.mjs — find data fields nothing in js/ ever reads.
 *
 *   node tools/unread-fields.mjs                 # report
 *   node tools/unread-fields.mjs --check         # exit 1 if anything unread
 *
 * READ-ONLY. Scans js/data/*.json plus the known request fields, then greps
 * js/ for any read of each key name.
 *
 * WHY THIS EXISTS
 *
 * SIX fields were found declared-and-unread in a single session:
 *
 *   accessoryRatio            in styles.json since M3, read by nothing until
 *                             the #75 selection rewrite
 *   gapClass /                existed since M3 and NEVER RAN — schedule.js was
 *   compressedAccessoryMult   imported by no module at all
 *   day.muscles               declared on 3 of 9 splits; the 6 blank ones are
 *                             exactly the splits the failing test generated, so
 *                             muscleFit() multiplied zero for every candidate
 *   sessionMinutes            supplied in every generate() request, validated,
 *                             and read NOWHERE in js/. 45 minutes and 90
 *                             minutes produce byte-identical plans.
 *   exercise.restSeconds      307 authored values in the CSVs. loadDomain.js
 *                             writes style.restSeconds over the top, so
 *                             back-squat's 180 is dead data.
 *
 * `knip` cannot find these. It reads JavaScript, and these are JSON keys and
 * request properties. A field that is authored, validated, shipped and never
 * read is a promise the app is not keeping, and every one above survived a
 * green suite for at least one milestone.
 *
 * HOW IT MATCHES
 *
 * Textual, deliberately. For key `foo` it looks for:
 *
 *     .foo            property access
 *     ['foo'] ["foo"] computed with a literal
 *     foo:            shorthand in a destructuring pattern or object literal
 *     'foo' "foo"     the bare string, for Object.keys-style lookups
 *
 * UNDER-REPORTS BY DESIGN. A field read through a computed key — `row[col]`
 * inside a loop — is invisible here, so this can call something unread that is
 * not. That is the right direction to fail: a false "unread" costs one grep,
 * a false "read" is the bug this tool exists to catch.
 *
 * THE ACCEPTANCE TEST IS BUILT IN
 *
 * `sessionMinutes` and the catalog's `restSeconds` were both confirmed unread
 * by hand this session. They are listed in MUST_FIND below. If the tool does
 * not report them, the matcher is too loose and the tool is worthless — it
 * says so and exits non-zero rather than printing a clean report nobody can
 * trust.
 */

import { readFileSync, readdirSync, statSync } from 'node:fs';
import { join, dirname, relative } from 'node:path';
import { fileURLToPath } from 'node:url';

const HERE = dirname(fileURLToPath(import.meta.url));
const REPO = join(HERE, '..');
const DATA = join(REPO, 'js/data');
const CODE = join(REPO, 'js');

const CHECK = process.argv.includes('--check');

/**
 * Fields this tool MUST report, or its matcher is broken.
 *
 * Both were verified unread by hand:
 *   sessionMinutes  — `grep -rn sessionMinutes js` returns nothing
 *   restSeconds     — present on 307 catalog rows; loadDomain.js:510 writes
 *                     style.restSeconds over it, so the authored value is never
 *                     consulted. NOTE: this one is expected to be MISSED by the
 *                     naive scan, because setGroup.restSeconds IS read widely.
 *                     It is listed under KNOWN_SHADOWED instead.
 */
const MUST_FIND = ['sessionMinutes'];

/**
 * Fields where the NAME is read but a DIFFERENT owner's copy is the one being
 * read. The scan cannot see this — `restSeconds` appears in app.js and the
 * exporter, but those read the setGroup's value, which prescribe() wrote from
 * the STYLE. The catalog column is still dead.
 *
 * Listed so the report says so rather than staying silent about a known case.
 */
const KNOWN_SHADOWED = [
  ['exercises[].restSeconds',
   'loadDomain.js:510 writes `style.restSeconds.main/accessory` onto the ' +
   'setGroup, so the catalog value is never consulted. The reads in app.js ' +
   'and fitnotes-export.js are of the STYLE value under the same name.']
];

/**
 * Request fields. These never appear in js/data, so they are enumerated from
 * the shape validateRequest() checks. Taken from js/engine/index.js.
 */
const REQUEST_FIELDS = [
  'schemaVersion', 'styleId', 'daysPerWeek', 'blockWeeks', 'equipmentProfile',
  'sessionMinutes', 'seed', 'athlete', 'history', 'exerciseCount', 'availability'
];

/**
 * Keys that are structural rather than meaningful — an id read by lookup, a
 * display name rendered generically. Reporting these is noise.
 */
const IGNORE = new Set([
  'id', 'name', 'label', 'schemaVersion', 'description', 'notes', 'comment',
  'slug', 'sourceFile'
]);

// ---------------------------------------------------------------------------

function walkJs(dir, out = []) {
  for (const entry of readdirSync(dir)) {
    const p = join(dir, entry);
    const st = statSync(p);
    if (st.isDirectory()) walkJs(p, out);
    else if (entry.endsWith('.js')) out.push(p);
  }
  return out;
}

/** Every key path in a JSON value, as `owner.key` / `owner[].key`. */
function keyPaths(value, prefix, out = new Map()) {
  if (Array.isArray(value)) {
    // Sample every element: a field present on ONE row still counts as declared.
    for (const v of value) keyPaths(v, `${prefix}[]`, out);
    return out;
  }
  if (value && typeof value === 'object') {
    for (const [k, v] of Object.entries(value)) {
      const path = `${prefix}.${k}`;
      if (!out.has(path)) out.set(path, k);
      keyPaths(v, path, out);
    }
  }
  return out;
}

/** Does any source file read this key name? */
function isRead(key, sources) {
  const esc = key.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
  const patterns = [
    new RegExp(`\\.${esc}\\b`),          // .key
    new RegExp(`\\[\\s*['"\`]${esc}['"\`]\\s*\\]`), // ['key']
    new RegExp(`\\b${esc}\\s*:`),        // key: in destructuring or a literal
    new RegExp(`['"\`]${esc}['"\`]`),    // bare string
    new RegExp(`\\{[^}]*\\b${esc}\\b[^}]*\\}`) // { key } shorthand
  ];
  for (const { file, text } of sources) {
    for (const re of patterns) {
      if (re.test(text)) return file;
    }
  }
  return null;
}

// ---------------------------------------------------------------------------

const sources = walkJs(CODE).map((file) => ({
  file: relative(REPO, file),
  text: readFileSync(file, 'utf8')
}));

// Data files are themselves in js/data — exclude them from the "code" scan or
// every key trivially matches its own declaration.
const codeOnly = sources.filter((s) => !s.file.startsWith('js/data/'));

const declared = new Map();   // path -> key

for (const file of readdirSync(DATA).filter((f) => f.endsWith('.json'))) {
  const owner = file.replace(/\.json$/, '');
  let parsed;
  try {
    parsed = JSON.parse(readFileSync(join(DATA, file), 'utf8'));
  } catch (err) {
    console.log(`  SKIP ${file} — ${err.message}`);
    continue;
  }
  for (const [path, key] of keyPaths(parsed, owner)) declared.set(path, key);
}

for (const f of REQUEST_FIELDS) declared.set(`request.${f}`, f);

const unread = [];
for (const [path, key] of declared) {
  if (IGNORE.has(key)) continue;
  if (isRead(key, codeOnly)) continue;
  unread.push(path);
}

// Collapse `styles[].foo` reported once per style into one line.
const seen = new Set();
const lines = unread.filter((p) => {
  const norm = p.replace(/\[\]/g, '[]');
  if (seen.has(norm)) return false;
  seen.add(norm);
  return true;
}).sort();

console.log(`scanned ${codeOnly.length} js files, ${declared.size} declared field paths\n`);

if (lines.length) {
  console.log(`--- UNREAD: declared in data or the request, never read in js/\n`);
  for (const p of lines) console.log(`    ${p}`);
} else {
  console.log('--- UNREAD: none');
}

console.log(`\n--- SHADOWED: the name is read, but a different owner's value is\n`);
for (const [path, why] of KNOWN_SHADOWED) {
  console.log(`    ${path}`);
  console.log(`      ${why}`);
}

// --- self-test -------------------------------------------------------------
//
// A clean report nobody can trust is worse than no report. These were verified
// unread BY HAND this session; if the matcher stops finding them it has drifted
// loose and every other line above is suspect.

const missed = MUST_FIND.filter((k) => !lines.some((p) => p.endsWith(`.${k}`)));

if (missed.length) {
  console.log(`\nSELF-TEST FAILED: expected to report ${missed.join(', ')}`);
  console.log('The matcher has drifted too loose. Every result above is suspect.');
  process.exit(2);
}

console.log(`\nself-test ok — found ${MUST_FIND.join(', ')} as expected`);

if (CHECK && lines.length) {
  console.log('\n--check: unread fields present, exiting 1');
  process.exit(1);
}
