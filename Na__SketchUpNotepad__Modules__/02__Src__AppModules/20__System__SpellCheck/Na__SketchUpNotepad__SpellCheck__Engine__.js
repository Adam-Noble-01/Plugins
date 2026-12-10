// =============================================================================
// NA SKETCHUP NOTEPAD - SPELL CHECK - ENGINE
// =============================================================================
//
// FILE       : Na__SketchUpNotepad__SpellCheck__Engine__.js
// NAMESPACE  : window.Na__Notepad.Spell
// MODULE     : SpellCheck
// AUTHOR     : Noble Architecture
// PURPOSE    : The notepad's own British English spellcheck, replacing the
//              browser's checker Adam rejected ("flags so many british english
//              words and recommends extremely dumb Correct spellings")
// CREATED    : 10-Dec-2026
//
// DESCRIPTION:
// - THE DICTIONARY: Marco A. G. Pinto's British English (-ise) Hunspell
//   dictionary, release 2026.09.01, the one LibreOffice ships, run by nspell
//   2.1.5. Both are vendored and version locked in 04__Lib__ThirdParty__VersionLocked
//   and loaded lazily, after the note is on screen, through Boot.loadScript.
//   Building the checker takes about half a second, once per window.
// - SUGGESTIONS: nspell's own list, widened by every one-edit word the
//   dictionary knows and the user's own words, then RE-RANKED by a typing
//   error model: swapped letters, a dropped or doubled letter and a wrong
//   vowel cost less than a random substitution, changing the first letter
//   costs more, and a proper noun comes last for a lower-case word. nspell
//   alone put "ten" before "the" for "teh" and "coward" before "forward".
// - WHAT IS NOT CHECKED (defaults, provisional): fenced and inline code,
//   URLs, emails, link and image targets (nbimg: tokens), file names and
//   paths, words with a digit or an underscore (Adam's Na__ identifiers),
//   words in capitals (TextRules.isCapsWord: VALE, MCP), CamelCase words
//   (SketchUp, getText), single letters, and the word still being typed.
// - THE USER'S WORDS: the starter list shipped in 05__Data__Dictionaries and
//   Adam's own dictionary in 90__UserData__UserFiles, both read by Ruby and
//   sent here. A word in them is accepted in any case, with 's after it and
//   with a plural s or es (ValeVision's matching rules, so both apps agree).
// - Errors are drawn by CORE's editor through registerDecorator, as the class
//   Na__Notepad__Spell__Error (a wavy underline: no change to glyph widths).
//
// RUBY CALLBACKS : Na__Notepad__Spell__GetDictionaries, Na__Notepad__Spell__AddWord,
//                  Na__Notepad__Spell__RemoveWord
// RUBY CALLS IN  : Na__Notepad.Spell.onUserDictionary(payload),
//                  Na__Notepad.Spell.onUserDictionarySaved(payload)
// WINDOW GLOBALS : Na__Notepad.Spell
//
// =============================================================================

