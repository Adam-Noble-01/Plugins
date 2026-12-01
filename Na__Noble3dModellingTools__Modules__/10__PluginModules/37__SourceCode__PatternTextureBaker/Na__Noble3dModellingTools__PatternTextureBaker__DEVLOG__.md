# Na Noble3d Modelling Tools - Pattern Texture Baker - Development Log
# =============================================================================

## Version 0.1.0 - 01-Dec-2026 - Initial Reversible Vector-to-Texture Baker (NPB####)

### Context
Dense 3D vector surface patterns (such as 125,000+ Rosemary plain tile and offset-band edges across a multi-slope roof) export into `.glb` as hundreds of thousands of GPU `LineSegments2` fat-line triangles in ValeVision 3D and TrueVision 3D, slowing browser framerates severely.

### Added
1. **`RasterEngine` (`Na__Noble3dModellingTools__PatternTextureBaker__RasterEngine__.rb`):**
   - Pure-Ruby 24-bit RGB PNG encoder using stdlib `zlib` (`Zlib::Deflate` + `Zlib.crc32`) with zero OS byte-order ambiguity and full offline testability.
   - Major-axis strip anti-aliased capsule segment drawer with painter's-order light-to-dark sorting (`MTE107` L85 course lines beneath `MTE103` L40 offset bands) and configurable `mm_per_px`, `max_texture_px`, `line_width_px`, `contrast`, and `background_hex`.
2. **`DataSerializer` (`Na__Noble3dModellingTools__PatternTextureBaker__DataSerializer__.rb`):**
   - Sequential `NPB0001`.. ID allocation and 16,000-character chunked `Zlib::Deflate` + Base64 (`pack('m0')`) `AttributeDictionary` storage (`Na__PatternBake__NPB####`) on container instances, plus `Na__PatternBake__FaceInfo` recovery stamps on baked host faces.
3. **`Engine` (`Na__Noble3dModellingTools__PatternTextureBaker__Engine__.rb`):**
   - Shared public seam (`Inspect`, `Bake`, `Unbake`, `Rebake`) used identically by the HtmlDialog, quick commands, Face Pattern Generator shortcut, and `Na__SketchUpMcp` (`pattern_texture_bake`).
   - Paints existing planar host `Sketchup::Face`s directly with `MAT000E__BakedPattern__NPB####__Fnn` corner-locked UVs (`face.position_material`), adding zero geometry, keeping solids 100% manifold, and exporting automatically in GLB Builder whitecard, indexed, and full modes.
   - Configurable `keep_offset_bands_vector` flag (default `false` so both tiles and Dark Grey offset bands bake into one PNG per slope; when `true`, hip/ridge/valley offset band groups remain live 3D vectors).
4. **HtmlDialog UI & Shortcut (`DialogManager__.rb`, `Run__.rb`, `UiLayout__.html`, `Styles__.css`, `UiBridge__.js`):**
   - Live candidate plane preview table + stored `NPB####` archive manager with per-record Select, Rebake, and Unbake controls, plus a direct `Bake / Unbake...` button inside Face Pattern Generator.
