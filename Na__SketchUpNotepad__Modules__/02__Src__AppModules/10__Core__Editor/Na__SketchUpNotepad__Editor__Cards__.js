// =============================================================================
// NA SKETCHUP NOTEPAD - CORE EDITOR - CARDS
// =============================================================================
//
// FILE       : Na__SketchUpNotepad__Editor__Cards__.js
// NAMESPACE  : window.Na__Notepad.Fold (pure) and window.Na__Notepad.Cards
// MODULE     : Cards
// AUTHOR     : Noble Architecture
// PURPOSE    : Show each picture line, camera capture and object capture in
//              the Notes editor as ONE slim card, while the note itself, the
//              saved text and every other system keep the full text
// CREATED    : 10-Dec-2026
//
// DESCRIPTION:
// - Adam, 10-Dec-2026: "The camera stats takje up dtoo much space in the
//   editor and the image shorthand is uggly ... it feels like 10% my test 90%
//   json". Contract: 95__DevReports\...AgentContract__EditorCards__.md.
// - THE FOLD: the textarea holds the VIEW text, in which every folded block is
//   ONE private-use character (U+E000 to U+F8FF). The session's fold map says
//   which block each character stands for. getText() expands the view back to
//   the full note, so the saved note is exactly what 1.0.1 saved.
// - THE MAP IS NEVER EMPTIED in a session and an entry never changes, so
//   Ctrl+Z can bring back a card deleted long ago. A character is reused only
//   for the SAME source, and never twice in one view, so the map stays small
//   when Adam switches between models.
// - WHAT FOLDS (whole lines only, contract 2.3): a line holding only a picture
//   token; "#### Camera Capture:", "#### Objects for Agents:" or (1.0.3)
//   "#### Library Asset:" through the closing fence of the first fenced block
//   after it. Fences follow Markdown: a picture line inside a code block is
//   code, not a card, as View & Share shows it.
// - CLICK ACTIONS (1.0.3): a click on a card opens the Block Viewer, unless a
//   system has claimed its kind with Cards.setClickAction(kind, { run, title }).
//   The card's Open button always opens the viewer. LIBRARY ASSET claims
//   'asset': a click shows the asset in the Component Editor's Gallery.
// - THE CARD LAYER sits above the textarea. Each card is drawn on the line of
//   its character, measured from the backdrop (which paints the view text),
//   and scrolls with the field. Only the cards take the pointer.
// - Region 1 to 3 are pure (no DOM): node tests load this file on its own.
//
// WINDOW GLOBALS : Na__Notepad.Fold, Na__Notepad.Cards (contract 4.2)
//
// =============================================================================

