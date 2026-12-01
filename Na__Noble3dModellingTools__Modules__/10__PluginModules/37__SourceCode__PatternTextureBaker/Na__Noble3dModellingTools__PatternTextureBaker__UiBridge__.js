// =============================================================================
// NA NOBLE3D MODELLING TOOLS - PATTERN TEXTURE BAKER - UI BRIDGE
// =============================================================================
//
// FILE       : Na__Noble3dModellingTools__PatternTextureBaker__UiBridge__.js
// NAMESPACE  : window.Na__PatternBake__*
// AUTHOR     : Adam Noble - Noble Architecture
// PURPOSE    : Synchronise Pattern Texture Baker controls, render candidate
//              and archive inspection tables, and send Bake / Unbake / Rebake
//              commands to Ruby.
// CREATED    : 01-Dec-2026
//
// =============================================================================

(function () {
    'use strict';

    var na_controlsInitialized = false;
    var na_debounceTimer       = null;

    function na_el(id) {
        return document.getElementById(id);
    }

    function na_escapeHtml(text) {
        return String(text == null ? '' : text)
            .replace(/&/g, '&amp;')
            .replace(/</g, '&lt;')
            .replace(/>/g, '&gt;')
            .replace(/"/g, '&quot;');
    }

    function na_readOptionsFromControls() {
        return {
            mm_per_px:                parseFloat(na_el('naBake_mmPerPx').value) || 5.0,
            max_texture_px:           parseInt(na_el('naBake_maxTexPx').value, 10) || 2048,
            line_width_px:            parseFloat(na_el('naBake_lineWidthPx').value) || 1.6,
            contrast:                 parseFloat(na_el('naBake_contrast').value) || 1.2,
            background_hex:           na_el('naBake_bgHex').value || '#FFFFFF',
            coplanar_tol_mm:          parseFloat(na_el('naBake_coplanarTol').value) || 10.0,
            keep_offset_bands_vector: !!na_el('naBake_keepBands').checked
        };
    }

    function na_applyOptionsToControls(opts) {
        if (!opts) { return; }
        if (opts.mm_per_px != null) {
            na_el('naBake_mmPerPx').value      = opts.mm_per_px;
            na_el('naBake_mmPerPxRange').value = opts.mm_per_px;
        }
        if (opts.max_texture_px != null) {
            na_el('naBake_maxTexPx').value = String(opts.max_texture_px);
        }
        if (opts.line_width_px != null) {
            na_el('naBake_lineWidthPx').value      = opts.line_width_px;
            na_el('naBake_lineWidthPxRange').value = opts.line_width_px;
        }
        if (opts.contrast != null) {
            na_el('naBake_contrast').value      = opts.contrast;
            na_el('naBake_contrastRange').value = opts.contrast;
        }
        if (opts.background_hex) {
            na_el('naBake_bgHex').value    = opts.background_hex;
            na_el('naBake_bgPicker').value = opts.background_hex.toLowerCase();
        }
        if (opts.coplanar_tol_mm != null) {
            na_el('naBake_coplanarTol').value = opts.coplanar_tol_mm;
        }
        if (opts.keep_offset_bands_vector != null) {
            na_el('naBake_keepBands').checked = !!opts.keep_offset_bands_vector;
        }
    }

    function na_scheduleLiveRefresh() {
        if (na_debounceTimer) {
            clearTimeout(na_debounceTimer);
        }
        na_debounceTimer = setTimeout(function () {
            na_requestRefresh();
        }, 180);
    }

    function na_requestRefresh() {
        if (window.sketchup && window.sketchup.na_refresh_state) {
            window.sketchup.na_refresh_state(JSON.stringify({
                scope:   na_el('naBake_scopeSelect').value,
                options: na_readOptionsFromControls()
            }));
        }
    }

    function na_bindRangePair(rangeId, numId) {
        var rEl = na_el(rangeId);
        var nEl = na_el(numId);

        rEl.addEventListener('input', function () {
            nEl.value = rEl.value;
            na_scheduleLiveRefresh();
        });
        nEl.addEventListener('change', function () {
            rEl.value = nEl.value;
            na_scheduleLiveRefresh();
        });
    }

    function na_renderCandidates(inspection) {
        var body  = na_el('naBake_candidatesBody');
        var badge = na_el('naBake_candSummaryBadge');

        if (!inspection || !inspection.candidate_scopes || inspection.candidate_scopes.length === 0) {
            badge.textContent = '0 faces';
            body.innerHTML    = '<div class="naBake__Empty">No unbaked vector surface pattern groups found in target scope.</div>';
            return;
        }

        badge.textContent = inspection.candidate_face_count + ' face(s) / ' + inspection.candidate_segment_count + ' segs';

        var html = '';
        inspection.candidate_scopes.forEach(function (sc) {
            html += '<div class="naBake__ScopeCard">';
            html += '  <div class="naBake__RowTop">';
            html += '    <span class="naBake__RowTitle">' + na_escapeHtml(sc.container_name) + '</span>';
            if (sc.container_id > 0) {
                html += '  <button class="naBake__Btn naBake__Btn--small" type="button" data-select-id="' + sc.container_id + '">Select</button>';
            }
            html += '  </div>';
            html += '  <div class="naBake__RowMeta">';
            html +=      sc.pattern_group_count + ' vector group(s), ' +
                         sc.instance_count + ' tile/slate instance(s), ' +
                         sc.matched_segment_count + ' matched segment(s) -> ' +
                         sc.matched_face_count + ' host face(s)';
            if (sc.offset_band_group_count > 0) {
                html += ' (' + sc.offset_band_group_count + ' offset band group(s) kept as 3D vectors)';
            }
            html += '  </div>';

            if (sc.faces && sc.faces.length > 0) {
                html += '<table class="naBake__FaceTable"><thead><tr>';
                html += '<th>Host Group / Face</th><th>Plane Size (mm)</th><th>Baked PNG (px)</th><th>Eff. mm/px</th><th>Segments</th>';
                html += '</tr></thead><tbody>';
                sc.faces.forEach(function (f) {
                    html += '<tr>';
                    html += '<td>' + na_escapeHtml(f.mass_group_name) + ' (#' + f.face_id + ')</td>';
                    html += '<td>' + f.span_u_mm + ' x ' + f.span_v_mm + '</td>';
                    html += '<td>' + f.width_px + ' x ' + f.height_px + '</td>';
                    html += '<td>' + f.eff_mm_per_px + '</td>';
                    html += '<td>' + f.segment_count + '</td>';
                    html += '</tr>';
                });
                html += '</tbody></table>';
            }
            html += '</div>';
        });

        body.innerHTML = html;
    }

    function na_renderRecords(records) {
        var body  = na_el('naBake_recordsBody');
        var badge = na_el('naBake_recordsSummaryBadge');
        var list  = Array.isArray(records) ? records : [];

        badge.textContent = list.length + ' stored';
        if (list.length === 0) {
            body.innerHTML = '<div class="naBake__Empty">No baked pattern archives stored in this model yet.</div>';
            return;
        }

        var html = '';
        list.forEach(function (rec) {
            var s = rec.settings || {};
            html += '<div class="naBake__RecordRow">';
            html += '  <div class="naBake__RowTop">';
            html += '    <span class="naBake__RowTitle">' + na_escapeHtml(rec.bake_id) + ' - ' + na_escapeHtml(rec.container_name) + '</span>';
            html += '    <div class="naBake__RowBtns">';
            if (rec.container_id > 0) {
                html += '  <button class="naBake__Btn naBake__Btn--small" type="button" data-select-id="' + rec.container_id + '">Select</button>';
            }
            html += '      <button class="naBake__Btn naBake__Btn--small naBake__Btn--amber" type="button" data-rebake-id="' + na_escapeHtml(rec.bake_id) + '">Rebake</button>';
            html += '      <button class="naBake__Btn naBake__Btn--small" type="button" data-unbake-id="' + na_escapeHtml(rec.bake_id) + '">Unbake</button>';
            html += '    </div>';
            html += '  </div>';
            html += '  <div class="naBake__RowMeta">';
            html +=      rec.baked_face_count + ' baked face(s) | Archived: ' +
                         rec.archived_group_count + ' group(s), ' +
                         rec.archived_edge_count + ' edges, ' +
                         rec.archived_instance_count + ' instances';
            if (s.mm_per_px != null) {
                html += ' | Settings: ' + s.mm_per_px + ' mm/px, max ' + s.max_texture_px + ' px, ' + s.line_width_px + ' px line, x' + s.contrast + ' contrast';
            }
            html += '  </div>';
            html += '</div>';
        });

        body.innerHTML = html;
    }

    window.Na__PatternBake__SetStatus = function (message, ok) {
        var el = na_el('naBake_statusText');
        el.textContent = String(message || '');
        el.className   = 'naBake__StatusText ' + (ok ? 'naBake__StatusText--ok' : 'naBake__StatusText--err');
    };

    window.Na__PatternBake__SetState = function (payload) {
        if (!payload) { return; }

        if (!na_controlsInitialized && payload.saved_options) {
            na_applyOptionsToControls(payload.saved_options);
            na_controlsInitialized = true;
        }

        if (payload.scope) {
            na_el('naBake_scopeSelect').value = payload.scope;
        }

        var selMeta = na_el('naBake_selectionMeta');
        if (payload.selection_empty) {
            selMeta.textContent = 'No selection (inspecting whole model)';
        } else {
            selMeta.textContent = payload.selection_count + ' selected entity/entities';
        }

        na_renderCandidates(payload.inspection);
        na_renderRecords(payload.all_bake_records);

        if (payload.inspection && payload.inspection.message) {
            var st = na_el('naBake_statusText');
            if (st.textContent === 'Ready.') {
                st.textContent = payload.inspection.message;
            }
        }
    };

    function na_attachEvents() {
        na_bindRangePair('naBake_mmPerPxRange', 'naBake_mmPerPx');
        na_bindRangePair('naBake_lineWidthPxRange', 'naBake_lineWidthPx');
        na_bindRangePair('naBake_contrastRange', 'naBake_contrast');

        na_el('naBake_maxTexPx').addEventListener('change', na_scheduleLiveRefresh);
        na_el('naBake_coplanarTol').addEventListener('change', na_scheduleLiveRefresh);
        na_el('naBake_keepBands').addEventListener('change', na_scheduleLiveRefresh);
        na_el('naBake_scopeSelect').addEventListener('change', na_requestRefresh);

        na_el('naBake_bgPicker').addEventListener('input', function (ev) {
            na_el('naBake_bgHex').value = String(ev.target.value || '#ffffff').toUpperCase();
        });
        na_el('naBake_bgHex').addEventListener('change', function (ev) {
            var v = String(ev.target.value || '').trim();
            if (/^#[0-9A-Fa-f]{6}$/.test(v)) {
                na_el('naBake_bgPicker').value = v.toLowerCase();
            }
        });

        na_el('naBake_btnRefresh').addEventListener('click', na_requestRefresh);

        na_el('naBake_btnBake').addEventListener('click', function () {
            if (window.sketchup && window.sketchup.na_bake) {
                window.Na__PatternBake__SetStatus('Baking vector pattern(s) to MAT000E textures...', true);
                window.sketchup.na_bake(JSON.stringify({
                    scope:   na_el('naBake_scopeSelect').value,
                    options: na_readOptionsFromControls()
                }));
            }
        });

        na_el('naBake_btnUnbakeAll').addEventListener('click', function () {
            if (window.sketchup && window.sketchup.na_unbake) {
                window.sketchup.na_unbake(JSON.stringify({
                    scope: na_el('naBake_scopeSelect').value
                }));
            }
        });

        na_el('naBake_btnRebakeAll').addEventListener('click', function () {
            if (window.sketchup && window.sketchup.na_rebake) {
                window.Na__PatternBake__SetStatus('Rebaking stored pattern record(s) with updated settings...', true);
                window.sketchup.na_rebake(JSON.stringify({
                    scope:   na_el('naBake_scopeSelect').value,
                    options: na_readOptionsFromControls()
                }));
            }
        });

        document.body.addEventListener('click', function (ev) {
            var btn = ev.target.closest('button');
            if (!btn) { return; }

            var selId    = btn.getAttribute('data-select-id');
            var unbakeId = btn.getAttribute('data-unbake-id');
            var rebakeId = btn.getAttribute('data-rebake-id');

            if (selId && window.sketchup && window.sketchup.na_select_container) {
                window.sketchup.na_select_container(selId);
            } else if (unbakeId && window.sketchup && window.sketchup.na_unbake) {
                window.sketchup.na_unbake(JSON.stringify({
                    scope:    'model',
                    bake_ids: [unbakeId]
                }));
            } else if (rebakeId && window.sketchup && window.sketchup.na_rebake) {
                window.Na__PatternBake__SetStatus('Rebaking ' + rebakeId + '...', true);
                window.sketchup.na_rebake(JSON.stringify({
                    scope:    'model',
                    bake_ids: [rebakeId],
                    options:  na_readOptionsFromControls()
                }));
            }
        });
    }

    document.addEventListener('DOMContentLoaded', function () {
        na_attachEvents();
        if (window.sketchup && window.sketchup.na_dialog_ready) {
            window.sketchup.na_dialog_ready('');
        }
    });
}());
