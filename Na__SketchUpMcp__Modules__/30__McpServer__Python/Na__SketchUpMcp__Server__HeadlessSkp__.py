# =============================================================================
# NA SKETCHUP MCP - PYTHON SERVER - HEADLESS SKP INSPECTOR & DIFF (C API)
# =============================================================================
#
# FILE       : Na__SketchUpMcp__Server__HeadlessSkp__.py
# PURPOSE    : Server-side read-only skp_inspect_headless and skp_diff backed
#              by SketchUp's standalone C API (SketchUpAPI.dll) via ctypes in
#              an isolated child subprocess so SketchUpAPI always runs on the
#              child's main thread and never touches any open SketchUp window.
# CREATED    : 01-Dec-2026 (1.0.49)
#
# STDLIB ONLY: Python 3.9+ standard library only (ctypes, json, os, pathlib,
# subprocess, sys). Zero third-party packages.
#
# =============================================================================

import ctypes as C
import json
import os
from pathlib import Path
import subprocess
import sys


NA_INCH_MM = 25.4
NA_COPLANAR_DOT = 0.9999
NA_DEFAULT_TIMEOUT_S = 90
NA_SU_VERSIONS = ('2027', '2026', '2025', '2024')
NA_BLOCKED_DIRS = {'00__Archive', '00__Retired', '95__TEMP__Ripdown'}
NA_CAPI_ERROR_NAMES = {
    1: 'SU_ERROR_NULL_POINTER_INPUT',
    2: 'SU_ERROR_INVALID_INPUT',
    3: 'SU_ERROR_NULL_POINTER_OUTPUT',
    4: 'SU_ERROR_INVALID_OUTPUT',
    5: 'SU_ERROR_OVERWRITE_VALID',
    6: 'SU_ERROR_GENERIC',
    7: 'SU_ERROR_SERIALIZATION',
    8: 'SU_ERROR_OUT_OF_RANGE',
    9: 'SU_ERROR_NO_DATA',
    10: 'SU_ERROR_INSUFFICIENT_SIZE',
    19: 'SU_ERROR_MODEL_VERSION (file saved in a newer SketchUp version than SketchUpAPI.dll)'
}


class Na__HeadlessSkpError(Exception):
    """Structured error returned to ToolRunner."""

    def __init__(self, code, message, hint=None):
        super().__init__(message)
        self.na_code = code
        self.na_message = message
        self.na_hint = hint


# -----------------------------------------------------------------------------
# REGION | Server-Side Entry Points (Spawn Main-Thread C API Subprocess)
# -----------------------------------------------------------------------------

def Na__HeadlessSkp__FindDllDir():
    env_dir = os.environ.get('NA_SKETCHUP_API_DLL_DIR', '').strip()
    if env_dir and os.path.isfile(os.path.join(env_dir, 'SketchUpAPI.dll')):
        return env_dir
    for year in NA_SU_VERSIONS:
        cand = os.path.join(r'C:\Program Files\SketchUp', 'SketchUp %s' % year, 'SketchUp')
        if os.path.isfile(os.path.join(cand, 'SketchUpAPI.dll')):
            return cand
    return None


def Na__HeadlessSkp__Inspect(arguments, timeout_s=NA_DEFAULT_TIMEOUT_S):
    path = str(arguments.get('path', '')).strip()
    if not path:
        raise Na__HeadlessSkpError('invalid_params', 'path is required.', 'Pass an absolute path to a .skp file or folder of .skp files.')
    if not os.path.exists(path):
        raise Na__HeadlessSkpError('file_error', 'Path not found: %s.' % path, 'Check the path and use forward slashes or escaped backslashes.')
    return na_run_worker({'op': 'inspect', 'arguments': arguments}, timeout_s)


def Na__HeadlessSkp__Diff(arguments, timeout_s=NA_DEFAULT_TIMEOUT_S):
    path_a = str(arguments.get('path_a', '')).strip()
    path_b = str(arguments.get('path_b', '')).strip()
    for label, p in (('path_a', path_a), ('path_b', path_b)):
        if not os.path.isfile(p):
            raise Na__HeadlessSkpError('file_error', '%s file not found: %s.' % (label, p), 'Pass two existing .skp files to compare.')
    return na_run_worker({'op': 'diff', 'arguments': arguments}, timeout_s)


