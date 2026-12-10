// =============================================================================
// NA SKETCHUP NOTEPAD - DEV TESTS - MARKDOWN RENDER
// =============================================================================
//
// FILE    : Na__SketchUpNotepad__DevTests__MarkdownRender__.js
// RUN     : node Na__SketchUpNotepad__DevTests__MarkdownRender__.js
// PURPOSE : Offline tests of Na__Notepad.Markdown (render, extractImages,
//           collectImages) against the vendored marked and CORE's real
//           TextRules. No SketchUp, no browser. Exit code 0 only when every
//           test passes.
//
// =============================================================================

'use strict';

const path   = require('path');
const assert = require('assert');

const Na__Tests__Modules = path.resolve(__dirname, '..');
const Na__Tests__Files   = {
    marked    : path.join(Na__Tests__Modules, '04__Lib__ThirdParty__VersionLocked', '03__Vendor__Marked__v18.3.0', 'marked.umd.js'),
    textRules : path.join(Na__Tests__Modules, '02__Src__AppModules', '10__Core__Editor', 'Na__SketchUpNotepad__Editor__TextRules__.js'),
    markdown  : path.join(Na__Tests__Modules, '02__Src__AppModules', '40__System__MarkdownRender', 'Na__SketchUpNotepad__MarkdownRender__Main__.js')
};

globalThis.marked      = require(Na__Tests__Files.marked);
globalThis.Na__Notepad = { TextRules: require(Na__Tests__Files.textRules) };   // <-- CORE's real rule, never a copy
const Markdown         = require(Na__Tests__Files.markdown);

const Na__Tests__Resolve = function (id) { return 'file:///C:/Cache/' + id + '__Notepad.png'; };


// -----------------------------------------------------------------------------
// REGION | Fixtures
// -----------------------------------------------------------------------------

// Adam's note from his screenshot of 10-Dec-2026, as typed.
const Na__Fixture__AdamsNote = [
    'PERFORMANCE REPORT  =  9/10',
    '',
    '',
    '',
    'VALE ORANGERY 9/10',
    '',
    'Vale Orangery Issues',
    '- Gable Panel was set too far forward so the so therefor these returned wing'
].join('\r\n');

const Na__Fixture__Table = [
    '| Element | Size | Note |',
    '|---|---:|---|',
    '| Stile | 65 | WINDOW |',
    '| Glaze bar | 25 | <b>raw</b> |'
].join('\n');

const Na__Fixture__Code = [
    'Before the block.',
    '',
    '```json',
    '{ "Camera": "EYE", "Note": "<script>x()</script>" }',
    'MCP VIEW_SET',
    '```',
    '',
    'Inline `code <i>here</i>` too.'
].join('\n');

const Na__Fixture__Script = 'Hello\n\n<script>sketchup.Na__Notepad__Core__Ready()</script>\n\nA <img src=x onerror=alert(1)> inline.';

const Na__Fixture__ThreeImages = [
    'First the porch ![Porch](nbimg:IMG_cccccccc).',
    '',
    'Then the gable ![Gable](nbimg:IMG_aaaaaaaa) and the porch again ![](nbimg:IMG_cccccccc).',
    '',
    '```',
    '![In code](nbimg:IMG_dddddddd)',
    '```',
    '',
    '- last the lantern ![Lantern](nbimg:IMG_bbbbbbbb)',
    '- a bad id ![Bad](nbimg:IMG_XYZ)',
    '- a web image ![Web](https://example.com/a.png) and a data one ![D](data:image/png;base64,AAAA)'
].join('\n');

const Na__Fixture__Links = '[site](https://example.com) [mail](mailto:a@b.co) [js](javascript:alert(1)) [vb](vbscript:x) [file](file:///C:/x) <https://auto.example.com>';

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | Tests
// -----------------------------------------------------------------------------

const Na__Tests = [];
function Na__Test(name, fn) { Na__Tests.push({ name: name, fn: fn }); }

Na__Test('render wraps in the scoped root', function () {
    const html = Markdown.render('plain', {});
    assert.ok(html.startsWith('<div class="Na__Notepad__Rendered">'), html);
    assert.ok(html.endsWith('</div>'), html);
});

Na__Test("Adam's note: caps lines bold, the rest plain, CRLF handled", function () {
    const html = Markdown.render(Na__Fixture__AdamsNote, {});
    assert.ok(html.includes('<strong class="Na__Notepad__CapsLine">PERFORMANCE REPORT  =  9/10</strong>'), html);
    assert.ok(html.includes('<strong class="Na__Notepad__CapsLine">VALE ORANGERY 9/10</strong>'), html);
    assert.ok(html.includes('<p>Vale Orangery Issues</p>'), html);
    assert.ok(html.includes('<li>Gable Panel was set too far forward'), html);
    assert.ok(!html.includes('\r'), 'no carriage returns left');
});

