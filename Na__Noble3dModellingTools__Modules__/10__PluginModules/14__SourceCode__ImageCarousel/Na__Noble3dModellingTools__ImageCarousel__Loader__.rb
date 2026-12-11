# =============================================================================
# NA NOBLE3D MODELLING TOOLS - IMAGE CAROUSEL - LOADER
# =============================================================================
#
# FILE       : Na__Noble3dModellingTools__ImageCarousel__Loader__.rb
# NAMESPACE  : Na__Noble3dModellingTools::Na__ImageCarousel
# PURPOSE    : Load all Image Carousel sub-modules in dependency order
# CREATED    : 2026
#
# =============================================================================

require_relative 'Na__Noble3dModellingTools__ImageCarousel__FolderScanner__'
require_relative 'Na__Noble3dModellingTools__ImageCarousel__ModelPersistence__'
require_relative 'Na__Noble3dModellingTools__ImageCarousel__CaptureStore__'        # <-- Before the stores: their KeyForPath asks it first
require_relative 'Na__Noble3dModellingTools__ImageCarousel__CaptureDialog__'       # <-- The Captures gallery's side of the dialog
require_relative 'Na__Noble3dModellingTools__ImageCarousel__CaptureFlight__'       # <-- The capture animation (0.9.57; requires its own Timeline and Native)
require_relative 'Na__Noble3dModellingTools__ImageCarousel__MarkupPersistence__'
require_relative 'Na__Noble3dModellingTools__ImageCarousel__DimensionPersistence__'
require_relative 'Na__Noble3dModellingTools__ImageCarousel__ToolStatePersistence__'
# NA-JOB 11-Dec-2026 | WORKER__VectorPolygons | start
require_relative 'Na__Noble3dModellingTools__ImageCarousel__VectorPersistence__'
# NA-JOB 11-Dec-2026 | WORKER__VectorPolygons | end
require_relative 'Na__Noble3dModellingTools__ImageCarousel__PhotoInfo__'
require_relative 'Na__Noble3dModellingTools__ImageCarousel__DialogManager__'
require_relative 'Na__Noble3dModellingTools__ImageCarousel__Run__'

# =============================================================================
# END OF FILE
# =============================================================================