def na_run_worker(job, timeout_s):
    dll_dir = Na__HeadlessSkp__FindDllDir()
    if not dll_dir:
        raise Na__HeadlessSkpError(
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
            timeout=max(10, int(timeout_s))
        )
    except subprocess.TimeoutExpired:
        raise Na__HeadlessSkpError('timeout', 'Headless .skp inspection timed out after %d s.' % timeout_s,
                                   'Narrow the request with target_name, max_depth, or a smaller limit.')
    except OSError as error:
        raise Na__HeadlessSkpError('operation_failed', 'Could not launch headless C API worker: %s' % error, None)

    out = (proc.stdout or '').strip()
    if not out:
        err = (proc.stderr or '').strip()[:800]
        raise Na__HeadlessSkpError('operation_failed', 'Headless C API worker returned no output (exit %d): %s' % (proc.returncode, err),
                                   'Check that SketchUpAPI.dll matches the .skp file version.')
    try:
        data = json.loads(out)
    except ValueError as error:
        raise Na__HeadlessSkpError('operation_failed', 'Invalid JSON from headless C API worker: %s' % error, None)

    if not data.get('ok'):
        err = data.get('error') or {}
        raise Na__HeadlessSkpError(err.get('code', 'operation_failed'), err.get('message', 'Headless inspection failed.'), err.get('hint'))
    return data['result']

# endregion -------------------------------------------------------------------


# -----------------------------------------------------------------------------
# REGION | Standalone SketchUp C API Binding (Main Thread Only inside Worker)
# -----------------------------------------------------------------------------

class Na__SuRef(C.Structure):
    _fields_ = [('ptr', C.c_void_p)]


class Na__SuPoint(C.Structure):
    _fields_ = [('x', C.c_double), ('y', C.c_double), ('z', C.c_double)]


class Na__SuTransform(C.Structure):
    _fields_ = [('values', C.c_double * 16)]


