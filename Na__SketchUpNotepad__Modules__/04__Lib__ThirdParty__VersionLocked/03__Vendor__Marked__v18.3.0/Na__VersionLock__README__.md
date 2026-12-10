# marked, Version Locked (v18.3.0)

Folder: `03__Vendor__Marked__v18.3.0`

The Markdown parser behind the Notepad's View & Share tab and its baked PDFs. Do not upgrade it on its own: a new
version means a new folder, a fresh hash check and the MarkdownRender tests passing again.

| Item | Value |
|---|---|
| Package | `marked` 18.3.0 on npm |
| Published | 24-Nov-2026 (fetched 10-Dec-2026: the newest release at least two weeks old; 18.4.0 of 30-Nov-2026 was too new) |
| Upstream | https://github.com/markedjs/marked |
| Licence | MIT, in `marked.LICENSE.md` (the package's `LICENSE` file, byte for byte, renamed only) |
| npm tarball | `marked-18.3.0.tgz`, integrity `sha512-ed8zmPXlBb3UfGXN5iHMQyMhFpdqLgoV5umUXx/Q1R+FW3q8VpqpyoKUwlENL9appo2UMvNLURDVaT3AMOryGA==`, shasum `6d5806657a56567edc9e25beb436b9053b1738ea`, matching the registry's own `dist` record |
| Browser entry | `marked.umd.js` (the package's `lib/marked.umd.js`): a classic script that sets the `window.marked` global, so it loads from `file://` with a plain `<script src>` |
| Loaded by | `Na__SketchUpNotepad__UiLayout__.html`, before `Na__SketchUpNotepad__MarkdownRender__Main__.js`, its only caller |

## File Hashes (SHA-256)

| File | SHA-256 |
|---|---|
| `marked.umd.js` | `f8c7f128939415995e2219e8a84bec42fab27f5980d22e361339e6901da5eadf` |
| `marked.LICENSE.md` | `8e3a3f82f59a60958f56ca08f445647c32a4733dc7ca6c2c46f6eb898471ab9c` |

`marked.umd.js` was checked against three sources on 10-Dec-2026 and all three matched:
1. the npm tarball (integrity above);
2. `https://cdn.jsdelivr.net/npm/marked@18.3.0/lib/marked.umd.js`;
3. `https://unpkg.com/marked@18.3.0/lib/marked.umd.js`.

Read before filing: the build makes no network calls and uses no `eval`, `new Function` or dynamic `import`; its only
URLs are the upstream links in its header comment.

## How the Notepad Uses It

- A private `new marked.Marked()` instance, so the global defaults are never changed.
- GitHub-flavoured Markdown with single line breaks kept, because the notes are typed as plain text.
- Raw HTML in a note is escaped, never run: the dialog has a live bridge to SketchUp's Ruby.
- To check the hashes: `python -c "import hashlib,sys;[print(hashlib.sha256(open(f,'rb').read()).hexdigest(),f) for f in sys.argv[1:]]" marked.umd.js marked.LICENSE.md`
