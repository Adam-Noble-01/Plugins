# =============================================================================
# NA SKETCHUP MCP - PYTHON SERVER - HEADLESS PLAN SLICER & WALL OVERLAY DIFF
# =============================================================================
#
# FILE       : Na__SketchUpMcp__Server__PlanOverlay__.py
# PURPOSE    : Server-side read-only skp_plan_slice and skp_wall_overlay_diff
#              backed by SketchUp's standalone C API (SketchUpAPI.dll) + Shapely
#              in an isolated main-thread child subprocess. Extracts horizontal
#              2D wall, clad pop-out, footing/plinth, bay, slab, door (with
#              02__Linetype__DoorSwings arcs), window and stair geometry, runs
#              an automatic Uncovered Footprint Audit (catching missing built-out
#              clad bays/cheeks), and computes exact 4-state Existing vs Proposed
#              demolition/retention overlays with 100% additive linear-m closure.
# CREATED    : 01-Dec-2026 (1.0.51)
#
# STDLIB AT IMPORT TIME:
# Server-side entry points use Python stdlib only. Shapely is imported strictly
# inside the --worker subprocess so MCP startup never fails if Shapely is absent.
#
# CLI (fallback when MCP tools are not loaded in a session):
#   python Na__SketchUpMcp__Server__PlanOverlay__.py slice <file.skp> [--out slice.json]
#   python Na__SketchUpMcp__Server__PlanOverlay__.py diff <existing.skp> <proposed.skp> [--out audit.json]
#
# =============================================================================

import argparse
import ctypes as C
from decimal import Decimal, ROUND_HALF_UP
import json
import math
import os
from pathlib import Path
import subprocess
import sys

import Na__SketchUpMcp__Server__HeadlessSkp__ as Na__HeadlessSkp


NA_INCH_MM = 25.4
NA_DEFAULT_TIMEOUT_S = 120
NA_IDENT = [
    1.0, 0.0, 0.0, 0.0,
    0.0, 1.0, 0.0, 0.0,
    0.0, 0.0, 1.0, 0.0,
    0.0, 0.0, 0.0, 1.0,
]

NA_SKIP_OVERHEAD_KEYWORDS = (
    'capping', 'downstand', 'bulkhead', 'pelmet', 'coffer', 'steelbeam',
    'soldiercourse', 'slattedpanelling', 'timber__dormer', 'wall__gable__frontright__timbers',
    'wall__gable__frontright__panels',
)


class Na__PlanOverlayError(Na__HeadlessSkp.Na__HeadlessSkpError):
    """Structured error returned to ToolRunner."""


# -----------------------------------------------------------------------------
# REGION | Server-Side Entry Points (Spawn Main-Thread C API Subprocess)
# -----------------------------------------------------------------------------

def Na__PlanOverlay__Slice(arguments, timeout_s=NA_DEFAULT_TIMEOUT_S):
    path = str(arguments.get('path', '')).strip()
    if not path:
        raise Na__PlanOverlayError('invalid_params', 'path is required.', 'Pass an absolute path to a .skp file.')
    if not os.path.isfile(path):
        raise Na__PlanOverlayError('file_error', 'File not found: %s.' % path, 'Check the .skp file path.')
    return na_run_worker({'op': 'slice', 'arguments': arguments}, timeout_s)


def Na__PlanOverlay__Diff(arguments, timeout_s=NA_DEFAULT_TIMEOUT_S):
    ex_path = str(arguments.get('existing_path', '')).strip()
    pr_path = str(arguments.get('proposed_path', '')).strip()
    for label, p in (('existing_path', ex_path), ('proposed_path', pr_path)):
        if not p:
            raise Na__PlanOverlayError('invalid_params', '%s is required.' % label, 'Pass existing_path and proposed_path.')
        if not os.path.isfile(p):
            raise Na__PlanOverlayError('file_error', '%s file not found: %s.' % (label, p), 'Check the .skp file path.')
    return na_run_worker({'op': 'diff', 'arguments': arguments}, timeout_s)


def na_run_worker(job, timeout_s):
    dll_dir = Na__HeadlessSkp.Na__HeadlessSkp__FindDllDir()
    if not dll_dir:
        raise Na__PlanOverlayError(
            'unsupported',
            'SketchUpAPI.dll was not found under C:\\Program Files\\SketchUp\\SketchUp 2027..2024.',
            'Install SketchUp 2026/2027 or set NA_SKETCHUP_API_DLL_DIR to the folder containing SketchUpAPI.dll.'
        )
    job['dll_dir'] = dll_dir
    cmd = [sys.executable, '-B', os.path.abspath(__file__), '--worker']
    try:
        proc = subprocess.run(
            cmd,
            input=json.dumps(job, ensure_ascii=False),
            capture_output=True,
            text=True,
            encoding='utf-8',
            timeout=max(15, int(timeout_s))
        )
    except subprocess.TimeoutExpired:
        raise Na__PlanOverlayError('timeout', 'Headless plan slice/overlay timed out after %d s.' % timeout_s,
                                   'Try slicing one storey at a time or increase timeout_s.')
    except OSError as error:
        raise Na__PlanOverlayError('operation_failed', 'Could not launch headless worker: %s' % error, None)

    out = (proc.stdout or '').strip()
    if not out:
        err = (proc.stderr or '').strip()[:800]
        raise Na__PlanOverlayError('operation_failed', 'Headless worker returned no output (exit %d): %s' % (proc.returncode, err),
                                   'Ensure SketchUpAPI.dll and shapely are installed.')
    try:
        data = json.loads(out)
    except ValueError as error:
        raise Na__PlanOverlayError('operation_failed', 'Invalid JSON from headless worker: %s' % error, None)

    if not data.get('ok'):
        err = data.get('error') or {}
        raise Na__PlanOverlayError(err.get('code', 'operation_failed'), err.get('message', 'Plan overlay failed.'), err.get('hint'))
    return data['result']

# endregion -------------------------------------------------------------------


# -----------------------------------------------------------------------------
# REGION | Worker Helpers (Main Thread Only, Shapely + SketchUpAPI.dll)
# -----------------------------------------------------------------------------

def r1(v):
    return float(Decimal(str(round(float(v), 6))).quantize(Decimal('0.1'), rounding=ROUND_HALF_UP))


def r2(v):
    return float(Decimal(str(round(float(v), 6))).quantize(Decimal('0.01'), rounding=ROUND_HALF_UP))


def na_is_hidden(api, de):
    h = C.c_bool()
    api.call('SUDrawingElementGetHidden', de, C.byref(h))
    return bool(h.value)


