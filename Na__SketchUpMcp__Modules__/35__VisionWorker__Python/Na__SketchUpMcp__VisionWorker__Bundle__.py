# =============================================================================
# NA SKETCHUP MCP - VISION WORKER - MULTI-VIEW PHOTOGRAMMETRY BUNDLE
# =============================================================================
#
# FILE       : Na__SketchUpMcp__VisionWorker__Bundle__.py
# PURPOSE    : Computer-vision worker for match_photo_bundle (1.0.54). Runs as
#              a child process of the stdlib-only Python MCP server so heavy
#              numpy / OpenCV / SciPy bundle adjustment, multi-view 3D
#              triangulation and wireframe overlay rendering stay isolated.
# CREATED    : 03-Dec-2026 (1.0.54, Spink & Goodman 64260 retrospective)
#
# COORDINATES:
#   - World points and camera eyes are in millimetres (mm).
#   - Photo pixels [u, v] are in the EXIF-upright photo, u right and v down,
#     origin top-left (0..W, 0..H), matching VisionWorker__MatchPhoto__.py.
#   - Camera parameterisation: p = [rx, ry, rz, Cx, Cy, Cz, f_px] where
#     R = rod(p[:3]) maps world -> camera (rows: right, down, forward),
#     C = p[3:6] is eye (mm), and f_px = f_equiv_mm * hypot(W, H) / 43.27.
#
# USAGE:
#   python Na__SketchUpMcp__VisionWorker__Bundle__.py <job.json>
#   python Na__SketchUpMcp__VisionWorker__Bundle__.py --deps
#   python Na__SketchUpMcp__VisionWorker__Bundle__.py --selftest
#
# =============================================================================

import json
import math
import os
import shutil
import sys
import tempfile
import time
import traceback

NA_BUNDLE_WORKER_VERSION = '1.0.54'
NA_FULL_FRAME_DIAG_MM = 43.27
NA_AXES = {'x': (1.0, 0.0, 0.0), 'y': (0.0, 1.0, 0.0), 'z': (0.0, 0.0, 1.0)}
NA_DEFAULT_PALETTE_HEX = [
    '#00E5FF',  # Cyan
    '#FF2D95',  # Magenta
    '#39FF14',  # Lime
    '#FFB300',  # Amber
    '#FF6D00',  # Orange
    '#B388FF',  # Violet
    '#00E676',  # Emerald
    '#40C4FF',  # Sky Blue
]

np = None
cv2 = None


class Na__BundleVisionError(Exception):
    """Refusal shaped like the bridge's: code, message and fix hint."""

    def __init__(self, code, message, hint=None):
        super().__init__(message)
        self.na_code = code
        self.na_message = message
        self.na_hint = hint


# -----------------------------------------------------------------------------
# REGION | Dependencies
# -----------------------------------------------------------------------------

def Na__VisionBundle__Deps():
    out = {'python': sys.executable, 'worker': NA_BUNDLE_WORKER_VERSION}
    for name in ('numpy', 'cv2', 'scipy', 'PIL'):
        try:
            mod = __import__(name)
            out[name] = getattr(mod, '__version__', 'present')
        except Exception:                                   # noqa: BLE001
            out[name] = None
    return out


def na_import():
    global np, cv2
    deps = Na__VisionBundle__Deps()
    missing = [name for name in ('numpy', 'cv2', 'scipy') if not deps.get(name)]
    if missing:
        raise Na__BundleVisionError(
            'unsupported',
            'The multi-view bundle vision worker needs %s, which %s does not have.' % (' and '.join(missing), sys.executable),
            'Install them for that Python: "%s" -m pip install numpy scipy opencv-contrib-python-headless '
            '(or set defaults.vision_python in AppConfig).' % sys.executable
        )
    import numpy as _np
    import cv2 as _cv2
    np = _np
    cv2 = _cv2
    return deps

# endregion -------------------------------------------------------------------


# -----------------------------------------------------------------------------
# REGION | Camera Maths & Conversions
# -----------------------------------------------------------------------------

def na_rod(r):
    r = np.asarray(r, float)
    th = float(np.linalg.norm(r))
    if th < 1e-12:
        return np.eye(3)
    k = r / th
    K = np.array([[0.0, -k[2], k[1]], [k[2], 0.0, -k[0]], [-k[1], k[0], 0.0]])
    return np.eye(3) + math.sin(th) * K + (1.0 - math.cos(th)) * (K @ K)


def na_from_R(R):
    from scipy.spatial.transform import Rotation
    return Rotation.from_matrix(np.asarray(R, float)).as_rotvec()


def na_project(rvec, eye, f_px, X, W, H):
    R = na_rod(rvec)
    Xc = (np.atleast_2d(np.asarray(X, float)) - np.asarray(eye, float)) @ R.T
    z = Xc[:, 2]
    safe = np.where(np.abs(z) < 1e-9, 1e-9, z)
    uv = np.column_stack([f_px * Xc[:, 0] / safe + W / 2.0, f_px * Xc[:, 1] / safe + H / 2.0])
    return uv, z


def na_ray_world(rvec, f_px, px, W, H):
    R = na_rod(rvec)
    cam_dir = np.array([(px[0] - W / 2.0) / f_px, (px[1] - H / 2.0) / f_px, 1.0], float)
    d = R.T @ cam_dir
    return d / np.linalg.norm(d)


def na_pose_angles(rvec):
    R = na_rod(rvec)
    right, fwd = R[0], R[2]
    clip = lambda v: max(-1.0, min(1.0, float(v)))
    return (
        math.degrees(math.asin(clip(fwd[2]))),
        math.degrees(math.asin(clip(right[2]))),
        math.degrees(math.atan2(fwd[1], fwd[0]))
    )


def na_camera_dict_to_p(cam_dict, W, H):
    """Convert either {p: [...]} or {eye, target, up, fov_v_deg} into (rvec, eye, f_px)."""
    if 'p' in cam_dict and isinstance(cam_dict['p'], (list, tuple)) and len(cam_dict['p']) == 7:
        p = np.asarray(cam_dict['p'], float)
        f_px = float(p[6])
        src_w = cam_dict.get('W') or cam_dict.get('width_px')
        src_h = cam_dict.get('H') or cam_dict.get('height_px')
        if src_w and src_h and (int(src_w) != W or int(src_h) != H):
            f_px = f_px * (math.hypot(W, H) / math.hypot(float(src_w), float(src_h)))
        return p[:3].copy(), p[3:6].copy(), f_px

    eye = np.asarray(cam_dict['eye'], float)
    target = np.asarray(cam_dict['target'], float)
    up_in = np.asarray(cam_dict.get('up', [0.0, 0.0, 1.0]), float)
    fwd = target - eye
    fn = float(np.linalg.norm(fwd))
    if fn < 1e-6:
        raise Na__BundleVisionError('invalid_params', 'initial_camera eye and target coincide.', 'Give distinct eye and target points.')
    fwd /= fn
    up = up_in - float(np.dot(up_in, fwd)) * fwd
    un = float(np.linalg.norm(up))
    if un < 1e-6:
        up = np.array([0.0, 1.0, 0.0]) if abs(fwd[2]) > 0.9 else np.array([0.0, 0.0, 1.0])
        up = up - float(np.dot(up, fwd)) * fwd
        un = float(np.linalg.norm(up))
    up /= un
    right = np.cross(fwd, up)
    right /= np.linalg.norm(right)
    down = -up
    R = np.array([right, down, fwd])
    if 'f_px' in cam_dict and cam_dict['f_px']:
        f_px = float(cam_dict['f_px'])
    else:
        fov_v = float(cam_dict.get('fov_v_deg', 45.0))
        f_px = (H / 2.0) / math.tan(math.radians(fov_v) / 2.0)
    return na_from_R(R), eye, f_px