(function () {
    'use strict';

    const Na__Root = (typeof window !== 'undefined') ? window : globalThis;
    Na__Root.Na__Notepad = Na__Root.Na__Notepad || {};
    const NS = Na__Root.Na__Notepad;

// -----------------------------------------------------------------------------
// REGION | Constants
// -----------------------------------------------------------------------------

    const Na__Fold__FIRST_CHAR  = 0xE000;                                         // <-- The Basic Multilingual Plane's private-use area: one UTF-16 unit each
    const Na__Fold__LAST_CHAR   = 0xF8FF;
    const Na__Fold__CARD_CHARS  = /[\uE000-\uF8FF]/g;
    const Na__Fold__HEADING     = /^#### (Camera Capture|Objects for Agents|Library Asset):/;   // <-- CAPTURE's two headings and LIBRARY ASSET's (1.0.3), at the very start of a line
    const Na__Fold__IMAGE_LINE  = /^[ \t]*!\[([^\]\n]*)\]\(nbimg:(IMG_[0-9a-f]{8})\)[ \t]*$/;   // <-- TextRules.IMAGE_TOKEN alone on its line
    const Na__Fold__FENCE_OPEN  = /^ {0,3}(`{3,}|~{3,})(.*)$/;                     // <-- Markdown's fence: three or more, up to three spaces in
    const Na__Fold__BLANK       = /^[ \t]*$/;
    const Na__Fold__TIME        = /\s*\(([^()]*)\)\s*$/;                           // <-- "(10-Dec-2026 12:15)" at the end of a heading
    const Na__Fold__KIND_OF     = { 'Camera Capture' : 'camera', 'Objects for Agents' : 'objects', 'Library Asset' : 'asset' };
    const Na__Fold__SEPARATOR   = ' ' + String.fromCharCode(0xB7) + ' ';            // <-- " · ": an asset heading's code, then its name

    const Na__Cards__LAYER_ID     = 'Na__Notepad__Editor__Cards';
    const Na__Cards__ANCHOR_CLASS = 'na-notepad__card-anchor';
    const Na__Cards__ICON_FOLDER  = '01__AppAssets__SketchUpNotepad/';
    const Na__Cards__ICONS        = {
        image   : 'Na__SketchUpNotepad__Icon__CardImage__.svg',
        camera  : 'Na__SketchUpNotepad__Icon__CardCamera__.svg',
        objects : 'Na__SketchUpNotepad__Icon__CardObjects__.svg',
        asset   : 'Na__SketchUpNotepad__Icon__CardAsset__.svg'                      // <-- 1.0.3: the Component Editor's Gallery tiles, one picked
    };
    const Na__Cards__LABELS       = { image : 'Image', camera : 'Camera', objects : 'Objects', asset : 'Asset' };
    const Na__Cards__NO_SCENE     = 'Live view';                                    // <-- Contract 2.4.2: a capture with no scene
    const Na__Cards__MISSING      = 'missing';                                      // <-- Contract 2.4.1: a picture not in the store
    const Na__Cards__MARKED       = /^\s*Marked Up\b/i;                              // <-- 1.0.5: the Image Viewer's Snapshot with marks (Adam, 11-Dec-2026)
    const Na__Cards__MARKED_LABEL = 'Marked Up Image';

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | 1. Finding the Blocks That Fold (Pure)
// -----------------------------------------------------------------------------

    // HELPER FUNCTION | Split a Text Into Lines With Their Offsets
    // ------------------------------------------------------------
    function Na__Fold__Lines(text) {
        const lines = [];
        let start = 0;
        while (start <= text.length) {
            let end = text.indexOf('\n', start);
            if (end === -1) end = text.length;
            lines.push({ start : start, end : end, text : text.slice(start, end) });
            start = end + 1;
        }
        return lines;
    }
    // ------------------------------------------------------------


    // HELPER FUNCTION | Does This Line Open a Fence? Returns { mark, length } or null
    // ------------------------------------------------------------
    function Na__Fold__Opens(line) {
        const match = Na__Fold__FENCE_OPEN.exec(line);
        if (!match) return null;
        if (match[1].charAt(0) === '`' && match[2].indexOf('`') !== -1) return null;   // <-- A backtick fence's info text holds no backtick (Markdown)
        return { mark : match[1].charAt(0), length : match[1].length };
    }
    // ------------------------------------------------------------


    // HELPER FUNCTION | Does This Line Close the Open Fence?
    // ------------------------------------------------------------
    // The same mark, at least as long (CAPTURE's na_fence_for may use four or
    // more backticks), with nothing but spaces after it.
    // ------------------------------------------------------------
    function Na__Fold__Closes(line, fence) {
        const match = /^ {0,3}(`{3,}|~{3,})[ \t]*$/.exec(line);
        return !!match && match[1].charAt(0) === fence.mark && match[1].length >= fence.length;
    }
    // ------------------------------------------------------------


    // FUNCTION | Every Block in a Text That Folds Into a Card
    // ------------------------------------------------------------
    // @param  {string}   text     A full note, or a view text holding cards
    // @param  {function} isCard   fn(character) -> true for a card character;
    //                             a card is an ordinary line to this scan and
    //                             never folds into another card
    // @return {Array<{start, end, kind}>} In order; end excludes the newline
    // ------------------------------------------------------------
    function Na__Fold__Scan(text, isCard) {
        const value  = String(text == null ? '' : text);
        const lines  = Na__Fold__Lines(value);
        const blocks = [];
        let fence    = null;
        for (let i = 0; i < lines.length; i++) {
            const line = lines[i].text;
            if (fence) {
                if (Na__Fold__Closes(line, fence)) fence = null;
                continue;
            }
            const heading = Na__Fold__HEADING.exec(line);
            if (heading) {
                let j = i + 1;
                while (j < lines.length && Na__Fold__BLANK.test(lines[j].text)) j += 1;   // <-- Blank lines between the heading and its fence are allowed
                const open = j < lines.length ? Na__Fold__Opens(lines[j].text) : null;
                if (open) {
                    let k = j + 1;
                    while (k < lines.length && !Na__Fold__Closes(lines[k].text, open)) k += 1;
                    if (k < lines.length) {
                        const block = { start : lines[i].start, end : lines[k].end, kind : Na__Fold__KIND_OF[heading[1]] };
                        if (!Na__Fold__HasCard(value, block, isCard)) blocks.push(block);
                        i = k;
                        continue;
                    }
                }
                continue;                                                            // <-- No fence, or never closed: the heading stays text (contract 2.3.4)
            }
            const open = Na__Fold__Opens(line);
            if (open) { fence = open; continue; }                                    // <-- An ordinary code block: nothing inside it folds
            if (Na__Fold__IMAGE_LINE.test(line)) blocks.push({ start : lines[i].start, end : lines[i].end, kind : 'image' });
        }
        return blocks;
    }
    // ------------------------------------------------------------


    // HELPER FUNCTION | Does a Block Hold a Card Already? (Then It Never Folds)
    // ------------------------------------------------------------
    function Na__Fold__HasCard(text, block, isCard) {
        if (typeof isCard !== 'function') return false;
        Na__Fold__CARD_CHARS.lastIndex = block.start;
        let match;
        while ((match = Na__Fold__CARD_CHARS.exec(text)) !== null && match.index < block.end) {
            if (isCard(match[0])) { Na__Fold__CARD_CHARS.lastIndex = 0; return true; }
        }
        Na__Fold__CARD_CHARS.lastIndex = 0;
        return false;
    }
    // ------------------------------------------------------------

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | 2. The Fold Map: Folding, Expanding, Offsets (Pure)
// -----------------------------------------------------------------------------

    // FUNCTION | A New, Empty Fold Map (One per Editor, Kept for the Session)
    // ------------------------------------------------------------
    function Na__Fold__CreateMap() {
        return {
            ByChar    : new Map(),                                                  // <-- character -> { source, kind }; never changed once set
            BySource  : new Map(),                                                  // <-- source -> [characters], for reuse on the same source
            Reserved  : new Set(),                                                  // <-- Private-use characters Adam's own text holds: never handed out
            Next      : Na__Fold__FIRST_CHAR,
            IndexMemo : null,
            FullMemo  : null
        };
    }
    // ------------------------------------------------------------


    // FUNCTION | Is This Character a Card?
    // ------------------------------------------------------------
    function Na__Fold__IsCard(map, character) {
        return !!character && map.ByChar.has(character);
    }
    // ------------------------------------------------------------


    // FUNCTION | Keep Out of the Way of Private-Use Characters in a Full Text
    // ------------------------------------------------------------
    // @return {Array<string>} characters that were ALREADY cards: a full text
    //         holding one cannot be read safely (logged by the caller)
    // ------------------------------------------------------------
    function Na__Fold__Reserve(map, fullText) {
        const clashes = [];
        const found   = String(fullText || '').match(Na__Fold__CARD_CHARS) || [];
        found.forEach(function (character) {
            if (map.ByChar.has(character)) { if (clashes.indexOf(character) === -1) clashes.push(character); }
            else map.Reserved.add(character);
        });
        return clashes;
    }
    // ------------------------------------------------------------


    // FUNCTION | The Character for a Block: the Same Source's Own, or a New One
    // ------------------------------------------------------------
    // @param  {Set<string>} inUse  Characters this view already shows
    // @return {string|null}        null when all 6,400 are used (the block then
    //                              stays text: nothing is lost)
    // ------------------------------------------------------------
    function Na__Fold__Allocate(map, source, kind, inUse) {
        const known = map.BySource.get(source);
        if (known) {
            for (let i = 0; i < known.length; i++) if (!inUse.has(known[i])) return known[i];
        }
        while (map.Next <= Na__Fold__LAST_CHAR) {
            const character = String.fromCharCode(map.Next);
            map.Next += 1;
            if (map.Reserved.has(character) || map.ByChar.has(character) || inUse.has(character)) continue;
            map.ByChar.set(character, { source : source, kind : kind });
            if (known) known.push(character); else map.BySource.set(source, [character]);
            return character;
        }
        return null;
    }
    // ------------------------------------------------------------


    // HELPER FUNCTION | The Card Characters a Text Holds
    // ------------------------------------------------------------
    function Na__Fold__CardsIn(map, text) {
        const set   = new Set();
        const found = String(text || '').match(Na__Fold__CARD_CHARS) || [];
        found.forEach(function (character) { if (map.ByChar.has(character)) set.add(character); });
        return set;
    }
    // ------------------------------------------------------------


    // FUNCTION | Fold Every Block in a Text
    // ------------------------------------------------------------
    // @param  {string}      text   A full note, or part of a view
    // @param  {Set<string>} inUse  Characters shown elsewhere in the view
    // @param  {function}    keep   Optional fn(block) -> false to leave a block as text
    // @return {string} The view text
    // ------------------------------------------------------------
    function Na__Fold__FoldText(map, text, inUse, keep) {
        const value  = String(text == null ? '' : text);
        const used   = new Set(inUse || []);
        Na__Fold__CardsIn(map, value).forEach(function (character) { used.add(character); });
        const blocks = Na__Fold__Scan(value, function (character) { return map.ByChar.has(character); });
        let out  = '';
        let last = 0;
        blocks.forEach(function (block) {
            if (typeof keep === 'function' && keep(block) === false) return;
            const character = Na__Fold__Allocate(map, value.slice(block.start, block.end), block.kind, used);
            if (!character) return;
            used.add(character);
            out += value.slice(last, block.start) + character;
            last = block.end;
        });
        return out + value.slice(last);
    }
    // ------------------------------------------------------------


    // FUNCTION | Expand a View Text to the Full Note
    // ------------------------------------------------------------
    function Na__Fold__Expand(map, view) {
        const value = String(view == null ? '' : view);
        if (map.FullMemo && map.FullMemo.view === value) return map.FullMemo.full;
        const full = value.replace(Na__Fold__CARD_CHARS, function (character) {
            const entry = map.ByChar.get(character);
            return entry ? entry.source : character;
        });
        map.FullMemo = { view : value, full : full };
        return full;
    }
    // ------------------------------------------------------------


    // FUNCTION | Where Each Card Sits in a View, and in the Full Note
    // ------------------------------------------------------------
    // @return {{cards: Array<{character, view, full, length, kind}>, fullLength}}
    // ------------------------------------------------------------
    function Na__Fold__Index(map, view) {
        const value = String(view == null ? '' : view);
        if (map.IndexMemo && map.IndexMemo.view === value) return map.IndexMemo.index;
        const cards = [];
        let extra   = 0;
        let match;
        Na__Fold__CARD_CHARS.lastIndex = 0;
        while ((match = Na__Fold__CARD_CHARS.exec(value)) !== null) {
            const entry = map.ByChar.get(match[0]);
            if (!entry) continue;
            cards.push({ character : match[0], view : match.index, full : match.index + extra, length : entry.source.length, kind : entry.kind });
            extra += entry.source.length - 1;
        }
        Na__Fold__CARD_CHARS.lastIndex = 0;
        const index = { cards : cards, fullLength : value.length + extra };
        map.IndexMemo = { view : value, index : index };
        return index;
    }
    // ------------------------------------------------------------


    // HELPER FUNCTION | The Last Card Whose Key Is Below a Value (Binary Search)
    // ------------------------------------------------------------
    function Na__Fold__LastBefore(cards, key, value) {
        let low = 0, high = cards.length - 1, found = -1;
        while (low <= high) {
            const middle = (low + high) >> 1;
            if (cards[middle][key] < value) { found = middle; low = middle + 1; }
            else high = middle - 1;
        }
        return found;
    }
    // ------------------------------------------------------------


    // FUNCTION | A View Offset as a Full-Note Offset
    // ------------------------------------------------------------
    function Na__Fold__ToFull(map, view, offset) {
        const index = Na__Fold__Index(map, view);
        const at    = Math.max(0, Math.min(String(view || '').length, Math.floor(Number(offset) || 0)));
        const i     = Na__Fold__LastBefore(index.cards, 'view', at);
        if (i === -1) return at;
        const card = index.cards[i];
        return card.full + card.length + (at - card.view - 1);
    }
    // ------------------------------------------------------------


    // FUNCTION | A Full-Note Offset as a View Offset
    // ------------------------------------------------------------
    // @param {string} bias  'start' or 'end': where an offset INSIDE a card's
    //                       block lands (before or after its character)
    // ------------------------------------------------------------
    function Na__Fold__ToView(map, view, offset, bias) {
        const index = Na__Fold__Index(map, view);
        const at    = Math.max(0, Math.min(index.fullLength, Math.floor(Number(offset) || 0)));
        const i     = Na__Fold__LastBefore(index.cards, 'full', at + 1);              // <-- The last card starting at or before the offset
        if (i === -1) return at;
        const card = index.cards[i];
        if (at === card.full) return card.view;
        if (at < card.full + card.length) return bias === 'end' ? card.view + 1 : card.view;
        return card.view + 1 + (at - card.full - card.length);
    }
    // ------------------------------------------------------------


    // FUNCTION | The Card Whose Block Has an Offset Strictly Inside It, or Null
    // ------------------------------------------------------------
    function Na__Fold__CardInside(map, view, offset) {
        const index = Na__Fold__Index(map, view);
        const i     = Na__Fold__LastBefore(index.cards, 'full', offset);
        if (i === -1) return null;
        const card = index.cards[i];
        return (offset > card.full && offset < card.full + card.length) ? card : null;
    }
    // ------------------------------------------------------------


    // FUNCTION | Fold a Piece of Full Text That Will Replace View [from, to)
    // ------------------------------------------------------------
    // The piece is read with the rest of its first and last lines, so a block
    // folds only when it stands on whole lines in the note. A card is never
    // left sharing a line: a newline is added between it and any text.
    // @return {string} The view text to put in
    // ------------------------------------------------------------
    function Na__Fold__FoldPiece(map, view, from, to, piece) {
        const isCard = function (character) { return map.ByChar.has(character); };
        let text = String(piece == null ? '' : piece);
        if (text.length) {
            if (from > 0 && isCard(view.charAt(from - 1)) && text.charAt(0) !== '\n') text = '\n' + text;
            if (to < view.length && isCard(view.charAt(to)) && text.charAt(text.length - 1) !== '\n') text += '\n';
        }
        const lineStart = view.lastIndexOf('\n', from - 1) + 1;
        let lineEnd     = view.indexOf('\n', to);
        if (lineEnd === -1) lineEnd = view.length;
        const prefix = view.slice(lineStart, from);
        const suffix = view.slice(to, lineEnd);
        const inUse  = new Set();
        Na__Fold__Index(map, view).cards.forEach(function (card) { if (card.view < from || card.view >= to) inUse.add(card.character); });
        const blocks = Na__Fold__Scan(prefix + text + suffix, isCard).filter(function (block) {
            return block.start >= prefix.length && block.end <= prefix.length + text.length;
        });
        let out  = '';
        let last = 0;
        blocks.forEach(function (block) {
            const start     = block.start - prefix.length;
            const end       = block.end - prefix.length;
            const character = Na__Fold__Allocate(map, text.slice(start, end), block.kind, inUse);
            if (!character) return;
            inUse.add(character);
            out += text.slice(last, start) + character;
            last = end;
        });
        out += text.slice(last);
        if (out.length && isCard(out.charAt(out.length - 1)) && to >= view.length) out += '\n';   // <-- A card at the very end still gets a line below it (contract 2.8)
        return out;
    }
    // ------------------------------------------------------------


    // FUNCTION | Expand Any Card Characters in Text Coming In (Paste, Drop)
    // ------------------------------------------------------------
    // A card character that reaches the note from outside would stand for a
    // block it was never meant to; its block's text goes in instead.
    // ------------------------------------------------------------
    function Na__Fold__Sanitise(map, text) {
        return Na__Fold__Expand(map, String(text == null ? '' : text).replace(/\r\n?/g, '\n'));
    }
    // ------------------------------------------------------------

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | 3. What a Card Says (Pure)
// -----------------------------------------------------------------------------

    // FUNCTION | The Words on a Card From Its Block
    // ------------------------------------------------------------
    // @return {{ref, detail, imageId, caption}}
    //   Image:   ref IMG_ced6a80d, detail the caption
    //   Camera:  ref the scene (or "Live view"), detail the time
    //   Objects: ref "3 objects", detail the time
    //   Asset:   ref the code, detail the name ("#### Library Asset: 11_2401 ·
    //            CutStone Column"); no code: ref the name. No time is read, so
    //            a name ending in brackets keeps them.
    // ------------------------------------------------------------
    function Na__Fold__Describe(source, kind) {
        const first = String(source || '').split('\n')[0];
        if (kind === 'image') {
            const match = Na__Fold__IMAGE_LINE.exec(first);
            return { ref : match ? match[2] : '', detail : match ? match[1].trim() : '', imageId : match ? match[2] : '', caption : match ? match[1] : '' };
        }
        if (kind === 'asset') {
            const title = first.replace(/^#### [^:]*:\s*/, '').trim();
            const cut   = title.indexOf(Na__Fold__SEPARATOR);
            if (cut === -1) return { ref : title, detail : '', imageId : '', caption : '' };
            return { ref : title.slice(0, cut).trim(), detail : title.slice(cut + Na__Fold__SEPARATOR.length).trim(), imageId : '', caption : '' };
        }
        let rest  = first.replace(/^#### [^:]*:\s*/, '');
        const time = Na__Fold__TIME.exec(rest);
        const when = time ? time[1].trim() : '';
        if (time) rest = rest.slice(0, time.index);
        rest = rest.trim();
        if (kind === 'camera' && (!rest || rest === 'no scene')) rest = Na__Cards__NO_SCENE;
        return { ref : rest, detail : when, imageId : '', caption : '' };
    }
    // ------------------------------------------------------------


    // FUNCTION | Number to Two Digits (Card 01)
    // ------------------------------------------------------------
    function Na__Fold__Pad(n) {
        return n ? String(n).padStart(2, '0') : '';
    }
    // ------------------------------------------------------------

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | 4. The Card Layer (DOM)
// -----------------------------------------------------------------------------

    const Na__Cards__State = {
        Editor     : null,                                                         // <-- CORE's private hooks, given by Editor.init
        Layer      : null,
        Inner      : null,
        Elements   : new Map(),                                                    // <-- id -> the card's element, kept while the card stays
        List       : [],
        ListKey    : '',
        Listeners  : [],
        NumberMemo : null,
        Actions    : new Map()                                                     // <-- kind -> { run(card), title(card) }: a system's click on the card's body (1.0.3)
    };


    // HELPER FUNCTION | A Card's Id From Its Character
    // ------------------------------------------------------------
    function Na__Cards__IdOf(character) {
        return 'card-' + character.charCodeAt(0).toString(16);
    }
    // ------------------------------------------------------------


    // HELPER FUNCTION | The Images Tab's Own Numbers (Markdown's Walk, Not a Copy)
    // ------------------------------------------------------------
    // Contract 2.4.1: by first appearance in the full note. Lexing a long note
    // on every key would be slow, so the numbers are kept until the pictures
    // named, or the fences around them, change.
    // ------------------------------------------------------------
    function Na__Cards__ImageNumbers(full) {
        const key  = (full.match(/nbimg:IMG_[0-9a-f]{8}|^ {0,3}(?:`{3,}|~{3,})/gm) || []).join('|');
        const memo = Na__Cards__State.NumberMemo;
        if (memo && memo.key === key) return memo.numbers;
        const numbers = {};
        const md      = NS.Markdown;
        if (md && typeof md.collectImages === 'function') {
            try { (md.collectImages(full) || []).forEach(function (image) { numbers[image.id] = image.n; }); }
            catch (error) { console.error('[Na Notepad] Picture numbers failed:', error); }
        }
        Na__Cards__State.NumberMemo = { key : key, numbers : numbers };
        return numbers;
    }
    // ------------------------------------------------------------


    // FUNCTION | Every Card in the Note, in Order (Contract 4.2)
    // ------------------------------------------------------------
    // @return {Array<{id, kind, number, ref, detail, source, imageId, caption, missing}>}
    // ------------------------------------------------------------
    function Na__Cards__BuildList() {
        const editor = Na__Cards__State.Editor;
        if (!editor) return [];
        const map     = editor.map;
        const view    = editor.view();
        const index   = Na__Fold__Index(map, view);
        const counts  = { camera : 0, objects : 0, image : 0, asset : 0 };
        const numbers = index.cards.some(function (card) { return card.kind === 'image'; }) ? Na__Cards__ImageNumbers(editor.fullText()) : {};
        const images  = NS.Images;
        return index.cards.map(function (card) {
            const source = map.ByChar.get(card.character).source;
            const words  = Na__Fold__Describe(source, card.kind);
            counts[card.kind] = (counts[card.kind] || 0) + 1;
            let number   = counts[card.kind];
            let missing  = false;
            let marked   = false;
            if (card.kind === 'image') {
                number  = numbers[words.imageId] || 0;
                missing = !!(images && images.received && typeof images.has === 'function' && !images.has(words.imageId));
                const kept = images && typeof images.get === 'function' ? images.get(words.imageId) : null;
                marked  = Na__Cards__MARKED.test(words.caption) || !!(kept && Na__Cards__MARKED.test(String(kept.caption || '')));
            }
            return {
                id      : Na__Cards__IdOf(card.character),
                kind    : card.kind,
                number  : number,
                label   : (marked ? Na__Cards__MARKED_LABEL : Na__Cards__LABELS[card.kind]) + (number ? ' ' + Na__Fold__Pad(number) : ''),
                marked  : marked,
                ref     : words.ref,
                detail  : missing ? Na__Cards__MISSING : (marked ? words.detail.replace(/^\s*Marked Up\s*:?\s*/i, '') : words.detail),   // <-- The label says Marked Up: not twice
                source  : source,
                imageId : words.imageId,
                caption : words.caption,
                missing : missing
            };
        });
    }
    // ------------------------------------------------------------


    // HELPER FUNCTION | One Element
    // ------------------------------------------------------------
    function Na__Cards__El(tag, className, text) {
        const el = document.createElement(tag);
        if (className) el.className = className;
        if (text != null) el.textContent = text;
        return el;
    }
    // ------------------------------------------------------------


    // HELPER FUNCTION | Build or Refresh One Card's Element
    // ------------------------------------------------------------
    function Na__Cards__Render(card) {
        let el = Na__Cards__State.Elements.get(card.id);
        const action = Na__Cards__State.Actions.get(card.kind) || null;
        const sign   = [card.kind, card.label, card.ref, card.detail, action ? 'action' : ''].join('|');
        if (el && el.Na__Sign === sign) return el;
        if (!el) {
            el = Na__Cards__El('div', 'na-notepad__card');
            el.setAttribute('role', 'button');
            el.dataset.cardId = card.id;
            el.addEventListener('mousedown', function (event) { event.preventDefault(); });   // <-- The note keeps its focus and caret
            el.addEventListener('click', function (event) {
                event.preventDefault();
                const onOpen = !!(event.target && event.target.closest && event.target.closest('.na-notepad__card-open'));
                if (!onOpen && Na__Cards__RunClickAction(el.dataset.cardId)) return;   // <-- 1.0.3: a system's click on the body; Open always opens the viewer
                Na__Cards__Open(el.dataset.cardId);
            });
            Na__Cards__State.Elements.set(card.id, el);
        }
        el.className = 'na-notepad__card na-notepad__card--' + card.kind + (card.missing ? ' na-notepad__card--missing' : '') + (card.marked ? ' na-notepad__card--markedup' : '');
        el.dataset.cardKind = card.kind;
        el.title     = Na__Cards__ActionTitle(action, card) || ('Open ' + card.label);
        el.textContent = '';
        const icon = Na__Cards__El('img', 'na-notepad__card-icon');
        icon.src = Na__Cards__IconSrc(card.kind);
        icon.alt = '';
        icon.setAttribute('draggable', 'false');
        el.appendChild(icon);
        el.appendChild(Na__Cards__El('span', 'na-notepad__card-kind', card.label));
        if (card.ref) {
            el.appendChild(Na__Cards__El('span', 'na-notepad__card-sep', '·'));
            el.appendChild(Na__Cards__El('span', 'na-notepad__card-ref', card.ref));
        }
        if (card.detail) {
            el.appendChild(Na__Cards__El('span', 'na-notepad__card-sep', '·'));
            el.appendChild(Na__Cards__El('span', 'na-notepad__card-detail', card.detail));
        }
        el.appendChild(Na__Cards__El('span', 'na-notepad__card-fill'));
        const open = Na__Cards__El('button', 'na-notepad__card-open', 'Open');
        open.type = 'button';
        open.tabIndex = -1;
        if (action) open.title = 'Open the block';
        el.appendChild(open);
        el.Na__Sign = sign;
        return el;
    }
    // ------------------------------------------------------------


    // HELPER FUNCTION | What a Claimed Card's Tooltip Says (a System's Own Words), or ''
    // ------------------------------------------------------------
    function Na__Cards__ActionTitle(action, card) {
        if (!action || typeof action.title !== 'function') return '';
        try { return String(action.title(card) || ''); }
        catch (error) { console.error('[Na Notepad] A card title failed:', error); return ''; }
    }
    // ------------------------------------------------------------


    // FUNCTION | Run the Click Action a System Gave a Card's Kind (1.0.3)
    // ------------------------------------------------------------
    // @return {boolean} true when an action ran; false sends the click to the
    //         Block Viewer, as on any other card
    // ------------------------------------------------------------
    function Na__Cards__RunClickAction(id) {
        const card = Na__Cards__BuildList().find(function (item) { return item.id === String(id); });
        if (!card) return false;
        const action = Na__Cards__State.Actions.get(card.kind);
        if (!action || typeof action.run !== 'function') return false;
        try { return action.run(card) !== false; }
        catch (error) { console.error('[Na Notepad] A card action failed:', error); return false; }
    }
    // ------------------------------------------------------------


    // FUNCTION | Claim the Click on One Kind of Card (Contract 4.2, 1.0.3)
    // ------------------------------------------------------------
    // @param {string} kind    'asset' (any kind the fold knows)
    // @param {{run: function(card): boolean, title: function(card): string}|null} action
    //        null hands the click back to the Block Viewer
    // ------------------------------------------------------------
    function Na__Cards__SetClickAction(kind, action) {
        const key = String(kind || '');
        if (!key) return false;
        if (action && typeof action.run === 'function') Na__Cards__State.Actions.set(key, action);
        else Na__Cards__State.Actions.delete(key);
        if (Na__Cards__State.Editor && Na__Cards__State.Inner) Na__Cards__Layout();   // <-- Redrawn at once, so every tooltip says what a click does
        return true;
    }
    // ------------------------------------------------------------


    // FUNCTION | Place Every Card on Its Line (After Each Backdrop Paint)
    // ------------------------------------------------------------
    function Na__Cards__Layout() {
        const s      = Na__Cards__State;
        const editor = s.Editor;
        if (!editor || !s.Inner) return;
        const list = Na__Cards__BuildList();
        const key  = list.map(function (card) { return card.id + ':' + card.label + ':' + card.ref + ':' + card.detail; }).join('|');
        const anchors = editor.backdrop.querySelectorAll('.' + Na__Cards__ANCHOR_CLASS);
        const style   = window.getComputedStyle(editor.field);
        const padLeft = parseFloat(style.paddingLeft) || 0;
        const padRight = parseFloat(style.paddingRight) || 0;
        const lineHeight = parseFloat(style.lineHeight) || 21;
        const width   = Math.max(40, editor.field.clientWidth - padLeft - padRight);
        const keep    = new Set();
        const tops    = [];
        for (let i = 0; i < list.length; i++) tops.push(anchors[i] ? anchors[i].offsetTop : -1000);   // <-- Every read first, then every write: one layout
        list.forEach(function (card) { keep.add(card.id); });
        s.Elements.forEach(function (el, id) {
            if (keep.has(id)) return;
            if (el.parentNode) el.parentNode.removeChild(el);
            s.Elements.delete(id);
        });
        list.forEach(function (card, i) {
            const el = Na__Cards__Render(card);
            el.style.top    = (tops[i] + 1) + 'px';                                // <-- One pixel clear of the lines above and below
            el.style.left   = padLeft + 'px';
            el.style.width  = width + 'px';
            el.style.height = Math.max(12, lineHeight - 2) + 'px';
            if (s.Inner.children[i] !== el) s.Inner.insertBefore(el, s.Inner.children[i] || null);   // <-- The page keeps the note's order (a card brought back by Ctrl+Z included)
        });
        s.List = list;
        Na__Cards__SyncScroll();
        Na__Cards__ShowSelection();
        if (key !== s.ListKey) {
            s.ListKey = key;
            s.Listeners.forEach(function (fn) {
                try { fn(list.slice()); }
                catch (error) { console.error('[Na Notepad] A cards listener failed:', error); }
            });
        }
    }
    // ------------------------------------------------------------


    // FUNCTION | Scroll the Cards With the Field
    // ------------------------------------------------------------
    function Na__Cards__SyncScroll() {
        const s = Na__Cards__State;
        if (!s.Inner || !s.Editor) return;
        s.Inner.style.transform = 'translate(' + (-s.Editor.field.scrollLeft) + 'px,' + (-s.Editor.field.scrollTop) + 'px)';
    }
    // ------------------------------------------------------------


    // FUNCTION | Show Which Cards the Selection Covers, and the Caret Beside One
    // ------------------------------------------------------------
    // The caret on a card's line is under the card, so the card shows it: a
    // bar at its Left edge (the caret is before it) or Right edge (after it).
    // ------------------------------------------------------------
    function Na__Cards__ShowSelection() {
        const s      = Na__Cards__State;
        const editor = s.Editor;
        if (!editor) return;
        const field   = editor.field;
        const focused = document.activeElement === field;
        const start   = field.selectionStart;
        const end     = field.selectionEnd;
        const index   = Na__Fold__Index(editor.map, editor.view());
        index.cards.forEach(function (card) {
            const el = s.Elements.get(Na__Cards__IdOf(card.character));
            if (!el) return;
            const selected = start < end && start <= card.view && end >= card.view + 1;
            el.classList.toggle('na-notepad__card--selected', selected);
            el.classList.toggle('na-notepad__card--caret-before', focused && start === end && start === card.view);
            el.classList.toggle('na-notepad__card--caret-after', focused && start === end && start === card.view + 1);
        });
    }
    // ------------------------------------------------------------


    // FUNCTION | Hide the Cards From One Hit Test (offsetFromPoint)
    // ------------------------------------------------------------
    function Na__Cards__WithoutHits(fn) {
        const layer = Na__Cards__State.Layer;
        if (!layer) return fn();
        layer.classList.add('na-notepad__cards--no-hit');
        try { return fn(); }
        finally { layer.classList.remove('na-notepad__cards--no-hit'); }
    }
    // ------------------------------------------------------------

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | 5. The Cards API (Contract 4.2)
// -----------------------------------------------------------------------------

    // HELPER FUNCTION | A Card's View Position by Id, or -1
    // ------------------------------------------------------------
    function Na__Cards__Find(id) {
        const editor = Na__Cards__State.Editor;
        if (!editor) return null;
        const index = Na__Fold__Index(editor.map, editor.view());
        for (let i = 0; i < index.cards.length; i++) {
            if (Na__Cards__IdOf(index.cards[i].character) === String(id)) return index.cards[i];
        }
        return null;
    }
    // ------------------------------------------------------------


    // FUNCTION | The Cards in Order
    // ------------------------------------------------------------
    function Na__Cards__List() {
        return Na__Cards__BuildList();
    }
    // ------------------------------------------------------------


    // FUNCTION | Open the Block Viewer on a Card
    // ------------------------------------------------------------
    function Na__Cards__Open(id) {
        const card = Na__Cards__BuildList().find(function (item) { return item.id === String(id); });
        if (!card) return false;
        const viewer = NS.BlockViewer;
        if (!viewer || typeof viewer.open !== 'function') {
            if (NS.Status) NS.Status.show('The block viewer is not loaded, so ' + card.label + ' cannot open.', { kind : 'error' });
            return false;
        }
        viewer.open(card, {
            onSave   : function (text) { return Na__Cards__UpdateSource(card.id, text); },
            onRemove : function () { return Na__Cards__Remove(card.id); }
        });
        return true;
    }
    // ------------------------------------------------------------


    // FUNCTION | Replace a Card's Block (One Undoable Edit; Refolds or Shows Text)
    // ------------------------------------------------------------
    function Na__Cards__UpdateSource(id, text) {
        const editor = Na__Cards__State.Editor;
        const card   = Na__Cards__Find(id);
        if (!editor || !card) return false;
        return editor.replaceFull(card.full, card.full + card.length, String(text == null ? '' : text)) !== false;
    }
    // ------------------------------------------------------------


    // FUNCTION | Remove a Card's Block and Its Line (One Undoable Edit)
    // ------------------------------------------------------------
    function Na__Cards__Remove(id) {
        const editor = Na__Cards__State.Editor;
        const card   = Na__Cards__Find(id);
        if (!editor || !card) return false;
        const view = editor.view();
        let from = card.view;
        let to   = card.view + 1;
        if (view.charAt(to) === '\n') to += 1;                                       // <-- Its line goes too
        else if (from > 0 && view.charAt(from - 1) === '\n') from -= 1;
        return editor.replaceView(from, to, '', from) !== false;
    }
    // ------------------------------------------------------------


    // FUNCTION | The Icon for a Kind of Card
    // ------------------------------------------------------------
    function Na__Cards__IconSrc(kind) {
        return Na__Cards__ICON_FOLDER + (Na__Cards__ICONS[kind] || Na__Cards__ICONS.camera);
    }
    // ------------------------------------------------------------


    // FUNCTION | Run a Function When the Cards Change
    // ------------------------------------------------------------
    function Na__Cards__OnChange(fn) {
        if (typeof fn === 'function') Na__Cards__State.Listeners.push(fn);
    }
    // ------------------------------------------------------------


    // FUNCTION | Build the Layer (Called by Editor.init With CORE's Hooks)
    // ------------------------------------------------------------
    // @param {{field, backdrop, container, map, view(), fullText(),
    //          replaceFull(start, end, text), replaceView(from, to, text, caret)}} editor
    // ------------------------------------------------------------
    function Na__Cards__Init(editor) {
        const s = Na__Cards__State;
        s.Editor = editor;
        let layer = document.getElementById(Na__Cards__LAYER_ID);
        if (!layer) {
            layer = Na__Cards__El('div', 'na-notepad__cards');
            layer.id = Na__Cards__LAYER_ID;
            layer.setAttribute('aria-hidden', 'true');
            editor.container.appendChild(layer);
        }
        const inner = Na__Cards__El('div', 'na-notepad__cards-inner');
        layer.textContent = '';
        layer.appendChild(inner);
        s.Layer = layer;
        s.Inner = inner;
    }
    // ------------------------------------------------------------

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | Module Exports
// -----------------------------------------------------------------------------

    const Na__Fold = {
        ANCHOR_CLASS : Na__Cards__ANCHOR_CLASS,
        createMap    : Na__Fold__CreateMap,
        isCard       : Na__Fold__IsCard,
        reserve      : Na__Fold__Reserve,
        scan         : Na__Fold__Scan,
        foldText     : Na__Fold__FoldText,
        foldPiece    : Na__Fold__FoldPiece,
        expand       : Na__Fold__Expand,
        index        : Na__Fold__Index,
        toFull       : Na__Fold__ToFull,
        toView       : Na__Fold__ToView,
        cardInside   : Na__Fold__CardInside,
        sanitise     : Na__Fold__Sanitise,
        describe     : Na__Fold__Describe
    };

    const Na__Cards = {
        list         : Na__Cards__List,
        open         : Na__Cards__Open,
        updateSource : Na__Cards__UpdateSource,
        remove       : Na__Cards__Remove,
        iconSrc      : Na__Cards__IconSrc,
        onChange     : Na__Cards__OnChange,
        setClickAction : Na__Cards__SetClickAction,                                 // <-- 1.0.3: a system claims the click on one kind of card
        init         : Na__Cards__Init,                                             // <-- CORE only (Editor.init)
        layout       : Na__Cards__Layout,                                           // <-- CORE only (after each paint)
        syncScroll   : Na__Cards__SyncScroll,                                       // <-- CORE only
        showSelection: Na__Cards__ShowSelection,                                    // <-- CORE only
        withoutHits  : Na__Cards__WithoutHits                                       // <-- CORE only (offsetFromPoint)
    };

    NS.Fold  = Na__Fold;
    NS.Cards = Na__Cards;
    if (typeof module !== 'undefined' && module.exports) module.exports = Na__Fold;   // <-- node tests load the same file

// endregion -------------------------------------------------------------------

})();

// =============================================================================
// END OF FILE
// =============================================================================
