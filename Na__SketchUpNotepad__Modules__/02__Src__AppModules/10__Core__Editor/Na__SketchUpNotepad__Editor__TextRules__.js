// =============================================================================
// NA SKETCHUP NOTEPAD - CORE EDITOR - TEXT RULES
// =============================================================================
//
// FILE       : Na__SketchUpNotepad__Editor__TextRules__.js
// NAMESPACE  : window.Na__Notepad.TextRules
// MODULE     : TextRules
// AUTHOR     : Noble Architecture
// PURPOSE    : The ONE home of the notepad's text rules: the all-capitals
//              line rule (Adam's item 1), the capitals word test and the
//              word characters, so the editor, the spellcheck and the
//              rendered view can never disagree
// CREATED    : 10-Dec-2026
//
// DESCRIPTION:
// - THE BOLD RULE IS PER LINE (MANAGER ruling, 10-Dec-2026). Adam asked for
//   ALL CAPS in bold "like we did in the codeblocks in IdeaSpace". IdeaSpace's
//   rule (Ids__NoteText__Layout__.js, Ids__NoteText__IsHeading) marks a whole
//   LINE whose letters are all capitals, with at least two letters, and draws
//   it at weight 650 in the heading colour. Digits and punctuation are allowed:
//   "PERFORMANCE REPORT = 9/10" and "VALE ORANGERY 9/10" are headings.
// - isCapsWord is for SPELL only: a word written in capitals (a code, an
//   acronym, VALE) is never spell checked.
// - Plain functions, no DOM: node can test this file on its own.
//
// =============================================================================

(function () {
    'use strict';

// -----------------------------------------------------------------------------
// REGION | Constants
// -----------------------------------------------------------------------------

    const Na__TextRules__MIN_CAPS_LETTERS = 2;                                       // <-- IdeaSpace's own: a lone "A" is not a heading
    const Na__TextRules__CAPS_WORD        = /\b[A-Z][A-Z0-9'’]*[A-Z0-9]\b/g;          // <-- Two or more characters, capitals first, no lower case
    const Na__TextRules__WORD_CHAR        = /[\p{L}\p{M}\p{N}_'’]/u;                   // <-- Letters (any script), digits, underscore and apostrophes join a word
    const Na__TextRules__EDGE_QUOTES      = /^['’]+|['’]+$/g;                          // <-- "'tis'" is the word tis: quotes at the ends do not belong to it
    const Na__TextRules__IMAGE_TOKEN      = /!\[[^\]\n]*\]\(nbimg:(IMG_[0-9a-f]{8})\)/g;   // <-- Contract section 2: ![caption](nbimg:IMG_xxxxxxxx)

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | Rules
// -----------------------------------------------------------------------------

    // FUNCTION | Is This Line Written in Capitals? (The Bold Rule)
    // ------------------------------------------------------------
    // @param  {string}  line  One line of the note, without its newline
    // @return {boolean}       True when every letter is a capital and there
    //                         are at least two letters (IdeaSpace's rule)
    // ------------------------------------------------------------
    function Na__TextRules__IsCapsLine(line) {
        const letters = String(line == null ? '' : line).replace(/[^\p{L}]/gu, '');
        if (letters.length < Na__TextRules__MIN_CAPS_LETTERS) return false;
        return letters === letters.toUpperCase() && letters !== letters.toLowerCase();   // <-- The second test keeps scripts without case (Chinese) out
    }
    // ------------------------------------------------------------


    // FUNCTION | Is This Word Written in Capitals?
    // ------------------------------------------------------------
    // @param  {string}  word
    // @return {boolean} True for VALE, MCP, AWN101; false for A, Vale, iPad
    // ------------------------------------------------------------
    function Na__TextRules__IsCapsWord(word) {
        const text = String(word == null ? '' : word);
        Na__TextRules__CAPS_WORD.lastIndex = 0;
        const match = Na__TextRules__CAPS_WORD.exec(text);
        Na__TextRules__CAPS_WORD.lastIndex = 0;
        return !!match && match[0].length === text.length;
    }
    // ------------------------------------------------------------


    // FUNCTION | Does This Character Belong to a Word?
    // ------------------------------------------------------------
    function Na__TextRules__IsWordChar(character) {
        return !!character && Na__TextRules__WORD_CHAR.test(character);
    }
    // ------------------------------------------------------------


    // FUNCTION | The Word Around an Offset in a Text
    // ------------------------------------------------------------
    // @param  {string} text    The whole note
    // @param  {number} offset  A caret offset (0..length)
    // @return {{word, start, end}|null} The word touching the offset, with its
    //         end quotes trimmed; null when the offset touches no word
    // ------------------------------------------------------------
    function Na__TextRules__WordAt(text, offset) {
        const value = String(text == null ? '' : text);
        let at = Math.max(0, Math.min(value.length, Number(offset) || 0));
        if (!Na__TextRules__IsWordChar(value.charAt(at)) && Na__TextRules__IsWordChar(value.charAt(at - 1))) at -= 1;   // <-- A caret just after a word still names it
        if (!Na__TextRules__IsWordChar(value.charAt(at))) return null;
        let start = at;
        let end   = at + 1;
        while (start > 0 && Na__TextRules__IsWordChar(value.charAt(start - 1))) start -= 1;
        while (end < value.length && Na__TextRules__IsWordChar(value.charAt(end))) end += 1;
        while (start < end && /['’]/.test(value.charAt(start))) start += 1;            // <-- Trim the quotes at the ends, keep "don't"
        while (end > start && /['’]/.test(value.charAt(end - 1))) end -= 1;
        if (end <= start) return null;
        return { word : value.slice(start, end), start : start, end : end };
    }
    // ------------------------------------------------------------


    // FUNCTION | Every Line's Range, With Its Caps Mark
    // ------------------------------------------------------------
    // @param  {string} text
    // @return {Array<{start, end, caps}>} One entry per line; end excludes the newline
    // ------------------------------------------------------------
    function Na__TextRules__Lines(text) {
        const value = String(text == null ? '' : text);
        const lines = [];
        let start = 0;
        while (start <= value.length) {
            let end = value.indexOf('\n', start);
            if (end === -1) end = value.length;
            lines.push({ start : start, end : end, caps : Na__TextRules__IsCapsLine(value.slice(start, end)) });
            start = end + 1;
        }
        return lines;
    }
    // ------------------------------------------------------------

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | Module Exports
// -----------------------------------------------------------------------------

    const Na__TextRules = {
        CAPS_WORD   : Na__TextRules__CAPS_WORD,
        WORD_CHAR   : Na__TextRules__WORD_CHAR,
        IMAGE_TOKEN : Na__TextRules__IMAGE_TOKEN,
        isCapsLine  : Na__TextRules__IsCapsLine,
        isCapsWord  : Na__TextRules__IsCapsWord,
        isWordChar  : Na__TextRules__IsWordChar,
        wordAt      : Na__TextRules__WordAt,
        lines       : Na__TextRules__Lines
    };

    if (typeof window !== 'undefined') {
        window.Na__Notepad           = window.Na__Notepad || {};
        window.Na__Notepad.TextRules = Na__TextRules;
    }
    if (typeof module !== 'undefined' && module.exports) module.exports = Na__TextRules;   // <-- node tests load the same file

// endregion -------------------------------------------------------------------

})();

// =============================================================================
// END OF FILE
// =============================================================================
