# =============================================================================
# NA SKETCHUP MCP - PYTHON SERVER - MULTI-VIEW MATCH PHOTO BUNDLE
# =============================================================================
#
# FILE       : Na__SketchUpMcp__Server__MatchPhotoBundle__.py
# PURPOSE    : match_photo_bundle (1.0.54): joint multi-camera photogrammetry
#              calibration, shared-focal bundle adjustment, multi-view 3D
#              triangulation, and simultaneous multi-angle wireframe overlay
#              contact sheets. Works completely offline (cameras + optional
#              wireframe_groups) OR connected to a live SketchUp window
#              (fetching existing PM01..PMnn scenes and overlay_group_ids
#              read-only via the bridge, with optional per-call pid routing).
# CREATED    : 03-Dec-2026 (1.0.54, Spink & Goodman 64260 retrospective)
#
# STDLIB ONLY: heavy numpy / OpenCV / SciPy work runs in the child vision
# worker 35__VisionWorker__Python/Na__SketchUpMcp__VisionWorker__Bundle__.py.
#
# WHERE FILES GO: out_dir, or <job>/01__ReferenceFiles/20__AgentProduction/
# 12__Photos__MatchPhoto (resolved from the first camera photo), else a
# MatchPhoto folder beside the first photo. Existing files are never
# overwritten (__2, __3 suffixes).
#
# =============================================================================

import json
import os
import shutil
import subprocess
import sys
import tempfile
import time

import Na__SketchUpMcp__Server__MatchPhoto__ as Na__MatchPhotoModule

NA_SERVER_DIR = os.path.dirname(os.path.abspath(__file__))
NA_MODULES_ROOT = os.path.abspath(os.path.join(NA_SERVER_DIR, '..'))
NA_BUNDLE_WORKER_PATH = os.path.join(
    NA_MODULES_ROOT, '35__VisionWorker__Python', 'Na__SketchUpMcp__VisionWorker__Bundle__.py'
)
NA_FORMATS = Na__MatchPhotoModule.NA_FORMATS


class Na__MatchPhotoBundleError(Exception):
    """Refusal shaped like the bridge's: code, message and fix hint."""

    def __init__(self, code, message, hint=None):
        super().__init__(message)
        self.na_code = code
        self.na_message = message
        self.na_hint = hint


# -----------------------------------------------------------------------------
# REGION | Bridge Fetchers (existing_scenes & overlay_group_ids)
# -----------------------------------------------------------------------------

def na_fetch_existing_scenes(bridge, existing_scenes, pid=None):
    """Read existing PM* Match Photo scenes from SketchUp into bundle camera dicts."""
    if not existing_scenes:
        return []
    if bridge is None:
        raise Na__MatchPhotoBundleError(
            'not_connected', 'existing_scenes requires a connected SketchUp window.',
            'Open SketchUp with the Match Photo scenes, or pass cameras directly.'
        )

    listed = bridge.Na__BridgeClient__Request('match_photo', {'action': 'list', 'units': 'mm'}, 30, pid=pid)
    if not listed.get('ok'):
        err = listed.get('error') or {}
        raise Na__MatchPhotoBundleError(err.get('code', 'operation_failed'), err.get('message', 'Could not list Match Photo scenes.'), err.get('hint'))
    scene_records = {
        entry['name']: (entry.get('record') or {})
        for entry in ((listed.get('result') or {}).get('scenes') or [])
    }

    cameras = []
    for item in existing_scenes:
        if isinstance(item, str):
            scene_name = item
            spec = {}
        elif isinstance(item, dict):
            scene_name = str(item.get('scene') or '')
            spec = item
        else:
            continue
        if not scene_name:
            raise Na__MatchPhotoBundleError('invalid_params', 'Each existing_scenes entry needs a scene name.', 'Pass scene names like "PM01__FrontRight__".')

        rec = scene_records.get(scene_name) or {}
        photo_path = spec.get('photo') or rec.get('photo') or rec.get('source_photo')
        if not photo_path or not os.path.isfile(os.path.abspath(str(photo_path))):
            raise Na__MatchPhotoBundleError(
                'file_error',
                "Could not find photo file for existing scene '%s' (%s)." % (scene_name, photo_path or 'no recorded path'),
                'Pass {"scene": "%s", "photo": "<abs path>"} inside existing_scenes.' % scene_name
            )
        photo_abs = os.path.abspath(str(photo_path))

        cam_req = {'action': 'camera', 'scene': scene_name, 'photo': photo_abs, 'units': 'mm'}
        cam_resp = bridge.Na__BridgeClient__Request('match_photo', cam_req, 30, pid=pid)
        if not cam_resp.get('ok'):
            err = cam_resp.get('error') or {}
            raise Na__MatchPhotoBundleError(err.get('code', 'operation_failed'), err.get('message', "Could not read scene '%s'." % scene_name), err.get('hint'))

        cam_res = cam_resp.get('result') or {}
        kit_cam = cam_res.get('kit_camera') or {}
        cam_id = str(spec.get('id') or scene_name)
        cameras.append({
            'id': cam_id,
            'source_scene': scene_name,
            'photo': photo_abs,
            'focal_group': str(spec.get('focal_group') or 'default'),
            'fix_pose': bool(spec.get('fix_pose', True)),
            'fix_focal': bool(spec.get('fix_focal', True)),
            'initial_camera': kit_cam,
            'points': spec.get('points') or [],
            'lines': spec.get('lines') or []
        })
    return cameras


