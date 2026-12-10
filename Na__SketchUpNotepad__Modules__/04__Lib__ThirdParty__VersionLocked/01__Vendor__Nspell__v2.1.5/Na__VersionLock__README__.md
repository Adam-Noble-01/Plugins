# nspell, Version Locked (v2.1.5)

Folder: `01__Vendor__Nspell__v2.1.5`

The spelling engine behind the Notepad's own British English spellcheck. It reads a Hunspell dictionary (the one in
`02__Vendor__EnGbPinto__v2026.09.01`) and answers two questions: is this word right, and what might it have been.
Do not upgrade it on its own: a new version means a new folder, a fresh hash check, a fresh build and the SpellCheck
tests passing again.

| Item | Value |
|---|---|
| Package | `nspell` 2.1.5 on npm, with its one dependency `is-buffer` 2.0.5 |
| Published | nspell 17-Jan-2021, is-buffer 03-Nov-2020 (fetched 10-Dec-2026; 2.1.5 is still nspell's newest release) |
| Upstream | https://github.com/wooorm/nspell and https://github.com/feross/is-buffer |
| Licence | MIT, both: `01__Upstream__SourceAsFetched/nspell/license` and `01__Upstream__SourceAsFetched/is-buffer/LICENSE`, byte for byte |
| nspell tarball | `nspell-2.1.5.tgz`, integrity `sha512-PSStyugKMiD9mHmqI/CR5xXrSIGejUXPlo88FBRq5Og1kO5QwQ5Ilu8D8O5I/SHpoS+mibpw6uKA8rd3vXd2Sg==`, shasum `85d51ef71499da72d899f261d7399ea2fc607633`, SHA-256 `ac75b5de50e9766b2d99e8b0cab63fa12d4dbe91b04853ec051aa13502ceafc5` |
| is-buffer tarball | `is-buffer-2.0.5.tgz`, integrity `sha512-i2R6zNFDwgEHJyQUtJEk0XFi1i0dPFn/oqjK3/vPCcDeJvW5NQ83V8QbicfF1SupOaB0h8ntgBC2YiE7dfyctQ==`, shasum `ebc252e400d22ff8d77fa09888821a24a658c191`, SHA-256 `2cde04866539c2397671a21d79773d4b95e3a7ae6573ee106c1cd437950fc05e` |
| Browser entry | `nspell-2.1.5.iife.js`: a classic script that sets `window.Na__Notepad.Vendor.NSpell`, so it loads from `file://` |
| Loaded by | `Na__SketchUpNotepad__SpellCheck__Engine__.js`, lazily through `Na__Notepad.Boot.loadScript`, after the note is on screen |

## Why This Engine

Three were measured on 10-Dec-2026 in Node 22 with the same British word lists (90 good words, 26 misspellings):

| Engine | Load | Worst suggestion | Verdict |
|---|---|---|---|
| nspell 2.1.5 | 0.43 s, about 68 MB | 10 ms | Chosen: correct answers, fast, no Workers or modules needed |
| Typo.js 2.0.0 | similar | 2.77 s for one word | Rejected: a right click would freeze the notepad |
| Chromium's own checker | none | n/a | Rejected by Adam: it is what the notepad used, and it flags British words |

nspell's own suggestion order is weak ("teh" gave "ten" first, "foward" gave "coward"), so the Engine re-ranks its
candidates with a typing-error model. That code is the Notepad's own, in the Engine file; nothing here is changed.

## Folder Contents

- `01__Upstream__SourceAsFetched/nspell/` and `.../is-buffer/`: the published package files, unmodified (tests and
  dotfiles left out). The folder follows the house pattern; the two package folders and every file inside keep their
  published names, so they can be compared with npm file for file.
- `Na__VersionLock__BuildIife__.js`: the build. No bundler is downloaded or run; it wraps each CommonJS module in one
  IIFE with a ten-line `require`, and also writes the dictionary wrapper in the next folder.
- `nspell-2.1.5.iife.js`: the built file the page loads.

To rebuild (the output must match the hashes below byte for byte; it does, run twice from two different folders on
10-Dec-2026):

```text
node Na__VersionLock__BuildIife__.js
```

Given a dictionary folder, the same script wraps that folder's `en_GB.aff` and `en_GB.dic` instead: how another
spelling variant is swapped in (see the dictionary's README, section "Spelling: -ise, a Provisional Default").

## File Hashes (SHA-256)

| File | Bytes | SHA-256 |
|---|---|---|
| `nspell-2.1.5.iife.js` | 30274 | `50788ea5298ff664fc2fde7e10041b4191f7b26677e8e4db671c69f3e8191146` |
| `Na__VersionLock__BuildIife__.js` | 8167 | `b063d31cc533b970fe14a3bcf4d792bf673ec533e0b36842cf0d6e2f2ffa30e1` |
| `01__Upstream__SourceAsFetched/is-buffer/LICENSE` | 1081 | `c7cc929b57080f4b9d0c6cf57669f0463fc5b39906344dfc8d3bc43426b30eac` |
| `01__Upstream__SourceAsFetched/is-buffer/README.md` | 1777 | `46944eb7e983a4de439ec7ae80901fe1ff9a00eb66f8ff220c4eeba5d93e685f` |
| `01__Upstream__SourceAsFetched/is-buffer/index.js` | 301 | `ac6e4f458a75a01d177462b89912166e53c6adeb55d7ddbc25991c11501722fb` |
| `01__Upstream__SourceAsFetched/is-buffer/package.json` | 1365 | `79325587cb7a4e56a8bb43343b6cc98ebed94f36f79ec9f10baad9deef52bfda` |
| `01__Upstream__SourceAsFetched/nspell/changelog.md` | 119 | `2f82e786cd5d73e8250356003f63ff0ef201b61e88d9ccf6f4cd58d2daa40c6e` |
| `01__Upstream__SourceAsFetched/nspell/lib/add.js` | 249 | `e4b36d59aadb188b5237a8eb73dc014a8ab041bee906d792382b728d0b6601e5` |
| `01__Upstream__SourceAsFetched/nspell/lib/correct.js` | 172 | `396edb94b30636874c9bff5f0f554b2227bdcdff6b4e45a0e1e6676c36a618fc` |
| `01__Upstream__SourceAsFetched/nspell/lib/dictionary.js` | 707 | `038b7227bb8c47543d377206e156e5cc69968dda5c528b1ad0d0b2018ddc02aa` |
| `01__Upstream__SourceAsFetched/nspell/lib/index.js` | 1512 | `635a2a22f330137a60aa0c3c9be7016f3264f6067b15e757e8c6ca204907e34d` |
| `01__Upstream__SourceAsFetched/nspell/lib/personal.js` | 818 | `71b692e11e1aa64236fbfec8a7254b5241477869ae4e5ff3ae71c9f8888f8d08` |
| `01__Upstream__SourceAsFetched/nspell/lib/remove.js` | 162 | `8ad01564aea88bf0fd1ffa9683b4892fbc4fb508038a98a6f0161d2a7f273fac` |
| `01__Upstream__SourceAsFetched/nspell/lib/spell.js` | 557 | `17d770cda8ae7249d5f24f8d57f1ca85708dcd4f6e63edaff110486a801f2a71` |
| `01__Upstream__SourceAsFetched/nspell/lib/suggest.js` | 8440 | `5fb302aea501bad7dfdebd40bb7ec365edd0c7ee0729e604d74c356f0afdaf8f` |
| `01__Upstream__SourceAsFetched/nspell/lib/util/add.js` | 2027 | `5fddb153a9d0a9e4129459f6a30e35d02c6b1302f892a1f5b142087eed3992f2` |
| `01__Upstream__SourceAsFetched/nspell/lib/util/affix.js` | 5979 | `270c6046bef8aef3387b3e6a16182e7ee28d5a57db5eac5a945d63b5f9687232` |
| `01__Upstream__SourceAsFetched/nspell/lib/util/apply.js` | 850 | `6b34fead3f3b49c8366a1dd81e97e143aab43ce4799fa1d012439970c6f5c707` |
| `01__Upstream__SourceAsFetched/nspell/lib/util/casing.js` | 468 | `7e34755959a9d48144c90db5684c8a517d333829ec434f43bd734fcf6aab27ef` |
| `01__Upstream__SourceAsFetched/nspell/lib/util/dictionary.js` | 1852 | `34fd43a5901faeb6496601fff96664fff6031b3161d780d8cecfd94c7872445d` |
| `01__Upstream__SourceAsFetched/nspell/lib/util/exact.js` | 525 | `3ed34856438898ee28e2d40fd2b87b3a559cf1e962b10ceda771fd4600d52f8f` |
| `01__Upstream__SourceAsFetched/nspell/lib/util/flag.js` | 184 | `a199d9a409f533c9fcffaa6e6b057cefd61fe18df849c9aa9c3103da605f77c8` |
| `01__Upstream__SourceAsFetched/nspell/lib/util/form.js` | 1240 | `bc5cd8513bd8a92ef74053439a9eded541387e8311ef96a1b99561a283b6302d` |
| `01__Upstream__SourceAsFetched/nspell/lib/util/normalize.js` | 260 | `2780fb0a8a6a10185484ba82bd9c177e9bdcbabbb9d45d52be32d9d5e4f1c787` |
| `01__Upstream__SourceAsFetched/nspell/lib/util/rule-codes.js` | 571 | `553ee7d2fdfd34f57d61d01575757f07e0daceb3265521bc26517f22e132aa84` |
| `01__Upstream__SourceAsFetched/nspell/lib/word-characters.js` | 160 | `8846974179567339af1d0e007395875c070d7f38205c95cc11ab00f94f902906` |
| `01__Upstream__SourceAsFetched/nspell/license` | 1099 | `ca4662cb5d1b738fbe5350c0d5485ba11773b4b7208974082ae6e129a52d631d` |
| `01__Upstream__SourceAsFetched/nspell/package.json` | 2394 | `5f4c5cf282bf0bd3ce44ed4f54683eb59f548879accdfca09a800bc46e573e0c` |
| `01__Upstream__SourceAsFetched/nspell/readme.md` | 12068 | `f14c6a250a33f53220272a7414adf8a25135f5d17d253bd65ffd8d4317a4a9ee` |

Every upstream file was checked against two sources on 10-Dec-2026 and all matched:
1. the npm tarballs, whose bytes match the registry's own `dist.integrity` above;
2. the same file from `https://cdn.jsdelivr.net/npm/nspell@2.1.5/<file>` and `https://cdn.jsdelivr.net/npm/is-buffer@2.0.5/<file>`.

Read before filing: no network calls, no `eval`, no `new Function`, no dynamic `import`, no globals of its own; the
build adds only `window.Na__Notepad.Vendor.NSpell`.

## Known Quirks (Worked Round in the Engine)

1. `dictionary()` skips the first line of a `.dic` (its word count), as Hunspell does.
2. Loading a dictionary twice breaks its compound rules (they turn into RegExps on the first load), so the Engine
   builds the checker in ONE call: a single pause of about half a second, once per window, after the note is shown.
3. `add(word)` only accepts a word nspell can store; the Engine keeps its own set of the user's words as well, so a
   word nspell refuses is still accepted.