class Na__SuCapi:
    NO_DATA = 9

    def __init__(self, dll_dir):
        self.dll_dir = os.path.abspath(dll_dir)
        self.handle = os.add_dll_directory(self.dll_dir) if hasattr(os, 'add_dll_directory') else None
        self.dll = C.CDLL(os.path.join(self.dll_dir, 'SketchUpAPI.dll'))
        self.invoke('SUInitialize', restype=None)

    def close(self):
        self.invoke('SUTerminate', restype=None)
        if self.handle is not None:
            self.handle.close()

    def invoke(self, name, *args, restype=C.c_int):
        fn = getattr(self.dll, name)
        types = []
        for arg in args:
            if isinstance(arg, bytes):
                types.append(C.c_char_p)
            elif hasattr(arg, '_obj'):
                types.append(C.POINTER(type(arg._obj)))
            else:
                types.append(type(arg))
        fn.argtypes = types
        fn.restype = restype
        return fn(*args)

    def call(self, name, *args, optional=False):
        res = self.invoke(name, *args)
        if optional and res == self.NO_DATA:
            return False
        if res != 0:
            label = NA_CAPI_ERROR_NAMES.get(res, 'code %d' % res)
            raise RuntimeError('%s failed (%s).' % (name, label))
        return True

    def ref(self, name, *args, optional=False):
        val = Na__SuRef()
        ok = self.call(name, *args, C.byref(val), optional=optional)
        return val if ok else Na__SuRef()

    def scalar(self, name, owner, vtype=C.c_size_t, optional=False):
        val = vtype()
        ok = self.call(name, owner, C.byref(val), optional=optional)
        return val.value if ok else None

    def refs(self, prefix, suffix, owner, *extra):
        cnt = C.c_size_t()
        self.call(prefix + 'GetNum' + suffix, owner, *extra, C.byref(cnt))
        if not cnt.value:
            return []
        arr = (Na__SuRef * cnt.value)()
        got = C.c_size_t()
        self.call(prefix + 'Get' + suffix, owner, *extra, cnt, arr, C.byref(got))
        return list(arr[:got.value])

    def text(self, name, owner, optional=False):
        s = self.ref('SUStringCreate')
        try:
            ok = self.call(name, owner, C.byref(s), optional=optional)
            if not ok:
                return ''
            ln = self.scalar('SUStringGetUTF8Length', s)
            buf = C.create_string_buffer(ln + 1)
            copied = C.c_size_t()
            self.call('SUStringGetUTF8', s, C.c_size_t(ln + 1), buf, C.byref(copied))
            return buf.value.decode('utf-8', errors='replace')
        finally:
            self.call('SUStringRelease', C.byref(s))

    def convert(self, name, val):
        return self.invoke(name, val, restype=Na__SuRef)

    def all_edges(self, entities):
        cnt = C.c_size_t()
        self.call('SUEntitiesGetNumEdges', entities, C.c_bool(False), C.byref(cnt))
        if not cnt.value:
            return []
        arr = (Na__SuRef * cnt.value)()
        got = C.c_size_t()
        self.call('SUEntitiesGetEdges', entities, C.c_bool(False), cnt, arr, C.byref(got))
        return list(arr[:got.value])

    def layer_name(self, drawing_elem):
        layer = self.ref('SUDrawingElementGetLayer', drawing_elem, optional=True)
        if not layer.ptr:
            return 'Untagged'
        name = self.text('SULayerGetName', layer, optional=True)
        return 'Untagged' if name in ('', 'Layer0') else name

    def model_version(self, model):
        maj, mn, build = C.c_int(), C.c_int(), C.c_int()
        ok = self.call('SUModelGetVersion', model, C.byref(maj), C.byref(mn), C.byref(build), optional=True)
        return '%d.%d.%d' % (maj.value, mn.value, build.value) if ok else 'unknown'

    def entity_attributes(self, entity):
        dicts = self.refs('SUEntity', 'AttributeDictionaries', entity)
        out = {}
        for d in dicts:
            dname = self.text('SUAttributeDictionaryGetName', d, optional=True)
            if not dname.startswith('Na__'):
                continue
            cnt = C.c_size_t()
            self.call('SUAttributeDictionaryGetNumKeys', d, C.byref(cnt))
            if not cnt.value:
                continue
            keys = (Na__SuRef * cnt.value)()
            for i in range(cnt.value):
                self.call('SUStringCreate', C.byref(keys[i]))
            got = C.c_size_t()
            vals = {}
            try:
                self.call('SUAttributeDictionaryGetKeys', d, cnt, keys, C.byref(got))
                for i in range(got.value):
                    ln = self.scalar('SUStringGetUTF8Length', keys[i])
                    buf = C.create_string_buffer(ln + 1)
                    cp = C.c_size_t()
                    self.call('SUStringGetUTF8', keys[i], C.c_size_t(ln + 1), buf, C.byref(cp))
                    k = buf.value.decode('utf-8', errors='replace')
                    tv = self.ref('SUTypedValueCreate')
                    try:
                        if self.call('SUAttributeDictionaryGetValue', d, k.encode('utf-8'), C.byref(tv), optional=True):
                            vals[k] = self.typed_value_str(tv)
                    finally:
                        self.call('SUTypedValueRelease', C.byref(tv))
            finally:
                for i in range(cnt.value):
                    self.call('SUStringRelease', C.byref(keys[i]))
            if vals:
                out[dname] = vals
        return out

    def typed_value_str(self, tv):
        vtype = C.c_int()
        self.call('SUTypedValueGetType', tv, C.byref(vtype))
        t = vtype.value
        if t == 10:  # String
            return self.text('SUTypedValueGetString', tv, optional=True)
        if t == 7:  # Double
            d = C.c_double()
            self.call('SUTypedValueGetDouble', tv, C.byref(d))
            return round(d.value, 4)
        if t in (2, 3, 4, 5):  # Int
            iv = C.c_int32()
            self.call('SUTypedValueGetInt32', tv, C.byref(iv))
            return iv.value
        if t == 8:  # Bool
            bv = C.c_bool()
            self.call('SUTypedValueGetBool', tv, C.byref(bv))
            return bool(bv.value)
        return '<type:%d>' % t


# -----------------------------------------------------------------------------
# REGION | Worker Analysis Functions
# -----------------------------------------------------------------------------