def na_fetch_overlay_groups(bridge, overlay_group_ids, max_edges_per_group=4000, pid=None):
    """Read world-space hard edges from SketchUp groups via match_photo action='wireframe'."""
    if not overlay_group_ids:
        return []
    if bridge is None:
        raise Na__MatchPhotoBundleError(
            'not_connected', 'overlay_group_ids requires a connected SketchUp window.',
            'Open SketchUp, or pass wireframe_groups directly.'
        )

    id_list = []
    meta_by_id = {}
    for entry in overlay_group_ids:
        if isinstance(entry, int):
            id_list.append(entry)
            meta_by_id[entry] = {}
        elif isinstance(entry, dict) and entry.get('id') is not None:
            eid = int(entry['id'])
            id_list.append(eid)
            meta_by_id[eid] = entry

    if not id_list:
        return []

    resp = bridge.Na__BridgeClient__Request(
        'match_photo',
        {'action': 'wireframe', 'ids': id_list, 'max_edges_per_group': int(max_edges_per_group), 'units': 'mm'},
        60,
        pid=pid
    )
    if not resp.get('ok'):
        err = resp.get('error') or {}
        hint = err.get('hint')
        if err.get('code') == 'invalid_params' and 'wireframe' in str(err.get('message', '')):
            hint = 'In SketchUp run Extensions > Na SketchUp MCP > Reload Plugin Data (needs bridge 1.0.54 for match_photo action="wireframe").'
        raise Na__MatchPhotoBundleError(err.get('code', 'operation_failed'), err.get('message', 'Could not extract wireframe edges.'), hint)

    groups_out = []
    for grp in ((resp.get('result') or {}).get('groups') or []):
        gid = grp.get('id')
        override = meta_by_id.get(gid) or {}
        groups_out.append({
            'id': gid,
            'name': override.get('name') or grp.get('name') or ('Group_%s' % gid),
            'color': override.get('color'),
            'edges': grp.get('edges') or []
        })
    return groups_out

# endregion -------------------------------------------------------------------


# -----------------------------------------------------------------------------
# REGION | Public Bundle Runner
# -----------------------------------------------------------------------------