Na__Test('caps bolding is per line, kept line breaks', function () {
    const html = Markdown.render('UPPER LINE\nlower line\nANOTHER ONE', {});
    assert.ok(html.includes('<strong class="Na__Notepad__CapsLine">UPPER LINE</strong><br>'), html);
    assert.ok(html.includes('lower line<br>'), html);
    assert.ok(!html.includes('<strong class="Na__Notepad__CapsLine">lower'), html);
    assert.ok(html.includes('<strong class="Na__Notepad__CapsLine">ANOTHER ONE</strong>'), html);
});

Na__Test('no TextRules: renders without bolding, never a local copy', function () {
    const saved = globalThis.Na__Notepad.TextRules;
    delete globalThis.Na__Notepad.TextRules;
    try {
        const html = Markdown.render('VALE ORANGERY', {});
        assert.ok(!html.includes('Na__Notepad__CapsLine'), html);
        assert.ok(html.includes('VALE ORANGERY'), html);
    } finally {
        globalThis.Na__Notepad.TextRules = saved;
    }
});

Na__Test('table: GFM table, alignment kept, raw HTML in a cell escaped, caps cell bold', function () {
    const html = Markdown.render(Na__Fixture__Table, {});
    assert.ok(html.includes('<table>'), html);
    assert.ok(/<th[^>]*>Element<\/th>/.test(html), html);
    assert.ok(/<td align="right">65<\/td>/.test(html), html);
    assert.ok(html.includes('&lt;b&gt;raw&lt;/b&gt;'), html);
    assert.ok(!html.includes('<b>raw</b>'), html);
    assert.ok(html.includes('<td><strong class="Na__Notepad__CapsLine">WINDOW</strong></td>'), html);
    assert.ok(html.includes('<td>Stile</td>'), html);
});

Na__Test('code: fenced block escaped, language kept, caps line bold inside it; inline code escaped', function () {
    const html = Markdown.render(Na__Fixture__Code, {});
    assert.ok(html.includes('<pre class="Na__Notepad__CodeBlock"><code class="language-json" data-lang="json">'), html);
    assert.ok(html.includes('&lt;script&gt;x()&lt;/script&gt;'), html);
    assert.ok(html.includes('<strong class="Na__Notepad__CapsLine">MCP VIEW_SET</strong>'), html);
    assert.ok(html.includes('<code>code &lt;i&gt;here&lt;/i&gt;</code>'), html);
    assert.ok(!/<script/i.test(html), html);
});

Na__Test('raw <script> and inline HTML come out escaped, never live', function () {
    const html = Markdown.render(Na__Fixture__Script, {});
    assert.ok(!/<script/i.test(html), html);
    assert.ok(!/<img src=x/i.test(html), html);
    assert.ok(html.includes('&lt;script&gt;sketchup.Na__Notepad__Core__Ready()&lt;/script&gt;'), html);
    assert.ok(html.includes('&lt;img src=x onerror=alert(1)&gt;'), html);
});