def na_analyze_entities_mesh(api, entities, detail_planes=False):
    faces = api.refs('SUEntities', 'Faces', entities)
    edges = api.all_edges(entities)

    normals = {}
    for f in faces:
        n = Na__SuPoint()
        api.call('SUFaceGetNormal', f, C.byref(n))
        normals[f.ptr] = (n.x, n.y, n.z)

    coplanar_hard = 0
    unsmoothed_curved = 0
    unpainted_edges = 0
    xs, ys, zs = [], [], []
    cos_225 = 0.9238795325  # cos(22.5 deg)

    for e in edges:
        soft = C.c_bool()
        smooth = C.c_bool()
        api.call('SUEdgeGetSoft', e, C.byref(soft))
        api.call('SUEdgeGetSmooth', e, C.byref(smooth))

        de = api.convert('SUEdgeToDrawingElement', e)
        mat = api.ref('SUDrawingElementGetMaterial', de, optional=True)
        if not mat.ptr:
            unpainted_edges += 1

        efaces = api.refs('SUEdge', 'Faces', e)
        if len(efaces) == 2 and not soft.value and not smooth.value:
            n0 = normals.get(efaces[0].ptr)
            n1 = normals.get(efaces[1].ptr)
            if n0 and n1:
                dot = n0[0] * n1[0] + n0[1] * n1[1] + n0[2] * n1[2]
                if dot >= NA_COPLANAR_DOT:
                    coplanar_hard += 1
                elif dot >= cos_225:
                    unsmoothed_curved += 1

        for fn in ('SUEdgeGetStartVertex', 'SUEdgeGetEndVertex'):
            v = api.ref(fn, e)
            pt = Na__SuPoint()
            api.call('SUVertexGetPosition', v, C.byref(pt))
            xs.append(pt.x * NA_INCH_MM)
            ys.append(pt.y * NA_INCH_MM)
            zs.append(pt.z * NA_INCH_MM)

    bounds = None
    size = None
    if xs:
        bounds = {
            'min_mm': [round(min(xs), 1), round(min(ys), 1), round(min(zs), 1)],
            'max_mm': [round(max(xs), 1), round(max(ys), 1), round(max(zs), 1)]
        }
        size = [round(max(xs) - min(xs), 1), round(max(ys) - min(ys), 1), round(max(zs) - min(zs), 1)]

    info = {
        'faces': len(faces),
        'edges': len(edges),
        'coplanar_hard_edges': coplanar_hard,
        'unsmoothed_curved_edges': unsmoothed_curved,
        'unpainted_edges': unpainted_edges,
        'local_bounds_mm': bounds,
        'size_mm': size
    }

    if detail_planes and xs:
        info['distinct_x_mm'] = sorted(set(round(v, 1) for v in xs))[:60]
        info['distinct_y_mm'] = sorted(set(round(v, 1) for v in ys))[:60]
        info['distinct_z_mm'] = sorted(set(round(v, 1) for v in zs))[:60]
    return info


def na_transform_origin_mm(tr):
    return [round(tr.values[12] * NA_INCH_MM, 1), round(tr.values[13] * NA_INCH_MM, 1), round(tr.values[14] * NA_INCH_MM, 1)]


def na_transform_point(tr_vals, x, y, z):
    m = tr_vals
    return (
        m[0] * x + m[4] * y + m[8] * z + m[12],
        m[1] * x + m[5] * y + m[9] * z + m[13],
        m[2] * x + m[6] * y + m[10] * z + m[14],
    )


def na_mul_transform(a, b):
    out = [0.0] * 16
    for col in range(4):
        for row in range(4):
            out[col * 4 + row] = sum(a[k * 4 + row] * b[col * 4 + k] for k in range(4))
    return out


