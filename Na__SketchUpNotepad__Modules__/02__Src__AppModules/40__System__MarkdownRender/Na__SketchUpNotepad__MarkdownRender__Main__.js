// =============================================================================
// NA SKETCHUP NOTEPAD - MARKDOWN RENDER
// =============================================================================
//
// FILE       : Na__SketchUpNotepad__MarkdownRender__Main__.js
// NAMESPACE  : window.Na__Notepad.Markdown
// AUTHOR     : Adam Noble / Noble Architecture
// VERSION    : 1.0.1 (10-Dec-2026)
//
// PURPOSE:
// - Turns the note (ONE Markdown string) into SAFE HTML for the View & Share tab
//   and the baked PDF, and lists its images in order for Copy All.
//
// PUBLIC API (team contract, section 4.1):
// - Na__Notepad.Markdown.render(text, { resolveImage }) -> safe HTML string
// - Na__Notepad.Markdown.extractImages(text) -> { text, images: [{ n, label, id, alt }] }
// - Na__Notepad.Markdown.collectImages(text) -> [{ n, label, id, alt }]  (render's own numbering)
//
// RULES IT KEEPS:
// - The dialog has a live bridge into SketchUp's Ruby, so nothing in a note may
//   run: raw HTML is escaped, links are http, https or mailto only, and a click
//   on one goes out to the system browser through the bridge, never in-dialog.
// - Images written `![caption](nbimg:IMG_xxxxxxxx)` are numbered Image-01,
//   Image-02 ... by order of FIRST appearance, the same id keeping its number.
//   Render and extractImages share one walk of marked's own tokens, so a token
//   inside code is never counted and the two always agree.
// - ALL CAPS lines are bolded by CORE's Na__Notepad.TextRules.isCapsLine, the
//   one home of IdeaSpace's per-line rule (MANAGER ruling, 10-Dec-2026). With no
//   TextRules loaded the note renders without the bolding: never a local copy.
//
// LOADS AS A CLASSIC SCRIPT (file:// in SketchUp's HtmlDialog, no ES modules),
// after `marked.umd.js`. It also loads in node for the tests.
//
// =============================================================================