def na_p_to_camera_dict(rvec, eye, f_px, W, H):
    R = na_rod(rvec)
    fwd = R[2]
    up = -R[1]
    fov_v = 2.0 * math.degrees(math.atan((H / 2.0) / f_px))
    pitch, roll, yaw = na_pose_angles(rvec)
    f_equiv = float(f_px) * NA_FULL_FRAME_DIAG_MM / math.hypot(W, H)
    return {
        'eye': [round(float(v), 1) for v in eye],
        'target': [round(float(v), 1) for v in (eye + fwd * 10000.0)],
        'up': [round(float(v), 6) for v in up],
        'fov_v_deg': round(float(fov_v), 4),
        'aspect': round(float(W) / float(H), 6),
        'f_px': round(float(f_px), 2),
        'f_equiv_mm': round(float(f_equiv), 2),
        'width_px': int(W),
        'height_px': int(H),
        'pitch_deg': round(float(pitch), 2),
        'roll_deg': round(float(roll), 2),
        'yaw_deg': round(float(yaw), 2),
        'p': [float(v) for v in list(rvec) + list(eye) + [f_px]]
    }


def na_round(arr, nd=1):
    return [round(float(v), nd) for v in arr]


def na_hex_to_bgr(hex_str):
    text = str(hex_str or '#00E5FF').strip().lstrip('#')
    if len(text) == 6:
        try:
            r = int(text[0:2], 16)
            g = int(text[2:4], 16)
            b = int(text[4:6], 16)
            return (b, g, r)
        except ValueError:
            pass
    return (255, 229, 0)

# endregion -------------------------------------------------------------------


# -----------------------------------------------------------------------------
# REGION | Image I/O (EXIF-upright)
# -----------------------------------------------------------------------------

def na_read_upright(path):
    """Read BGR image with EXIF orientation applied and return (bgr, orientation, f35_mm)."""
    data = np.fromfile(path, dtype=np.uint8)
    flags = cv2.IMREAD_COLOR | getattr(cv2, 'IMREAD_IGNORE_ORIENTATION', 0)
    img = cv2.imdecode(data, flags)
    if img is None:
        raise Na__BundleVisionError('file_error', 'OpenCV could not read %s.' % path, 'Use a JPEG or PNG photo.')
    orientation, f35 = 1, None
    try:
        from PIL import Image
        with Image.open(path) as im:
            exif = im.getexif()
            orientation = int(exif.get(0x0112, 1) or 1)
            sub = exif.get_ifd(0x8769) if hasattr(exif, 'get_ifd') else {}
            value = sub.get(0xA405) if sub else None
            f35 = float(value) if value else None
    except Exception:                                       # noqa: BLE001
        pass
    turn = {
        2: lambda a: a[:, ::-1],
        3: lambda a: a[::-1, ::-1],
        4: lambda a: a[::-1, :],
        5: lambda a: np.transpose(a, (1, 0, 2)),
        6: lambda a: np.rot90(a, -1),
        7: lambda a: np.transpose(a, (1, 0, 2))[::-1, ::-1],
        8: lambda a: np.rot90(a, 1)
    }
    if orientation in turn:
        img = np.ascontiguousarray(turn[orientation](img))
    return img, orientation, f35


def na_write_image(path, bgr, quality=92):
    ext = os.path.splitext(path)[1].lower() or '.jpg'
    params = [int(cv2.IMWRITE_JPEG_QUALITY), int(quality)] if ext in ('.jpg', '.jpeg') else []
    ok, buf = cv2.imencode(ext, bgr, params)
    if not ok:
        raise Na__BundleVisionError('file_error', 'OpenCV could not encode %s.' % path, None)
    buf.tofile(path)


def na_unique_path(path):
    if not os.path.exists(path):
        return path
    stem, ext = os.path.splitext(path)
    idx = 2
    while os.path.exists('%s__%d%s' % (stem, idx, ext)):
        idx += 1
    return '%s__%d%s' % (stem, idx, ext)


def na_safe_token(text):
    keep = ''.join(ch if (ch.isalnum() or ch in '_-') else '_' for ch in str(text or 'cam'))
    while '__' in keep:
        keep = keep.replace('__', '_')
    return keep.strip('_')[:50] or 'cam'

# endregion -------------------------------------------------------------------


# -----------------------------------------------------------------------------
# REGION | Per-Camera PnP Initialisation & Joint Bundle Adjustment
# -----------------------------------------------------------------------------

def na_line_residuals(rvec, eye, f_px, lines, W, H):
    """Per-line directional (vanishing-point) + optional through-point pixel residuals."""
    if not lines:
        return []
    R = na_rod(rvec)
    K = np.array([[f_px, 0.0, W / 2.0], [0.0, f_px, H / 2.0], [0.0, 0.0, 1.0]])
    out = []
    for ln in lines:
        w = float(ln.get('weight', 1.0))
        d_world = np.asarray(NA_AXES[ln['axis']], float)
        vp = K @ (R @ d_world)
        a = np.asarray(ln['px_a'], float)
        b = np.asarray(ln['px_b'], float)
        mid = 0.5 * (a + b)
        dv = np.array([vp[0] - vp[2] * mid[0], vp[1] - vp[2] * mid[1]], float)
        dn = float(np.linalg.norm(dv))
        if dn > 1e-6:
            n2 = np.array([-dv[1] / dn, dv[0] / dn])
            err_dir = float(np.dot(n2, a - mid))
            out.append(w * err_dir)
        else:
            out.append(0.0)
        if ln.get('through') is not None:
            uv, z = na_project(rvec, eye, f_px, np.asarray(ln['through'], float), W, H)
            ab = b - a
            ab_len = float(np.linalg.norm(ab))
            if ab_len > 1e-6:
                n_obs = np.array([-ab[1] / ab_len, ab[0] / ab_len])
                err_pos = float(np.dot(n_obs, uv[0] - a))
                if z[0] <= 10.0:
                    err_pos += (50.0 - z[0]) * 0.5
                out.append(w * err_pos)
    return out


