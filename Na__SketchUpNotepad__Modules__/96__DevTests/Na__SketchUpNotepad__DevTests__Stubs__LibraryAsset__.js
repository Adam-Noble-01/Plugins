// =============================================================================
// NA SKETCHUP NOTEPAD - DEV TESTS - STUBS - LIBRARY ASSET
// =============================================================================
//
// FILE       : Na__SketchUpNotepad__DevTests__Stubs__LibraryAsset__.js
// PURPOSE    : Stands in for Ruby's side of LIBRARY ASSET (1.0.3) in a browser
// CREATED    : 10-Dec-2026
//
// DESCRIPTION:
// - Loaded only with ?devtest=1 (Boot's DevTestScripts), never in SketchUp.
// - Na__Notepad__Asset__Reveal: records each ask in
//   window.Na__DevTests__AssetCalls and answers on the status line, as Ruby
//   does once the Component Editor has the asset.
// - window.Na__DevTests__SendAsset(place): sends a sample block exactly as the
//   Component Editor's Send to Notepad does ('caret', or 'end' for a window
//   that has just opened).
//
// =============================================================================

(function () {
    'use strict';

    window.sketchup                 = window.sketchup || {};
    window.Na__DevTests__AssetCalls = window.Na__DevTests__AssetCalls || [];

    const Na__DOT = String.fromCharCode(0xB7);

    const Na__RECORD = {
        SketchUp__LibraryAsset__Record             : {
            Asset__Code        : '11_2401',
            Asset__Name        : 'CutStone Column TuscanOrder Rounded Type-01',
            Asset__Definition  : '11_2401__CutStone__Column__TuscanOrder__Rounded__Type-01__',
            Asset__Category    : 'Building',
            Asset__Type        : '',
            Asset__Is2d        : false,
            File__Name         : '11_2401__CutStone__Column__TuscanOrder__Rounded__Type-01__.skp',
            File__RelativePath : 'Na__CoreLib__3dAssets/11__Building__Masonry/11_2000__CutStone/11_2401__CutStone__Column__TuscanOrder__Rounded__Type-01__.skp',
            File__Path         : 'D:/Stub/Library/Na__CoreLib__3dAssets/11__Building__Masonry/11_2000__CutStone/11_2401__CutStone__Column__TuscanOrder__Rounded__Type-01__.skp'
        },
        SketchUp__LibraryAsset__AssetLibraryGet    : { action : 'get', path : 'Na__CoreLib__3dAssets/11__Building__Masonry/11_2000__CutStone/11_2401__CutStone__Column__TuscanOrder__Rounded__Type-01__.skp' }
    };

    const Na__ASSET_TEXT = [
        '#### Library Asset: 11_2401 ' + Na__DOT + ' CutStone Column TuscanOrder Rounded Type-01',
        '',
        '```json',
        JSON.stringify(Na__RECORD, null, 4),
        '```'
    ].join('\n');

    function Na__CallJs(target, payload) {
        const stub = window.Na__NotepadStub;
        if (stub && typeof stub.callJs === 'function') { stub.callJs(target, payload); return; }
        setTimeout(function () {
            const asset = window.Na__Notepad && window.Na__Notepad.LibraryAsset;
            if (asset && typeof asset.receive === 'function') asset.receive(payload);
        }, 60);
    }

    function Na__On(name, fn) {
        const stub = window.Na__NotepadStub;
        if (stub && typeof stub.on === 'function') { stub.on(name, fn); return; }      // <-- CORE's: logs the call, adds only if missing
        if (typeof window.sketchup[name] === 'function') return;
        window.sketchup[name] = function (json) { fn(JSON.parse(json || '{}')); };
    }

    Na__On('Na__Notepad__Asset__Reveal', function (payload) {
        window.Na__DevTests__AssetCalls.push(payload);
        const status = window.Na__Notepad && window.Na__Notepad.Status;
        if (status && typeof status.show === 'function') status.show('[stub] ' + (payload.code || 'The asset') + ': shown in the Component Editor Gallery.', { kind : 'info' });
    });

    window.Na__DevTests__ASSET_TEXT = Na__ASSET_TEXT;
    window.Na__DevTests__SendAsset  = function (place) {
        Na__CallJs('Na__Notepad.LibraryAsset.receive', {
            ok      : true,
            kind    : 'asset',
            text    : Na__ASSET_TEXT,
            place   : place === 'end' ? 'end' : 'caret',
            message : '[stub] 11_2401 ' + Na__DOT + ' CutStone Column TuscanOrder Rounded Type-01: added to the note.'
        });
    };

})();
