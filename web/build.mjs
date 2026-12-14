// SPDX-License-Identifier: GPL-2.0-or-later
//
// Puts the site together in web/public: the pages' own files, and 7-Zip from
// the 7z-wasm package (which reads RAR and 7z for the game card page) as
// vendor/. `npm run build` runs it; Vercel does so at every deployment.
import { cpSync, mkdirSync, rmSync } from 'node:fs';

const site = ['index.html', 'cards.html', 'style.css', 'favicon.svg', 'app.js', 'unpack.js', 'card.js', 'cards.js', 'NGage-QD.zip'];
const sevenZip = ['7zz.umd.js', '7zz.wasm', 'License.txt', 'unRarLicense.txt'];

rmSync('public', { recursive: true, force: true });
mkdirSync('public/vendor', { recursive: true });
for (const f of site) cpSync(f, 'public/' + f);
for (const f of sevenZip) cpSync('node_modules/7z-wasm/' + f, 'public/vendor/' + f);
console.log('public/: ' + site.length + ' files of the site, ' + sevenZip.length + ' of 7z-wasm');
