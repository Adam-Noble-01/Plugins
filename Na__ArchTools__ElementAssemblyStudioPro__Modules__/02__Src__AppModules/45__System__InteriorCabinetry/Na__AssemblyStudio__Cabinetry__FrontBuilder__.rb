# =============================================================================
# ELEMENT ASSEMBLY STUDIO PRO - INTERIOR CABINETRY SYSTEM - FRONT BUILDER
# =============================================================================
#
# FILE       : Na__AssemblyStudio__Cabinetry__FrontBuilder__.rb
# NAMESPACE  : Na__AssemblyStudio::Na__InteriorCabinetrySystem
# MODULE     : Na__FrontBuilder
# AUTHOR     : Noble Architecture
# PURPOSE    : Builds every door and drawer front of a resolved layout in one
#              of the three styles: Flat, Shaker or Recessed Handle.
# CREATED    : 29-Oct-2026
#
# THE THREE STYLES
# - Flat     : a plain slab.
# - Shaker   : a frame of two stiles and two rails round a recessed centre
#              panel. The stiles and rails are separate faces on the front,
#              so the frame joints read as on a real shaker door; the panel
#              sits the recess depth back, with four reveal faces round it.
# - Recessed : a slab with a round-bottomed finger groove routed across it a
#              set distance in from the opening edge (top of base fronts,
#              bottom of wall doors, up the opening edge of a full height
#              tall door). Built as the grooved side profile run the width of
#              the front, so the groove is real geometry, not a texture.
# - Handleless (V2.7.8): a slab with a groove routed in its BACK along its
#              grip edge (the top of base and tall fronts, the foot of wall
#              doors), a fillet in the groove's inside corner. The fingers
#              come through the gap the resolver leaves at that edge and hook
#              behind the lip. Adam's approved detail, SK02, 23-Nov-2026.
#
# DESCRIPTION:
# - Each front is its own solid group, named Na__Front__<part>, inside
#   Na__Cabinet__Fronts. Faces are added from explicit points and turned to
#   face outward (Na__GeometryHelpers), so no pushpull is used.
#
# NAMING CONVENTION:
# - All custom identifiers use Na__ or na_ prefix.
#
# =============================================================================

require 'sketchup.rb'
require_relative '../03__AppUtils/Na__AssemblyStudio__AppUtils__DebugTools__'
require_relative 'Na__AssemblyStudio__Cabinetry__GeometryHelpers__'

module Na__AssemblyStudio
module Na__InteriorCabinetrySystem
    module Na__FrontBuilder