def na_deep_bounds_and_counts(api, entities, tr_vals, depth=0, max_depth=8):
    faces = len(api.refs('SUEntities', 'Faces', entities))
    edges_list = api.all_edges(entities)
    edges = len(edges_list)
    unpainted = 0
    has_origin = False
    xs, ys, zs = [], [], []

    for e in edges_list:
        de = api.convert('SUEdgeToDrawingElement', e)
        mat = api.ref('SUDrawingElementGetMaterial', de, optional=True)
        if not mat.ptr:
            unpainted += 1
        for fn in ('SUEdgeGetStartVertex', 'SUEdgeGetEndVertex'):
            v = api.ref(fn, e)
            pt = Na__SuPoint()
            api.call('SUVertexGetPosition', v, C.byref(pt))
            wx, wy, wz = na_transform_point(tr_vals, pt.x, pt.y, pt.z)
            xs.append(wx * NA_INCH_MM)
            ys.append(wy * NA_INCH_MM)
            zs.append(wz * NA_INCH_MM)

    if depth < max_depth:
        for g in api.refs('SUEntities', 'Groups', entities):
            gn = api.text('SUGroupGetName', g, optional=True)
            gde = api.convert('SUGroupToDrawingElement', g)
            gtag = api.layer_name(gde)
            if '00__OriginPoint' in gn or '00__OriginPoint' in gtag:
                has_origin = True
                continue
            gtr = Na__SuTransform()
            api.call('SUGroupGetTransform', g, C.byref(gtr))
            sub = na_deep_bounds_and_counts(api, api.ref('SUGroupGetEntities', g), na_mul_transform(tr_vals, list(gtr.values)), depth + 1, max_depth)
            faces += sub['faces']; edges += sub['edges']; unpainted += sub['unpainted']
            has_origin = has_origin or sub['has_origin']
            if sub['min_mm']:
                xs.extend([sub['min_mm'][0], sub['max_mm'][0]])
                ys.extend([sub['min_mm'][1], sub['max_mm'][1]])
                zs.extend([sub['min_mm'][2], sub['max_mm'][2]])
        for ci in api.refs('SUEntities', 'Instances', entities):
            cn = api.text('SUComponentInstanceGetName', ci, optional=True)
            cde = api.convert('SUComponentInstanceToDrawingElement', ci)
            ctag = api.layer_name(cde)
            if '00__OriginPoint' in cn or '00__OriginPoint' in ctag:
                has_origin = True
                continue
            ctr = Na__SuTransform()
            api.call('SUComponentInstanceGetTransform', ci, C.byref(ctr))
            cd = api.ref('SUComponentInstanceGetDefinition', ci)
            sub = na_deep_bounds_and_counts(api, api.ref('SUComponentDefinitionGetEntities', cd), na_mul_transform(tr_vals, list(ctr.values)), depth + 1, max_depth)
            faces += sub['faces']; edges += sub['edges']; unpainted += sub['unpainted']
            has_origin = has_origin or sub['has_origin']
            if sub['min_mm']:
                xs.extend([sub['min_mm'][0], sub['max_mm'][0]])
                ys.extend([sub['min_mm'][1], sub['max_mm'][1]])
                zs.extend([sub['min_mm'][2], sub['max_mm'][2]])

    min_mm = [round(min(xs), 1), round(min(ys), 1), round(min(zs), 1)] if xs else None
    max_mm = [round(max(xs), 1), round(max(ys), 1), round(max(zs), 1)] if xs else None
    size_mm = [round(max_mm[i] - min_mm[i], 1) for i in range(3)] if min_mm else None
    return {'faces': faces, 'edges': edges, 'unpainted': unpainted, 'has_origin': has_origin,
            'min_mm': min_mm, 'max_mm': max_mm, 'size_mm': size_mm}