def na_init_camera_pnp(cam_rec, f_init):
    """Initialise (rvec, eye_mm) via OpenCV PnP + single-camera LM polish."""
    from scipy.optimize import least_squares
    pts = cam_rec['points']
    W, H = cam_rec['W'], cam_rec['H']
    if len(pts) < 4:
        raise Na__BundleVisionError(
            'invalid_params',
            "Camera '%s' has %d anchor point(s) and no initial_camera; at least 4 points are needed for PnP initialisation." % (cam_rec['id'], len(pts)),
            'Supply at least 4 well-spread 2D-3D anchor points for this photo, or pass initial_camera.'
        )

    obj = np.array([pt['world'] for pt in pts], dtype=np.float64)
    img = np.array([pt['px'] for pt in pts], dtype=np.float64)
    K = np.array([[f_init, 0.0, W / 2.0], [0.0, f_init, H / 2.0], [0.0, 0.0, 1.0]], dtype=np.float64)
    dist = np.zeros((4, 1), dtype=np.float64)

    candidates = []
    # 1. Try IPPE (best for 4 coplanar points) and SQPNP (works on coplanar & 3D) and EPNP / ITERATIVE.
    if len(pts) == 4:
        try:
            n_sol, rvecs, tvecs, _ = cv2.solvePnPGeneric(obj, img, K, dist, flags=cv2.SOLVEPNP_IPPE)
            for i in range(n_sol):
                candidates.append((rvecs[i].reshape(3), tvecs[i].reshape(3)))
        except Exception:                                   # noqa: BLE001
            pass

    for flag_name in ('SOLVEPNP_SQPNP', 'SOLVEPNP_EPNP', 'SOLVEPNP_ITERATIVE'):
        flag = getattr(cv2, flag_name, None)
        if flag is None:
            continue
        try:
            ok, rv, tv = cv2.solvePnP(obj, img, K, dist, flags=flag)
            if ok:
                candidates.append((rv.reshape(3), tv.reshape(3)))
        except Exception:                                   # noqa: BLE001
            pass

    if not candidates:
        raise Na__BundleVisionError(
            'operation_failed',
            "PnP initialisation failed for camera '%s'." % cam_rec['id'],
            'Check that the 2D pixels and 3D world coordinates match and are not collinear.'
        )

    best = None
    for rv, tv in candidates:
        R, _ = cv2.Rodrigues(rv)
        eye = -(R.T @ tv)
        rvec = na_from_R(R)
        uv, z = na_project(rvec, eye, f_init, obj, W, H)
        behind = int(np.sum(z <= 10.0))
        err = float(np.sqrt(np.mean(np.sum((uv - img) ** 2, axis=1))))
        # Prefer upright roll (camera down vector pointing roughly -Z in world) on tie-breaks
        roll_pen = 50.0 if R[1, 2] > 0.35 else 0.0
        score = behind * 1e5 + err + roll_pen
        if best is None or score < best[0]:
            best = (score, rvec, eye)

    rvec0, eye0 = best[1], best[2]

    # Single-camera 6-DOF pose polish (holding f_init) before joint bundle adjustment
    weights = np.array([float(pt.get('weight', 1.0)) for pt in pts], dtype=np.float64)

    def res_single(x):
        rv_i = x[:3]
        ey_i = x[3:6]
        uv, z = na_project(rv_i, ey_i, f_init, obj, W, H)
        diff = (uv - img) * weights[:, None]
        parts = [diff.ravel()]
        bad_z = np.maximum(0.0, 50.0 - z)
        if np.any(bad_z > 0):
            parts.append(bad_z * 2.0)
        lres = na_line_residuals(rv_i, ey_i, f_init, cam_rec['lines'], W, H)
        if lres:
            parts.append(np.asarray(lres, float))
        return np.concatenate(parts)

    x0 = np.concatenate([rvec0, eye0])
    sol = least_squares(res_single, x0, method='trf', loss='soft_l1', f_scale=4.0, max_nfev=200)
    return sol.x[:3].copy(), sol.x[3:6].copy()


