# British English Dictionary (Marco A. G. Pinto), Version Locked (2026.09.01)

Folder: `02__Vendor__EnGbPinto__v2026.09.01`

The word list behind the Notepad's own British English spellcheck: Marco A. G. Pinto's English (GB) Hunspell
dictionary, the one LibreOffice and Firefox ship, in its `-ise` spelling (realise, organisation). It is read by the
nspell engine in `01__Vendor__Nspell__v2.1.5`. Do not upgrade it on its own: a new release means a new folder, a fresh
hash check, a fresh build and the SpellCheck tests passing again.

| Item | Value |
|---|---|
| Release | `2026.09.01`, published 01-Sep-2026 (fetched 10-Dec-2026: the newest release at least two weeks old) |
| Upstream | https://github.com/marcoagpinto/aoo-mozilla-en-dict |
| Download | `https://github.com/marcoagpinto/aoo-mozilla-en-dict/releases/download/2026.09.01/2026-09-01gb_ise.zip` |
| Spelling | British, `-ise` only: "realize" and "organization" are marked, with "realise" and "organisation" offered |
| Size | 285,215 entries in `en_GB.dic`; nspell holds 474,995 word forms once loaded |
| Licence | LGPL-3.0, in `LICENSE` (the repository's own, at the tag) and in `README_en_GB_ZA_US_CA_AU.txt` |
| Browser entry | `en_GB.wrapped.js`: the `.aff` and `.dic` as two JSON strings on `window.Na__Notepad.Vendor.EnGb` |
| Loaded by | `Na__SketchUpNotepad__SpellCheck__Engine__.js`, lazily through `Na__Notepad.Boot.loadScript` |

## Spelling: -ise, a Provisional Default

The notepad ships the `-ise` list (MANAGER's ruling, 10-Dec-2026, provisional until Adam confirms): realise and
organisation are right; realize and organization are marked, with the `-ise` form offered first.

Release 2026.09.01 has two other British lists, in the repository's own folders at the same tag:

| Variant | Folder at the tag | Accepts |
|---|---|---|
| `-ise` (shipped) | `en_GB (-ise)` | realise, organisation |
| `-ise` and `-ize` | `en_GB (-ise -ize)` (release asset `2026-09-01gb_both.zip`) | both spellings |
| `-ize` (Oxford) | `en_GB (-ize) (Oxford)` (asset `2026-09-01gb_oed_ize.zip`, files named `en_GB-oxendict.*`) | realize, organization |

To swap, only ONE file the page loads changes, `en_GB.wrapped.js`:
1. Vendor the variant's `en_GB.aff` and `en_GB.dic` in a folder of its own, such as
   `02__Vendor__EnGbPintoIseIze__v2026.09.01` (Oxford's two files renamed to `en_GB.*`), with its own README and hashes.
2. `node ..\01__Vendor__Nspell__v2.1.5\Na__VersionLock__BuildIife__.js <that folder>` writes its `en_GB.wrapped.js`.
3. Point `DictionaryScript` in the Engine's CONFIG block at it (one line), and run the three SpellCheck suites.

## Why This Dictionary

Measured on 10-Dec-2026 against 87 British and trade words and 26 misspellings and Americanisms (113 in all; rerun with
`96__DevTests\Na__SketchUpNotepad__DevTests__SpellCheck__Benchmark__.js`, which holds the lists and these numbers):

| Dictionary | Missed (good words marked wrong) | Let through (bad words accepted) | Verdict |
|---|---|---|---|
| Pinto en_GB 2026.09.01 | cill, rooflight, upstand, bargeboard | "gray" | Chosen: knows soffit, purlin, downpipe, orangery, architrave |
| SCOWL en_GB-ise 2026.02.25 | soffit, purlin, downpipe and more | "therefor" | Rejected: weaker on building words, and accepts Adam's own example |

The trade words Pinto lacks are in the Notepad's shipped starter list,
`05__Data__Dictionaries\Na__SketchUpNotepad__Dictionary__ArchitecturalTerms__.json`, not added here: the vendored
files stay exactly as published.

## Why a `.js` Wrapper

A page opened from `file://` cannot `fetch()` a local file in Chromium (CORE's Bridge notes the same), so the two
dictionary files are carried in a script. `en_GB.wrapped.js` holds them as JSON string literals, byte for byte, BOM
kept; `Na__VersionLock__BuildIife__.js` in the engine's folder writes it:

```text
node ..\01__Vendor__Nspell__v2.1.5\Na__VersionLock__BuildIife__.js
```

LGPL: the dictionary files ship here unmodified, with their licence, and anyone can swap in another release and run
the build again.

## File Hashes (SHA-256)

| File | Bytes | SHA-256 |
|---|---|---|
| `en_GB.aff` | 49716 | `829971e01e107e10e8f6279d641ba5ca3aa755395621f0dac01624c018d72751` |
| `en_GB.dic` | 1277640 | `36907fe10b62fe23b36942f2bff193f2a2eee1a76221b79396dac26f5a0f0b05` |
| `README_en_GB_ZA_US_CA_AU.txt` | 23311 | `9d3eab80d3fa3d7001156222f8859b7c64bfb7a5c9af20787a0e6f1a0f84edd8` |
| `LICENSE` | 7655 | `73dd453d54eaecec96ea89cca810c66a5d9b13cf209ab26ecd350af0cd9f84c7` |
| `en_GB.wrapped.js` | 1435992 | `0c53ce21c882888b327384298bc4339144de85e0bf502f69538cdabc363fc8ea` |

`en_GB.aff`, `en_GB.dic` and the README were checked against two sources on 10-Dec-2026 and all matched:
1. the release zip above;
2. the same files in the repository tree at the `2026.09.01` tag,
   `https://raw.githubusercontent.com/marcoagpinto/aoo-mozilla-en-dict/2026.09.01/en_GB%20(-ise)/<file>`.

Read before filing: plain word and affix lists, no code.