# -----------------------------------------------------------------------------
# REGION | Module References and Constants
# -----------------------------------------------------------------------------

        DebugTools      = Na__AssemblyStudio::Na__AppUtils::Na__DebugTools
        GeometryHelpers = Na__AssemblyStudio::Na__InteriorCabinetrySystem::Na__GeometryHelpers

        NA_GROUP_NAME              = "Na__Cabinet__Fronts".freeze
        NA_PART_PREFIX             = "Na__Front__".freeze
        NA_GROOVE_SEGMENTS         = 12                                        # <-- Facets round the groove's half-round bottom
        NA_FILLET_SEGMENTS         = 6                                         # <-- V2.7.8: a quarter fillet under 10mm (Adam's arc budget: 6 edges)
        NA_DOOR_GLASS_THICKNESS_MM = 6.0                                       # <-- V2.7.15: closed manifold glass pane inside glazed Shaker doors

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Public API
# -----------------------------------------------------------------------------

        # FUNCTION | Build the Fronts Group (Nil When the Unit Is Open)
        # ------------------------------------------------------------
        # @return [Sketchup::Group, nil]
        def self.na_build(layout, entities, materials)
            return nil if layout[:fronts].empty?
            group = GeometryHelpers.na_add_group(entities, NA_GROUP_NAME)
            layout[:fronts].each { |front| na_build_front(front, group.entities, materials) }
            DebugTools.na_debug_geometry("Cabinet fronts: #{layout[:fronts].length} (#{layout[:fronts].first[:style]})")
            group
        end
        # ---------------------------------------------------------------

        # FUNCTION | Build One Front Into Any Entities (V2.7.20)
        # ------------------------------------------------------------
        # Na__InteractionBuilder builds an openable door or drawer front inside
        # its own MOD group (Openable Fronts); the front itself is exactly what
        # na_build makes, Na__Front__<part> in its style and infill.
        # @return [Sketchup::Group, nil]
        def self.na_build_one(front, entities, materials)
            na_build_front(front, entities, materials)
        end
        # ---------------------------------------------------------------

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | One Front
# -----------------------------------------------------------------------------

        # SUB FUNCTION | Build One Front in Its Style and Infill (V2.7.15)
        # ------------------------------------------------------------
        def self.na_build_front(front, entities, materials)
            name      = "#{NA_PART_PREFIX}#{front[:name]}"
            infill    = front[:infill] || "Solid"
            door_mat  = materials[:door]
            glass_mat = materials[:glass]
            mirror_mat = materials[:mirror]

            if front[:shaker]
                group = GeometryHelpers.na_add_group(entities, name)
                if infill == "Glass"
                    na_build_shaker_glazed(front, group.entities, name, door_mat, glass_mat)
                else
                    is_mirror = (infill == "Mirror")
                    panel_mat = is_mirror ? mirror_mat : door_mat
                    na_build_shaker(front, group.entities, door_mat, panel_mat, is_mirror)
                end
                group
            elsif front[:groove]
                group = GeometryHelpers.na_add_group(entities, name)
                mat   = (infill == "Glass") ? glass_mat : door_mat
                na_build_grooved(front, group.entities, mat)
                na_paint_front_plane(group.entities, front, mirror_mat) if infill == "Mirror"
                group
            elsif front[:back_groove]
                group = GeometryHelpers.na_add_group(entities, name)
                mat   = (infill == "Glass") ? glass_mat : door_mat
                na_build_back_grooved(front, group.entities, mat)
                na_paint_front_plane(group.entities, front, mirror_mat) if infill == "Mirror"
                group
            else
                mat   = (infill == "Glass") ? glass_mat : door_mat
                group = GeometryHelpers.na_add_box_part(entities, front, NA_PART_PREFIX, mat)
                na_paint_front_plane(group.entities, front, mirror_mat) if group && infill == "Mirror"
                group
            end
        end
        private_class_method :na_build_front
        # ---------------------------------------------------------------

        # HELPER FUNCTION | Paint Front-Facing Plane Faces in Mirror Finish (Non-Shaker Doors)
        # ------------------------------------------------------------
        # Fits untiled 0..1 mirror UVs continuously across the full front plane
        # bounds so even split grooved mirror doors show zero tile seams.
        def self.na_paint_front_plane(entities, front, mirror_mat)
            return unless mirror_mat
            yf_mm = front[:y0]
            yf_in = yf_mm.mm
            ref_pts = [
                GeometryHelpers.na_point(front[:x0], yf_mm, front[:z0]),
                GeometryHelpers.na_point(front[:x1], yf_mm, front[:z0]),
                GeometryHelpers.na_point(front[:x1], yf_mm, front[:z1]),
                GeometryHelpers.na_point(front[:x0], yf_mm, front[:z1])
            ]
            entities.grep(Sketchup::Face).each do |face|
                next unless face.normal.y < -0.99
                next unless face.vertices.all? { |vtx| (vtx.position.y - yf_in).abs < 0.05.mm }
                face.material = mirror_mat
                GeometryHelpers.na_fit_face_uv(face, mirror_mat, ref_pts)
            end
        end
        private_class_method :na_paint_front_plane
        # ---------------------------------------------------------------

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Shaker
# -----------------------------------------------------------------------------

        # HELPER FUNCTION | Mid Rails Array and Vertical Aperture/Panel Spans
        # ------------------------------------------------------------
        def self.na_shaker_spans(front, zi0, zi1)
            mids = Array(front[:shaker][:mids])
            mids = [front[:shaker][:mid]] if mids.empty? && front[:shaker][:mid]
            spans  = []
            cursor = zi0
            mids.each do |m|
                spans << [cursor, m[:z0]]
                cursor = m[:z1]
            end
            spans << [cursor, zi1]
            [mids, spans]
        end
        private_class_method :na_shaker_spans
        # ---------------------------------------------------------------

        # SUB FUNCTION | Solid or Mirrored Shaker Door (Single Manifold Solid)
        # ------------------------------------------------------------
        # yf is the front face (most negative Y), yb the back face. The panel
        # sits at yp = yf + recess. When panel_material is mirror, only the
        # recessed front panel face(s) receive the mirror finish; the frame,
        # reveals and solid timber back stay in the door finish (matching NP03).
        def self.na_build_shaker(front, entities, frame_material, panel_material = nil, fit_panel_uv = false)
            panel_mat = panel_material.nil? ? frame_material : panel_material
            x0, x1, z0, z1 = front[:x0], front[:x1], front[:z0], front[:z1]
            yf, yb = front[:y0], front[:y1]
            s  = front[:shaker][:stile]
            r  = front[:shaker][:rail]
            yp = yf + front[:shaker][:recess]
            xi0, xi1, zi0, zi1 = x0 + s, x1 - s, z0 + r, z1 - r
            p  = ->(x, y, z) { GeometryHelpers.na_point(x, y, z) }
            v  = ->(x, y, z) { Geom::Vector3d.new(x, y, z) }
            add = ->(pts, out, mat = frame_material) { GeometryHelpers.na_add_oriented_face(entities, pts, out, mat) }

            add.call([p.(x0, yb, z0), p.(x1, yb, z0), p.(x1, yb, z1), p.(x0, yb, z1)], v.(0, 1, 0))    # <-- Back
            add.call([p.(x0, yf, z0), p.(x0, yb, z0), p.(x0, yb, z1), p.(x0, yf, z1)], v.(-1, 0, 0))   # <-- Left edge
            add.call([p.(x1, yf, z0), p.(x1, yb, z0), p.(x1, yb, z1), p.(x1, yf, z1)], v.(1, 0, 0))    # <-- Right edge
            add.call([p.(x0, yf, z0), p.(x1, yf, z0), p.(x1, yb, z0), p.(x0, yb, z0)], v.(0, 0, -1))   # <-- Bottom edge
            add.call([p.(x0, yf, z1), p.(x1, yf, z1), p.(x1, yb, z1), p.(x0, yb, z1)], v.(0, 0, 1))    # <-- Top edge

            add.call([p.(x0, yf, z0), p.(xi0, yf, z0), p.(xi0, yf, z1), p.(x0, yf, z1)], v.(0, -1, 0))  # <-- Left stile
            add.call([p.(xi1, yf, z0), p.(x1, yf, z0), p.(x1, yf, z1), p.(xi1, yf, z1)], v.(0, -1, 0))  # <-- Right stile
            add.call([p.(xi0, yf, z0), p.(xi1, yf, z0), p.(xi1, yf, zi0), p.(xi0, yf, zi0)], v.(0, -1, 0)) # <-- Bottom rail
            add.call([p.(xi0, yf, zi1), p.(xi1, yf, zi1), p.(xi1, yf, z1), p.(xi0, yf, z1)], v.(0, -1, 0)) # <-- Top rail

            # V2.7.12 / V2.7.15: 0, 1, 2 or 3 horizontal mid rails split the recess into 1..4 panels.
            mids, recesses = na_shaker_spans(front, zi0, zi1)
            mids.each do |m|
                add.call([p.(xi0, yf, m[:z0]), p.(xi1, yf, m[:z0]), p.(xi1, yf, m[:z1]), p.(xi0, yf, m[:z1])], v.(0, -1, 0))
            end

            recesses.each do |ra, rb|
                add.call([p.(xi0, yf, ra), p.(xi0, yp, ra), p.(xi0, yp, rb), p.(xi0, yf, rb)], v.(1, 0, 0))   # <-- Reveal, left
                add.call([p.(xi1, yf, ra), p.(xi1, yp, ra), p.(xi1, yp, rb), p.(xi1, yf, rb)], v.(-1, 0, 0))  # <-- Reveal, right
                add.call([p.(xi0, yf, ra), p.(xi1, yf, ra), p.(xi1, yp, ra), p.(xi0, yp, ra)], v.(0, 0, 1))   # <-- Reveal, bottom
                add.call([p.(xi0, yf, rb), p.(xi1, yf, rb), p.(xi1, yp, rb), p.(xi0, yp, rb)], v.(0, 0, -1))  # <-- Reveal, top
                panel_face = add.call([p.(xi0, yp, ra), p.(xi1, yp, ra), p.(xi1, yp, rb), p.(xi0, yp, rb)], v.(0, -1, 0), panel_mat) # <-- Panel
                GeometryHelpers.na_fit_face_uv(panel_face, panel_mat) if fit_panel_uv && panel_face
            end
        end
        private_class_method :na_build_shaker
        # ---------------------------------------------------------------

        # SUB FUNCTION | Hollow Glazed Shaker Door (Manifold Frame + Manifold Glass Panes) (V2.7.15)
        # ------------------------------------------------------------
        # Builds a true see-through Shaker frame (EB03 dressing room style) as
        # one closed hollow manifold solid plus one closed manifold glass pane
        # solid centred inside each aperture so the cabinet interior is clearly
        # visible through the glass.
        def self.na_build_shaker_glazed(front, entities, group_name, frame_material, glass_material)
            x0, x1, z0, z1 = front[:x0], front[:x1], front[:z0], front[:z1]
            yf, yb = front[:y0], front[:y1]
            s  = front[:shaker][:stile]
            r  = front[:shaker][:rail]
            xi0, xi1, zi0, zi1 = x0 + s, x1 - s, z0 + r, z1 - r
            mids, panes = na_shaker_spans(front, zi0, zi1)

            frame_group = GeometryHelpers.na_add_group(entities, "#{group_name}__Frame")
            fe  = frame_group.entities
            p   = ->(x, y, z) { GeometryHelpers.na_point(x, y, z) }
            v   = ->(x, y, z) { Geom::Vector3d.new(x, y, z) }
            add = ->(pts, out) { GeometryHelpers.na_add_oriented_face(fe, pts, out, frame_material) }

            # Outer perimeter (4 faces)
            add.call([p.(x0, yf, z0), p.(x0, yb, z0), p.(x0, yb, z1), p.(x0, yf, z1)], v.(-1, 0, 0))   # <-- Left outer edge
            add.call([p.(x1, yf, z0), p.(x1, yb, z0), p.(x1, yb, z1), p.(x1, yf, z1)], v.(1, 0, 0))    # <-- Right outer edge
            add.call([p.(x0, yf, z0), p.(x1, yf, z0), p.(x1, yb, z0), p.(x0, yb, z0)], v.(0, 0, -1))   # <-- Bottom outer edge
            add.call([p.(x0, yf, z1), p.(x1, yf, z1), p.(x1, yb, z1), p.(x0, yb, z1)], v.(0, 0, 1))    # <-- Top outer edge

            # Front and back frame faces (matching stiles, rails and glazing bars)
            [[yf, v.(0, -1, 0)], [yb, v.(0, 1, 0)]].each do |yp, out|
                add.call([p.(x0, yp, z0), p.(xi0, yp, z0), p.(xi0, yp, z1), p.(x0, yp, z1)], out)      # <-- Left stile
                add.call([p.(xi1, yp, z0), p.(x1, yp, z0), p.(x1, yp, z1), p.(xi1, yp, z1)], out)      # <-- Right stile
                add.call([p.(xi0, yp, z0), p.(xi1, yp, z0), p.(xi1, yp, zi0), p.(xi0, yp, zi0)], out)  # <-- Bottom rail
                add.call([p.(xi0, yp, zi1), p.(xi1, yp, zi1), p.(xi1, yp, z1), p.(xi0, yp, z1)], out)  # <-- Top rail
                mids.each do |m|
                    add.call([p.(xi0, yp, m[:z0]), p.(xi1, yp, m[:z0]), p.(xi1, yp, m[:z1]), p.(xi0, yp, m[:z1])], out)
                end
            end

            # Full-depth aperture reveals (4 faces per pane opening)
            panes.each do |ra, rb|
                add.call([p.(xi0, yf, ra), p.(xi0, yb, ra), p.(xi0, yb, rb), p.(xi0, yf, rb)], v.(1, 0, 0))   # <-- Aperture left
                add.call([p.(xi1, yf, ra), p.(xi1, yb, ra), p.(xi1, yb, rb), p.(xi1, yf, rb)], v.(-1, 0, 0))  # <-- Aperture right
                add.call([p.(xi0, yf, ra), p.(xi1, yf, ra), p.(xi1, yb, ra), p.(xi0, yb, ra)], v.(0, 0, 1))   # <-- Aperture bottom
                add.call([p.(xi0, yf, rb), p.(xi1, yf, rb), p.(xi1, yb, rb), p.(xi0, yb, rb)], v.(0, 0, -1))  # <-- Aperture top
            end

            # Closed manifold glass panes centred in the frame depth
            gt  = [[NA_DOOR_GLASS_THICKNESS_MM, (yb - yf) - 2.0].min, 2.0].max
            ym  = (yf + yb) / 2.0
            gy0 = ym - gt / 2.0
            gy1 = ym + gt / 2.0
            panes.each_with_index do |(ra, rb), idx|
                pane_box = {
                    :name => format("Glass__%02d", idx + 1),
                    :x0 => xi0, :x1 => xi1, :y0 => gy0, :y1 => gy1, :z0 => ra, :z1 => rb
                }
                GeometryHelpers.na_add_box_part(entities, pane_box, "#{group_name}__", glass_material)
            end
        end
        private_class_method :na_build_shaker_glazed
        # ---------------------------------------------------------------

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Recessed Handle (Finger Groove)
# -----------------------------------------------------------------------------

        # SUB FUNCTION | The Grooved Profile, Run Across the Front
        # ------------------------------------------------------------
        # A top or bottom groove runs along X: the profile is drawn in the
        # (Y, Z) plane at x0 and run the front's width. A left or right
        # groove runs up the front: the profile is drawn in the (Y, X) plane
        # at z0 and run its height.
        def self.na_build_grooved(front, entities, material)
            groove     = front[:groove]
            horizontal = (groove[:edge] == "top" || groove[:edge] == "bottom")
            low, high  = horizontal ? [front[:z0], front[:z1]] : [front[:x0], front[:x1]]
            from_high  = (groove[:edge] == "top" || groove[:edge] == "right")
            profile, soft = na_groove_profile(front[:y0], front[:y1], low, high, groove, from_high)

            if horizontal
                GeometryHelpers.na_add_prism(entities, profile, [front[:x0], 0, 0], [0, 1, 0], [0, 0, 1], [1, 0, 0],
                                             front[:x1] - front[:x0], material, soft)
            else
                GeometryHelpers.na_add_prism(entities, profile, [0, 0, front[:z0]], [0, 1, 0], [1, 0, 0], [0, 0, 1],
                                             front[:z1] - front[:z0], material, soft)
            end
        end
        private_class_method :na_build_grooved
        # ---------------------------------------------------------------

        # FUNCTION | The Closed Side Profile of a Grooved Front (Pure, mm)
        # ------------------------------------------------------------
        # (a, b) = (Y, across): the front face at a = yf, the back at a = yb.
        # The groove opens on the front face, `offset` in from the edge
        # (`from_high` measures down from `high`, else up from `low`), is
        # `width` wide and `depth` deep, with a half-round bottom of radius
        # width / 2. Returns [points, indices of the edges to soften]. No
        # point repeats, so the indices stay true after the prism builder
        # tidies the profile.
        def self.na_groove_profile(yf, yb, low, high, groove, from_high)
            radius = groove[:width] / 2.0
            centre = from_high ? high - groove[:offset] - radius : low + groove[:offset] + radius
            deep   = yf + groove[:depth] - radius                                # <-- Centre of the half round
            walls  = deep > yf + 1e-6                                            # <-- Straight sides before the half round

            points = [[yf, low], [yb, low], [yb, high], [yf, high], [yf, centre + radius]]
            soft   = []
            if walls
                soft << points.length                                            # <-- Wall meets the round bottom tangentially
                points << [deep, centre + radius]
            end
            (1...NA_GROOVE_SEGMENTS).each do |index|
                angle = Math::PI / 2.0 - Math::PI * index / NA_GROOVE_SEGMENTS   # <-- From +90 deg (towards high) round to -90
                soft << points.length
                points << [deep + radius * Math.cos(angle), centre + radius * Math.sin(angle)]
            end
            if walls
                soft << points.length
                points << [deep, centre - radius]
            end
            points << [yf, centre - radius]
            [points, soft]
        end
        # ---------------------------------------------------------------

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Handleless (Finger Groove in the Back) (V2.7.8)
# -----------------------------------------------------------------------------

        # SUB FUNCTION | The Back-Grooved Side Profile, Run Across the Front
        # ------------------------------------------------------------
        def self.na_build_back_grooved(front, entities, material)
            profile, soft = na_back_groove_profile(front[:y0], front[:y1], front[:z0], front[:z1], front[:back_groove])
            GeometryHelpers.na_add_prism(entities, profile, [front[:x0], 0, 0], [0, 1, 0], [0, 0, 1], [1, 0, 0],
                                         front[:x1] - front[:x0], material, soft)
        end
        private_class_method :na_build_back_grooved
        # ---------------------------------------------------------------

        # FUNCTION | The Closed Side Profile of a Back-Grooved Front (Pure, mm)
        # ------------------------------------------------------------
        # (a, b) = (Y, Z): the front face at a = yf, the back at a = yb. The
        # groove is cut from the back, `depth` into the front and `height`
        # from the grip edge (the top, or the bottom when groove[:edge] is
        # "bottom"), leaving a lip at the front; its inside corner (where the
        # groove's floor meets the lip) is rounded by `fillet`, a quarter arc
        # whose run edges are softened. Built for a top groove, then mirrored
        # for a bottom one. No point repeats, so the indices stay true.
        # @return [Array] [points, indices of the run edges to soften]
        def self.na_back_groove_profile(yf, yb, z0, z1, groove)
            h, d, r = groove[:height].to_f, groove[:depth].to_f, groove[:fillet].to_f
            pts  = []
            soft = []
            add  = lambda do |point, smooth|
                same = pts.last && (pts.last[0] - point[0]).abs < 1e-6 && (pts.last[1] - point[1]).abs < 1e-6
                next if same                                                     # <-- A fillet as deep as the groove starts on the back face: a corner, not softened
                soft << pts.length if smooth
                pts << point
            end

            add.call([yf, z0], false)
            add.call([yb, z0], false)
            add.call([yb, z1 - h], false)
            lip = yb - d
            if r > 1e-6
                cy, cz = lip + r, z1 - h + r                                     # <-- The fillet's centre, in the cut
                add.call([cy, z1 - h], true)                                     # <-- Tangent to the groove's floor
                (1...NA_FILLET_SEGMENTS).each do |index|
                    angle = -Math::PI / 2.0 - (Math::PI / 2.0) * index / NA_FILLET_SEGMENTS
                    add.call([cy + r * Math.cos(angle), cz + r * Math.sin(angle)], true)
                end
                add.call([lip, cz], cz < z1 - 1e-6)                              # <-- Tangent to the lip's back, unless the fillet fills the groove's height
            else
                add.call([lip, z1 - h], false)
            end
            add.call([lip, z1], false)
            add.call([yf, z1], false)
            pts = pts.map { |a, b| [a, z0 + z1 - b] } if groove[:edge] == "bottom"
            [pts, soft]
        end
        # ---------------------------------------------------------------

# endregion -------------------------------------------------------------------

    end # module Na__FrontBuilder
end # module Na__InteriorCabinetrySystem
end # module Na__AssemblyStudio

# =============================================================================
# END OF FILE
# =============================================================================