def na_solve_bundle(cameras, shared_focal=True):
    """Joint Levenberg-Marquardt / TRF bundle adjustment across all cameras & shared focal groups."""
    from scipy.optimize import least_squares

    # 1. Assign focal groups and initial f_equiv_mm
    group_fixed_vals = {}
    group_init_vals = {}
    for cam in cameras:
        grp = cam['focal_group'] if shared_focal else cam['id']
        cam['_fgroup'] = grp
        diag = math.hypot(cam['W'], cam['H'])
        feq = None
        if cam.get('initial_camera') is not None:
            rvec, eye, f_px = na_camera_dict_to_p(cam['initial_camera'], cam['W'], cam['H'])
            cam['_rvec'] = rvec
            cam['_eye'] = eye
            feq = f_px * NA_FULL_FRAME_DIAG_MM / diag
        if cam.get('focal_px'):
            feq = float(cam['focal_px']) * NA_FULL_FRAME_DIAG_MM / diag
        elif cam.get('focal_equiv_mm'):
            feq = float(cam['focal_equiv_mm'])
        elif feq is None and cam.get('exif_f35'):
            feq = float(cam['exif_f35'])

        if feq is not None:
            group_init_vals.setdefault(grp, []).append(feq)
            if cam.get('fix_focal'):
                group_fixed_vals.setdefault(grp, []).append(feq)

    group_f_equiv = {}
    group_is_fixed = {}
    for cam in cameras:
        grp = cam['_fgroup']
        if grp in group_f_equiv:
            continue
        if grp in group_fixed_vals:
            group_f_equiv[grp] = float(np.median(group_fixed_vals[grp]))
            group_is_fixed[grp] = True
        elif grp in group_init_vals:
            group_f_equiv[grp] = float(np.median(group_init_vals[grp]))
            group_is_fixed[grp] = False
        else:
            group_f_equiv[grp] = 28.0
            group_is_fixed[grp] = False

    # 2. Initialise any camera missing initial_camera via PnP
    for cam in cameras:
        diag = math.hypot(cam['W'], cam['H'])
        f_init = group_f_equiv[cam['_fgroup']] * diag / NA_FULL_FRAME_DIAG_MM
        if '_rvec' not in cam:
            rvec, eye = na_init_camera_pnp(cam, f_init)
            cam['_rvec'] = rvec
            cam['_eye'] = eye

    # 3. Pack free variables: [log(f_equiv) for free focal groups, then (rvec, eye) for unfixed cameras]
    free_groups = [grp for grp, fixed in group_is_fixed.items() if not fixed]
    free_cams = [idx for idx, cam in enumerate(cameras) if not cam.get('fix_pose')]

    # Check if there is anything to optimise at all (e.g. overlay-only bundle with all fixed cameras!)
    total_obs = sum(len(cam['points']) + len(cam['lines']) for cam in cameras if not cam.get('fix_pose'))
    if (free_groups or free_cams) and total_obs > 0:
        x0 = []
        lb = []
        ub = []
        grp_slot = {}
        for grp in free_groups:
            grp_slot[grp] = len(x0)
            v0 = max(11.0, min(240.0, group_f_equiv[grp]))
            x0.append(math.log(v0))
            lb.append(math.log(10.0))
            ub.append(math.log(250.0))
        cam_slot = {}
        for idx in free_cams:
            cam_slot[idx] = len(x0)
            x0.extend(cameras[idx]['_rvec'].tolist())
            x0.extend(cameras[idx]['_eye'].tolist())
            lb.extend([-2.0 * math.pi] * 3 + [-1e7] * 3)
            ub.extend([2.0 * math.pi] * 3 + [1e7] * 3)

        x0 = np.asarray(x0, dtype=np.float64)
        lb = np.asarray(lb, dtype=np.float64)
        ub = np.asarray(ub, dtype=np.float64)

        def unpack(theta):
            f_map = dict(group_f_equiv)
            for grp, sl in grp_slot.items():
                f_map[grp] = math.exp(float(theta[sl]))
            poses = []
            for idx, cam in enumerate(cameras):
                if idx in cam_slot:
                    sl = cam_slot[idx]
                    poses.append((theta[sl:sl + 3], theta[sl + 3:sl + 6]))
                else:
                    poses.append((cam['_rvec'], cam['_eye']))
            return f_map, poses

        def residual_vec(theta):
            f_map, poses = unpack(theta)
            parts = []
            for idx, cam in enumerate(cameras):
                pts = cam['points']
                lns = cam['lines']
                if not pts and not lns:
                    continue
                W, H = cam['W'], cam['H']
                diag = math.hypot(W, H)
                f_px = f_map[cam['_fgroup']] * diag / NA_FULL_FRAME_DIAG_MM
                rvec, eye = poses[idx]
                if pts:
                    obj = cam['_obj']
                    img = cam['_img']
                    wts = cam['_wts']
                    uv, z = na_project(rvec, eye, f_px, obj, W, H)
                    diff = (uv - img) * wts[:, None]
                    parts.append(diff.ravel())
                    bad_z = np.maximum(0.0, 50.0 - z)
                    if np.any(bad_z > 0):
                        parts.append(bad_z * 2.0)
                if lns:
                    lres = na_line_residuals(rvec, eye, f_px, lns, W, H)
                    if lres:
                        parts.append(np.asarray(lres, dtype=np.float64))
            return np.concatenate(parts) if parts else np.zeros(1, dtype=np.float64)

        # Guard: TRF needs n_residuals >= n_vars; if underdetermined, freeze focal groups to initial prior.
        r0 = residual_vec(x0)
        if r0.size >= x0.size:
            sol = least_squares(residual_vec, x0, bounds=(lb, ub), method='trf', loss='soft_l1', f_scale=3.0, max_nfev=400)
            f_final, poses_final = unpack(sol.x)
            for grp, val in f_final.items():
                group_f_equiv[grp] = val
            for idx, (rv, ey) in enumerate(poses_final):
                cameras[idx]['_rvec'] = rv.copy()
                cameras[idx]['_eye'] = ey.copy()

    # 4. Evaluate final per-camera reprojection errors and camera payloads
    all_pt_sq = []
    for cam in cameras:
        W, H = cam['W'], cam['H']
        diag = math.hypot(W, H)
        f_px = group_f_equiv[cam['_fgroup']] * diag / NA_FULL_FRAME_DIAG_MM
        cam['_f_px'] = f_px
        cam['_f_equiv_mm'] = group_f_equiv[cam['_fgroup']]
        cam['_camera_out'] = na_p_to_camera_dict(cam['_rvec'], cam['_eye'], f_px, W, H)

        pt_rows = []
        if cam['points']:
            uv, z = na_project(cam['_rvec'], cam['_eye'], f_px, cam['_obj'], W, H)
            for i, pt in enumerate(cam['points']):
                err = float(np.hypot(uv[i, 0] - pt['px'][0], uv[i, 1] - pt['px'][1]))
                all_pt_sq.append(err * err)
                pt_rows.append({
                    'id': pt.get('id', 'P%d' % (i + 1)),
                    'obs_px': na_round(pt['px'], 2),
                    'proj_px': na_round(uv[i], 2),
                    'err_px': round(err, 2),
                    'in_front': bool(z[i] > 0)
                })
        lres = na_line_residuals(cam['_rvec'], cam['_eye'], f_px, cam['lines'], W, H)
        pt_errs = [row['err_px'] for row in pt_rows]
        cam['_point_rows'] = pt_rows
        cam['_point_rms_px'] = round(math.sqrt(sum(e * e for e in pt_errs) / len(pt_errs)), 2) if pt_errs else 0.0
        cam['_point_max_px'] = round(max(pt_errs), 2) if pt_errs else 0.0
        cam['_line_rms_px'] = round(math.sqrt(sum(e * e for e in lres) / len(lres)), 2) if lres else 0.0

    bundle_rms = round(math.sqrt(sum(all_pt_sq) / len(all_pt_sq)), 2) if all_pt_sq else 0.0
    return {
        'bundle_rms_px': bundle_rms,
        'focal_groups': {
            grp: {'f_equiv_mm': round(float(val), 2), 'fixed': bool(group_is_fixed[grp])}
            for grp, val in group_f_equiv.items()
        }
    }

# endregion -------------------------------------------------------------------


# -----------------------------------------------------------------------------
# REGION | Multi-View 3D Triangulation
# -----------------------------------------------------------------------------

def na_triangulate_points(cameras, targets):
    """Triangulate unknown 3D world points from 2+ pixel observations across calibrated cameras."""
    from scipy.optimize import least_squares
    if not targets:
        return []
    by_id = {cam['id']: cam for cam in cameras}
    results = []
    for item in targets:
        tid = str(item.get('id') or ('T%d' % (len(results) + 1)))
        obs_list = item.get('observations') or []
        rays = []
        valid_obs = []
        for obs in obs_list:
            cid = str(obs.get('camera_id') or '')
            cam = by_id.get(cid)
            if cam is None:
                raise Na__BundleVisionError(
                    'invalid_params',
                    "triangulate '%s' references unknown camera_id '%s'." % (tid, cid),
                    'Use camera ids from cameras or existing_scenes: %s.' % ', '.join(sorted(by_id.keys()))
                )
            px = [float(obs['px'][0]), float(obs['px'][1])]
            d = na_ray_world(cam['_rvec'], cam['_f_px'], px, cam['W'], cam['H'])
            rays.append((cam['_eye'], d))
            valid_obs.append((cam, px))

        if len(valid_obs) < 2:
            raise Na__BundleVisionError(
                'invalid_params',
                "triangulate '%s' needs observations in at least 2 cameras (got %d)." % (tid, len(valid_obs)),
                'Pick the feature pixel in 2 or more photos from different angles.'
            )

        # Linear closest point to all viewing rays: sum (I - d d^T) X = sum (I - d d^T) C
        A = np.zeros((3, 3), dtype=np.float64)
        b = np.zeros(3, dtype=np.float64)
        I3 = np.eye(3)
        for C, d in rays:
            M = I3 - np.outer(d, d)
            A += M
            b += M @ C
        X0, _, _, _ = np.linalg.lstsq(A, b, rcond=None)

        # Non-linear reprojection polish
        def res_tri(X):
            errs = []
            for cam, px in valid_obs:
                uv, z = na_project(cam['_rvec'], cam['_eye'], cam['_f_px'], X, cam['W'], cam['H'])
                errs.append(uv[0, 0] - px[0])
                errs.append(uv[0, 1] - px[1])
                if z[0] <= 10.0:
                    errs.append((50.0 - z[0]) * 2.0)
            return np.asarray(errs, dtype=np.float64)

        sol = least_squares(res_tri, X0, method='trf', loss='soft_l1', f_scale=3.0, max_nfev=150)
        X = sol.x

        # Compute ray misses, parallax convergence angle, and per-camera reprojection error
        ray_misses = []
        for C, d in rays:
            v = X - C
            t = float(np.dot(v, d))
            perp = v - t * d
            ray_misses.append(float(np.linalg.norm(perp)))

        angles_deg = []
        for i in range(len(rays)):
            for j in range(i + 1, len(rays)):
                cang = max(-1.0, min(1.0, float(np.dot(rays[i][1], rays[j][1]))))
                angles_deg.append(math.degrees(math.acos(cang)))

        per_cam = []
        px_errs = []
        for cam, px in valid_obs:
            uv, _ = na_project(cam['_rvec'], cam['_eye'], cam['_f_px'], X, cam['W'], cam['H'])
            epx = float(np.hypot(uv[0, 0] - px[0], uv[0, 1] - px[1]))
            px_errs.append(epx)
            per_cam.append({'camera_id': cam['id'], 'obs_px': na_round(px, 2), 'proj_px': na_round(uv[0], 2), 'err_px': round(epx, 2)})

        max_ang = max(angles_deg) if angles_deg else 0.0
        entry = {
            'id': tid,
            'world_mm': na_round(X, 1),
            'observations': len(valid_obs),
            'rms_px': round(math.sqrt(sum(e * e for e in px_errs) / len(px_errs)), 2),
            'max_px': round(max(px_errs), 2),
            'ray_miss_mm': round(max(ray_misses), 1),
            'max_parallax_deg': round(max_ang, 1),
            'per_camera': per_cam
        }
        if max_ang < 8.0:
            entry['warning'] = 'Shallow parallax angle (%.1f deg < 8 deg); depth along the viewing rays is poorly constrained.' % max_ang
        results.append(entry)
    return results