Na__Test('links: http, https and mailto kept and marked for the bridge; others become text', function () {
    const html = Markdown.render(Na__Fixture__Links, {});
    assert.ok(html.includes('href="https://example.com" data-na-href="https://example.com"'), html);
    assert.ok(html.includes('href="mailto:a@b.co"'), html);
    assert.ok(html.includes('data-na-href="https://auto.example.com"'), html);
    assert.ok(!/javascript:/i.test(html), html);
    assert.ok(!/vbscript:/i.test(html), html);
    assert.ok(!/href="file:/i.test(html), html);
    assert.ok(html.includes('> js <') || html.includes(' js '), html);
});

Na__Test('three images out of order: numbered by first appearance, repeats keep their number', function () {
    const html = Markdown.render(Na__Fixture__ThreeImages, { resolveImage: Na__Tests__Resolve });
    const labels = [];
    html.replace(/data-na-image-id="(IMG_[0-9a-f]{8})" data-na-image-label="(Image-\d\d)"/g, function (m, id, label) { labels.push(id + '=' + label); });
    assert.deepStrictEqual(labels, ['IMG_cccccccc=Image-01', 'IMG_aaaaaaaa=Image-02', 'IMG_cccccccc=Image-01', 'IMG_bbbbbbbb=Image-03']);
    assert.ok(html.includes('src="file:///C:/Cache/IMG_aaaaaaaa__Notepad.png"'), html);
    assert.ok(html.includes('Image-02 <span class="Na__Notepad__FigCaptionText">Gable</span>'), html);
    assert.ok(!html.includes('IMG_dddddddd" data-na-image-label'), 'an image token inside code is not an image');
    assert.ok(html.includes('![In code](nbimg:IMG_dddddddd)'), 'it stays as code text');
    assert.ok(!html.includes('IMG_XYZ'), 'a bad id is shown as its alt text only');
    assert.ok(html.includes('<img class="Na__Notepad__WebImage" src="https://example.com/a.png"'), html);
    assert.ok(!html.includes('data:image/png;base64,AAAA'), 'a data: image written in the note is dropped');
});

Na__Test('an image with no cache file shows a placeholder, not a broken img', function () {
    const html = Markdown.render('![x](nbimg:IMG_aaaaaaaa)', { resolveImage: function () { return null; } });
    assert.ok(html.includes('Na__Notepad__FigMissing'), html);
    assert.ok(!html.includes('<img'), html);
});

Na__Test('resolveImage may not inject a javascript: source', function () {
    const html = Markdown.render('![x](nbimg:IMG_aaaaaaaa)', { resolveImage: function () { return 'javascript:alert(1)'; } });
    assert.ok(!/javascript:/i.test(html), html);
});

Na__Test('extractImages: placeholders in order, code untouched, distinct list', function () {
    const result = Markdown.extractImages(Na__Fixture__ThreeImages);
    assert.ok(result.text.startsWith('First the porch {{Image-01}}.\n\nThen the gable {{Image-02}} and the porch again {{Image-01}}.'), result.text);
    assert.ok(result.text.includes('```\n![In code](nbimg:IMG_dddddddd)\n```'), result.text);
    assert.ok(result.text.includes('- last the lantern {{Image-03}}'), result.text);
    assert.ok(result.text.includes('![Bad](nbimg:IMG_XYZ)'), 'a bad id is left as written');
    assert.ok(result.text.includes('![Web](https://example.com/a.png)'), 'web images are left as written');
    assert.deepStrictEqual(result.images, [
        { n: 1, label: 'Image-01', id: 'IMG_cccccccc', alt: 'Porch' },
        { n: 2, label: 'Image-02', id: 'IMG_aaaaaaaa', alt: 'Gable' },
        { n: 3, label: 'Image-03', id: 'IMG_bbbbbbbb', alt: 'Lantern' }
    ]);
});

Na__Test('extractImages: the same token text inside an earlier code span is skipped', function () {
    const text = 'See `![a](nbimg:IMG_aaaaaaaa)` then ![a](nbimg:IMG_aaaaaaaa)';
    const result = Markdown.extractImages(text);
    assert.strictEqual(result.text, 'See `![a](nbimg:IMG_aaaaaaaa)` then {{Image-01}}');
});

Na__Test('extractImages and render agree on every number', function () {
    const listed = Markdown.collectImages(Na__Fixture__ThreeImages).map(function (i) { return i.id + '=' + i.label; });
    const html = Markdown.render(Na__Fixture__ThreeImages, { resolveImage: Na__Tests__Resolve });
    listed.forEach(function (pair) {
        const parts = pair.split('=');
        assert.ok(html.includes('data-na-image-id="' + parts[0] + '" data-na-image-label="' + parts[1] + '"'), pair);
    });
});

Na__Test('empty and missing text render safely', function () {
    assert.strictEqual(Markdown.extractImages('').text, '');
    assert.ok(Markdown.render(null, {}).includes('Na__Notepad__Rendered'));
    assert.deepStrictEqual(Markdown.extractImages(undefined).images, []);
});

Na__Test('GFM extras: task list, strikethrough, quote, headings', function () {
    const html = Markdown.render('# Title\n\n- [x] done\n- [ ] todo\n\n~~gone~~\n\n> QUOTED LINE', {});
    assert.ok(html.includes('<h1>Title</h1>'), html);
    assert.ok(html.includes('checked="" disabled="" type="checkbox"'), html);
    assert.ok(html.includes('<del>gone</del>'), html);
    assert.ok(html.includes('<blockquote>'), html);
    assert.ok(html.includes('<strong class="Na__Notepad__CapsLine">QUOTED LINE</strong>'), html);
});

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | Runner
// -----------------------------------------------------------------------------

let Na__Tests__Failed = 0;
Na__Tests.forEach(function (test) {
    try {
        test.fn();
        console.log('PASS  ' + test.name);
    } catch (error) {
        Na__Tests__Failed++;
        console.log('FAIL  ' + test.name + '\n      ' + String(error.message).split('\n')[0].slice(0, 300));
    }
});
console.log('\n' + (Na__Tests.length - Na__Tests__Failed) + ' of ' + Na__Tests.length + ' passed');
process.exit(Na__Tests__Failed ? 1 : 0);

// endregion -------------------------------------------------------------------