def na_face_tris_mm(api, face, tr_vals):
    mh = Na__HeadlessSkp.Na__SuRef()
    if not api.call('SUMeshHelperCreate', C.byref(mh), face, optional=True):
        return []
    try:
        nv = C.c_size_t()
        nt = C.c_size_t()
        api.call('SUMeshHelperGetNumVertices', mh, C.byref(nv))
        api.call('SUMeshHelperGetNumTriangles', mh, C.byref(nt))
        if not nv.value or not nt.value:
            return []
        verts = (Na__HeadlessSkp.Na__SuPoint * nv.value)()
        got_v = C.c_size_t()
        api.call('SUMeshHelperGetVertices', mh, nv, verts, C.byref(got_v))
        nidx = nt.value * 3
        idxs = (C.c_size_t * nidx)()
        got_i = C.c_size_t()
        api.call('SUMeshHelperGetVertexIndices', mh, C.c_size_t(nidx), idxs, C.byref(got_i))

        wpts = []
        for i in range(got_v.value):
            wx, wy, wz = Na__HeadlessSkp.na_transform_point(tr_vals, verts[i].x, verts[i].y, verts[i].z)
            wpts.append((wx * NA_INCH_MM, wy * NA_INCH_MM, wz * NA_INCH_MM))

        tris = []
        for t in range(got_i.value // 3):
            a, b, c = idxs[t * 3], idxs[t * 3 + 1], idxs[t * 3 + 2]
            if a < len(wpts) and b < len(wpts) and c < len(wpts):
                tris.append((wpts[a], wpts[b], wpts[c]))
        return tris
    finally:
        api.call('SUMeshHelperRelease', C.byref(mh))


def na_collect_tris(api, entities, tr_vals, out_tris):
    for f in api.refs('SUEntities', 'Faces', entities):
        fde = api.convert('SUFaceToDrawingElement', f)
        if na_is_hidden(api, fde):
            continue
        out_tris.extend(na_face_tris_mm(api, f, tr_vals))
    for g in api.refs('SUEntities', 'Groups', entities):
        gde = api.convert('SUGroupToDrawingElement', g)
        if na_is_hidden(api, gde):
            continue
        gtr = Na__HeadlessSkp.Na__SuTransform()
        api.call('SUGroupGetTransform', g, C.byref(gtr))
        wtr = Na__HeadlessSkp.na_mul_transform(tr_vals, list(gtr.values))
        na_collect_tris(api, api.ref('SUGroupGetEntities', g), wtr, out_tris)
    for ci in api.refs('SUEntities', 'Instances', entities):
        cde = api.convert('SUComponentInstanceToDrawingElement', ci)
        if na_is_hidden(api, cde):
            continue
        ctr = Na__HeadlessSkp.Na__SuTransform()
        api.call('SUComponentInstanceGetTransform', ci, C.byref(ctr))
        wtr = Na__HeadlessSkp.na_mul_transform(tr_vals, list(ctr.values))
        cd = api.ref('SUComponentInstanceGetDefinition', ci)
        na_collect_tris(api, api.ref('SUComponentDefinitionGetEntities', cd), wtr, out_tris)


def na_collect_edges_by_tag(api, entities, tr_vals, out_edges, inherited_tag='Untagged'):
    for e in api.all_edges(entities):
        de = api.convert('SUEdgeToDrawingElement', e)
        if na_is_hidden(api, de):
            continue
        etg = api.layer_name(de)
        tg = etg if etg != 'Untagged' else inherited_tag
        v0 = api.ref('SUEdgeGetStartVertex', e)
        v1 = api.ref('SUEdgeGetEndVertex', e)
        p0, p1 = Na__HeadlessSkp.Na__SuPoint(), Na__HeadlessSkp.Na__SuPoint()
        api.call('SUVertexGetPosition', v0, C.byref(p0))
        api.call('SUVertexGetPosition', v1, C.byref(p1))
        w0 = Na__HeadlessSkp.na_transform_point(tr_vals, p0.x, p0.y, p0.z)
        w1 = Na__HeadlessSkp.na_transform_point(tr_vals, p1.x, p1.y, p1.z)
        out_edges.append({
            'tag': tg,
            'p0': [round(w0[0] * NA_INCH_MM, 1), round(w0[1] * NA_INCH_MM, 1), round(w0[2] * NA_INCH_MM, 1)],
            'p1': [round(w1[0] * NA_INCH_MM, 1), round(w1[1] * NA_INCH_MM, 1), round(w1[2] * NA_INCH_MM, 1)],
        })
    for g in api.refs('SUEntities', 'Groups', entities):
        gde = api.convert('SUGroupToDrawingElement', g)
        if na_is_hidden(api, gde):
            continue
        gtg = api.layer_name(gde)
        tg = gtg if gtg != 'Untagged' else inherited_tag
        gtr = Na__HeadlessSkp.Na__SuTransform()
        api.call('SUGroupGetTransform', g, C.byref(gtr))
        wtr = Na__HeadlessSkp.na_mul_transform(tr_vals, list(gtr.values))
        na_collect_edges_by_tag(api, api.ref('SUGroupGetEntities', g), wtr, out_edges, tg)
    for ci in api.refs('SUEntities', 'Instances', entities):
        cde = api.convert('SUComponentInstanceToDrawingElement', ci)
        if na_is_hidden(api, cde):
            continue
        ctg = api.layer_name(cde)
        tg = ctg if ctg != 'Untagged' else inherited_tag
        ctr = Na__HeadlessSkp.Na__SuTransform()
        api.call('SUComponentInstanceGetTransform', ci, C.byref(ctr))
        wtr = Na__HeadlessSkp.na_mul_transform(tr_vals, list(ctr.values))
        cd = api.ref('SUComponentInstanceGetDefinition', ci)
        na_collect_edges_by_tag(api, api.ref('SUComponentDefinitionGetEntities', cd), wtr, out_edges, tg)


def na_iter_polys(g):
    from shapely.geometry import Polygon
    if g is None or g.is_empty:
        return []
    if isinstance(g, Polygon):
        return [g]
    if hasattr(g, 'geoms'):
        out = []
        for s in g.geoms:
            out.extend(na_iter_polys(s))
        return out
    return []


def na_slice_tris_to_poly(tris, z_cut):
    from shapely.geometry import LineString, MultiPolygon
    from shapely.ops import polygonize, unary_union

    zc = float(z_cut) + 0.137
    segs = []
    for p0, p1, p2 in tris:
        zs = (p0[2] - zc, p1[2] - zc, p2[2] - zc)
        if (zs[0] > 0 and zs[1] > 0 and zs[2] > 0) or (zs[0] < 0 and zs[1] < 0 and zs[2] < 0):
            continue
        pts = (p0, p1, p2)
        crossings = []
        for i in range(3):
            j = (i + 1) % 3
            zi, zj = zs[i], zs[j]
            if (zi < 0 and zj > 0) or (zi > 0 and zj < 0):
                t = -zi / (zj - zi)
                crossings.append((
                    round(pts[i][0] + t * (pts[j][0] - pts[i][0]), 1),
                    round(pts[i][1] + t * (pts[j][1] - pts[i][1]), 1),
                ))
        if len(crossings) == 2 and crossings[0] != crossings[1]:
            segs.append((crossings[0], crossings[1]))

    if not segs:
        return MultiPolygon()

    noded = unary_union([LineString([a, b]) for a, b in segs])
    candidates = list(polygonize(noded))
    if not candidates:
        return MultiPolygon()

    solid_polys = []
    for poly in candidates:
        if poly.area < 50.0:
            continue
        rp = poly.representative_point()
        rx, ry = rp.x, rp.y + 0.031
        hits = 0
        for (x1, y1), (x2, y2) in segs:
            if (y1 > ry) != (y2 > ry):
                x_int = x1 + (ry - y1) * (x2 - x1) / (y2 - y1)
                if x_int > rx:
                    hits += 1
        if hits % 2 == 1:
            solid_polys.append(poly)

    return unary_union(solid_polys).buffer(0) if solid_polys else MultiPolygon()


def na_clean_slivers(g, min_w=40.0, min_area=3000.0):
    from shapely.geometry import MultiPolygon
    from shapely.ops import unary_union
    if g is None or g.is_empty:
        return MultiPolygon()
    opened = g.buffer(-min_w / 2.0, join_style=2).buffer(min_w / 2.0, join_style=2)
    res = opened.intersection(g).buffer(0)
    polys = [p for p in na_iter_polys(res) if p.area >= min_area]
    return unary_union(polys).buffer(0) if polys else MultiPolygon()


def na_keep_collinear(g, min_run_mm=500.0):
    from shapely.geometry import MultiPolygon
    from shapely.ops import unary_union
    polys = []
    for p in na_iter_polys(g):
        b = p.bounds
        if max(b[2] - b[0], b[3] - b[1]) >= min_run_mm:
            polys.append(p)
    return unary_union(polys).buffer(0) if polys else MultiPolygon()


def na_wall_linear_m(geom):
    if geom is None or geom.is_empty:
        return 0.0
    total_mm = 0.0
    for p in na_iter_polys(geom):
        if p.area < 2500.0:
            continue
        mrr = p.minimum_rotated_rectangle
        coords = list(mrr.exterior.coords)
        e1 = math.hypot(coords[1][0] - coords[0][0], coords[1][1] - coords[0][1])
        e2 = math.hypot(coords[2][0] - coords[1][0], coords[2][1] - coords[1][1])
        if p.area / max(1.0, mrr.area) > 0.84:
            total_mm += max(e1, e2)
        else:
            perim = p.length
            t_approx = max(100.0, min(310.0, 2.0 * p.area / max(1.0, perim)))
            total_mm += max(p.area / t_approx, (perim - 2.0 * t_approx) / 2.0)
    return total_mm / 1000.0


def na_geom_dict(g):
    from shapely.geometry import mapping
    if g is None or g.is_empty:
        return None
    return mapping(g)


def na_extract_door(api, entities, wtr, name, defname, tag):
    edges = []
    na_collect_edges_by_tag(api, entities, wtr, edges, tag)
    swing_segs = []
    all_xs, all_ys, all_zs = [], [], []
    for e in edges:
        for p in (e['p0'], e['p1']):
            all_xs.append(p[0]); all_ys.append(p[1]); all_zs.append(p[2])
        if 'DoorSwings' in e['tag'] or '02__Linetype' in e['tag']:
            swing_segs.append([e['p0'][:2], e['p1'][:2]])
    return {
        'name': name,
        'def': defname,
        'tag': tag,
        'bbox': [round(min(all_xs), 1), round(min(all_ys), 1), round(min(all_zs), 1),
                 round(max(all_xs), 1), round(max(all_ys), 1), round(max(all_zs), 1)] if all_xs else None,
        'swing_segs': swing_segs,
    }


def na_slice_model_storeys(api, skp_path, storey_specs, min_wall_thickness_mm=80.0,
                           include_bay_walls=True, include_doors=True, include_windows=True):
    """Slice requested storeys of one .skp model cleanly with thickness-aware clad projection inclusion."""
    from collections import defaultdict
    from shapely.geometry import MultiPolygon, box
    from shapely.ops import unary_union

    model = Na__HeadlessSkp.Na__SuRef()
    api.call('SUModelCreateFromFile', C.byref(model), skp_path.encode('utf-8'))
    result = {'path': skp_path, 'file': os.path.basename(skp_path), 'storeys': {}}

    try:
        result['version'] = api.model_version(model)
        ents = api.ref('SUModelGetEntities', model)
        wanted = {s['name']: s for s in storey_specs}

        # Pre-pass: collect multi-storey bay & glazed-screen groups (often stored in Ground Floor yet spanning FF Z)
        global_bay_tris = []
        global_glazed_screens = []
        for g in api.refs('SUEntities', 'Groups', ents):
            gn = api.text('SUGroupGetName', g, optional=True)
            if gn not in wanted:
                continue
            gtr = Na__HeadlessSkp.Na__SuTransform()
            api.call('SUGroupGetTransform', g, C.byref(gtr))
            wtr = Na__HeadlessSkp.na_mul_transform(NA_IDENT, list(gtr.values))
            ge = api.ref('SUGroupGetEntities', g)
            for sub in api.refs('SUEntities', 'Groups', ge):
                sn = api.text('SUGroupGetName', sub, optional=True)
                sn_l = sn.lower()
                sde = api.convert('SUGroupToDrawingElement', sub)
                if na_is_hidden(api, sde):
                    continue
                stg = api.layer_name(sde)
                if stg in ('14__ExistingBuilding__Windows', '24__ProposedBuilding__Windows'):
                    str_m = Na__HeadlessSkp.Na__SuTransform()
                    api.call('SUGroupGetTransform', sub, C.byref(str_m))
                    swtr = Na__HeadlessSkp.na_mul_transform(wtr, list(str_m.values))
                    sge = api.ref('SUGroupGetEntities', sub)
                    bb = Na__HeadlessSkp.na_deep_bounds_and_counts(api, sge, swtr, 0, 2)
                    if bb['min_mm']:
                        mn, mx = bb['min_mm'], bb['max_mm']
                        if include_bay_walls and 'baywindow' in sn_l:
                            na_collect_tris(api, sge, swtr, global_bay_tris)
                        elif include_windows and 'glazedscreen' in sn_l:
                            global_glazed_screens.append({'name': sn, 'def': sn, 'bbox': mn + mx, 'source_storey': gn})

        for g in api.refs('SUEntities', 'Groups', ents):
            gn = api.text('SUGroupGetName', g, optional=True)
            if gn not in wanted:
                continue
            spec = wanted[gn]
            fl_key = spec.get('key') or gn.lower().replace(' ', '_')
            gtr = Na__HeadlessSkp.Na__SuTransform()
            api.call('SUGroupGetTransform', g, C.byref(gtr))
            wtr = Na__HeadlessSkp.na_mul_transform(NA_IDENT, list(gtr.values))
            ge = api.ref('SUGroupGetEntities', g)

            buckets = defaultdict(list)
            slab_tris = []
            plinth_tris = []
            bay_tris = []
            cons_tris = []
            porch_tris = []
            stair_edges = []
            doors = []
            windows = []
            included_groups = []
            skipped_groups = []
            slab_z_max = None

            # First pass: inspect slab Z to auto-calibrate z_cut if not explicitly given
            for sub in api.refs('SUEntities', 'Groups', ge):
                sn = api.text('SUGroupGetName', sub, optional=True)
                sde = api.convert('SUGroupToDrawingElement', sub)
                if na_is_hidden(api, sde):
                    continue
                stg = api.layer_name(sde)
                if stg in ('12__ExistingBuilding__Floors', '22__ProposedBuilding__Floors') and 'Ceiling' not in sn and 'BathPlinth' not in sn:
                    str_m = Na__HeadlessSkp.Na__SuTransform()
                    api.call('SUGroupGetTransform', sub, C.byref(str_m))
                    swtr = Na__HeadlessSkp.na_mul_transform(wtr, list(str_m.values))
                    sge = api.ref('SUGroupGetEntities', sub)
                    bb = Na__HeadlessSkp.na_deep_bounds_and_counts(api, sge, swtr, 0, 2)
                    if bb['max_mm']:
                        slab_z_max = bb['max_mm'][2] if slab_z_max is None else max(slab_z_max, bb['max_mm'][2])
                    na_collect_tris(api, sge, swtr, slab_tris)

            if slab_z_max is None:
                slab_z_max = 0.0 if 'ground' in gn.lower() else 2690.0
            z_cut = float(spec['z_cut_mm']) if spec.get('z_cut_mm') is not None else (
                slab_z_max + (1250.0 if 'ground' in gn.lower() else 1350.0)
            )
            z_low = float(spec['z_low_mm']) if spec.get('z_low_mm') is not None else (slab_z_max + 400.0)
            z_slab = float(spec['z_slab_mm']) if spec.get('z_slab_mm') is not None else (slab_z_max - 150.0)

            # Second pass: walls, clad pop-outs (thickness >= min_wall_thickness_mm), plinths, bays, doors, windows, stairs
            for sub in api.refs('SUEntities', 'Groups', ge):
                sn = api.text('SUGroupGetName', sub, optional=True)
                sn_l = sn.lower()
                sde = api.convert('SUGroupToDrawingElement', sub)
                if na_is_hidden(api, sde):
                    continue
                stg = api.layer_name(sde)
                str_m = Na__HeadlessSkp.Na__SuTransform()
                api.call('SUGroupGetTransform', sub, C.byref(str_m))
                swtr = Na__HeadlessSkp.na_mul_transform(wtr, list(str_m.values))
                sge = api.ref('SUGroupGetEntities', sub)

                if stg in ('11__ExistingBuilding__Walls', '21__ProposedBuilding__Walls'):
                    if any(kw in sn_l for kw in NA_SKIP_OVERHEAD_KEYWORDS):
                        skipped_groups.append({'name': sn, 'reason': 'overhead_or_trim'})
                        continue
                    if 'plinth' in sn_l:
                        na_collect_tris(api, sge, swtr, plinth_tris)
                        included_groups.append({'name': sn, 'bucket': 'plinth'})
                        continue
                    if any(k in sn_l for k in ('halfheight', 'cistern980', 'cistern__', 'vanityservice')):
                        na_collect_tris(api, sge, swtr, buckets['low_boxing'])
                        included_groups.append({'name': sn, 'bucket': 'low_boxing'})
                        continue

                    # Thickness-aware handling for Cladding / Built-Out Mass containers:
                    # Inspect child solids individually so thick cheeks (>= min_wall_thickness_mm, e.g. 300 mm
                    # Front Central Bay) are INCLUDED while thin 20-45 mm surface skins/ribs are skipped!
                    if 'cladding' in sn_l:
                        sub_children = api.refs('SUEntities', 'Groups', sge)
                        checked_any = False
                        for ch in sub_children:
                            cn = api.text('SUGroupGetName', ch, optional=True)
                            cde = api.convert('SUGroupToDrawingElement', ch)
                            if na_is_hidden(api, cde):
                                continue
                            ctr = Na__HeadlessSkp.Na__SuTransform()
                            api.call('SUGroupGetTransform', ch, C.byref(ctr))
                            cwtr = Na__HeadlessSkp.na_mul_transform(swtr, list(ctr.values))
                            cge = api.ref('SUGroupGetEntities', ch)
                            cbb = Na__HeadlessSkp.na_deep_bounds_and_counts(api, cge, cwtr, 0, 2)
                            if not cbb['min_mm']:
                                continue
                            dx = cbb['max_mm'][0] - cbb['min_mm'][0]
                            dy = cbb['max_mm'][1] - cbb['min_mm'][1]
                            dz = cbb['max_mm'][2] - cbb['min_mm'][2]
                            # Check thickness in XY and vertical span across z_cut
                            if min(dx, dy) >= min_wall_thickness_mm and cbb['min_mm'][2] <= z_cut <= cbb['max_mm'][2] and dz >= 400.0:
                                na_collect_tris(api, cge, cwtr, buckets['clad_projections'])
                                included_groups.append({'name': f'{sn}/{cn}', 'bucket': 'clad_projections', 'size_mm': [round(dx), round(dy), round(dz)]})
                                checked_any = True
                        if not checked_any:
                            bb = Na__HeadlessSkp.na_deep_bounds_and_counts(api, sge, swtr, 0, 2)
                            if bb['min_mm']:
                                dx = bb['max_mm'][0] - bb['min_mm'][0]
                                dy = bb['max_mm'][1] - bb['min_mm'][1]
                                skipped_groups.append({'name': sn, 'reason': 'thin_surface_cladding', 'min_xy_mm': round(min(dx, dy), 1)})
                        continue

                    # Existing survey walls vs Proposed tagged walls
                    if stg == '11__ExistingBuilding__Walls':
                        sub_groups = api.refs('SUEntities', 'Groups', sge)
                        if sub_groups:
                            for sg in sub_groups:
                                sgtr = Na__HeadlessSkp.Na__SuTransform()
                                api.call('SUGroupGetTransform', sg, C.byref(sgtr))
                                sgwtr = Na__HeadlessSkp.na_mul_transform(swtr, list(sgtr.values))
                                sge2 = api.ref('SUGroupGetEntities', sg)
                                bb = Na__HeadlessSkp.na_deep_bounds_and_counts(api, sge2, sgwtr, 0, 2)
                                if not bb['min_mm']:
                                    continue
                                mn, mx = bb['min_mm'], bb['max_mm']
                                if 'ground' in gn.lower() and mn[1] >= 18900 and mx[2] <= 750:
                                    na_collect_tris(api, sge2, sgwtr, cons_tris)
                                elif 'first' in gn.lower() and mx[0] <= 10500:
                                    skipped_groups.append({'name': sn or 'garage_roof_gable', 'reason': 'unoccupied_roof_gable'})
                                    continue
                                elif mx[2] - mn[2] < 100:
                                    continue
                                else:
                                    na_collect_tris(api, sge2, sgwtr, buckets['existing_walls'])
                        else:
                            bb = Na__HeadlessSkp.na_deep_bounds_and_counts(api, sge, swtr, 0, 1)
                            if bb['min_mm'] and (bb['max_mm'][2] - bb['min_mm'][2]) > 500:
                                dx = bb['max_mm'][0] - bb['min_mm'][0]
                                dy = bb['max_mm'][1] - bb['min_mm'][1]
                                if min(dx, dy) >= 60:
                                    na_collect_tris(api, sge, swtr, buckets['existing_walls'])
                    else:
                        if 'groundfloorwalls__existing' in sn_l or 'firstfloorwalls__existing' in sn_l:
                            na_collect_tris(api, sge, swtr, buckets['ext_existing_tagged'])
                            included_groups.append({'name': sn, 'bucket': 'ext_existing_tagged'})
                        elif sn in ('SUB__ProposedDwelling__GroundFloorWalls', 'OuterShell'):
                            na_collect_tris(api, sge, swtr, buckets['ext_proposed_tagged'])
                            included_groups.append({'name': sn, 'bucket': 'ext_proposed_tagged'})
                        elif 'internalwalls__existing' in sn_l:
                            na_collect_tris(api, sge, swtr, buckets['int_existing_tagged'])
                            included_groups.append({'name': sn, 'bucket': 'int_existing_tagged'})
                        elif 'internalwalls__proposed' in sn_l:
                            na_collect_tris(api, sge, swtr, buckets['int_proposed_tagged'])
                            included_groups.append({'name': sn, 'bucket': 'int_proposed_tagged'})
                        else:
                            na_collect_tris(api, sge, swtr, buckets['studs_and_piers'])
                            included_groups.append({'name': sn, 'bucket': 'studs_and_piers'})

                elif stg in ('14__ExistingBuilding__Windows', '24__ProposedBuilding__Windows'):
                    bb = Na__HeadlessSkp.na_deep_bounds_and_counts(api, sge, swtr, 0, 2)
                    if bb['min_mm']:
                        mn, mx = bb['min_mm'], bb['max_mm']
                        if stg.startswith('14__') and 'ground' in gn.lower() and mx[1] <= 10200 and mn[0] >= 15000 and mx[0] <= 17600:
                            na_collect_tris(api, sge, swtr, porch_tris)
                        elif include_bay_walls and 'baywindow' in sn_l:
                            na_collect_tris(api, sge, swtr, bay_tris)
                            included_groups.append({'name': sn, 'bucket': 'bay_walls'})
                        elif include_windows and 'glazedscreen' in sn_l:
                            windows.append({'name': sn, 'def': sn, 'bbox': mn + mx})
                elif stg in ('15__ExistingBuilding__Doors', '25__ProposedBuilding__Doors') and include_doors:
                    doors.append(na_extract_door(api, sge, swtr, sn or 'GarageDoor', sn or 'GarageDoor', stg))
                elif stg in ('16__ExistingBuilding__Staircase', '26__ProposedBuilding__Staircase'):
                    na_collect_edges_by_tag(api, sge, swtr, stair_edges, stg)

            for ci in api.refs('SUEntities', 'Instances', ge):
                cn = api.text('SUComponentInstanceGetName', ci, optional=True)
                cd = api.ref('SUComponentInstanceGetDefinition', ci)
                dn = api.text('SUComponentDefinitionGetName', cd, optional=True)
                cde = api.convert('SUComponentInstanceToDrawingElement', ci)
                if na_is_hidden(api, cde):
                    continue
                ctg = api.layer_name(cde)
                ctr = Na__HeadlessSkp.Na__SuTransform()
                api.call('SUComponentInstanceGetTransform', ci, C.byref(ctr))
                cwtr = Na__HeadlessSkp.na_mul_transform(wtr, list(ctr.values))
                ce = api.ref('SUComponentDefinitionGetEntities', cd)
                if ctg in ('15__ExistingBuilding__Doors', '25__ProposedBuilding__Doors') and include_doors:
                    doors.append(na_extract_door(api, ce, cwtr, cn, dn, ctg))
                elif ctg in ('14__ExistingBuilding__Windows', '24__ProposedBuilding__Windows') and include_windows:
                    bb = Na__HeadlessSkp.na_deep_bounds_and_counts(api, ce, cwtr, 0, 2)
                    if bb['min_mm']:
                        windows.append({'name': cn or dn, 'def': dn, 'bbox': bb['min_mm'] + bb['max_mm']})

            # Carry over multi-storey glazed screens whose Z range crosses this storey's cut plane
            existing_win_names = {w['name'] for w in windows}
            for gs in global_glazed_screens:
                bb = gs['bbox']
                if gs['name'] not in existing_win_names and bb[2] <= z_cut <= bb[5]:
                    windows.append({'name': gs['name'], 'def': gs['def'], 'bbox': bb})
                    existing_win_names.add(gs['name'])

            # Slice every collected bucket
            sliced = {}
            for bk, trs in buckets.items():
                zc = z_low if bk == 'low_boxing' else z_cut
                poly = na_slice_tris_to_poly(trs, zc)
                if bk == 'clad_projections':
                    # Keep only thick structural/clad footprint cheeks (remove < min_wall_thickness_mm noise)
                    poly = na_clean_slivers(poly, min_w=min_wall_thickness_mm * 0.8, min_area=5000.0)
                sliced[bk] = poly

            slab_poly = na_slice_tris_to_poly(slab_tris, z_slab)
            plinth_poly = na_slice_tris_to_poly(plinth_tris, -75.0) if plinth_tris else MultiPolygon()
            bay_src = bay_tris if bay_tris else global_bay_tris
            bay_cut_poly = na_clean_slivers(na_slice_tris_to_poly(bay_src, z_cut), 35.0, 2000.0) if bay_src else MultiPolygon()
            bay_footing_poly = na_clean_slivers(na_slice_tris_to_poly(bay_src, slab_z_max + 300.0), 40.0, 5000.0) if bay_src else MultiPolygon()
            cons_poly = na_slice_tris_to_poly(cons_tris, 350.0) if cons_tris else MultiPolygon()
            porch_poly = na_slice_tris_to_poly(porch_tris, z_cut) if porch_tris else MultiPolygon()

            # Combine structural walls (excluding clad_projections which are tracked separately AND in combined footprint)
            main_wall_polys = [
                sliced.get(k, MultiPolygon()) for k in (
                    'existing_walls', 'ext_existing_tagged', 'ext_proposed_tagged',
                    'int_existing_tagged', 'int_proposed_tagged', 'studs_and_piers'
                ) if not sliced.get(k, MultiPolygon()).is_empty
            ]
            walls_cut_main = unary_union(main_wall_polys).buffer(0) if main_wall_polys else MultiPolygon()
            clad_poly = sliced.get('clad_projections', MultiPolygon())
            walls_cut_all = unary_union([walls_cut_main, clad_poly]).buffer(0)

            # AUTOMATIC SECOND-PASS UNCOVERED FOOTPRINT AUDIT:
            # Check whether any projecting slab or plinth exterior edge extends >= 100 mm outside the sliced
            # walls + clad_projections + bay_footing + window/door envelope!
            uncovered_warnings = []
            fp_union = unary_union([slab_poly, plinth_poly]).buffer(0)
            if not fp_union.is_empty and not walls_cut_all.is_empty:
                # Build outer closed hull of walls + openings + bays + conservatory/porch
                openings_boxes = []
                for item in doors + windows:
                    bb = item.get('bbox')
                    if bb:
                        openings_boxes.append(box(bb[0] - 80, bb[1] - 80, bb[3] + 80, bb[4] + 80))
                envelope_parts = [walls_cut_all, bay_cut_poly, bay_footing_poly, cons_poly, porch_poly] + openings_boxes
                covered_ring = unary_union(envelope_parts).buffer(120.0, join_style=2)
                # Only check the perimeter band of the slab/plinth (not interior room floor!)
                fp_outer = unary_union([p.exterior.buffer(150.0, join_style=2).intersection(p) for p in na_iter_polys(fp_union)])
                uncov = na_clean_slivers(fp_outer.difference(covered_ring).buffer(0), min_w=90.0, min_area=50000.0)
                for p in na_iter_polys(uncov):
                    b = p.bounds
                    uncovered_warnings.append({
                        'bounds_mm': [round(b[0]), round(b[1]), round(b[2]), round(b[3])],
                        'area_m2': r2(p.area / 1e6),
                        'note': 'Slab/plinth edge projects outside cut walls + openings (verify covered porch vs un-sliced clad pop-out).'
                    })

            stair_bbox = None
            if stair_edges:
                xs = [p[0] for e in stair_edges for p in (e['p0'], e['p1'])]
                ys = [p[1] for e in stair_edges for p in (e['p0'], e['p1'])]
                stair_bbox = [round(min(xs), 1), round(min(ys), 1), round(max(xs), 1), round(max(ys), 1)]

            result['storeys'][fl_key] = {
                'storey_name': gn,
                'slab_top_z_mm': round(slab_z_max, 1),
                'z_cut_mm': round(z_cut, 1),
                'walls_cut_main': na_geom_dict(walls_cut_main),
                'walls_cut_all': na_geom_dict(walls_cut_all),
                'clad_projections': na_geom_dict(clad_poly),
                'plinth_footprints': na_geom_dict(plinth_poly),
                'bay_walls': na_geom_dict(bay_cut_poly),
                'bay_footing': na_geom_dict(bay_footing_poly),
                'low_boxing': na_geom_dict(sliced.get('low_boxing', MultiPolygon())),
                'conservatory_wall': na_geom_dict(cons_poly),
                'porch_glazing': na_geom_dict(porch_poly),
                'slab': na_geom_dict(slab_poly),
                'buckets': {k: na_geom_dict(v) for k, v in sliced.items()},
                'doors': doors,
                'windows': windows,
                'stair_bbox': stair_bbox,
                'included_groups': included_groups,
                'skipped_groups': skipped_groups,
                'uncovered_footprint_warnings': uncovered_warnings,
                'stats': {
                    'walls_main_m2': r2(walls_cut_main.area / 1e6),
                    'clad_projections_m2': r2(clad_poly.area / 1e6),
                    'clad_projections_m': r2(na_wall_linear_m(clad_poly)),
                    'slab_m2': r2(slab_poly.area / 1e6),
                    'door_count': len(doors),
                    'window_count': len(windows),
                }
            }
    finally:
        api.call('SUModelRelease', C.byref(model))
    return result


def na_build_overlay_floor(ex_st, pr_st, fl_key, plaster_tol=25.0, collinear_min=500.0):
    from shapely.geometry import shape, MultiPolygon, box
    from shapely.ops import unary_union

    def g(d):
        return shape(d).buffer(0) if d else MultiPolygon()

    ex_cut = g(ex_st.get('walls_cut_main'))
    ex_slab = g(ex_st.get('slab'))
    ex_cons = g(ex_st.get('conservatory_wall'))
    ex_porch_glaz = g(ex_st.get('porch_glazing'))

    pr_cut_main = g(pr_st.get('walls_cut_main'))
    pr_clad = g(pr_st.get('clad_projections'))
    pr_plinth = g(pr_st.get('plinth_footprints'))
    pr_bay_walls = g(pr_st.get('bay_walls'))
    pr_bay_footing = g(pr_st.get('bay_footing'))
    pr_cut_all = unary_union([pr_cut_main, pr_clad]).buffer(0)
    pr_slab = g(pr_st.get('slab'))
    pr_low = g(pr_st.get('low_boxing'))
    bks = pr_st.get('buckets', {})

    pr_ext_ex = g(bks.get('ext_existing_tagged'))
    pr_ext_pr = g(bks.get('ext_proposed_tagged'))
    pr_int_ex = g(bks.get('int_existing_tagged'))
    pr_int_pr = g(bks.get('int_proposed_tagged'))
    pr_studs = g(bks.get('studs_and_piers'))

    pr_tagged_ex = unary_union([pr_ext_ex, pr_int_ex]).buffer(0)
    pr_tagged_new = unary_union([pr_ext_pr, pr_int_pr, pr_studs, pr_clad]).buffer(0)

    # 1. Retained Existing: tagged __Existing in proposed AND coinciding with Survey within plaster_tol
    ret_ext = na_clean_slivers(pr_ext_ex.intersection(ex_cut.buffer(plaster_tol, join_style=2)).buffer(0), 40.0)
    ret_int = na_clean_slivers(pr_int_ex.intersection(ex_cut.buffer(plaster_tol, join_style=2)).buffer(0), 40.0)
    retained = unary_union([ret_ext, ret_int]).buffer(0)

    # 2. Altered / Rebuilt on Existing Line (collinear >= collinear_min, rejecting 90-deg T-crossings)
    raw_alt = na_clean_slivers(
        ex_cut.intersection(pr_tagged_new).difference(retained.buffer(plaster_tol, join_style=2)).buffer(0),
        40.0
    )
    alt_collinear = na_keep_collinear(raw_alt, min_run_mm=collinear_min)
    raised_gable = na_clean_slivers(pr_tagged_ex.difference(ex_cut.buffer(plaster_tol, join_style=2)).buffer(0), 40.0)
    altered = unary_union([alt_collinear, raised_gable]).buffer(0)

    # Tagging discrepancy audit
    tagging_discrepancies = []
    for p in na_iter_polys(raised_gable):
        b = p.bounds
        tagging_discrepancies.append({
            'kind': 'tagged_existing_not_present_at_survey_z_cut',
            'bounds_mm': [round(b[0]), round(b[1]), round(b[2]), round(b[3])],
            'area_m2': r2(p.area / 1e6),
            'len_m': r2(na_wall_linear_m(p)),
        })
    for p in na_iter_polys(alt_collinear):
        b = p.bounds
        tagging_discrepancies.append({
            'kind': 'collinear_overlap_tagged_proposed',
            'bounds_mm': [round(b[0]), round(b[1]), round(b[2]), round(b[3])],
            'area_m2': r2(p.area / 1e6),
            'len_m': r2(na_wall_linear_m(p)),
        })

    # 3. Demolished Existing (absorbs <= plaster_tol plaster diff on retained wall)
    demo_draw = na_clean_slivers(
        ex_cut.difference(retained.buffer(plaster_tol, join_style=2)).difference(altered.buffer(15.0, join_style=2)).buffer(0),
        40.0
    )
    demo_metric = na_clean_slivers(
        ex_cut.difference(retained.buffer(plaster_tol, join_style=2)).difference(alt_collinear.buffer(plaster_tol, join_style=2)).buffer(0),
        40.0
    )

    # 4. Brand-New Proposed Masonry/Stud Walls (excl. clad_projections which are shown in their own clad-popout style + summed into proposed!)
    new_main_walls = na_clean_slivers(
        pr_cut_main.difference(retained.buffer(plaster_tol, join_style=2)).difference(altered.buffer(15.0, join_style=2)).buffer(0),
        40.0
    )
    clad_clean = na_clean_slivers(pr_clad.difference(retained.buffer(15.0)).buffer(0), 40.0)

    # Footprints & Existing External vs Internal breakdown
    is_gf = (fl_key == 'gf')
    if is_gf and not ex_slab.is_empty:
        # Separate main house slab from projecting conservatory & porch if present
        ex_house_fp = ex_slab.intersection(box(9900, 9350, 21750, 19050)).buffer(0)
        if ex_house_fp.is_empty:
            ex_house_fp = ex_slab
        ex_cons_fp = ex_slab.intersection(box(17800, 18970, 21750, 23350)).buffer(0)
        ex_porch_fp = ex_slab.intersection(box(15150, 8650, 17450, 10000)).buffer(0)
    else:
        ex_house_fp = ex_slab
        ex_cons_fp = MultiPolygon()
        ex_porch_fp = MultiPolygon()

    ex_hull = max(na_iter_polys(ex_house_fp), key=lambda p: p.area) if not ex_house_fp.is_empty else MultiPolygon()
    perim_band = ex_hull.exterior.buffer(360.0, join_style=2) if not ex_hull.is_empty else MultiPolygon()

    ret_ext_m = na_wall_linear_m(ret_ext)
    ret_int_m = na_wall_linear_m(ret_int)
    ret_tot_m = ret_ext_m + ret_int_m

    alt_ex_m = na_wall_linear_m(alt_collinear)
    alt_raised_m = na_wall_linear_m(raised_gable)
    alt_tot_m = alt_ex_m + alt_raised_m

    demo_ext = na_clean_slivers(demo_metric.intersection(perim_band).buffer(0), 40.0) if not perim_band.is_empty else MultiPolygon()
    demo_int = na_clean_slivers(demo_metric.difference(demo_ext).buffer(0), 40.0)
    alt_ext_g = na_clean_slivers(alt_collinear.intersection(perim_band).buffer(0), 40.0) if not perim_band.is_empty else MultiPolygon()
    alt_int_g = na_clean_slivers(alt_collinear.difference(alt_ext_g).buffer(0), 40.0)

    demo_ext_m = na_wall_linear_m(demo_ext)
    demo_int_m = na_wall_linear_m(demo_int)
    alt_ext_m = na_wall_linear_m(alt_ext_g)
    alt_int_m = na_wall_linear_m(alt_int_g)

    ex_ext_m = ret_ext_m + alt_ext_m + demo_ext_m
    ex_int_m = ret_int_m + alt_int_m + demo_int_m
    ex_main_m = ex_ext_m + ex_int_m
    demo_main_m = demo_ext_m + demo_int_m

    ex_cons_m = na_wall_linear_m(ex_cons) if not ex_cons.is_empty else 0.0
    ex_porch_m = round((ex_porch_fp.exterior.length - 2200.0) / 1000.0, 1) if (is_gf and not ex_porch_fp.is_empty) else 0.0
    if is_gf and ex_porch_m < 0:
        ex_porch_m = 0.0

    new_ext_g = na_clean_slivers(new_main_walls.intersection(unary_union([pr_ext_pr, pr_ext_ex]).buffer(10.0)).buffer(0), 40.0)
    new_int_g = na_clean_slivers(new_main_walls.difference(new_ext_g).buffer(0), 40.0)
    clad_proj_m = na_wall_linear_m(clad_clean)
    new_ext_m = na_wall_linear_m(new_ext_g) + clad_proj_m
    new_int_m = na_wall_linear_m(new_int_g)
    new_tot_m = new_ext_m + new_int_m
    pr_tot_m = ret_tot_m + alt_tot_m + new_tot_m

    ret_m2 = retained.area / 1e6
    alt_m2 = altered.area / 1e6
    demo_m2 = demo_metric.area / 1e6
    ex_main_m2 = ret_m2 + (alt_collinear.area / 1e6) + demo_m2
    clad_m2 = clad_clean.area / 1e6
    new_m2 = (new_main_walls.area / 1e6) + clad_m2
    pr_tot_m2 = ret_m2 + alt_m2 + new_m2

    # Window & door retention matching (by horizontal centroid proximity <= 200 mm)
    ex_doors = ex_st.get('doors', [])
    pr_doors = pr_st.get('doors', [])
    ex_wins = ex_st.get('windows', [])
    pr_wins = pr_st.get('windows', [])

    def count_matched_openings(a_list, b_list, tol_mm=180.0, max_size_diff_mm=None):
        matched = []
        replaced_near = []
        for a in a_list:
            ba = a.get('bbox')
            if not ba:
                continue
            ax, ay = (ba[0] + ba[3]) * 0.5, (ba[1] + ba[4]) * 0.5
            aw, ah, az = ba[3] - ba[0], ba[4] - ba[1], ba[5] - ba[2]
            for b in b_list:
                bb = b.get('bbox')
                if not bb:
                    continue
                bx, by = (bb[0] + bb[3]) * 0.5, (bb[1] + bb[4]) * 0.5
                dist = math.hypot(ax - bx, ay - by)
                if dist <= tol_mm:
                    bw, bh, bz = bb[3] - bb[0], bb[4] - bb[1], bb[5] - bb[2]
                    size_diff = max(abs(bw - aw), abs(bh - ah), abs(bz - az))
                    rec = {
                        'existing': a['name'],
                        'proposed': b['name'],
                        'xy_shift_mm': round(dist, 1),
                        'max_size_diff_mm': round(size_diff, 1),
                        'delta_z_mm': round(((bb[2] + bb[5]) - (ba[2] + ba[5])) * 0.5, 1),
                    }
                    if max_size_diff_mm is not None and (dist > 100.0 or size_diff > max_size_diff_mm):
                        replaced_near.append(rec)
                    else:
                        matched.append(rec)
                    break
        return matched, replaced_near

    ret_doors_list, replaced_doors_near = count_matched_openings(ex_doors, pr_doors, 180.0, max_size_diff_mm=50.0)
    ret_wins_list, replaced_wins_near = count_matched_openings(ex_wins, pr_wins, 180.0, max_size_diff_mm=None)

    metrics = {
        'ex_main_m': r1(ex_main_m),
        'ex_main_m2': r2(ex_main_m2),
        'ex_ext_m': r1(ex_ext_m),
        'ex_int_m': r1(ex_int_m),
        'ex_cons_m': r1(ex_cons_m),
        'ex_porch_m': r1(ex_porch_m),
        'ex_all_incl_ancil_m': r1(ex_main_m + ex_cons_m + ex_porch_m),
        'ret_tot_m': r1(ret_tot_m),
        'ret_tot_m2': r2(ret_m2),
        'ret_ext_m': r1(ret_ext_m),
        'ret_int_m': r1(ret_int_m),
        'alt_tot_m': r1(alt_tot_m),
        'alt_ex_m': r1(alt_ex_m),
        'alt_raised_m': r1(alt_raised_m),
        'alt_tot_m2': r2(alt_m2),
        'demo_main_m': r1(demo_main_m),
        'demo_main_m2': r2(demo_m2),
        'demo_ext_m': r1(demo_ext_m),
        'demo_int_m': r1(demo_int_m),
        'demo_all_incl_ancil_m': r1(demo_main_m + ex_cons_m + ex_porch_m),
        'clad_proj_m': r1(clad_proj_m),
        'clad_proj_m2': r2(clad_m2),
        'new_tot_m': r1(new_tot_m),
        'new_tot_m2': r2(new_m2),
        'new_ext_m': r1(new_ext_m),
        'new_int_m': r1(new_int_m),
        'pr_tot_m': r1(pr_tot_m),
        'pr_tot_m2': r2(pr_tot_m2),
        'pct_ex_retained_len': r1((ret_tot_m / ex_main_m) * 100.0) if ex_main_m else 0.0,
        'pct_ex_retained_incl_ancil_len': r1((ret_tot_m / (ex_main_m + ex_cons_m + ex_porch_m)) * 100.0) if (ex_main_m + ex_cons_m + ex_porch_m) else 0.0,
        'pct_ex_retained_area': r1((ret_m2 / ex_main_m2) * 100.0) if ex_main_m2 else 0.0,
        'pct_ex_ext_retained': r1((ret_ext_m / ex_ext_m) * 100.0) if ex_ext_m else 0.0,
        'pct_ex_int_retained': r1((ret_int_m / ex_int_m) * 100.0) if ex_int_m else 0.0,
        'pct_ex_altered_len': r1((alt_ex_m / ex_main_m) * 100.0) if ex_main_m else 0.0,
        'pct_ex_demolished_len': r1((demo_main_m / ex_main_m) * 100.0) if ex_main_m else 0.0,
        'pct_pr_is_retained': r1((ret_tot_m / pr_tot_m) * 100.0) if pr_tot_m else 0.0,
        'pct_pr_is_new_or_rebuilt': r1(((new_tot_m + alt_tot_m) / pr_tot_m) * 100.0) if pr_tot_m else 0.0,
        'ex_doors': len(ex_doors),
        'pr_doors': len(pr_doors),
        'ret_doors': len(ret_doors_list),
        'ex_windows': len(ex_wins),
        'pr_windows': len(pr_wins),
        'ret_windows': len(ret_wins_list),
    }

    geoms = {
        'ex_cut': na_geom_dict(ex_cut),
        'ex_cons': na_geom_dict(ex_cons),
        'ex_porch_glaz': na_geom_dict(ex_porch_glaz),
        'ex_house_fp': na_geom_dict(ex_house_fp),
        'ex_cons_fp': na_geom_dict(ex_cons_fp),
        'ex_porch_fp': na_geom_dict(ex_porch_fp),
        'pr_cut': na_geom_dict(pr_cut_all),
        'pr_slab': na_geom_dict(pr_slab),
        'pr_low_boxing': na_geom_dict(pr_low),
        'pr_bay_walls': na_geom_dict(pr_bay_walls),
        'pr_bay_footing': na_geom_dict(pr_bay_footing),
        'pr_plinth': na_geom_dict(pr_plinth),
        'clad_projections': na_geom_dict(clad_clean),
        'retained': na_geom_dict(retained),
        'retained_ext': na_geom_dict(ret_ext),
        'retained_int': na_geom_dict(ret_int),
        'altered': na_geom_dict(altered),
        'demolished_draw': na_geom_dict(demo_draw),
        'new_proposed': na_geom_dict(new_main_walls),
    }

    return {
        'metrics': metrics,
        'geoms': geoms,
        'ex_doors': ex_doors,
        'pr_doors': pr_doors,
        'ex_windows': ex_wins,
        'pr_windows': pr_wins,
        'retained_doors': ret_doors_list,
        'reused_position_replaced_doors': replaced_doors_near,
        'retained_windows': ret_wins_list,
        'ex_stair_bbox': ex_st.get('stair_bbox'),
        'pr_stair_bbox': pr_st.get('stair_bbox'),
        'tagging_discrepancies': tagging_discrepancies,
        'uncovered_footprint_warnings': pr_st.get('uncovered_footprint_warnings', []),
        'slab_z_mm': {'existing': ex_st.get('slab_top_z_mm'), 'proposed': pr_st.get('slab_top_z_mm')},
        'cut_z_mm': {'existing': ex_st.get('z_cut_mm'), 'proposed': pr_st.get('z_cut_mm')},
    }


def na_worker_main():
    try:
        import shapely  # noqa: F401
    except ImportError:
        sys.stdout.write(json.dumps({
            'ok': False,
            'error': {'code': 'missing_dependency', 'message': 'Python package "shapely" is required for plan slicing.',
                      'hint': 'Install with: pip install shapely'}
        }))
        return

    raw = sys.stdin.read()
    job = json.loads(raw)
    op = job.get('op')
    args = job.get('arguments') or {}
    dll_dir = job['dll_dir']

    default_storeys = [
        {'name': 'Ground Floor', 'key': 'gf'},
        {'name': 'First Floor', 'key': 'ff'},
    ]
    storey_specs = args.get('storeys') or default_storeys
    min_thick = float(args.get('min_wall_thickness_mm', 80.0))

    api = Na__HeadlessSkp.Na__SuCapi(dll_dir)
    try:
        if op == 'slice':
            res = na_slice_model_storeys(
                api, args['path'], storey_specs,
                min_wall_thickness_mm=min_thick,
                include_bay_walls=args.get('include_bay_walls', True) is not False,
                include_doors=args.get('include_doors', True) is not False,
                include_windows=args.get('include_windows', True) is not False,
            )
            out_path = args.get('output_json')
            if out_path:
                Path(out_path).parent.mkdir(parents=True, exist_ok=True)
                Path(out_path).write_text(json.dumps(res, indent=2), encoding='utf-8')
            compact = {
                'file': res['file'],
                'version': res['version'],
                'output_json': out_path,
                'storeys': {
                    k: {
                        'storey_name': v['storey_name'],
                        'slab_top_z_mm': v['slab_top_z_mm'],
                        'z_cut_mm': v['z_cut_mm'],
                        'stats': v['stats'],
                        'included_groups': v['included_groups'],
                        'skipped_groups': v['skipped_groups'],
                        'uncovered_footprint_warnings': v['uncovered_footprint_warnings'],
                    } for k, v in res['storeys'].items()
                },
                'summary': 'Sliced %s (%d storey(s)); %d uncovered footprint warning(s).' % (
                    res['file'], len(res['storeys']),
                    sum(len(v['uncovered_footprint_warnings']) for v in res['storeys'].values())
                )
            }
            if args.get('include_geojson', False) and not out_path:
                compact['full'] = res
            sys.stdout.write(json.dumps({'ok': True, 'result': compact}))
            return

        if op == 'diff':
            ex_res = na_slice_model_storeys(api, args['existing_path'], storey_specs, min_wall_thickness_mm=min_thick)
            pr_res = na_slice_model_storeys(api, args['proposed_path'], storey_specs, min_wall_thickness_mm=min_thick)
            plaster_tol = float(args.get('plaster_tolerance_mm', 25.0))
            collinear_min = float(args.get('collinear_min_run_mm', 500.0))

            floors = {}
            for sp in storey_specs:
                k = sp.get('key') or sp['name'].lower().replace(' ', '_')
                if k in ex_res['storeys'] and k in pr_res['storeys']:
                    floors[k] = na_build_overlay_floor(ex_res['storeys'][k], pr_res['storeys'][k], k, plaster_tol, collinear_min)

            # Aggregate whole-house metrics across all matched storeys
            m_list = [v['metrics'] for v in floors.values()]
            ex_m = sum(m['ex_main_m'] for m in m_list)
            ex_all_m = sum(m['ex_all_incl_ancil_m'] for m in m_list)
            ex_ext_m = sum(m['ex_ext_m'] for m in m_list)
            ex_int_m = sum(m['ex_int_m'] for m in m_list)
            ret_m = sum(m['ret_tot_m'] for m in m_list)
            ret_ext_m = sum(m['ret_ext_m'] for m in m_list)
            ret_int_m = sum(m['ret_int_m'] for m in m_list)
            alt_ex_m = sum(m['alt_ex_m'] for m in m_list)
            alt_tot_m = sum(m['alt_tot_m'] for m in m_list)
            demo_m = sum(m['demo_main_m'] for m in m_list)
            demo_all_m = sum(m['demo_all_incl_ancil_m'] for m in m_list)
            clad_m = sum(m['clad_proj_m'] for m in m_list)
            new_m = sum(m['new_tot_m'] for m in m_list)
            pr_m = sum(m['pr_tot_m'] for m in m_list)

            whole_house = {
                'ex_main_m': r1(ex_m),
                'ex_all_incl_ancil_m': r1(ex_all_m),
                'ex_ext_m': r1(ex_ext_m),
                'ex_int_m': r1(ex_int_m),
                'ret_tot_m': r1(ret_m),
                'ret_ext_m': r1(ret_ext_m),
                'ret_int_m': r1(ret_int_m),
                'alt_tot_m': r1(alt_tot_m),
                'alt_ex_m': r1(alt_ex_m),
                'demo_main_m': r1(demo_m),
                'demo_all_incl_ancil_m': r1(demo_all_m),
                'clad_proj_m': r1(clad_m),
                'new_tot_m': r1(new_m),
                'pr_tot_m': r1(pr_m),
                'pct_ex_retained_len': r1((ret_m / ex_m) * 100.0) if ex_m else 0.0,
                'pct_ex_retained_incl_ancil_len': r1((ret_m / ex_all_m) * 100.0) if ex_all_m else 0.0,
                'pct_ex_ext_retained': r1((ret_ext_m / ex_ext_m) * 100.0) if ex_ext_m else 0.0,
                'pct_ex_int_retained': r1((ret_int_m / ex_int_m) * 100.0) if ex_int_m else 0.0,
                'pct_pr_is_retained': r1((ret_m / pr_m) * 100.0) if pr_m else 0.0,
                'pct_pr_is_new_or_rebuilt': r1(((new_m + alt_tot_m) / pr_m) * 100.0) if pr_m else 0.0,
                'ex_doors': sum(m['ex_doors'] for m in m_list),
                'pr_doors': sum(m['pr_doors'] for m in m_list),
                'ret_doors': sum(m['ret_doors'] for m in m_list),
                'ex_windows': sum(m['ex_windows'] for m in m_list),
                'pr_windows': sum(m['pr_windows'] for m in m_list),
                'ret_windows': sum(m['ret_windows'] for m in m_list),
            }

            full_payload = {
                'existing_model': os.path.basename(args['existing_path']),
                'proposed_model': os.path.basename(args['proposed_path']),
                'whole_house': whole_house,
            }
            for k, v in floors.items():
                full_payload[k] = v

            out_path = args.get('output_json')
            if out_path:
                Path(out_path).parent.mkdir(parents=True, exist_ok=True)
                Path(out_path).write_text(json.dumps(full_payload, indent=2), encoding='utf-8')

            compact = {
                'existing_model': full_payload['existing_model'],
                'proposed_model': full_payload['proposed_model'],
                'output_json': out_path,
                'whole_house': whole_house,
                'storeys': {
                    k: {
                        'metrics': v['metrics'],
                        'slab_z_mm': v['slab_z_mm'],
                        'cut_z_mm': v['cut_z_mm'],
                        'retained_doors': v['retained_doors'],
                        'reused_position_replaced_doors': v.get('reused_position_replaced_doors', []),
                        'retained_windows': v['retained_windows'],
                        'tagging_discrepancies': v['tagging_discrepancies'],
                        'uncovered_footprint_warnings': v['uncovered_footprint_warnings'],
                    } for k, v in floors.items()
                },
                'summary': (
                    'Overlay %s vs %s: %.1f m / %.1f m existing main walls retained (%.1f%%), '
                    '%.1f m proposed (%.1f%% new/rebuilt, incl. %.1f m clad pop-out cheeks); '
                    '%d/%d doors kept, %d/%d windows kept.'
                ) % (
                    full_payload['existing_model'], full_payload['proposed_model'],
                    whole_house['ret_tot_m'], whole_house['ex_main_m'], whole_house['pct_ex_retained_len'],
                    whole_house['pr_tot_m'], whole_house['pct_pr_is_new_or_rebuilt'], whole_house['clad_proj_m'],
                    whole_house['ret_doors'], whole_house['ex_doors'],
                    whole_house['ret_windows'], whole_house['ex_windows'],
                )
            }
            sys.stdout.write(json.dumps({'ok': True, 'result': compact}))
            return

        sys.stdout.write(json.dumps({'ok': False, 'error': {'code': 'invalid_params', 'message': 'Unknown op: %s' % op}}))
    except Exception as exc:
        sys.stdout.write(json.dumps({'ok': False, 'error': {'code': 'operation_failed', 'message': str(exc)}}))
    finally:
        api.close()


def na_cli():
    ap = argparse.ArgumentParser(description='Headless SketchUp 2D plan slicer and Existing vs Proposed wall overlay diff.')
    sub = ap.add_subparsers(dest='cmd', required=True)
    p1 = sub.add_parser('slice', help='Slice 2D walls, clad pop-outs, doors, windows and slabs from one .skp.')
    p1.add_argument('path')
    p1.add_argument('--out', dest='output_json')
    p1.add_argument('--min-thickness', type=float, default=80.0)
    p2 = sub.add_parser('diff', help='Compute 4-state Existing vs Proposed wall overlay audit JSON.')
    p2.add_argument('existing_path')
    p2.add_argument('proposed_path')
    p2.add_argument('--out', dest='output_json')
    p2.add_argument('--min-thickness', type=float, default=80.0)
    args = ap.parse_args()
    if args.cmd == 'slice':
        res = Na__PlanOverlay__Slice({'path': args.path, 'output_json': args.output_json, 'min_wall_thickness_mm': args.min_thickness})
    else:
        res = Na__PlanOverlay__Diff({'existing_path': args.existing_path, 'proposed_path': args.proposed_path,
                                     'output_json': args.output_json, 'min_wall_thickness_mm': args.min_thickness})
    print(json.dumps(res, indent=2))


if __name__ == '__main__':
    if '--worker' in sys.argv:
        na_worker_main()
    else:
        na_cli()