# endregion -------------------------------------------------------------------


# -----------------------------------------------------------------------------
# REGION | Wireframe Projection & Multi-Angle Contact Sheet
# -----------------------------------------------------------------------------

def na_clip_and_project_segment(R, eye, f_px, p1, p2, W, H, z_near=50.0):
    """Transform 3D segment to camera space, clip cleanly to z >= z_near, and project to 2D pixels."""
    c1 = (p1 - eye) @ R.T
    c2 = (p2 - eye) @ R.T
    if c1[2] < z_near and c2[2] < z_near:
        return None
    if c1[2] < z_near:
        t = (z_near - c1[2]) / (c2[2] - c1[2])
        c1 = c1 + t * (c2 - c1)
    elif c2[2] < z_near:
        t = (z_near - c2[2]) / (c1[2] - c2[2])
        c2 = c2 + t * (c1 - c2)
    u1 = f_px * c1[0] / c1[2] + W / 2.0
    v1 = f_px * c1[1] / c1[2] + H / 2.0
    u2 = f_px * c2[0] / c2[2] + W / 2.0
    v2 = f_px * c2[1] / c2[2] + H / 2.0
    # Reject segments completely outside an expanded viewport margin
    margin = max(W, H) * 0.5
    if (u1 < -margin and u2 < -margin) or (u1 > W + margin and u2 > W + margin):
        return None
    if (v1 < -margin and v2 < -margin) or (v1 > H + margin and v2 > H + margin):
        return None
    return (int(round(u1)), int(round(v1))), (int(round(u2)), int(round(v2)))


def na_draw_camera_overlay(cam, wireframe_groups, triangulated):
    """Render wireframe edges, anchor residuals and triangulated points onto one camera photo."""
    canvas = cam['_bgr'].copy()
    W, H = cam['W'], cam['H']
    R = na_rod(cam['_rvec'])
    eye = cam['_eye']
    f_px = cam['_f_px']

    scale_thick = max(1, int(round(max(W, H) / 1400.0)))
    outline_t = max(2, scale_thick * 2 + 1)
    stroke_t = max(1, scale_thick)

    # 1. Wireframe groups (dark outline first, bright coloured line on top)
    for gidx, grp in enumerate(wireframe_groups):
        bgr = na_hex_to_bgr(grp.get('color') or NA_DEFAULT_PALETTE_HEX[gidx % len(NA_DEFAULT_PALETTE_HEX)])
        for seg in grp.get('edges') or []:
            p1 = np.asarray(seg[0], float)
            p2 = np.asarray(seg[1], float)
            proj = na_clip_and_project_segment(R, eye, f_px, p1, p2, W, H)
            if proj is None:
                continue
            cv2.line(canvas, proj[0], proj[1], (15, 18, 22), outline_t, cv2.LINE_AA)
            cv2.line(canvas, proj[0], proj[1], bgr, stroke_t, cv2.LINE_AA)

    # 2. Anchor points (observed green circle, reprojected yellow cross, red error stem)
    rad = max(5, int(round(max(W, H) / 360.0)))
    for row in cam.get('_point_rows') or []:
        if not row.get('in_front'):
            continue
        obs = (int(round(row['obs_px'][0])), int(round(row['obs_px'][1])))
        prj = (int(round(row['proj_px'][0])), int(round(row['proj_px'][1])))
        if row['err_px'] > 3.0:
            cv2.line(canvas, obs, prj, (30, 30, 240), max(1, stroke_t), cv2.LINE_AA)
        cv2.circle(canvas, obs, rad, (40, 220, 60), max(1, stroke_t), cv2.LINE_AA)
        cv2.drawMarker(canvas, prj, (0, 235, 255), cv2.MARKER_CROSS, rad * 2, max(1, stroke_t), cv2.LINE_AA)

    # 3. Triangulated 3D points (cyan diamond + label)
    font_scale = max(0.45, max(W, H) / 2800.0)
    for tri in triangulated or []:
        uv, z = na_project(cam['_rvec'], eye, f_px, np.asarray(tri['world_mm'], float), W, H)
        if z[0] <= 50.0:
            continue
        u, v = int(round(uv[0, 0])), int(round(uv[0, 1]))
        if 0 <= u < W and 0 <= v < H:
            cv2.drawMarker(canvas, (u, v), (15, 18, 22), cv2.MARKER_DIAMOND, rad * 3 + 2, max(2, stroke_t + 1), cv2.LINE_AA)
            cv2.drawMarker(canvas, (u, v), (255, 235, 0), cv2.MARKER_DIAMOND, rad * 3, max(1, stroke_t), cv2.LINE_AA)
            cv2.putText(canvas, tri['id'], (u + rad + 4, v - 4), cv2.FONT_HERSHEY_SIMPLEX, font_scale, (15, 18, 22), max(2, stroke_t + 2), cv2.LINE_AA)
            cv2.putText(canvas, tri['id'], (u + rad + 4, v - 4), cv2.FONT_HERSHEY_SIMPLEX, font_scale, (255, 240, 80), max(1, stroke_t), cv2.LINE_AA)

    return canvas