(function () {
    'use strict';

    const Na__Root = (typeof window !== 'undefined') ? window : globalThis;
    Na__Root.Na__Notepad = Na__Root.Na__Notepad || {};
    const NS = Na__Root.Na__Notepad;

// -----------------------------------------------------------------------------
// REGION | Configuration
// -----------------------------------------------------------------------------

    const Na__SpellCheck__CONFIG = {
        EngineScript      : '04__Lib__ThirdParty__VersionLocked/01__Vendor__Nspell__v2.1.5/nspell-2.1.5.iife.js',
        DictionaryScript  : '04__Lib__ThirdParty__VersionLocked/02__Vendor__EnGbPinto__v2026.09.01/en_GB.wrapped.js',
        BuildDelayMs      : 60,                                                       // <-- Let the note paint before the half-second build
        TypingGraceMs     : 1200,                                                     // <-- The word under a typing caret is left alone this long
        MaxSuggestions    : 6,
        MaxEditCandidates : 400,                                                      // <-- One-edit words kept before ranking
        DecoratorName     : 'spell',
        ErrorClass        : 'Na__Notepad__Spell__Error',
        AcceptPossessive  : true,                                                     // <-- ValeVision's Dictionary__AcceptPossessive
        AcceptPlural      : true,                                                     // <-- ValeVision's Dictionary__AcceptPlural
        MaxWordLength     : 60,
        Callbacks : {
            GetDictionaries : 'Na__Notepad__Spell__GetDictionaries',
            AddWord         : 'Na__Notepad__Spell__AddWord',
            RemoveWord      : 'Na__Notepad__Spell__RemoveWord'
        },
        Labels : {
            Added        : 'Added “{word}” to My Dictionary.',
            Removed      : 'Took “{word}” out of My Dictionary.',
            Ignored      : 'Ignoring “{word}” until the notepad closes.',
            NotAWord     : '“{word}” is not one word: a dictionary word is letters and digits, with an apostrophe inside it if it needs one.',
            Unreadable   : 'My Dictionary cannot be changed until its file is put right: {reason}',
            Failed       : 'My Dictionary was not changed: {reason}',
            EngineFailed : 'The British English spellcheck could not load: {reason}'
        }
    };

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | State
// -----------------------------------------------------------------------------

    const Na__SpellCheck__State = {
        Engine        : null,                                                         // <-- The nspell checker once built
        Ready         : false,
        Loading       : false,
        ReadyWaiters  : [],
        Cache         : new Map(),                                                    // <-- word as written -> true when spelt right
        UserWords     : new Set(),                                                    // <-- Every accepted word, lower case: starter list and Adam's
        UserEntries   : [],                                                           // <-- { word, groupKey, groupTitle, appAdded } as written
        AppAdded      : new Set(),                                                    // <-- Lower-case words the app added (the only ones it can remove)
        Ignored       : new Set(),                                                    // <-- This window only
        Dictionary    : { ok : false, file : '', error : '', appGroupKey : 'AddedInTheApp' },
        Received      : false,                                                        // <-- Ruby has sent the word lists at least once
        LastWarned    : '',
        LastEditAt    : 0,
        LastEditCaret : -1,                                                           // <-- Where the caret was after the last edit
        GraceTimer    : null,
        Stats         : { engineLoadMs : null, dictionaryLoadMs : null, buildMs : null, words : 0 }
    };

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | Small Helpers
// -----------------------------------------------------------------------------

    // HELPER FUNCTION | Fill {tokens} in a Label
    // ------------------------------------------------------------
    function Na__SpellCheck__Label(key, values) {
        return String(Na__SpellCheck__CONFIG.Labels[key] || key).replace(/\{(\w+)\}/g, function (all, name) {
            return values && values[name] != null ? String(values[name]) : all;
        });
    }
    // ------------------------------------------------------------


    // HELPER FUNCTION | Tell Adam Something on the Status Line
    // ------------------------------------------------------------
    function Na__SpellCheck__Say(message, kind) {
        if (NS.Status && typeof NS.Status.show === 'function') NS.Status.show(message, { kind : kind || 'info' });
    }
    // ------------------------------------------------------------


    // HELPER FUNCTION | Milliseconds Now
    // ------------------------------------------------------------
    function Na__SpellCheck__Now() {
        return (typeof performance !== 'undefined' && performance.now) ? performance.now() : Date.now();
    }
    // ------------------------------------------------------------


    // HELPER FUNCTION | Straight Apostrophes, the Way the Dictionary Spells
    // ------------------------------------------------------------
    function Na__SpellCheck__Normalise(word) {
        return String(word == null ? '' : word).replace(/’/g, "'");
    }
    // ------------------------------------------------------------


    // HELPER FUNCTION | Is This One Word a Dictionary Could Hold?
    // ------------------------------------------------------------
    // Letters and digits with an apostrophe only inside: ValeVision's own rule
    // (WORD_PATTERN in ValeVision3D__Api__UserConfig__.py), so a word added
    // here would be accepted there too.
    // ------------------------------------------------------------
    const Na__SpellCheck__WORD_PATTERN = /^[\p{L}\p{N}]+(?:['’][\p{L}\p{N}]+)*$/u;
    function Na__SpellCheck__CleanWord(raw) {
        const word = String(raw == null ? '' : raw).normalize('NFC').trim();
        if (!word || word.length > Na__SpellCheck__CONFIG.MaxWordLength) return null;
        if (!Na__SpellCheck__WORD_PATTERN.test(word)) return null;
        if (!/\p{L}/u.test(word)) return null;
        return word;
    }
    // ------------------------------------------------------------

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | What Gets Checked: Masks and Words
// -----------------------------------------------------------------------------

    // Stretches of the note that are never spell checked. Each pattern's whole
    // match is masked. Order does not matter; overlaps merge.
    const Na__SpellCheck__MASKS = [
        /^[ \t]*(```|~~~)[^\n]*\n[\s\S]*?(?:^[ \t]*\1[^\n]*$|(?![\s\S]))/gm,           // <-- Fenced code blocks (to their closing fence, or the end)
        /`[^`\n]+`/g,                                                                // <-- Inline code
        /!\[[^\]\n]*\]\([^)\n]*\)/g,                                                 // <-- A whole picture token, caption and all: ![caption](nbimg:IMG_...)
        /\]\([^)\n]*\)/g,                                                            // <-- Link targets: ](https://...); the link's own text is checked
        /<[^>\s]+>/g,                                                                // <-- Autolinks and tags: <https://...>
        /\b(?:https?|ftp|file):\/\/[^\s)>\]]+/gi,                                    // <-- URLs
        /\bwww\.[^\s)>\]]+/gi,
        /[^\s@]+@[^\s@]+\.[^\s@]+/g,                                                 // <-- Emails
        /[^\s()[\]<>"]*[\\/][^\s()[\]<>"]*/g,                                         // <-- Anything with a slash: paths, 9/10, and/or
        /[\p{L}\p{N}_-]+(?:\.[\p{L}\p{N}_-]+)+/gu                                     // <-- Dotted names: file.rb, app.valegardenhouses.com, e.g
    ];

    // FUNCTION | Every Masked Range in a Text, Merged
    // ------------------------------------------------------------
    // @param  {string} text
    // @return {Array<[number, number]>} Sorted, non-overlapping [start, end) ranges
    // ------------------------------------------------------------
    function Na__SpellCheck__MaskedRanges(text) {
        const found = [];
        Na__SpellCheck__MASKS.forEach(function (pattern) {
            pattern.lastIndex = 0;
            let match;
            while ((match = pattern.exec(text)) !== null) {
                if (match[0].length === 0) { pattern.lastIndex += 1; continue; }
                found.push([match.index, match.index + match[0].length]);
            }
        });
        found.sort(function (a, b) { return a[0] - b[0]; });
        const merged = [];
        found.forEach(function (range) {
            const last = merged[merged.length - 1];
            if (last && range[0] <= last[1]) last[1] = Math.max(last[1], range[1]);
            else merged.push([range[0], range[1]]);
        });
        return merged;
    }
    // ------------------------------------------------------------


    // HELPER FUNCTION | The Word Characters (CORE's Rule, With a Fallback for Tests)
    // ------------------------------------------------------------
    function Na__SpellCheck__WordCharPattern() {
        return (NS.TextRules && NS.TextRules.WORD_CHAR) || /[\p{L}\p{M}\p{N}_'’]/u;
    }
    // ------------------------------------------------------------


    // HELPER FUNCTION | Is a Word Written in Capitals? (CORE's Rule)
    // ------------------------------------------------------------
    function Na__SpellCheck__IsCapsWord(word) {
        if (NS.TextRules && typeof NS.TextRules.isCapsWord === 'function') return NS.TextRules.isCapsWord(word);
        return /^[A-Z][A-Z0-9'’]*[A-Z0-9]$/.test(word);
    }
    // ------------------------------------------------------------


    // FUNCTION | Should This Word Be Checked at All?
    // ------------------------------------------------------------
    // @param  {string} word  One word, its end quotes trimmed
    // @return {boolean} false for the kinds of word left alone (see DESCRIPTION)
    // ------------------------------------------------------------
    function Na__SpellCheck__IsCheckable(word) {
        if (!word || word.length < 2) return false;
        if (/[\p{N}_]/u.test(word)) return false;                                     // <-- AWN101, Na__Editor, 2nd
        if (!/\p{L}/u.test(word)) return false;
        if (Na__SpellCheck__IsCapsWord(word)) return false;                           // <-- VALE, MCP, PERFORMANCE
        if (/^\p{L}[\p{Ll}'’]*\p{Lu}/u.test(word)) return false;                       // <-- CamelCase: SketchUp, getText, iPad
        return true;
    }
    // ------------------------------------------------------------


    // FUNCTION | Every Word in a Text That Should Be Checked
    // ------------------------------------------------------------
    // Words are runs of CORE's word characters (letters, digits, underscore,
    // apostrophes) outside the masks, with their end quotes trimmed, the same
    // words TextRules.wordAt finds, so a right click names the word underlined.
    // @return {Array<{word, start, end}>}
    // ------------------------------------------------------------
    function Na__SpellCheck__Words(text) {
        const value  = String(text == null ? '' : text);
        const masks  = Na__SpellCheck__MaskedRanges(value);
        const isChar = Na__SpellCheck__WordCharPattern();
        const words  = [];
        let maskIndex = 0;
        let i = 0;
        while (i < value.length) {
            while (maskIndex < masks.length && masks[maskIndex][1] <= i) maskIndex += 1;
            if (maskIndex < masks.length && masks[maskIndex][0] <= i) { i = masks[maskIndex][1]; continue; }
            if (!isChar.test(value.charAt(i))) { i += 1; continue; }
            let start = i;
            let end   = i;
            while (end < value.length && isChar.test(value.charAt(end))) end += 1;
            i = end;
            if (maskIndex < masks.length && masks[maskIndex][0] < end) continue;      // <-- A word running into a mask is part of it
            while (start < end && /['’]/.test(value.charAt(start))) start += 1;
            while (end > start && /['’]/.test(value.charAt(end - 1))) end -= 1;
            if (end <= start) continue;
            const word = value.slice(start, end);
            if (Na__SpellCheck__IsCheckable(word)) words.push({ word : word, start : start, end : end });
        }
        return words;
    }
    // ------------------------------------------------------------

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | Checking
// -----------------------------------------------------------------------------

    // FUNCTION | Is This Word in the User's Words (Starter List or Adam's)?
    // ------------------------------------------------------------
    // In any case, with 's after it, and with a plural s or es: ValeVision's
    // matching (Dictionary__AcceptPossessive, Dictionary__AcceptPlural).
    // ------------------------------------------------------------
    function Na__SpellCheck__IsUserWord(word) {
        const set   = Na__SpellCheck__State.UserWords;
        let lower   = Na__SpellCheck__Normalise(word).toLowerCase();
        if (set.has(lower)) return true;
        if (Na__SpellCheck__CONFIG.AcceptPossessive && /'s$/.test(lower)) {
            lower = lower.slice(0, -2);
            if (set.has(lower)) return true;
        }
        if (Na__SpellCheck__CONFIG.AcceptPlural) {
            if (/es$/.test(lower) && set.has(lower.slice(0, -2))) return true;
            if (/s$/.test(lower) && set.has(lower.slice(0, -1))) return true;
        }
        return false;
    }
    // ------------------------------------------------------------


    // FUNCTION | Is This Word Spelt Right?
    // ------------------------------------------------------------
    // @param  {string}  word
    // @return {boolean} true when it is right, ignored, not a word that is
    //                   checked, or the dictionary is still loading
    // ------------------------------------------------------------
    function Na__SpellCheck__Check(word) {
        const raw = String(word == null ? '' : word);
        if (!Na__SpellCheck__IsCheckable(raw)) return true;
        const cache = Na__SpellCheck__State.Cache;
        if (cache.has(raw)) return cache.get(raw);
        if (!Na__SpellCheck__State.Ready) return true;                                // <-- Nothing is marked until the dictionary is in
        const normal = Na__SpellCheck__Normalise(raw);
        const right  = Na__SpellCheck__State.Ignored.has(normal.toLowerCase())
                    || Na__SpellCheck__IsUserWord(normal)
                    || Na__SpellCheck__State.Engine.correct(normal);
        cache.set(raw, right);
        return right;
    }
    // ------------------------------------------------------------


    // FUNCTION | Every Misspelt Word in a Text
    // ------------------------------------------------------------
    // @param  {string} text
    // @param  {{skipOffset: number}} options  A caret offset whose touching
    //         word is left alone (the word being typed)
    // @return {Array<{word, start, end}>}
    // ------------------------------------------------------------
    function Na__SpellCheck__FindErrors(text, options) {
        if (!Na__SpellCheck__State.Ready) return [];
        const skip = options && Number.isFinite(options.skipOffset) ? options.skipOffset : -1;
        return Na__SpellCheck__Words(text).filter(function (item) {
            if (skip >= item.start && skip <= item.end) return false;
            return !Na__SpellCheck__Check(item.word);
        });
    }
    // ------------------------------------------------------------

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | Suggestions: Candidates and the Typing-Error Ranking
// -----------------------------------------------------------------------------

    const Na__SpellCheck__ALPHABET = 'abcdefghijklmnopqrstuvwxyz';
    const Na__SpellCheck__VOWELS   = 'aeiou';
    const Na__SpellCheck__KEY_ROWS = ['qwertyuiop', 'asdfghjkl', 'zxcvbnm'];           // <-- UK QWERTY letters

    // HELPER FUNCTION | Are Two Letters Neighbours on the Keyboard?
    // ------------------------------------------------------------
    const Na__SpellCheck__KEY_POS = (function () {
        const map = {};
        Na__SpellCheck__KEY_ROWS.forEach(function (row, r) {
            for (let c = 0; c < row.length; c++) map[row[c]] = [r, c + r * 0.5];      // <-- Rows are staggered by half a key
        });
        return map;
    })();
    function Na__SpellCheck__KeysAdjacent(a, b) {
        const pa = Na__SpellCheck__KEY_POS[a], pb = Na__SpellCheck__KEY_POS[b];
        if (!pa || !pb) return false;
        return Math.abs(pa[0] - pb[0]) <= 1 && Math.abs(pa[1] - pb[1]) <= 1.01;
    }
    // ------------------------------------------------------------


    // FUNCTION | How Far a Typed Word Is From a Candidate, as Typing Errors
    // ------------------------------------------------------------
    // A weighted optimal-string-alignment distance. Cheaper: a swap of two
    // neighbouring letters, a doubled or undoubled letter, a dropped letter,
    // one vowel for another, a key next to the right one. Dearer: a random
    // substitution.
    // @param  {string} typed      What Adam typed, lower case
    // @param  {string} candidate  A dictionary word, lower case
    // @return {number}
    // ------------------------------------------------------------
    function Na__SpellCheck__TypingDistance(typed, candidate) {
        const a = typed, b = candidate;
        const rows = a.length + 1, cols = b.length + 1;
        const d = [];
        for (let i = 0; i < rows; i++) { d.push(new Array(cols).fill(0)); d[i][0] = i * 0.8; }
        for (let j = 0; j < cols; j++) d[0][j] = j * 0.75;
        for (let i = 1; i < rows; i++) {
            for (let j = 1; j < cols; j++) {
                const ca = a.charAt(i - 1), cb = b.charAt(j - 1);
                let sub = 0;
                if (ca !== cb) {
                    if (Na__SpellCheck__VOWELS.indexOf(ca) >= 0 && Na__SpellCheck__VOWELS.indexOf(cb) >= 0) sub = 0.7;
                    else if (Na__SpellCheck__KeysAdjacent(ca, cb)) sub = 0.75;
                    else sub = 1.0;
                }
                const deleteCost = (ca === a.charAt(i - 2) || ca === b.charAt(j - 1)) ? 0.45 : 0.8;   // <-- Typed one letter too many (often a double)
                const insertCost = (cb === b.charAt(j - 2) || cb === a.charAt(i - 1)) ? 0.45 : 0.75;  // <-- Left a letter out (often half a double)
                let best = Math.min(d[i - 1][j] + deleteCost, d[i][j - 1] + insertCost, d[i - 1][j - 1] + sub);
                if (i > 1 && j > 1 && ca === b.charAt(j - 2) && a.charAt(i - 2) === cb && ca !== cb) {
                    best = Math.min(best, d[i - 2][j - 2] + 0.55);                    // <-- Two letters swapped: teh -> the
                }
                d[i][j] = best;
            }
        }
        return d[rows - 1][cols - 1];
    }
    // ------------------------------------------------------------


    // FUNCTION | The Cost of Offering a Candidate for a Typed Word
    // ------------------------------------------------------------
    function Na__SpellCheck__CandidateCost(typed, candidate) {
        const t = typed.toLowerCase(), c = candidate.toLowerCase();
        if (t === c) return 0.6;                                                      // <-- Only the capitals differ (london -> London), yet a near British
                                                                                      //     spelling still wins (center -> centre, a swap at 0.55)
        let cost = Na__SpellCheck__TypingDistance(t, c);
        if (t.charAt(0) !== c.charAt(0)) cost += 0.9;                                 // <-- People rarely get the first letter wrong
        const typedLower = typed.charAt(0) === typed.charAt(0).toLowerCase();
        if (typedLower && candidate.charAt(0) !== candidate.charAt(0).toLowerCase()) cost += 0.6;   // <-- A proper noun for a lower-case word comes last
        if (/[\s\-']/.test(candidate) && !/[\s\-']/.test(typed)) cost += 0.3;
        return cost;
    }
    // ------------------------------------------------------------


    // HELPER FUNCTION | Every Word One Edit Away That the Dictionary Knows
    // ------------------------------------------------------------
    function Na__SpellCheck__EditCandidates(lower) {
        const engine = Na__SpellCheck__State.Engine;
        const out    = new Set();
        const tryOne = function (word) {
            if (out.size < Na__SpellCheck__CONFIG.MaxEditCandidates && word && word !== lower && engine.correct(word)) out.add(word);
        };
        for (let i = 0; i <= lower.length; i++) {
            const head = lower.slice(0, i), tail = lower.slice(i);
            if (tail) tryOne(head + tail.slice(1));                                   // <-- Delete
            if (tail.length > 1) tryOne(head + tail.charAt(1) + tail.charAt(0) + tail.slice(2));   // <-- Swap
            for (let k = 0; k < Na__SpellCheck__ALPHABET.length; k++) {
                const ch = Na__SpellCheck__ALPHABET.charAt(k);
                if (tail) tryOne(head + ch + tail.slice(1));                          // <-- Replace
                tryOne(head + ch + tail);                                             // <-- Insert
            }
        }
        return Array.from(out);
    }
    // ------------------------------------------------------------


    // HELPER FUNCTION | Write a Suggestion the Way the Word Was Written
    // ------------------------------------------------------------
    function Na__SpellCheck__MatchCase(typed, suggestion) {
        if (typed.length > 1 && typed === typed.toUpperCase() && typed !== typed.toLowerCase()) return suggestion.toUpperCase();
        const first = typed.charAt(0);
        if (first !== first.toLowerCase() && suggestion.charAt(0) === suggestion.charAt(0).toLowerCase()) {
            return suggestion.charAt(0).toUpperCase() + suggestion.slice(1);
        }
        return suggestion;
    }
    // ------------------------------------------------------------


    // FUNCTION | Suggestions for a Misspelt Word, Best First
    // ------------------------------------------------------------
    // @param  {string} word
    // @return {Array<string>} At most MaxSuggestions, written in the word's own case
    // ------------------------------------------------------------
    function Na__SpellCheck__Suggest(word) {
        const typed = Na__SpellCheck__Normalise(word).trim();
        if (!Na__SpellCheck__State.Ready || !typed) return [];
        const engine = Na__SpellCheck__State.Engine;
        const lower  = typed.toLowerCase();
        const pool   = new Map();                                                     // <-- candidate as written -> nspell's own rank (lower is better)
        let ownList  = [];
        try { ownList = engine.suggest(typed); } catch (error) { ownList = []; }
        ownList.forEach(function (candidate, index) { if (!pool.has(candidate)) pool.set(candidate, index); });
        Na__SpellCheck__EditCandidates(lower).forEach(function (candidate) { if (!pool.has(candidate)) pool.set(candidate, 50); });
        Na__SpellCheck__State.UserEntries.forEach(function (entry) {
            if (/\s/.test(entry.word)) return;
            const candidate = Na__SpellCheck__Normalise(entry.word);
            if (Math.abs(candidate.length - typed.length) <= 2 && Na__SpellCheck__TypingDistance(lower, candidate.toLowerCase()) <= 2) {
                if (!pool.has(candidate)) pool.set(candidate, 40);
            }
        });
        const ranked = Array.from(pool.entries())
            .filter(function (pair) { return pair[0].toLowerCase() !== lower || pair[0] !== typed; })
            .map(function (pair) { return { word : pair[0], rank : pair[1], cost : Na__SpellCheck__CandidateCost(typed, pair[0]) }; })
            .sort(function (a, b) { return (a.cost - b.cost) || (a.rank - b.rank) || (a.word.length - b.word.length); });
        const seen = new Set();
        const out  = [];
        for (const item of ranked) {
            const shown = Na__SpellCheck__MatchCase(typed, item.word);
            const key   = shown.toLowerCase();
            if (seen.has(key) || shown === typed) continue;
            seen.add(key);
            out.push(shown);
            if (out.length >= Na__SpellCheck__CONFIG.MaxSuggestions) break;
        }
        return out;
    }
    // ------------------------------------------------------------

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | The User's Words (Ruby Sends Them; Adding and Removing)
// -----------------------------------------------------------------------------

    // HELPER FUNCTION | Each Single Word of an Entry ("Farrow & Ball" -> Farrow, Ball)
    // ------------------------------------------------------------
    function Na__SpellCheck__EntryWords(entry) {
        return String(entry || '').match(/[\p{L}\p{N}]+(?:['’][\p{L}\p{N}]+)*/gu) || [];
    }
    // ------------------------------------------------------------


    // HELPER FUNCTION | Rebuild the Accepted Set From Every Entry
    // ------------------------------------------------------------
    function Na__SpellCheck__RebuildUserWords() {
        const s = Na__SpellCheck__State;
        s.UserWords.clear();
        s.AppAdded.clear();
        s.UserEntries.forEach(function (entry) {
            Na__SpellCheck__EntryWords(entry.word).forEach(function (part) { s.UserWords.add(Na__SpellCheck__Normalise(part).toLowerCase()); });
            if (entry.appAdded) s.AppAdded.add(Na__SpellCheck__Normalise(entry.word).toLowerCase());
        });
        s.Cache.clear();
    }
    // ------------------------------------------------------------


    // HELPER FUNCTION | Read the Groups Ruby Sent Into Entries
    // ------------------------------------------------------------
    function Na__SpellCheck__EntriesFrom(groups, appGroupKey) {
        const entries = [];
        (Array.isArray(groups) ? groups : []).forEach(function (group) {
            const key = String((group && group.key) || '');
            (Array.isArray(group && group.words) ? group.words : []).forEach(function (word) {
                if (typeof word === 'string' && word.trim()) {
                    entries.push({ word : word.trim(), groupKey : key, groupTitle : String(group.title || key), appAdded : key === appGroupKey });
                }
            });
        });
        return entries;
    }
    // ------------------------------------------------------------


    // FUNCTION | Ruby Sends Both Dictionaries (on_dialog_ready, and After Every Change)
    // ------------------------------------------------------------
    // @param {Object|string} payload  { ok, file, error, appGroupKey, groups:[{key,title,note,words}],
    //                                   starter: { ok, file, error, groups } }
    // ------------------------------------------------------------
    function Na__SpellCheck__OnUserDictionary(payload) {
        const data = (NS.Bridge && NS.Bridge.parse) ? NS.Bridge.parse(payload) : (typeof payload === 'string' ? JSON.parse(payload) : (payload || {}));
        const s    = Na__SpellCheck__State;
        const appKey = String(data.appGroupKey || 'AddedInTheApp');
        s.Dictionary = { ok : !!data.ok, file : String(data.file || ''), error : String(data.error || ''), appGroupKey : appKey };
        s.Received   = true;
        const starter = data.starter || {};
        s.UserEntries = Na__SpellCheck__EntriesFrom(starter.groups, null).concat(Na__SpellCheck__EntriesFrom(data.groups, appKey));
        Na__SpellCheck__RebuildUserWords();
        if (s.Ready) Na__SpellCheck__TeachEngine();
        if (data.error) {
            console.warn('[Na Notepad] My Dictionary: ' + data.error);
            if (s.LastWarned !== data.error) Na__SpellCheck__Say(Na__SpellCheck__Label('Unreadable', { reason : data.error }), 'error');   // <-- Once per fault, not on every resend
        }
        s.LastWarned = String(data.error || '');
        if (starter.error) console.warn('[Na Notepad] Starter word list: ' + starter.error);
        Na__SpellCheck__Refresh();
    }
    // ------------------------------------------------------------


    // FUNCTION | Ruby Answers an Add or a Remove
    // ------------------------------------------------------------
    // @param {Object|string} payload  { ok, action, word, message, dictionary }
    // ------------------------------------------------------------
    function Na__SpellCheck__OnUserDictionarySaved(payload) {
        const data = (NS.Bridge && NS.Bridge.parse) ? NS.Bridge.parse(payload) : (typeof payload === 'string' ? JSON.parse(payload) : (payload || {}));
        if (data.dictionary) Na__SpellCheck__OnUserDictionary(data.dictionary);       // <-- The file as Ruby wrote it is the truth
        if (data.message) Na__SpellCheck__Say(data.message, data.ok ? 'info' : 'error');
    }
    // ------------------------------------------------------------


    // HELPER FUNCTION | Give nspell the User's Words, So It Suggests Them Too
    // ------------------------------------------------------------
    function Na__SpellCheck__TeachEngine() {
        const engine = Na__SpellCheck__State.Engine;
        if (!engine) return;
        Na__SpellCheck__State.UserEntries.forEach(function (entry) {
            Na__SpellCheck__EntryWords(entry.word).forEach(function (part) {
                const word = Na__SpellCheck__Normalise(part);
                try { engine.add(word); } catch (error) { /* a word nspell refuses is still accepted by the user set */ }
            });
        });
    }
    // ------------------------------------------------------------


    // FUNCTION | Add a Word to Adam's Own Dictionary
    // ------------------------------------------------------------
    // Accepted at once (the underline goes), then written by Ruby; Ruby's
    // answer resends the file as written.
    // @return {boolean} false when it is not a word a dictionary can hold
    // ------------------------------------------------------------
    function Na__SpellCheck__AddToUserDictionary(word) {
        const clean = Na__SpellCheck__CleanWord(word);
        if (!clean) { Na__SpellCheck__Say(Na__SpellCheck__Label('NotAWord', { word : word }), 'error'); return false; }
        const s = Na__SpellCheck__State;
        if (!s.Dictionary.ok && s.Dictionary.error) {
            Na__SpellCheck__Say(Na__SpellCheck__Label('Unreadable', { reason : s.Dictionary.error }), 'error');
            return false;
        }
        s.UserEntries.push({ word : clean, groupKey : s.Dictionary.appGroupKey, groupTitle : '', appAdded : true });
        Na__SpellCheck__RebuildUserWords();
        if (s.Engine) { try { s.Engine.add(Na__SpellCheck__Normalise(clean)); } catch (error) { /* see TeachEngine */ } }
        Na__SpellCheck__Refresh();
        if (NS.Bridge) NS.Bridge.call(Na__SpellCheck__CONFIG.Callbacks.AddWord, { word : clean });
        return true;
    }
    // ------------------------------------------------------------


    // FUNCTION | Take a Word the App Added Out of Adam's Dictionary
    // ------------------------------------------------------------
    function Na__SpellCheck__RemoveFromUserDictionary(word) {
        const clean = Na__SpellCheck__CleanWord(word);
        if (!clean || !Na__SpellCheck__IsAppAdded(clean)) return false;
        const lower = Na__SpellCheck__Normalise(clean).toLowerCase();
        const s = Na__SpellCheck__State;
        s.UserEntries = s.UserEntries.filter(function (entry) { return !(entry.appAdded && Na__SpellCheck__Normalise(entry.word).toLowerCase() === lower); });
        Na__SpellCheck__RebuildUserWords();
        if (s.Engine) { try { s.Engine.remove(Na__SpellCheck__Normalise(clean)); } catch (error) { /* nspell keeps it; the user set no longer does */ } }
        Na__SpellCheck__Refresh();
        if (NS.Bridge) NS.Bridge.call(Na__SpellCheck__CONFIG.Callbacks.RemoveWord, { word : clean });
        return true;
    }
    // ------------------------------------------------------------


    // FUNCTION | Was This Word Added From the App (So It Can Be Removed)?
    // ------------------------------------------------------------
    function Na__SpellCheck__IsAppAdded(word) {
        return Na__SpellCheck__State.AppAdded.has(Na__SpellCheck__Normalise(word).toLowerCase());
    }
    // ------------------------------------------------------------


    // FUNCTION | Ignore a Word Until the Notepad Closes
    // ------------------------------------------------------------
    function Na__SpellCheck__Ignore(word) {
        const lower = Na__SpellCheck__Normalise(word).toLowerCase();
        if (!lower) return;
        Na__SpellCheck__State.Ignored.add(lower);
        Na__SpellCheck__State.Cache.clear();
        Na__SpellCheck__Refresh();
        Na__SpellCheck__Say(Na__SpellCheck__Label('Ignored', { word : word }));
    }
    // ------------------------------------------------------------

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | The Editor's Underlines
// -----------------------------------------------------------------------------

    // HELPER FUNCTION | Ask the Editor to Repaint Its Decorations
    // ------------------------------------------------------------
    function Na__SpellCheck__Refresh() {
        if (NS.Editor && typeof NS.Editor.refreshDecorations === 'function') NS.Editor.refreshDecorations();
    }
    // ------------------------------------------------------------


    // HELPER FUNCTION | The Caret Offset to Leave Alone While Adam Types
    // ------------------------------------------------------------
    function Na__SpellCheck__TypingOffset() {
        const editor = NS.Editor;
        if (!editor || !editor.element || typeof document === 'undefined') return -1;
        const field = editor.element;
        if (document.activeElement !== field) return -1;
        if (Na__SpellCheck__Now() - Na__SpellCheck__State.LastEditAt > Na__SpellCheck__CONFIG.TypingGraceMs) return -1;
        if (field.selectionStart !== field.selectionEnd) return -1;
        if (field.selectionEnd !== Na__SpellCheck__State.LastEditCaret) return -1;    // <-- The caret moved away (a click, a right click): nothing is being typed there
        return field.selectionEnd;
    }
    // ------------------------------------------------------------


    // FUNCTION | The Decorator CORE's Editor Calls on Every Paint
    // ------------------------------------------------------------
    function Na__SpellCheck__Decorate(text) {
        const className = Na__SpellCheck__CONFIG.ErrorClass;
        return Na__SpellCheck__FindErrors(text, { skipOffset : Na__SpellCheck__TypingOffset() }).map(function (item) {
            return { start : item.start, end : item.end, className : className };
        });
    }
    // ------------------------------------------------------------


    // HELPER FUNCTION | After an Edit: Wait, Then Check the Word Just Typed
    // ------------------------------------------------------------
    function Na__SpellCheck__OnEdit() {
        const s = Na__SpellCheck__State;
        s.LastEditAt    = Na__SpellCheck__Now();
        s.LastEditCaret = (NS.Editor && NS.Editor.element) ? NS.Editor.element.selectionEnd : -1;
        if (s.GraceTimer) clearTimeout(s.GraceTimer);
        s.GraceTimer = setTimeout(function () { s.GraceTimer = null; Na__SpellCheck__Refresh(); }, Na__SpellCheck__CONFIG.TypingGraceMs + 50);
    }
    // ------------------------------------------------------------

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | Loading the Dictionary
// -----------------------------------------------------------------------------

    // FUNCTION | Build the Checker From the Vendored Engine and Dictionary
    // ------------------------------------------------------------
    // Exported for node tests, which load the two vendor files themselves.
    // ------------------------------------------------------------
    function Na__SpellCheck__BuildEngine() {
        const vendor = NS.Vendor || {};
        if (typeof vendor.NSpell !== 'function' || !vendor.EnGb || !vendor.EnGb.aff) throw new Error('the vendored engine or dictionary did not load');
        const t0 = Na__SpellCheck__Now();
        const engine = vendor.NSpell(vendor.EnGb.aff, vendor.EnGb.dic);
        Na__SpellCheck__State.Stats.buildMs = Math.round(Na__SpellCheck__Now() - t0);
        Na__SpellCheck__State.Stats.words   = Object.keys(engine.data).length;
        vendor.EnGb.aff = null;                                                       // <-- 1.4 MB of text no longer needed: the checker holds its own
        vendor.EnGb.dic = null;
        Na__SpellCheck__State.Engine = engine;
        Na__SpellCheck__TeachEngine();
        Na__SpellCheck__State.Ready = true;
        Na__SpellCheck__State.Cache.clear();
        Na__SpellCheck__State.ReadyWaiters.splice(0).forEach(function (fn) { try { fn(); } catch (error) { console.error(error); } });
        return engine;
    }
    // ------------------------------------------------------------


    // FUNCTION | Load the Vendored Files, Then Build (Once)
    // ------------------------------------------------------------
    async function Na__SpellCheck__Load() {
        const s = Na__SpellCheck__State;
        if (s.Ready || s.Loading) return;
        s.Loading = true;
        try {
            const boot = NS.Boot;
            const t0 = Na__SpellCheck__Now();
            if (!(NS.Vendor && NS.Vendor.NSpell)) {
                if (!(await boot.loadScript(Na__SpellCheck__CONFIG.EngineScript))) throw new Error('missing ' + Na__SpellCheck__CONFIG.EngineScript);
            }
            const t1 = Na__SpellCheck__Now();
            if (!(NS.Vendor && NS.Vendor.EnGb)) {
                if (!(await boot.loadScript(Na__SpellCheck__CONFIG.DictionaryScript))) throw new Error('missing ' + Na__SpellCheck__CONFIG.DictionaryScript);
            }
            const t2 = Na__SpellCheck__Now();
            s.Stats.engineLoadMs     = Math.round(t1 - t0);
            s.Stats.dictionaryLoadMs = Math.round(t2 - t1);
            await new Promise(function (resolve) { setTimeout(resolve, Na__SpellCheck__CONFIG.BuildDelayMs); });
            Na__SpellCheck__BuildEngine();
            if (!s.Received && NS.Bridge) NS.Bridge.call(Na__SpellCheck__CONFIG.Callbacks.GetDictionaries, {});   // <-- Ruby sends them at ready; ask again if they have not come
            console.info('[Na Notepad] British English spellcheck ready: ' + s.Stats.words + ' stems; engine ' + s.Stats.engineLoadMs
                       + ' ms, dictionary ' + s.Stats.dictionaryLoadMs + ' ms, build ' + s.Stats.buildMs + ' ms.');
            Na__SpellCheck__Refresh();
        } catch (error) {
            console.error('[Na Notepad] Spellcheck failed to load:', error);
            Na__SpellCheck__Say(Na__SpellCheck__Label('EngineFailed', { reason : error.message }), 'error');
        } finally {
            s.Loading = false;
        }
    }
    // ------------------------------------------------------------


    // FUNCTION | Run a Function Once the Dictionary Is In
    // ------------------------------------------------------------
    function Na__SpellCheck__OnReady(fn) {
        if (typeof fn !== 'function') return;
        if (Na__SpellCheck__State.Ready) fn(); else Na__SpellCheck__State.ReadyWaiters.push(fn);
    }
    // ------------------------------------------------------------


    // FUNCTION | Start: Register the Underlines, Load the Dictionary, Ask Ruby for the Words
    // ------------------------------------------------------------
    function Na__SpellCheck__Start() {
        const editor = NS.Editor;
        if (!editor || typeof editor.registerDecorator !== 'function') throw new Error('the editor is missing');
        editor.registerDecorator(Na__SpellCheck__CONFIG.DecoratorName, Na__SpellCheck__Decorate);
        if (typeof editor.onChange === 'function') editor.onChange(Na__SpellCheck__OnEdit);
        if (editor.element) editor.element.setAttribute('spellcheck', 'false');      // <-- Never the browser's checker as well (CORE sets it too)
        Na__SpellCheck__Load();
    }
    // ------------------------------------------------------------

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | Module Exports
// -----------------------------------------------------------------------------

    NS.Spell = {
        check                     : Na__SpellCheck__Check,
        suggest                   : Na__SpellCheck__Suggest,
        addToUserDictionary       : Na__SpellCheck__AddToUserDictionary,
        removeFromUserDictionary  : Na__SpellCheck__RemoveFromUserDictionary,
        isAppAdded                : Na__SpellCheck__IsAppAdded,
        isUserWord                : Na__SpellCheck__IsUserWord,
        isCheckable               : Na__SpellCheck__IsCheckable,
        ignore                    : Na__SpellCheck__Ignore,
        findErrors                : Na__SpellCheck__FindErrors,
        words                     : Na__SpellCheck__Words,
        onReady                   : Na__SpellCheck__OnReady,
        onUserDictionary          : Na__SpellCheck__OnUserDictionary,
        onUserDictionarySaved     : Na__SpellCheck__OnUserDictionarySaved,
        cleanWord                 : Na__SpellCheck__CleanWord,
        get ready()      { return Na__SpellCheck__State.Ready; },
        get stats()      { return Object.assign({}, Na__SpellCheck__State.Stats); },
        get dictionary() { return Object.assign({}, Na__SpellCheck__State.Dictionary); },
        _test : {                                                                     // <-- For node tests only
            buildEngine    : Na__SpellCheck__BuildEngine,
            maskedRanges   : Na__SpellCheck__MaskedRanges,
            typingDistance : Na__SpellCheck__TypingDistance,
            config         : Na__SpellCheck__CONFIG
        }
    };

    if (NS.Boot && typeof NS.Boot.onReady === 'function') NS.Boot.onReady(Na__SpellCheck__Start);

// endregion -------------------------------------------------------------------

})();

// =============================================================================
// END OF FILE
// =============================================================================