def na_walk_container(api, entities, depth, max_depth, target_filter):
    children = []
    for g in api.refs('SUEntities', 'Groups', entities):
        gn = api.text('SUGroupGetName', g, optional=True)
        gde = api.convert('SUGroupToDrawingElement', g)
        gtag = api.layer_name(gde)
        gtr = Na__SuTransform()
        api.call('SUGroupGetTransform', g, C.byref(gtr))
        ge = api.ref('SUGroupGetEntities', g)
        detail = bool(target_filter and target_filter.lower() in gn.lower())
        mesh = na_analyze_entities_mesh(api, ge, detail_planes=detail)
        entry = {
            'type': 'Group', 'name': gn, 'tag': gtag, 'origin_mm': na_transform_origin_mm(gtr),
            'faces': mesh['faces'], 'edges': mesh['edges'],
            'coplanar_hard_edges': mesh['coplanar_hard_edges'],
            'unsmoothed_curved_edges': mesh['unsmoothed_curved_edges'],
            'unpainted_edges': mesh['unpainted_edges'],
            'size_mm': mesh['size_mm']
        }
        if detail and 'distinct_x_mm' in mesh:
            entry['local_bounds_mm'] = mesh['local_bounds_mm']
            entry['distinct_x_mm'] = mesh['distinct_x_mm']
            entry['distinct_y_mm'] = mesh['distinct_y_mm']
            entry['distinct_z_mm'] = mesh['distinct_z_mm']
        if depth < max_depth:
            sub = na_walk_container(api, ge, depth + 1, max_depth, target_filter)
            if sub:
                entry['children'] = sub
        children.append(entry)

    for ci in api.refs('SUEntities', 'Instances', entities):
        cn = api.text('SUComponentInstanceGetName', ci, optional=True)
        cde = api.convert('SUComponentInstanceToDrawingElement', ci)
        ctag = api.layer_name(cde)
        ctr = Na__SuTransform()
        api.call('SUComponentInstanceGetTransform', ci, C.byref(ctr))
        cd = api.ref('SUComponentInstanceGetDefinition', ci)
        dn = api.text('SUComponentDefinitionGetName', cd, optional=True)
        ce = api.ref('SUComponentDefinitionGetEntities', cd)
        detail = bool(target_filter and (target_filter.lower() in cn.lower() or target_filter.lower() in dn.lower()))
        mesh = na_analyze_entities_mesh(api, ce, detail_planes=detail)
        entry = {
            'type': 'ComponentInstance', 'name': cn, 'definition': dn, 'tag': ctag,
            'origin_mm': na_transform_origin_mm(ctr),
            'faces': mesh['faces'], 'edges': mesh['edges'],
            'coplanar_hard_edges': mesh['coplanar_hard_edges'],
            'unsmoothed_curved_edges': mesh['unsmoothed_curved_edges'],
            'unpainted_edges': mesh['unpainted_edges'],
            'size_mm': mesh['size_mm']
        }
        if detail and 'distinct_x_mm' in mesh:
            entry['local_bounds_mm'] = mesh['local_bounds_mm']
            entry['distinct_x_mm'] = mesh['distinct_x_mm']
            entry['distinct_y_mm'] = mesh['distinct_y_mm']
            entry['distinct_z_mm'] = mesh['distinct_z_mm']
        children.append(entry)
    return children


def na_worker_inspect_file(api, skp_path, args):
    model = Na__SuRef()
    try:
        api.call('SUModelCreateFromFile', C.byref(model), skp_path.encode('utf-8'))
        version = api.model_version(model)
        target_filter = args.get('target_name')
        max_depth = int(args.get('max_depth', 2))
        limit = int(args.get('limit', 100))

        root = api.ref('SUModelGetEntities', model)
        roots = na_walk_container(api, root, 0, max_depth, target_filter)
        if target_filter:
            tf = target_filter.lower()
            filtered_roots = [r for r in roots if tf in r.get('name', '').lower() or tf in r.get('definition', '').lower()
                              or any(tf in c.get('name', '').lower() or tf in c.get('definition', '').lower() for c in r.get('children', []))]
            roots_shown = filtered_roots[:limit]
        else:
            roots_shown = roots[:limit]

        result = {
            'path': skp_path,
            'file': os.path.basename(skp_path),
            'version': version,
            'root_count': len(roots),
            'roots': roots_shown
        }

        if args.get('include_definitions', True):
            defs_out = []
            for d in api.refs('SUModel', 'ComponentDefinitions', model):
                dn = api.text('SUComponentDefinitionGetName', d, optional=True)
                if target_filter and target_filter.lower() not in dn.lower():
                    continue
                de = api.ref('SUComponentDefinitionGetEntities', d)
                detail = bool(target_filter)
                mesh = na_analyze_entities_mesh(api, de, detail_planes=detail)
                d_entry = {'name': dn}
                d_entry.update(mesh)
                if args.get('include_attributes', True):
                    ent = api.convert('SUComponentDefinitionToEntity', d)
                    attrs = api.entity_attributes(ent)
                    if attrs:
                        d_entry['attributes'] = attrs
                defs_out.append(d_entry)
                if len(defs_out) >= limit:
                    break
            result['definitions'] = defs_out

        if args.get('include_tags', True):
            result['tags'] = [api.text('SULayerGetName', l, optional=True) for l in api.refs('SUModel', 'Layers', model)]
        if args.get('include_scenes', True):
            result['scenes'] = [api.text('SUSceneGetName', s, optional=True) for s in api.refs('SUModel', 'Scenes', model)]
        if args.get('include_materials', False):
            result['materials'] = [api.text('SUMaterialGetName', m, optional=True) for m in api.refs('SUModel', 'Materials', model)]

        result['summary'] = 'Inspected %s (SketchUp %s): %d root(s), %d definition(s).' % (
            os.path.basename(skp_path), version, len(roots), len(result.get('definitions', []))
        )
        return result
    finally:
        if model.ptr:
            api.call('SUModelRelease', C.byref(model))