(function (Na__Root) {
    'use strict';

    // -------------------------------------------------------------------------
    // REGION | Constants
    // -------------------------------------------------------------------------

    const Na__Markdown__IMAGE_SCHEME        = 'nbimg:';                        // <-- Scheme of a note's own images
    const Na__Markdown__IMAGE_ID            = /^IMG_[0-9a-f]{8}$/;             // <-- Id-first image ids (contract section 2)
    const Na__Markdown__LINK_SCHEMES        = /^(https?:|mailto:)/i;           // <-- The only links that may be followed
    const Na__Markdown__REMOTE_IMAGE        = /^https?:/i;                     // <-- Images from the web, shown as they are
    const Na__Markdown__RESOLVED_IMAGE      = /^(file:|https?:|data:image\/(png|jpe?g|gif|webp);base64,)/i;  // <-- What resolveImage may hand back
    const Na__Markdown__OPEN_URL_CALLBACK   = 'Na__Notepad__Core__OpenUrl';    // <-- Ruby callback that runs UI.openURL
    const Na__Markdown__ROOT_CLASS          = 'Na__Notepad__Rendered';         // <-- Scope of the rendered-document CSS

    // endregion ---------------------------------------------------------------


    // -------------------------------------------------------------------------
    // REGION | Small Helpers
    // -------------------------------------------------------------------------

    // FUNCTION | Escape Text for HTML (text and attribute values alike)
    // ------------------------------------------------------------
    function Na__Markdown__Escape(value) {
        return String(value == null ? '' : value)
            .replace(/&/g, '&amp;')
            .replace(/</g, '&lt;')
            .replace(/>/g, '&gt;')
            .replace(/"/g, '&quot;')
            .replace(/'/g, '&#39;');
    }
    // ---------------------------------------------------------------

    // FUNCTION | Turn Inline HTML Back Into Its Visible Text
    // ------------------------------------------------------------
    // Used only to test a rendered line against isCapsLine, so tags are dropped
    // and the five entities the escaper writes are put back.
    function Na__Markdown__VisibleText(html) {
        return String(html)
            .replace(/<[^>]*>/g, '')
            .replace(/&lt;/g, '<').replace(/&gt;/g, '>')
            .replace(/&quot;/g, '"').replace(/&#39;/g, "'")
            .replace(/&amp;/g, '&');
    }
    // ---------------------------------------------------------------

    // FUNCTION | Number to Two Digits (Image-01)
    // ------------------------------------------------------------
    function Na__Markdown__Label(n) {
        return 'Image-' + (n < 10 ? '0' + n : String(n));
    }
    // ---------------------------------------------------------------

    // FUNCTION | The Id of a Note Image, or null
    // ------------------------------------------------------------
    function Na__Markdown__ImageId(href) {
        if (typeof href !== 'string') return null;
        const raw = href.trim();
        if (raw.slice(0, Na__Markdown__IMAGE_SCHEME.length).toLowerCase() !== Na__Markdown__IMAGE_SCHEME) return null;
        const id = raw.slice(Na__Markdown__IMAGE_SCHEME.length).replace(/^\/\//, '');
        return Na__Markdown__IMAGE_ID.test(id) ? id : null;
    }
    // ---------------------------------------------------------------

    // FUNCTION | CORE's Per-Line Caps Rule, Looked Up at Render Time
    // ------------------------------------------------------------
    // Looked up on every render, not at load, because the page's load order is
    // CORE's to choose. Returns null when TextRules is not there.
    function Na__Markdown__CapsRule() {
        const notepad = Na__Root.Na__Notepad;
        const rules   = notepad && notepad.TextRules;
        return rules && typeof rules.isCapsLine === 'function' ? rules.isCapsLine : null;
    }
    // ---------------------------------------------------------------

    // FUNCTION | Bold Every Caps Line of a Run of Inline HTML
    // ------------------------------------------------------------
    // A paragraph's lines are separated by <br> (breaks are kept). Each line whose
    // visible text passes isCapsLine is wrapped, but only when the line's own tags
    // balance, so the wrapper never splits an element that crosses a line break.
    function Na__Markdown__BoldCapsLines(html, isCapsLine) {
        if (!isCapsLine) return html;
        const parts = String(html).split(/(<br\s*\/?>\n?)/);
        for (let i = 0; i < parts.length; i += 2) {
            const line = parts[i];
            if (!line || !isCapsLine(Na__Markdown__VisibleText(line))) continue;
            const opens  = (line.match(/<[a-z][^>]*>/gi) || []).filter(function (t) { return !/^<(br|img|input|hr)\b/i.test(t) && !/\/>$/.test(t); }).length;
            const closes = (line.match(/<\/[a-z][^>]*>/gi) || []).length;
            if (opens !== closes) continue;
            parts[i] = '<strong class="Na__Notepad__CapsLine">' + line + '</strong>';
        }
        return parts.join('');
    }
    // ---------------------------------------------------------------

    // endregion ---------------------------------------------------------------


    // -------------------------------------------------------------------------
    // REGION | The Parser Instance
    // -------------------------------------------------------------------------

    let Na__Markdown__Parser = null;                                           // <-- Built once, on first use
    let Na__Markdown__Pass   = null;                                           // <-- The render in progress: numbers and resolver

    // FUNCTION | Build the Private marked Instance
    // ------------------------------------------------------------
    function Na__Markdown__GetParser() {
        if (Na__Markdown__Parser) return Na__Markdown__Parser;
        const lib = Na__Root.marked;
        if (!lib || typeof lib.Marked !== 'function') {
            throw new Error('Na__Notepad.Markdown: marked.umd.js has not loaded');
        }

        const parser = new lib.Marked({ gfm: true, breaks: true, async: false });
        parser.use({
            renderer: {

                // RAW HTML | Shown as text, never run
                html: function (token) {
                    const safe = Na__Markdown__Escape(token.text);
                    return token.block ? '<p class="Na__Notepad__RawHtml">' + safe.replace(/\n+$/, '').replace(/\n/g, '<br>') + '</p>\n' : safe;
                },

                // PARAGRAPH | Caps lines bolded
                paragraph: function (token) {
                    const inner = this.parser.parseInline(token.tokens);
                    return '<p>' + Na__Markdown__BoldCapsLines(inner, Na__Markdown__Pass && Na__Markdown__Pass.isCapsLine) + '</p>\n';
                },

                // BLOCK TEXT | A tight list item's text, caps lines bolded
                text: function (token) {
                    if (!token.tokens) return false;                           // <-- Inline text: marked's own escaping
                    const inner = this.parser.parseInline(token.tokens);
                    return Na__Markdown__BoldCapsLines(inner, Na__Markdown__Pass && Na__Markdown__Pass.isCapsLine);
                },

                // TABLE CELL | Each cell is one line: bolded when it is a caps line
                tablecell: function (token) {
                    const inner = Na__Markdown__BoldCapsLines(this.parser.parseInline(token.tokens), Na__Markdown__Pass && Na__Markdown__Pass.isCapsLine);
                    const tag   = token.header ? 'th' : 'td';
                    const align = token.align ? ' align="' + Na__Markdown__Escape(token.align) + '"' : '';
                    return '<' + tag + align + '>' + inner + '</' + tag + '>\n';
                },

                // CODE BLOCK | Escaped, caps lines bolded as in IdeaSpace's code blocks
                code: function (token) {
                    const isCapsLine = Na__Markdown__Pass && Na__Markdown__Pass.isCapsLine;
                    const body = String(token.text || '').replace(/\n$/, '').split('\n').map(function (line) {
                        const safe = Na__Markdown__Escape(line);
                        return isCapsLine && isCapsLine(line) ? '<strong class="Na__Notepad__CapsLine">' + safe + '</strong>' : safe;
                    }).join('\n');
                    const lang = String(token.lang || '').match(/^\S*/)[0];
                    const langAttr = lang ? ' class="language-' + Na__Markdown__Escape(lang) + '" data-lang="' + Na__Markdown__Escape(lang) + '"' : '';
                    return '<pre class="Na__Notepad__CodeBlock"><code' + langAttr + '>' + body + '\n</code></pre>\n';
                },

                // LINK | http, https and mailto only; opened outside the dialog
                link: function (token) {
                    const inner = this.parser.parseInline(token.tokens);
                    const href  = String(token.href || '').trim();
                    if (!Na__Markdown__LINK_SCHEMES.test(href)) return inner;
                    const title = token.title ? ' title="' + Na__Markdown__Escape(token.title) + '"' : '';
                    return '<a class="Na__Notepad__ExtLink" href="' + Na__Markdown__Escape(href) + '" data-na-href="' + Na__Markdown__Escape(href) + '"' + title + ' rel="noopener noreferrer">' + inner + '</a>';
                },

                // IMAGE | Note images numbered and captioned; web images as they are
                image: function (token) {
                    const alt = token.tokens ? Na__Markdown__VisibleText(this.parser.parseInline(token.tokens)) : String(token.text || '');
                    const id  = Na__Markdown__ImageId(token.href);
                    if (id) return Na__Markdown__FigureHtml(id, alt);
                    const href = String(token.href || '').trim();
                    if (!Na__Markdown__REMOTE_IMAGE.test(href)) return Na__Markdown__Escape(alt);
                    return '<img class="Na__Notepad__WebImage" src="' + Na__Markdown__Escape(href) + '" alt="' + Na__Markdown__Escape(alt) + '">';
                }
            }
        });

        Na__Markdown__Parser = parser;
        return parser;
    }
    // ---------------------------------------------------------------

    // FUNCTION | One Note Image as a Captioned Figure
    // ------------------------------------------------------------
    // Spans with display:block in the CSS, because an image sits inside a <p>
    // and a real <figure> there would break the paragraph.
    function Na__Markdown__FigureHtml(id, alt) {
        const pass  = Na__Markdown__Pass || { numbers: {}, next: 1, resolveImage: null };
        let n = pass.numbers[id];
        if (!n) { n = pass.next++; pass.numbers[id] = n; }                     // <-- Defensive: the walk numbers them first
        const label   = Na__Markdown__Label(n);
        const caption = Na__Markdown__Escape(label) + (alt ? ' <span class="Na__Notepad__FigCaptionText">' + Na__Markdown__Escape(alt) + '</span>' : '');
        let url = null;
        if (typeof pass.resolveImage === 'function') {
            try { url = pass.resolveImage(id); } catch (e) { url = null; }
        }
        const img = (typeof url === 'string' && Na__Markdown__RESOLVED_IMAGE.test(url))
            ? '<img class="Na__Notepad__FigImage" src="' + Na__Markdown__Escape(url) + '" alt="' + Na__Markdown__Escape(alt || label) + '">'
            : '<span class="Na__Notepad__FigMissing">' + Na__Markdown__Escape(label) + ' is not available (' + Na__Markdown__Escape(id) + ')</span>';
        return '<span class="Na__Notepad__Figure" data-na-image-id="' + Na__Markdown__Escape(id) + '" data-na-image-label="' + Na__Markdown__Escape(label) + '">'
             + img
             + '<span class="Na__Notepad__FigCaption">' + caption + '</span>'
             + '</span>';
    }
    // ---------------------------------------------------------------

    // endregion ---------------------------------------------------------------


    // -------------------------------------------------------------------------
    // REGION | The Token Walk (one numbering for render and extract)
    // -------------------------------------------------------------------------

    // FUNCTION | Visit Every Token in Document Order
    // ------------------------------------------------------------
    function Na__Markdown__Walk(tokens, visit) {
        if (!tokens) return;
        for (let i = 0; i < tokens.length; i++) {
            const token = tokens[i];
            visit(token);
            if (token.type === 'code' || token.type === 'codespan') continue;  // <-- Nothing inside code counts
            if (token.tokens) Na__Markdown__Walk(token.tokens, visit);
            if (token.items) {
                for (let j = 0; j < token.items.length; j++) Na__Markdown__Walk(token.items[j].tokens, visit);
            }
            if (token.header) {
                for (let j = 0; j < token.header.length; j++) Na__Markdown__Walk(token.header[j].tokens, visit);
            }
            if (token.rows) {
                for (let r = 0; r < token.rows.length; r++) {
                    for (let c = 0; c < token.rows[r].length; c++) Na__Markdown__Walk(token.rows[r][c].tokens, visit);
                }
            }
        }
    }
    // ---------------------------------------------------------------

    // FUNCTION | Lex the Note (line endings made \n, as marked itself does)
    // ------------------------------------------------------------
    function Na__Markdown__Lex(text) {
        const source = String(text == null ? '' : text).replace(/\r\n|\r/g, '\n');
        return { source: source, tokens: Na__Markdown__GetParser().lexer(source) };
    }
    // ---------------------------------------------------------------

    // FUNCTION | The Note's Images in Order, Numbered
    // ------------------------------------------------------------
    // Returns { images, items }: images is one entry per distinct id; items is
    // every image AND code token in document order, for extractImages.
    function Na__Markdown__Scan(tokens) {
        const numbers = {};
        const images  = [];
        const items   = [];
        Na__Markdown__Walk(tokens, function (token) {
            if (token.type === 'code' || token.type === 'codespan') {
                items.push({ kind: 'code', raw: token.raw });
                return;
            }
            if (token.type !== 'image') return;
            const id = Na__Markdown__ImageId(token.href);
            if (!id) return;
            if (!numbers[id]) {
                numbers[id] = images.length + 1;
                images.push({ n: numbers[id], label: Na__Markdown__Label(numbers[id]), id: id, alt: String(token.text || '') });
            }
            items.push({ kind: 'image', raw: token.raw, n: numbers[id] });
        });
        return { numbers: numbers, images: images, items: items };
    }
    // ---------------------------------------------------------------

    // endregion ---------------------------------------------------------------


    // -------------------------------------------------------------------------
    // REGION | Public API
    // -------------------------------------------------------------------------

    // FUNCTION | Render the Note to Safe HTML
    // ------------------------------------------------------------
    // options.resolveImage(id) -> url: Images.resolveUrl in the page.
    // The result is wrapped in <div class="Na__Notepad__Rendered">.
    function Na__Markdown__Render(text, options) {
        const opts    = options || {};
        const lexed   = Na__Markdown__Lex(text);
        const scan    = Na__Markdown__Scan(lexed.tokens);
        const parser  = Na__Markdown__GetParser();
        Na__Markdown__Pass = {
            numbers      : scan.numbers,
            next         : scan.images.length + 1,
            resolveImage : opts.resolveImage || null,
            isCapsLine   : Na__Markdown__CapsRule()
        };
        try {
            const html = parser.parser(lexed.tokens);
            return '<div class="' + Na__Markdown__ROOT_CLASS + '">\n' + html + '</div>';
        } finally {
            Na__Markdown__Pass = null;
        }
    }
    // ---------------------------------------------------------------

    // FUNCTION | The Note's Images, Numbered (render's own order)
    // ------------------------------------------------------------
    function Na__Markdown__CollectImages(text) {
        return Na__Markdown__Scan(Na__Markdown__Lex(text).tokens).images;
    }
    // ---------------------------------------------------------------

    // FUNCTION | Replace Every Image Token With {{Image-NN}}
    // ------------------------------------------------------------
    // Finds each token's own raw text in order from a moving cursor, stepping
    // over code tokens the same way, so an image token written inside code is
    // left alone. A raw that cannot be found (a code block inside a list loses
    // its indent in marked's tokens) is passed over.
    function Na__Markdown__ExtractImages(text) {
        const lexed  = Na__Markdown__Lex(text);
        const scan   = Na__Markdown__Scan(lexed.tokens);
        const source = lexed.source;
        let out    = '';
        let cursor = 0;
        for (let i = 0; i < scan.items.length; i++) {
            const item = scan.items[i];
            if (!item.raw) continue;
            const at = source.indexOf(item.raw, cursor);
            if (at < 0) continue;
            if (item.kind === 'code') {
                out   += source.slice(cursor, at + item.raw.length);
            } else {
                out   += source.slice(cursor, at) + '{{' + Na__Markdown__Label(item.n) + '}}';
            }
            cursor = at + item.raw.length;
        }
        out += source.slice(cursor);
        return { text: out, images: scan.images };
    }
    // ---------------------------------------------------------------

    // FUNCTION | Send a Rendered Link's Click to the System Browser
    // ------------------------------------------------------------
    // One listener on the document, for every rendered view (tab 3 now, any
    // later one too). A link is never followed inside the dialog.
    function Na__Markdown__OnClick(event) {
        const target = event.target;
        const link = target && target.closest ? target.closest('a') : null;
        if (!link || !link.closest('.' + Na__Markdown__ROOT_CLASS)) return;
        event.preventDefault();
        const href = link.getAttribute('data-na-href') || '';
        if (!Na__Markdown__LINK_SCHEMES.test(href)) return;
        const notepad = Na__Root.Na__Notepad || {};
        if (notepad.Bridge && typeof notepad.Bridge.call === 'function') {
            notepad.Bridge.call(Na__Markdown__OPEN_URL_CALLBACK, { url: href });
        } else if (notepad.Status && typeof notepad.Status.show === 'function') {
            notepad.Status.show('Links open from SketchUp only: ' + href, { kind: 'error' });
        }
    }
    // ---------------------------------------------------------------

    // FUNCTION | Start: Hook the Link Listener Once the Page Is Ready
    // ------------------------------------------------------------
    function Na__Markdown__Start() {
        if (typeof document === 'undefined' || Na__Markdown__Start.done) return;
        Na__Markdown__Start.done = true;
        document.addEventListener('click', Na__Markdown__OnClick, true);
    }
    // ---------------------------------------------------------------

    // endregion ---------------------------------------------------------------


    // -------------------------------------------------------------------------
    // REGION | Registration
    // -------------------------------------------------------------------------

    const Na__Notepad = Na__Root.Na__Notepad = Na__Root.Na__Notepad || {};
    Na__Notepad.Markdown = {
        render        : Na__Markdown__Render,                                  // <-- Published at load, so SHARE can call it at once
        extractImages : Na__Markdown__ExtractImages,
        collectImages : Na__Markdown__CollectImages,
        ROOT_CLASS    : Na__Markdown__ROOT_CLASS
    };

    if (Na__Notepad.Boot && typeof Na__Notepad.Boot.onReady === 'function') {
        Na__Notepad.Boot.onReady(Na__Markdown__Start);                         // <-- The contract's start point
    } else if (typeof document !== 'undefined') {
        document.addEventListener('DOMContentLoaded', function () {            // <-- Boot loads after this file: try again then
            if (Na__Notepad.Boot && typeof Na__Notepad.Boot.onReady === 'function') Na__Notepad.Boot.onReady(Na__Markdown__Start);
            else Na__Markdown__Start();
        });
    }

    if (typeof module === 'object' && module.exports) module.exports = Na__Notepad.Markdown;   // <-- For the node tests

    // endregion ---------------------------------------------------------------

})(typeof window !== 'undefined' ? window : globalThis);