def Na__MatchPhotoBundle__Run(arguments, bridge=None, timeout_s=180, pid=None):
    if not os.path.isfile(NA_BUNDLE_WORKER_PATH):
        raise Na__MatchPhotoBundleError(
            'unsupported',
            'The multi-view bundle worker is missing: %s.' % NA_BUNDLE_WORKER_PATH,
            'Restore 35__VisionWorker__Python/Na__SketchUpMcp__VisionWorker__Bundle__.py from the plugin.'
        )

    raw_cameras = list(arguments.get('cameras') or [])
    existing_scenes = list(arguments.get('existing_scenes') or [])
    if not raw_cameras and not existing_scenes:
        raise Na__MatchPhotoBundleError(
            'invalid_params',
            'Pass at least one entry in cameras or existing_scenes.',
            'Supply cameras (site photos with 2D-3D points) and/or existing_scenes (PM01..PMnn scene names).'
        )

    # Validate explicit camera photo paths upfront before touching SketchUp
    validated_cams = []
    for idx, cam in enumerate(raw_cameras):
        photo = os.path.abspath(str(cam.get('photo') or ''))
        if not os.path.isfile(photo):
            raise Na__MatchPhotoBundleError(
                'file_error',
                'No photo at %s (cameras[%d]).' % (photo, idx),
                'Give the absolute path of a JPEG or PNG site photo.'
            )
        ext = os.path.splitext(photo)[1].lower()
        if ext not in NA_FORMATS:
            raise Na__MatchPhotoBundleError(
                'invalid_params',
                '%s photos are not supported (cameras[%d]).' % (ext, idx),
                'Convert the photo to JPEG or PNG first.'
            )
        copy_cam = dict(cam)
        copy_cam['photo'] = photo
        validated_cams.append(copy_cam)

    # Fetch existing PM* scenes and SketchUp wireframe groups when requested
    scene_cams = na_fetch_existing_scenes(bridge, existing_scenes, pid=pid)
    all_cameras = scene_cams + validated_cams

    wireframe_groups = list(arguments.get('wireframe_groups') or [])
    overlay_specs = list(arguments.get('overlay_group_ids') or []) + list(arguments.get('overlay_groups') or [])
    if overlay_specs:
        max_epg = int(arguments.get('max_edges_per_group') or 4000)
        wireframe_groups.extend(na_fetch_overlay_groups(bridge, overlay_specs, max_edges_per_group=max_epg, pid=pid))

    first_photo = all_cameras[0]['photo']
    try:
        out_dir = Na__MatchPhotoModule.na_out_dir(first_photo, arguments.get('out_dir'))
    except Na__MatchPhotoModule.Na__MatchPhotoError as error:
        raise Na__MatchPhotoBundleError(error.na_code, error.na_message, error.na_hint)

    job = {
        'cameras': all_cameras,
        'wireframe_groups': wireframe_groups,
        'triangulate': list(arguments.get('triangulate') or []),
        'shared_focal': bool(arguments.get('shared_focal', True)),
        'out_dir': out_dir,
        'bundle_name': arguments.get('bundle_name') or 'MultiView__Bundle',
        'render_overlays': bool(arguments.get('render_overlays', True)),
        'render_contact_sheet': bool(arguments.get('render_contact_sheet', True)),
        'contact_sheet_width_px': int(arguments.get('contact_sheet_width_px') or 1920)
    }

    work = tempfile.mkdtemp(prefix='na_mpbundle_')
    job_path = os.path.join(work, 'job.json')
    result_path = os.path.join(work, 'result.json')
    job['result_path'] = result_path
    with open(job_path, 'w', encoding='utf-8') as handle:
        json.dump(job, handle)

    python_exe = Na__MatchPhotoModule.Na__MatchPhoto__Python()
    limit = float(arguments.get('timeout_s') or Na__MatchPhotoModule.na_defaults().get('vision_timeout_s') or timeout_s)
    started = time.time()
    try:
        flags = getattr(subprocess, 'CREATE_NO_WINDOW', 0)
        done = subprocess.run(
            [python_exe, NA_BUNDLE_WORKER_PATH, job_path],
            stdin=subprocess.DEVNULL, capture_output=True, text=True, timeout=limit, creationflags=flags
        )
    except FileNotFoundError:
        shutil.rmtree(work, ignore_errors=True)
        raise Na__MatchPhotoBundleError(
            'unsupported',
            "The vision worker's Python was not found: %s." % python_exe,
            'Set defaults.vision_python in AppConfig to a Python with numpy, scipy and OpenCV.'
        )
    except subprocess.TimeoutExpired:
        shutil.rmtree(work, ignore_errors=True)
        raise Na__MatchPhotoBundleError(
            'timeout',
            'The multi-view bundle worker ran past %.0f s.' % limit,
            'Pass a larger timeout_s or reduce overlay edge counts.'
        )

    try:
        with open(result_path, 'r', encoding='utf-8') as handle:
            result = json.load(handle)
    except (OSError, ValueError):
        tail = (done.stderr or done.stdout or '').strip()[-1500:]
        shutil.rmtree(work, ignore_errors=True)
        raise Na__MatchPhotoBundleError(
            'operation_failed',
            'The multi-view bundle worker stopped without a result (exit %s).' % done.returncode,
            'Last output: %s' % (tail or 'none')
        )
    shutil.rmtree(work, ignore_errors=True)

    if not result.get('ok'):
        err = result.get('error') or {}
        raise Na__MatchPhotoBundleError(
            err.get('code', 'operation_failed'),
            err.get('message', 'Multi-view bundle calibration failed.'),
            err.get('hint')
        )

    return na_shape_bundle_result(result, time.time() - started, return_sheet=bool(arguments.get('return_contact_sheet', True)))


def na_shape_bundle_result(result, seconds, return_sheet=True):
    cams = result.get('cameras') or []
    f_groups = result.get('focal_groups') or {}
    f_summary = ', '.join('%s=%.1fmm%s' % (k, v['f_equiv_mm'], '(fixed)' if v.get('fixed') else '') for k, v in f_groups.items())
    tri = result.get('triangulated') or []
    summary = (
        'Calibrated %d-camera bundle (%s): bundle RMS %.2f px; %d triangulated point(s); %d wireframe group(s) projected.'
        % (len(cams), f_summary or 'no focal groups', result.get('bundle_rms_px', 0.0),
           len(tri), len(result.get('wireframe_groups_drawn') or []))
    )
    payload = {'summary': summary}
    payload.update({k: v for k, v in result.items() if k != 'ok'})
    payload['seconds'] = round(seconds, 2)

    sheet = (result.get('files') or {}).get('contact_sheet')
    if return_sheet and sheet and os.path.isfile(sheet):
        payload['contact_sheet_image'] = {
            'image_file': sheet,
            'mime_type': 'image/jpeg',
            'keep_file': True,
            'note': 'Multi-angle wireframe overlay contact sheet: inspect every camera panel for simultaneous 3D alignment.'
        }
    payload['next'] = (
        'Each camera entry carries scene_arguments ready for match_photo_edit {action: "create", name: "PM05__<View>__", ...scene_arguments}.'
    )
    return payload

# endregion -------------------------------------------------------------------

# =============================================================================
# END OF FILE
# =============================================================================