def na_worker_inspect_dir(api, dir_path, args):
    pattern = args.get('glob') or '*.skp'
    recursive = bool(args.get('recursive', True))
    limit = int(args.get('limit', 100))
    root_p = Path(dir_path)
    iterator = root_p.rglob(pattern) if recursive else root_p.glob(pattern)
    skp_files = []
    for p in sorted(iterator):
        if not p.is_file() or p.suffix.lower() != '.skp':
            continue
        if any(part in NA_BLOCKED_DIRS for part in p.parts):
            continue
        skp_files.append(p)
        if len(skp_files) >= limit:
            break

    ident = [1.0, 0.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 0.0, 1.0]
    rows = []
    for p in skp_files:
        model = Na__SuRef()
        try:
            api.call('SUModelCreateFromFile', C.byref(model), str(p).encode('utf-8'))
            ver = api.model_version(model)
            cname = api.text('SUModelGetName', model, optional=True)
            ents = api.ref('SUModelGetEntities', model)
            deep = na_deep_bounds_and_counts(api, ents, ident)
            rows.append({
                'file': p.name,
                'rel_path': str(p.relative_to(root_p)),
                'version': ver,
                'component_name': cname,
                'faces': deep['faces'],
                'edges': deep['edges'],
                'unpainted_edges': deep['unpainted'],
                'has_origin_point': deep['has_origin'],
                'min_mm': deep['min_mm'],
                'max_mm': deep['max_mm'],
                'size_mm': deep['size_mm']
            })
        except Exception as error:
            rows.append({'file': p.name, 'rel_path': str(p.relative_to(root_p)), 'error': str(error)})
        finally:
            if model.ptr:
                api.call('SUModelRelease', C.byref(model))

    return {
        'directory': str(root_p),
        'count': len(rows),
        'files': rows,
        'summary': 'Audited %d .skp file(s) headlessly in %s.' % (len(rows), root_p.name)
    }


