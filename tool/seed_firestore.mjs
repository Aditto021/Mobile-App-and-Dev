// Loads the product catalogue (assets/data/products.json) into Cloud Firestore.
//
//   node tool/seed_firestore.mjs           adds products that are missing
//   node tool/seed_firestore.mjs --reset   rewrites every product (stock too)
//
// It signs in as the catalogue admin (catalogue-admin@feriwala.app), the only
// account firestore.rules lets write products. The password comes from
// FERIWALA_ADMIN_PASSWORD, or from ../keys/firebase-catalogue-admin.txt
// (outside the repository); on the first run a random one is created there.
import fs from 'node:fs';
import path from 'node:path';
import crypto from 'node:crypto';
import { fileURLToPath } from 'node:url';

const app = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
const reset = process.argv.includes('--reset');
const ADMIN = 'catalogue-admin@feriwala.app';

// Project id and web API key from the FlutterFire-generated options.
const options = fs.readFileSync(path.join(app, 'lib/firebase_options.dart'), 'utf8');
const web = options.slice(options.indexOf('static const FirebaseOptions web'));
const pick = (key) => (web.match(new RegExp(`${key}: '([^']+)'`)) || [])[1];
const apiKey = pick('apiKey');
const projectId = pick('projectId');
if (!apiKey || !projectId) throw new Error('Run flutterfire configure first (web options missing).');

function adminPassword() {
  if (process.env.FERIWALA_ADMIN_PASSWORD) return process.env.FERIWALA_ADMIN_PASSWORD;
  const file = path.resolve(app, '../keys/firebase-catalogue-admin.txt');
  if (fs.existsSync(file)) return fs.readFileSync(file, 'utf8').trim();
  const pw = `${crypto.randomBytes(18).toString('base64url')}Aa1!`;
  fs.mkdirSync(path.dirname(file), { recursive: true });
  fs.writeFileSync(file, pw);
  console.log(`Created the catalogue admin password in ${file}`);
  return pw;
}

async function call(url, body, token) {
  const res = await fetch(url, {
    method: body === undefined ? 'GET' : 'POST',
    headers: {
      'content-type': 'application/json',
      ...(token ? { authorization: `Bearer ${token}` } : {}),
    },
    body: body === undefined ? undefined : JSON.stringify(body),
  });
  const json = await res.json().catch(() => ({}));
  return { ok: res.ok, json };
}

async function signIn() {
  const password = adminPassword();
  const base = 'https://identitytoolkit.googleapis.com/v1/accounts';
  let r = await call(`${base}:signInWithPassword?key=${apiKey}`, { email: ADMIN, password, returnSecureToken: true });
  if (!r.ok && /EMAIL_NOT_FOUND|INVALID_LOGIN_CREDENTIALS/.test(r.json?.error?.message ?? '')) {
    const up = await call(`${base}:signUp?key=${apiKey}`, { email: ADMIN, password, returnSecureToken: true });
    if (up.ok) r = up;
  }
  if (!r.ok) throw new Error(`Admin sign-in failed: ${r.json?.error?.message}`);
  return r.json.idToken;
}

// JSON -> Firestore REST value.
function value(v) {
  if (v === null || v === undefined) return { nullValue: null };
  if (typeof v === 'string') return { stringValue: v };
  if (typeof v === 'boolean') return { booleanValue: v };
  if (typeof v === 'number') return Number.isInteger(v) ? { integerValue: String(v) } : { doubleValue: v };
  if (Array.isArray(v)) return { arrayValue: { values: v.map(value) } };
  return { mapValue: { fields: Object.fromEntries(Object.entries(v).map(([k, x]) => [k, value(x)])) } };
}

const docs = `projects/${projectId}/databases/(default)/documents`;
const api = `https://firestore.googleapis.com/v1/${docs}`;

const token = await signIn();
const products = JSON.parse(fs.readFileSync(path.join(app, 'assets/data/products.json'), 'utf8'));

const existing = new Set();
if (!reset) {
  let pageToken = '';
  do {
    const r = await call(`${api}/products?pageSize=300&mask.fieldPaths=stock${pageToken ? `&pageToken=${pageToken}` : ''}`, undefined, token);
    if (!r.ok) throw new Error(`Could not list products: ${r.json?.error?.message}`);
    for (const d of r.json.documents ?? []) existing.add(d.name.split('/').pop());
    pageToken = r.json.nextPageToken ?? '';
  } while (pageToken);
}

const todo = products.filter((p) => reset || !existing.has(String(p.id)));
for (let i = 0; i < todo.length; i += 200) {
  const writes = todo.slice(i, i + 200).map((p) => ({
    update: {
      name: `${docs}/products/${p.id}`,
      fields: value({ ...p, sold: Number.isInteger(p.sold) ? p.sold : 0 }).mapValue.fields,
    },
  }));
  const r = await call(`${api}:commit`, { writes }, token);
  if (!r.ok) throw new Error(`Writing products failed: ${r.json?.error?.message}`);
}
console.log(`Firestore project ${projectId}: ${todo.length} product(s) written, ${existing.size} already there.`);