def na_build_contact_sheet(panels, wireframe_groups, bundle_rms, total_width=1920):
    """Tile camera overlay panels into one crisp labelled JPEG with wireframe legend bar."""
    n = len(panels)
    if n == 0:
        return None
    cols = 1 if n == 1 else (2 if n <= 4 else (3 if n <= 9 else 4))
    rows = (n + cols - 1) // cols
    pad = 12
    hdr_h = 34
    legend_h = 36 if wireframe_groups else 0
    cell_w = max(240, (int(total_width) - pad * (cols + 1)) // cols)
    cell_h = int(round(cell_w * 0.68))

    sheet_w = pad + cols * (cell_w + pad)
    sheet_h = legend_h + pad + rows * (cell_h + hdr_h + pad)
    sheet = np.full((sheet_h, sheet_w, 3), (242, 245, 248), dtype=np.uint8)

    if legend_h > 0:
        cv2.rectangle(sheet, (0, 0), (sheet_w, legend_h), (24, 38, 52), -1)
        x_cur = 14
        title = 'BUNDLE RMS %.2fpx |' % bundle_rms
        cv2.putText(sheet, title, (x_cur, 24), cv2.FONT_HERSHEY_SIMPLEX, 0.56, (240, 244, 248), 1, cv2.LINE_AA)
        x_cur += int(len(title) * 10.5) + 12
        for gidx, grp in enumerate(wireframe_groups):
            bgr = na_hex_to_bgr(grp.get('color') or NA_DEFAULT_PALETTE_HEX[gidx % len(NA_DEFAULT_PALETTE_HEX)])
            label = str(grp.get('name') or ('Group %d' % (gidx + 1)))[:28]
            if x_cur + 24 + len(label) * 9 > sheet_w - 10:
                break
            cv2.rectangle(sheet, (x_cur, 11), (x_cur + 16, 25), bgr, -1)
            cv2.putText(sheet, label, (x_cur + 22, 24), cv2.FONT_HERSHEY_SIMPLEX, 0.52, (240, 244, 248), 1, cv2.LINE_AA)
            x_cur += 36 + int(len(label) * 9.5)

    for idx, (label, img) in enumerate(panels):
        r = idx // cols
        c = idx % cols
        sx = pad + c * (cell_w + pad)
        sy = legend_h + pad + r * (cell_h + hdr_h + pad)
        cv2.rectangle(sheet, (sx - 1, sy - 1), (sx + cell_w + 1, sy + hdr_h + cell_h + 1), (180, 188, 198), 1)
        cv2.rectangle(sheet, (sx, sy), (sx + cell_w, sy + hdr_h), (28, 46, 62), -1)
        cv2.putText(sheet, label[:68], (sx + 10, sy + 23), cv2.FONT_HERSHEY_SIMPLEX, 0.52, (245, 247, 250), 1, cv2.LINE_AA)

        ih, iw = img.shape[:2]
        sc = min(float(cell_w) / float(iw), float(cell_h) / float(ih))
        nw = max(1, int(round(iw * sc)))
        nh = max(1, int(round(ih * sc)))
        resized = cv2.resize(img, (nw, nh), interpolation=cv2.INTER_AREA if sc < 1.0 else cv2.INTER_LINEAR)
        cv2.rectangle(sheet, (sx, sy + hdr_h), (sx + cell_w, sy + hdr_h + cell_h), (226, 231, 236), -1)
        ox = sx + (cell_w - nw) // 2
        oy = sy + hdr_h + (cell_h - nh) // 2
        sheet[oy:oy + nh, ox:ox + nw] = resized

    return sheet

# endregion -------------------------------------------------------------------


# -----------------------------------------------------------------------------
# REGION | Main Worker Entrypoint
# -----------------------------------------------------------------------------

def Na__VisionBundle__Run(job):
    t_start = time.time()
    deps = na_import()

    raw_cams = job.get('cameras') or []
    if not raw_cams:
        raise Na__BundleVisionError('invalid_params', 'No cameras provided to match_photo_bundle.', 'Pass cameras and/or existing_scenes.')

    out_dir = job['out_dir']
    os.makedirs(out_dir, exist_ok=True)
    bundle_name = na_safe_token(job.get('bundle_name') or 'MultiView__Bundle')
    shared_focal = bool(job.get('shared_focal', True))
    render_overlays = bool(job.get('render_overlays', True))
    render_sheet = bool(job.get('render_contact_sheet', True))
    sheet_w = int(job.get('contact_sheet_width_px') or 1920)
    wireframe_groups = job.get('wireframe_groups') or []
    triangulate_spec = job.get('triangulate') or []

    # 1. Load every camera image EXIF-upright
    cameras = []
    seen_ids = set()
    for idx, spec in enumerate(raw_cams):
        cid = str(spec.get('id') or ('CAM%02d' % (idx + 1)))
        if cid in seen_ids:
            raise Na__BundleVisionError('invalid_params', "Duplicate camera id '%s'." % cid, 'Give each camera a unique id.')
        seen_ids.add(cid)

        photo_path = os.path.abspath(str(spec['photo']))
        if not os.path.isfile(photo_path):
            raise Na__BundleVisionError('file_error', "Photo not found for camera '%s': %s" % (cid, photo_path), 'Check the photo path.')
        bgr, orient, f35 = na_read_upright(photo_path)
        H, W = bgr.shape[:2]

        pts = []
        for p_idx, pt in enumerate(spec.get('points') or []):
            pts.append({
                'id': str(pt.get('id') or ('P%d' % (p_idx + 1))),
                'px': [float(pt['px'][0]), float(pt['px'][1])],
                'world': [float(pt['world'][0]), float(pt['world'][1]), float(pt['world'][2])],
                'weight': float(pt.get('weight', 1.0))
            })
        lns = []
        for l_idx, ln in enumerate(spec.get('lines') or []):
            axis = str(ln.get('axis') or '').lower()
            if axis not in NA_AXES:
                raise Na__BundleVisionError('invalid_params', "Camera '%s' line %d has unknown axis '%s'." % (cid, l_idx, axis), 'Use "x", "y" or "z".')
            lns.append({
                'id': str(ln.get('id') or ('L%d' % (l_idx + 1))),
                'axis': axis,
                'px_a': [float(ln['px_a'][0]), float(ln['px_a'][1])],
                'px_b': [float(ln['px_b'][0]), float(ln['px_b'][1])],
                'through': [float(v) for v in ln['through']] if ln.get('through') is not None else None,
                'weight': float(ln.get('weight', 1.0))
            })

        obj = np.array([p['world'] for p in pts], dtype=np.float64) if pts else np.zeros((0, 3), dtype=np.float64)
        img_pts = np.array([p['px'] for p in pts], dtype=np.float64) if pts else np.zeros((0, 2), dtype=np.float64)
        wts = np.array([p['weight'] for p in pts], dtype=np.float64) if pts else np.zeros((0,), dtype=np.float64)

        cameras.append({
            'id': cid,
            'source_scene': spec.get('source_scene'),
            'photo': photo_path,
            'focal_group': str(spec.get('focal_group') or 'default'),
            'focal_px': spec.get('focal_px'),
            'focal_equiv_mm': spec.get('focal_equiv_mm'),
            'fix_focal': bool(spec.get('fix_focal', False)),
            'fix_pose': bool(spec.get('fix_pose', False)),
            'initial_camera': spec.get('initial_camera'),
            'points': pts,
            'lines': lns,
            'W': W, 'H': H,
            'exif_orientation': orient,
            'exif_f35': f35,
            '_bgr': bgr,
            '_obj': obj,
            '_img': img_pts,
            '_wts': wts
        })

    # 2. Run joint bundle adjustment
    bundle_stats = na_solve_bundle(cameras, shared_focal=shared_focal)

    # 3. Triangulate any requested unknown 3D features across calibrated cameras
    tri_results = na_triangulate_points(cameras, triangulate_spec)

    # 4. Render overlays and multi-angle contact sheet
    overlay_files = {}
    sheet_panels = []
    if render_overlays or render_sheet:
        for cam in cameras:
            overlay_img = na_draw_camera_overlay(cam, wireframe_groups, tri_results)
            tag = '%s | f=%.1fmm | RMS=%.2fpx%s' % (
                cam['id'], cam['_f_equiv_mm'], cam['_point_rms_px'],
                ' (FIXED)' if cam.get('fix_pose') else ''
            )
            sheet_panels.append((tag, overlay_img))
            if render_overlays:
                ov_path = na_unique_path(os.path.join(out_dir, '%s__Overlay__%s.jpg' % (bundle_name, na_safe_token(cam['id']))))
                na_write_image(ov_path, overlay_img, quality=90)
                overlay_files[cam['id']] = ov_path

    contact_sheet_path = None
    if render_sheet and sheet_panels:
        sheet_img = na_build_contact_sheet(sheet_panels, wireframe_groups, bundle_stats['bundle_rms_px'], total_width=sheet_w)
        if sheet_img is not None:
            contact_sheet_path = na_unique_path(os.path.join(out_dir, '%s__ContactSheet__.jpg' % bundle_name))
            na_write_image(contact_sheet_path, sheet_img, quality=92)

    # 5. Assemble output payload + match_photo_edit compatible scene_arguments per camera
    cameras_out = []
    for cam in cameras:
        scene_photo = cam['photo']
        if cam['exif_orientation'] != 1:
            upright_path = na_unique_path(os.path.join(out_dir, '%s__Upright__%s.jpg' % (bundle_name, na_safe_token(cam['id']))))
            na_write_image(upright_path, cam['_bgr'], quality=95)
            scene_photo = upright_path

        # Build verification tests for match_photo_edit create (observed anchors, else 3 forward points)
        tests = []
        if cam['points']:
            for row, pt in zip(cam['_point_rows'][:8], cam['points'][:8]):
                if row['in_front']:
                    tests.append({'world': na_round(pt['world'], 1), 'px': row['proj_px']})
        if len(tests) < 3:
            R = na_rod(cam['_rvec'])
            eye = cam['_eye']
            for ox, oy in ((-0.25, -0.2), (0.25, -0.2), (0.0, 0.2)):
                pt_w = eye + R[2] * 5000.0 + R[0] * (ox * 2500.0) + R[1] * (oy * 2500.0)
                uv, _ = na_project(cam['_rvec'], eye, cam['_f_px'], pt_w, cam['W'], cam['H'])
                tests.append({'world': na_round(pt_w, 1), 'px': na_round(uv[0], 3)})

        cam_out = cam['_camera_out']
        cameras_out.append({
            'id': cam['id'],
            'source_scene': cam['source_scene'],
            'photo': cam['photo'],
            'focal_group': cam['_fgroup'],
            'fix_pose': cam['fix_pose'],
            'fix_focal': cam['fix_focal'],
            'exif_orientation': cam['exif_orientation'],
            'exif_f35_mm': cam['exif_f35'],
            'camera': cam_out,
            'fit': {
                'points': len(cam['points']),
                'lines': len(cam['lines']),
                'point_rms_px': cam['_point_rms_px'],
                'point_max_px': cam['_point_max_px'],
                'line_rms_px': cam['_line_rms_px'],
                'residuals': cam['_point_rows']
            },
            'overlay_file': overlay_files.get(cam['id']),
            'scene_arguments': {
                'photo': scene_photo,
                'camera': {k: cam_out[k] for k in ('eye', 'target', 'up', 'fov_v_deg')},
                'tests': tests,
                'record': {
                    'source_photo': cam['photo'],
                    'f_px': cam_out['f_px'],
                    'rms_px': cam['_point_rms_px'],
                    'width_px': cam['W'],
                    'height_px': cam['H'],
                    'bundle': bundle_name
                }
            }
        })

    result = {
        'ok': True,
        'worker': NA_BUNDLE_WORKER_VERSION,
        'deps': {k: v for k, v in deps.items() if k in ('numpy', 'cv2', 'scipy')},
        'bundle_name': bundle_name,
        'shared_focal': shared_focal,
        'bundle_rms_px': bundle_stats['bundle_rms_px'],
        'focal_groups': bundle_stats['focal_groups'],
        'cameras': cameras_out,
        'triangulated': tri_results,
        'wireframe_groups_drawn': [
            {'name': grp.get('name'), 'edges': len(grp.get('edges') or []), 'color': grp.get('color') or NA_DEFAULT_PALETTE_HEX[i % len(NA_DEFAULT_PALETTE_HEX)]}
            for i, grp in enumerate(wireframe_groups)
        ],
        'files': {
            'out_dir': out_dir,
            'contact_sheet': contact_sheet_path,
            'overlays': overlay_files
        },
        'seconds': round(time.time() - t_start, 2)
    }

    bundle_json = na_unique_path(os.path.join(out_dir, '%s__Bundle__.json' % bundle_name))
    with open(bundle_json, 'w', encoding='utf-8') as handle:
        json.dump(result, handle, indent=1, default=str)
    result['files']['bundle_json'] = bundle_json
    return result

# endregion -------------------------------------------------------------------


# -----------------------------------------------------------------------------
# REGION | Self-Test (3-camera synthetic site + shared focal + triangulation)
# -----------------------------------------------------------------------------

def na_selftest():
    na_import()
    rng = np.random.default_rng(42)
    tmp = tempfile.mkdtemp(prefix='na_mp_bundle_selftest_')
    try:
        f_equiv_true = 26.0
        # 3D house (X=[0..8000], Y=[0..6000], Z=[0..5500]) + offset garage (X=[9500..13500], Y=[-1500..2500], Z=[-1200..1800])
        house_pts = [
            ('H0', [0, 0, 0]), ('H1', [8000, 0, 0]), ('H2', [8000, 0, 5500]), ('H3', [0, 0, 5500]),
            ('H4', [8000, 6000, 0]), ('H5', [8000, 6000, 5500]), ('H6', [0, 6000, 5500]), ('H7', [4000, 3000, 7800])
        ]
        garage_pts = [
            ('G0', [9500, -1500, -1200]), ('G1', [13500, -1500, -1200]),
            ('G2', [13500, -1500, 1800]), ('G3', [9500, -1500, 1800]),
            ('G4', [13500, 2500, 1800]),  ('G5', [9500, 2500, 1800])
        ]
        unknown_targets = {
            'CHIMNEY_CORNER': np.array([2200.0, 2400.0, 8600.0]),
            'STEP_NOSING':    np.array([8800.0, -900.0, -450.0])
        }

        def make_cam(eye, tgt, W, H):
            eye = np.asarray(eye, float)
            tgt = np.asarray(tgt, float)
            fwd = (tgt - eye) / np.linalg.norm(tgt - eye)
            right = np.cross(fwd, [0.0, 0.0, 1.0])
            right /= np.linalg.norm(right)
            down = np.cross(fwd, right)
            rvec = na_from_R(np.array([right, down, fwd]))
            f_px = f_equiv_true * math.hypot(W, H) / NA_FULL_FRAME_DIAG_MM
            return rvec, eye, f_px

        cam_defs = [
            ('C01_FrontLeft',  [-6000, -13500, 1800], [5000, 1000, 2800], 1600, 1200),
            ('C02_FrontRight', [19500, -12000, 2200], [6500, 1000, 2200], 1600, 1200),
            ('C03_Portrait',   [11500, -10500, 1650], [7500,  800, 1800], 1200, 1600),  # portrait, same lens!
        ]

        job_cams = []
        true_poses = {}
        tri_obs = {k: [] for k in unknown_targets}
        for cid, eye_t, tgt_t, W, H in cam_defs:
            rvec, eye, f_px = make_cam(eye_t, tgt_t, W, H)
            true_poses[cid] = (rvec, eye, f_px)
            img = np.full((H, W, 3), (215, 222, 230), dtype=np.uint8)
            img[:H // 2] = (240, 232, 220)
            photo_path = os.path.join(tmp, cid + '.jpg')
            na_write_image(photo_path, img, quality=92)

            pts_in = []
            for pid, world in (house_pts + garage_pts):
                uv, z = na_project(rvec, eye, f_px, np.asarray(world, float), W, H)
                if z[0] > 100.0 and 20 < uv[0, 0] < W - 20 and 20 < uv[0, 1] < H - 20:
                    noisy = uv[0] + rng.normal(0.0, 0.9, 2)
                    pts_in.append({'id': pid, 'px': [float(noisy[0]), float(noisy[1])], 'world': list(world)})

            # Add vertical Z axis line constraint on H0->H3
            uv_a, z_a = na_project(rvec, eye, f_px, np.array([8000.0, 0.0, 0.0]), W, H)
            uv_b, z_b = na_project(rvec, eye, f_px, np.array([8000.0, 0.0, 5500.0]), W, H)
            lns_in = []
            if z_a[0] > 100.0 and z_b[0] > 100.0:
                lns_in.append({
                    'id': 'V_CORNER', 'axis': 'z',
                    'px_a': [float(uv_a[0, 0]), float(uv_a[0, 1])],
                    'px_b': [float(uv_b[0, 0]), float(uv_b[0, 1])],
                    'through': [8000.0, 0.0, 0.0]
                })

            for tk, t_world in unknown_targets.items():
                uv_t, z_t = na_project(rvec, eye, f_px, t_world, W, H)
                if z_t[0] > 100.0 and 10 < uv_t[0, 0] < W - 10 and 10 < uv_t[0, 1] < H - 10:
                    noisy_t = uv_t[0] + rng.normal(0.0, 0.7, 2)
                    tri_obs[tk].append({'camera_id': cid, 'px': [float(noisy_t[0]), float(noisy_t[1])]})

            job_cams.append({
                'id': cid, 'photo': photo_path, 'focal_group': 'iphone_main',
                'points': pts_in, 'lines': lns_in
            })

        wireframe_groups = [
            {
                'name': 'HostHouse', 'color': '#00E5FF',
                'edges': [
                    [[0, 0, 0], [8000, 0, 0]], [[8000, 0, 0], [8000, 0, 5500]],
                    [[8000, 0, 5500], [0, 0, 5500]], [[0, 0, 5500], [0, 0, 0]],
                    [[8000, 0, 5500], [8000, 6000, 5500]], [[0, 0, 5500], [4000, 3000, 7800]],
                    [[8000, 0, 5500], [4000, 3000, 7800]]
                ]
            },
            {
                'name': 'Garage', 'color': '#FF2D95',
                'edges': [
                    [[9500, -1500, -1200], [13500, -1500, -1200]],
                    [[13500, -1500, -1200], [13500, -1500, 1800]],
                    [[13500, -1500, 1800], [9500, -1500, 1800]],
                    [[9500, -1500, 1800], [9500, -1500, -1200]]
                ]
            }
        ]

        job = {
            'cameras': job_cams,
            'wireframe_groups': wireframe_groups,
            'triangulate': [{'id': k, 'observations': v} for k, v in tri_obs.items()],
            'shared_focal': True,
            'out_dir': tmp,
            'bundle_name': 'Selftest__MultiView',
            'render_overlays': True,
            'render_contact_sheet': True,
            'contact_sheet_width_px': 1280
        }
        res = Na__VisionBundle__Run(job)

        solved_f = res['focal_groups']['iphone_main']['f_equiv_mm']
        f_err = abs(solved_f / f_equiv_true - 1.0)
        ok_f = f_err < 0.025

        max_eye_rel = 0.0
        for cam in res['cameras']:
            _, true_eye, _ = true_poses[cam['id']]
            est_eye = np.asarray(cam['camera']['eye'], float)
            dist_subj = float(np.linalg.norm(true_eye - np.array([6000.0, 1000.0, 2000.0])))
            rel = float(np.linalg.norm(est_eye - true_eye)) / dist_subj
            max_eye_rel = max(max_eye_rel, rel)
        ok_eye = max_eye_rel < 0.025

        ok_rms = res['bundle_rms_px'] < 2.0

        max_tri_mm = 0.0
        for tri in res['triangulated']:
            err_mm = float(np.linalg.norm(np.asarray(tri['world_mm'], float) - unknown_targets[tri['id']]))
            max_tri_mm = max(max_tri_mm, err_mm)
        ok_tri = max_tri_mm < 35.0

        ok_files = (
            os.path.isfile(res['files']['bundle_json'])
            and os.path.isfile(res['files']['contact_sheet'])
            and len(res['files']['overlays']) == 3
            and all(os.path.isfile(p) for p in res['files']['overlays'].values())
        )

        print('3-camera mixed landscape+portrait bundle (0.9 px noise): shared f_equiv %.2f mm (true 26.0, %.2f %%)  %s'
              % (solved_f, 100.0 * f_err, 'OK' if ok_f else 'FAIL'))
        print('camera eyes recovered within %.2f %% of subject distance, bundle RMS %.2f px  %s'
              % (100.0 * max_eye_rel, res['bundle_rms_px'], 'OK' if (ok_eye and ok_rms) else 'FAIL'))
        print('multi-view 3D triangulation max error %.1f mm across 2 targets  %s'
              % (max_tri_mm, 'OK' if ok_tri else 'FAIL'))
        print('bundle json, 3 overlays and contact sheet written  %s' % ('OK' if ok_files else 'FAIL'))
        ok = ok_f and ok_eye and ok_rms and ok_tri and ok_files
        print('==> OK' if ok else '==> FAIL')
        return ok
    finally:
        shutil.rmtree(tmp, ignore_errors=True)

# endregion -------------------------------------------------------------------


def main(argv):
    if argv and argv[0] == '--deps':
        print(json.dumps(Na__VisionBundle__Deps()))
        return 0
    if argv and argv[0] == '--selftest':
        return 0 if na_selftest() else 1
    if not argv:
        print(__doc__ or 'usage: worker <job.json> | --deps | --selftest')
        return 2
    with open(argv[0], 'r', encoding='utf-8') as handle:
        job = json.load(handle)
    out_path = job.get('result_path') or os.path.splitext(argv[0])[0] + '__Result.json'
    try:
        result = Na__VisionBundle__Run(job)
    except Na__BundleVisionError as error:
        result = {'ok': False, 'error': {'code': error.na_code, 'message': error.na_message, 'hint': error.na_hint}}
    except Exception as error:                              # noqa: BLE001
        result = {
            'ok': False,
            'error': {
                'code': 'operation_failed',
                'message': 'The bundle vision worker failed: %s: %s' % (type(error).__name__, error),
                'hint': 'Details: ' + traceback.format_exc()[-1500:]
            }
        }
    with open(out_path, 'w', encoding='utf-8') as handle:
        json.dump(result, handle, indent=1, default=str)
    return 0 if result.get('ok') else 1


if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))

# =============================================================================
# END OF FILE
# =============================================================================