def na_worker_diff(api, args):
    path_a = args['path_a']
    path_b = args['path_b']
    root_name = args.get('root_name')
    def_name = args.get('definition_name')
    include_unchanged = bool(args.get('include_unchanged', False))

    snap_a = na_worker_inspect_file(api, path_a, {
        'target_name': def_name or root_name,
        'max_depth': 2 if root_name else 1,
        'limit': 500,
        'include_definitions': True,
        'include_tags': True,
        'include_scenes': True,
        'include_attributes': False
    })
    snap_b = na_worker_inspect_file(api, path_b, {
        'target_name': def_name or root_name,
        'max_depth': 2 if root_name else 1,
        'limit': 500,
        'include_definitions': True,
        'include_tags': True,
        'include_scenes': True,
        'include_attributes': False
    })

    def by_key(items, key='name'):
        out = {}
        for item in items:
            k = item.get(key) or '(unnamed)'
            if k in out:
                i = 2
                while '%s#%d' % (k, i) in out:
                    i += 1
                k = '%s#%d' % (k, i)
            out[k] = item
        return out

    # Diff component definitions
    defs_a = by_key(snap_a.get('definitions', []))
    defs_b = by_key(snap_b.get('definitions', []))
    defs_added = sorted(set(defs_b) - set(defs_a))
    defs_removed = sorted(set(defs_a) - set(defs_b))
    defs_changed = []
    defs_unchanged = 0
    for k in sorted(set(defs_a) & set(defs_b)):
        da, db = defs_a[k], defs_b[k]
        diff_keys = ('faces', 'edges', 'coplanar_hard_edges', 'unsmoothed_curved_edges', 'unpainted_edges', 'size_mm')
        if any(da.get(dk) != db.get(dk) for dk in diff_keys):
            entry = {
                'name': k,
                'faces': [da['faces'], db['faces']],
                'edges': [da['edges'], db['edges']],
                'coplanar_hard_edges': [da['coplanar_hard_edges'], db['coplanar_hard_edges']],
                'unsmoothed_curved_edges': [da['unsmoothed_curved_edges'], db['unsmoothed_curved_edges']],
                'unpainted_edges': [da['unpainted_edges'], db['unpainted_edges']],
                'size_mm': [da['size_mm'], db['size_mm']]
            }
            if 'distinct_x_mm' in da or 'distinct_x_mm' in db:
                entry['distinct_x_mm'] = [da.get('distinct_x_mm'), db.get('distinct_x_mm')]
                entry['distinct_y_mm'] = [da.get('distinct_y_mm'), db.get('distinct_y_mm')]
                entry['distinct_z_mm'] = [da.get('distinct_z_mm'), db.get('distinct_z_mm')]
            defs_changed.append(entry)
        else:
            defs_unchanged += 1

    # Diff root groups (and children of root_name if given)
    roots_a = by_key(snap_a.get('roots', []))
    roots_b = by_key(snap_b.get('roots', []))
    roots_added = sorted(set(roots_b) - set(roots_a))
    roots_removed = sorted(set(roots_a) - set(roots_b))
    children_diff = None
    if root_name and root_name in roots_a and root_name in roots_b:
        ca = by_key(roots_a[root_name].get('children', []))
        cb = by_key(roots_b[root_name].get('children', []))
        c_changed = []
        c_unchanged = []
        for k in sorted(set(ca) & set(cb)):
            a_item, b_item = ca[k], cb[k]
            if any(a_item.get(f) != b_item.get(f) for f in ('faces', 'edges', 'coplanar_hard_edges', 'size_mm', 'origin_mm')):
                c_changed.append({
                    'name': k, 'type': b_item.get('type'), 'definition': b_item.get('definition'),
                    'faces': [a_item.get('faces'), b_item.get('faces')],
                    'edges': [a_item.get('edges'), b_item.get('edges')],
                    'coplanar_hard_edges': [a_item.get('coplanar_hard_edges'), b_item.get('coplanar_hard_edges')],
                    'size_mm': [a_item.get('size_mm'), b_item.get('size_mm')]
                })
            else:
                c_unchanged.append(k)
        children_diff = {
            'root_name': root_name,
            'added': sorted(set(cb) - set(ca)),
            'removed': sorted(set(ca) - set(cb)),
            'changed': c_changed,
            'unchanged_count': len(c_unchanged)
        }
        if include_unchanged:
            children_diff['unchanged'] = c_unchanged

    tags_a, tags_b = set(snap_a.get('tags', [])), set(snap_b.get('tags', []))
    scenes_a, scenes_b = set(snap_a.get('scenes', [])), set(snap_b.get('scenes', []))

    summary = 'Diff %s -> %s: %d def(s) changed, %d added, %d removed; %d root(s) added, %d removed.' % (
        os.path.basename(path_a), os.path.basename(path_b),
        len(defs_changed), len(defs_added), len(defs_removed),
        len(roots_added), len(roots_removed)
    )
    out = {
        'path_a': path_a,
        'path_b': path_b,
        'versions': [snap_a['version'], snap_b['version']],
        'roots': {'added': roots_added, 'removed': roots_removed},
        'definitions': {
            'added': defs_added[:100],
            'removed': defs_removed[:100],
            'changed': defs_changed[:100],
            'unchanged_count': defs_unchanged
        },
        'tags': {'added': sorted(tags_b - tags_a), 'removed': sorted(tags_a - tags_b)},
        'scenes': {'added': sorted(scenes_b - scenes_a), 'removed': sorted(scenes_a - scenes_b)},
        'summary': summary
    }
    if children_diff is not None:
        out['children_diff'] = children_diff
    return out


def na_worker_main():
    try:
        job = json.loads(sys.stdin.read())
        api = Na__SuCapi(job['dll_dir'])
        try:
            op = job['op']
            args = job.get('arguments') or {}
            if op == 'inspect':
                p = args['path']
                res = na_worker_inspect_dir(api, p, args) if os.path.isdir(p) else na_worker_inspect_file(api, p, args)
            elif op == 'diff':
                res = na_worker_diff(api, args)
            else:
                raise RuntimeError('Unknown op %r' % op)
            sys.stdout.write(json.dumps({'ok': True, 'result': res}, ensure_ascii=False))
        finally:
            api.close()
    except Exception as error:
        sys.stdout.write(json.dumps({'ok': False, 'error': {'code': 'operation_failed', 'message': str(error)}}, ensure_ascii=False))


# endregion -------------------------------------------------------------------

if __name__ == '__main__':
    if '--worker' in sys.argv:
        na_worker_main()

# =============================================================================
# END OF FILE
# =============================================================================
