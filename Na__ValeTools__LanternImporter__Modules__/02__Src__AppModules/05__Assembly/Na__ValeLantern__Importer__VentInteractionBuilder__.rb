# =============================================================================
# VALE LANTERN IMPORTER - ROOF VENT INTERACTION BUILDER
# =============================================================================
#
# FILE       : Na__ValeLantern__Importer__VentInteractionBuilder__.rb
# NAMESPACE  : Na__ValeLantern::Na__Importer
# MODULE     : Na__VentInteractionBuilder
# AUTHOR     : Adam Noble - Noble Architecture
# PURPOSE    : Structure each schema 1.4.0+ roof vent PartGroup as a
#              ValeVision-ready ADR__RoofVentFixture__* interactive rig.
#
# DESCRIPTION:
# - Turns one placed roof vent's flat part stream into the exact SketchUp
#   hierarchy that GLB Builder (DoorObjectHandling) and ValeVision 3D consume:
#
#     ADR__RoofVentFixture__{Side}__{Index}   (PartGroup container, Layer0)
#       Kerb__Stationary                      (Group, Layer0, identity)
#       MOD001__ROT__{Angle}-Deg__RoofVentSash(Group, Na__Door__Closed, identity)
#       ROT001__RotationPoint__RoofVentHingeCentre (Group, Layer0, hinge frame)
#       PIV001__Mechanism__TrunnionBasis      (Group, Layer0, trunnion frame)
#       PIV002__Mechanism__ClevisClosed       (Group, Layer0, clevis origin)
#       MCH__{ETR|MAN}__{Role}                (Group, Na__Door__Closed, canon frame)
#
# - CRITICAL TAG RULE:
#   ROT001, PIV001, and PIV002 Group containers MUST sit on Layer0 (Untagged)
#   and remain visible. ONLY the internal red helper Sketchup::Edge entities
#   inside them carry tag 02__DoorHelpers__RotationPivots and edge material
#   MTE201__LineColour__Red, so DoorObjectHandling exports clean zero-mesh
#   pivot transform nodes while stripping every helper line from the GLBs.
#
# - CRITICAL COUPLED MECHANISM RULE:
#   Each mechanism part (InteractionRole == "mechanism") is wrapped in its own
#   MCH__* Group tagged Na__Door__Closed at MechCanonicalTransform (canon_tr),
#   with the part ComponentInstance placed at canon_tr.inverse * part_closed_tr
#   so world placement in SketchUp is preserved to 0.000000 mm. Retracted ETR
#   push-chain links (HiddenClosedRuntime == true) set mch_group.hidden = true
#   so the 0-degree SketchUp viewport stays clean while DoorObjectHandling
#   Guard 2 force-exports all 16 links into both Mesh and Linework GLBs.
#
# NAMING CONVENTION:
# - Importer namespace Na__Importer / na_ prefixes.
#
# =============================================================================

require 'sketchup.rb'

module Na__ValeLantern
    module Na__Importer
        module Na__VentInteractionBuilder

# -----------------------------------------------------------------------------
# REGION | Module References and Constants
# -----------------------------------------------------------------------------

            DebugTools    = Na__ValeLantern::Na__Importer::Na__DebugTools
            Units         = Na__ValeLantern::Na__Importer::Na__Units
            ConfigLoader  = Na__ValeLantern::Na__Importer::Na__ConfigLoader
            DataLibBridge = Na__ValeLantern::Na__Importer::Na__DataLibBridge
            TagManager    = Na__ValeLantern::Na__Importer::Na__TagManager
            PrismBuilder  = Na__ValeLantern::Na__Importer::Na__PrismBuilder
            MeshBuilder   = Na__ValeLantern::Na__Importer::Na__MeshBuilder
            LineBuilder   = Na__ValeLantern::Na__Importer::Na__LineBuilder

            NA_KIND_PRISM            = 'prism'.freeze
            NA_KIND_INSTANCE         = 'instance'.freeze
            NA_KIND_LINEWORK         = 'linework'.freeze

            NA_ROLE_FIXED_KERB       = 'fixedKerb'.freeze
            NA_ROLE_MOVING_SASH      = 'movingSash'.freeze
            NA_ROLE_MECHANISM        = 'mechanism'.freeze

            NA_DEFAULT_KERB_NAME     = 'Kerb__Stationary'.freeze
            NA_DEFAULT_ROT_NAME      = 'ROT001__RotationPoint__RoofVentHingeCentre'.freeze
            NA_DEFAULT_PIV1_NAME     = 'PIV001__Mechanism__TrunnionBasis'.freeze
            NA_DEFAULT_PIV2_NAME     = 'PIV002__Mechanism__ClevisClosed'.freeze
            NA_DEFAULT_ANGLE_DEG     = 17.5
            NA_DEFAULT_SPAN_MM       = 800.0
            NA_MIN_SPAN_MM           = 50.0
            NA_VEC_EPS               = 1.0e-6

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Rig Lifecycle - Public API
# -----------------------------------------------------------------------------

            # FUNCTION | Resolve the ADR container name from a part carrying GroupInteraction
            # ------------------------------------------------------------
            # @param part [Hash]
            # @param fallback_key [String]
            # @return [String]
            def self.na_adr_name_for(part, fallback_key)
                interaction = part.is_a?(Hash) ? part['GroupInteraction'] : nil
                if interaction.is_a?(Hash)
                    adr = interaction['AdrName'].to_s.strip
                    return adr unless adr.empty?
                end
                group_name = part.is_a?(Hash) ? part['GroupName'].to_s.strip : ''
                group_name.empty? ? fallback_key.to_s : group_name
            end
            # ---------------------------------------------------------------

            # FUNCTION | Whether a part triggers interactive ADR roof-vent rigging
            # ------------------------------------------------------------
            # @param part [Hash]
            # @return [Boolean]
            def self.na_interactive_part?(part)
                return false unless ConfigLoader.na_vent_interaction_enabled?
                return false unless part.is_a?(Hash)
                part['GroupInteraction'].is_a?(Hash)
            end
            # ---------------------------------------------------------------

            # FUNCTION | Initialise the ADR internal rig and build ROT001 / PIV001 / PIV002
            # ------------------------------------------------------------
            # @param model [Sketchup::Model]
            # @param adr_entities [Sketchup::Entities] Entities inside ADR definition
            # @param interaction [Hash] The payload's GroupInteraction hash
            # @param group_attributes [Hash, nil] Optional GroupAttributes hash
            # @return [Hash, nil] Rig state hash for na_build_part / na_finalise_rig
            def self.na_prepare_rig(model, adr_entities, interaction, group_attributes = nil)
                return nil unless model && adr_entities && interaction.is_a?(Hash)

                default_layer   = model.layers[0]
                door_closed_tag = TagManager.na_ensure_named_tag(
                    model,
                    ConfigLoader.na_vent_door_closed_tag,
                    { 'Visible' => true }
                )
                pivots_tag = TagManager.na_ensure_named_tag(
                    model,
                    ConfigLoader.na_vent_rotation_pivots_tag,
                    {
                        'ColorRgb'  => ConfigLoader.na_vent_rotation_pivots_rgb,
                        'LineStyle' => ConfigLoader.na_vent_rotation_pivots_line_style,
                        'Visible'   => true
                    }
                )
                red_edge_mat = DataLibBridge.na_palette_edge_material(
                    model,
                    ConfigLoader.na_vent_helper_edge_material_id
                )

                angle_deg   = interaction['OpeningAngleDeg'].is_a?(Numeric) ? interaction['OpeningAngleDeg'].to_f : NA_DEFAULT_ANGLE_DEG
                angle_token = na_format_angle_token(angle_deg)
                kerb_name   = na_non_empty(interaction['KerbGroupName'], NA_DEFAULT_KERB_NAME)
                mod_name    = na_non_empty(interaction['ModName'], "MOD001__ROT__#{angle_token}-Deg__RoofVentSash")
                rot_name    = na_non_empty(interaction['RotName'], NA_DEFAULT_ROT_NAME)
                span_mm     = na_resolve_hinge_span_mm(interaction, group_attributes)

                rig = {
                    :Model         => model,
                    :AdrEntities   => adr_entities,
                    :DefaultLayer  => default_layer,
                    :DoorClosedTag => door_closed_tag,
                    :PivotsTag     => pivots_tag,
                    :RedEdgeMat    => red_edge_mat,
                    :KerbName      => kerb_name,
                    :ModName       => mod_name,
                    :RotName       => rot_name,
                    :AngleDeg      => angle_deg,
                    :SpanMm        => span_mm,
                    :KerbGroup     => nil,
                    :ModGroup      => nil,
                    :RotGroup      => nil,
                    :Piv1Group     => nil,
                    :Piv2Group     => nil,
                    :MechGroups    => {}
                }

                rig[:RotGroup] = na_build_rot_marker(rig, interaction)
                na_build_mechanism_pivots(rig, interaction['Mechanism']) if interaction['Mechanism'].is_a?(Hash)
                rig
            end
            # ---------------------------------------------------------------

            # FUNCTION | Place one vent part into Kerb__Stationary, MOD001, or MCH__*
            # ------------------------------------------------------------
            # @param model [Sketchup::Model]
            # @param rig [Hash] Rig hash from na_prepare_rig
            # @param part [Hash] Payload part record
            # @param options [Hash] Payload Model.Options
            # @return [Boolean] true when built
            def self.na_build_part(model, rig, part, options)
                return false unless rig.is_a?(Hash) && part.is_a?(Hash)

                role = part['InteractionRole'].to_s
                if role == NA_ROLE_MECHANISM
                    built_mech = na_build_mechanism_part(rig, part, options)
                    return true if built_mech
                    # If MechNodeName or MechCanonicalTransform was omitted, fall back
                    # cleanly to Kerb__Stationary rather than dropping physical metal.
                    return false unless part['MechNodeName'].to_s.strip.empty? || part['MechCanonicalTransform'].nil?
                end

                target_entities = if role == NA_ROLE_MOVING_SASH
                                      na_ensure_mod_group(rig).entities
                                  else
                                      na_ensure_kerb_group(rig).entities
                                  end

                na_dispatch_geometry(target_entities, part, options)
            end
            # ---------------------------------------------------------------

            # FUNCTION | Prune any unpopulated inner group before commit_operation
            # ------------------------------------------------------------
            # @param rig [Hash, nil]
            def self.na_finalise_rig(rig)
                return unless rig.is_a?(Hash)

                [:KerbGroup, :ModGroup].each do |slot|
                    grp = rig[slot]
                    next unless grp && grp.valid?
                    if grp.entities.length.zero?
                        grp.erase!
                        rig[slot] = nil
                    end
                end

                rig[:MechGroups].each do |key, entry|
                    grp = entry[:Group]
                    next unless grp && grp.valid?
                    if grp.entities.length.zero?
                        grp.erase!
                        rig[:MechGroups].delete(key)
                    else
                        grp.hidden = true if entry[:AllHidden] == true
                    end
                end
            end
            # ---------------------------------------------------------------

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Math & Basis Builders - Public Helpers (Testable Offline)
# -----------------------------------------------------------------------------

            # FUNCTION | Determinant of a 3x3 basis [x_vec, y_vec, z_vec]
            # ------------------------------------------------------------
            def self.na_basis_determinant(x_vec, y_vec, z_vec)
                x_vec.dot(y_vec.cross(z_vec))
            end
            # ---------------------------------------------------------------

            # FUNCTION | Format a fractional opening angle cleanly (17.5 -> '17p5', 18.0 -> '18')
            # ------------------------------------------------------------
            def self.na_format_angle_token(angle_deg)
                rounded = angle_deg.to_f.round(3)
                if (rounded - rounded.round).abs < 1.0e-6
                    rounded.round.to_s
                else
                    text = format('%.3f', rounded).sub(/0+\z/, '').sub(/\.\z/, '')
                    text.tr('.', 'p')
                end
            end
            # ---------------------------------------------------------------

            # FUNCTION | Build the right-handed ROT001 hinge transformation (det == +1)
            # ------------------------------------------------------------
            # Local +Z = HingeAxisUnit, Local +X = DownSlopeUnit (orthogonalised),
            # Local +Y = Z x X = OutwardNormalUnit (pointing skyward outward).
            def self.na_build_rot_transformation(interaction)
                return nil unless interaction.is_a?(Hash)

                pivot_in = Units.na_point(interaction['HingePivotMm'])
                z_raw    = Units.na_vector(interaction['HingeAxisUnit'])
                return nil if pivot_in.nil? || z_raw.nil? || z_raw.length < NA_VEC_EPS

                z_vec = z_raw.normalize
                x_raw = Units.na_vector(interaction['DownSlopeUnit'])
                y_raw = Units.na_vector(interaction['OutwardNormalUnit'])

                x_vec = na_project_perpendicular_unit(x_raw, z_vec)
                if x_vec.nil? && y_raw && y_raw.length >= NA_VEC_EPS
                    cand = y_raw.cross(z_vec)
                    x_vec = cand.normalize if cand.length >= NA_VEC_EPS
                end
                if x_vec.nil?
                    fallback = z_vec.z.abs < 0.95 ? Geom::Vector3d.new(0.0, 0.0, -1.0) : Geom::Vector3d.new(1.0, 0.0, 0.0)
                    x_vec = na_project_perpendicular_unit(fallback, z_vec)
                end
                return nil if x_vec.nil?

                y_vec = z_vec.cross(x_vec).normalize
                if y_raw && y_raw.length >= NA_VEC_EPS && y_vec.dot(y_raw.normalize) < -0.1
                    DebugTools.na_warn('ROT001 OutwardNormalUnit disagrees with Z x X right-hand rule; keeping right-handed Z x X.')
                end

                Geom::Transformation.axes(pivot_in, x_vec, y_vec, z_vec)
            end
            # ---------------------------------------------------------------

            # FUNCTION | Build the right-handed PIV001 trunnion transformation (det == +1)
            # ------------------------------------------------------------
            # Local +X = AxisT, Local +Y = BasisU, Local +Z = AxisT x BasisU = BasisV.
            def self.na_build_piv1_transformation(mech)
                return nil unless mech.is_a?(Hash)

                origin_in = Units.na_point(mech['TrunnionPivotMm'])
                x_raw     = Units.na_vector(mech['AxisT'])
                y_raw     = Units.na_vector(mech['BasisU'])
                z_raw     = Units.na_vector(mech['BasisV'])
                return nil if origin_in.nil?

                if x_raw.nil? || x_raw.length < NA_VEC_EPS || y_raw.nil? || y_raw.length < NA_VEC_EPS
                    return Geom::Transformation.translation(Geom::Vector3d.new(origin_in.x, origin_in.y, origin_in.z))
                end

                x_vec = x_raw.normalize
                y_vec = na_project_perpendicular_unit(y_raw, x_vec)
                return nil if y_vec.nil?

                z_vec = x_vec.cross(y_vec).normalize
                if z_raw && z_raw.length >= NA_VEC_EPS && z_vec.dot(z_raw.normalize) < -0.1
                    DebugTools.na_warn('PIV001 BasisV disagrees with AxisT x BasisU right-hand rule; keeping right-handed AxisT x BasisU.')
                end

                Geom::Transformation.axes(origin_in, x_vec, y_vec, z_vec)
            end
            # ---------------------------------------------------------------

            # FUNCTION | Parse MechCanonicalTransform (Hash or 16-float mm matrix) as det == +1
            # ------------------------------------------------------------
            # Orthonormalising (cx, cy, cz) guarantees zero shear when GLB Builder
            # conjugates the MCH__ group to Y-up, while local_tr = canon_tr.inverse * part_tr
            # absorbs any rounding residual so canon_tr * local_tr == part_tr to 0.000000 mm.
            def self.na_parse_canonical_transform(raw)
                origin_mm = nil
                x_arr     = nil
                y_arr     = nil

                if raw.is_a?(Hash)
                    origin_mm = raw['Origin']
                    x_arr     = raw['XAxis']
                    y_arr     = raw['YAxis']
                elsif raw.is_a?(Array) && raw.length == 16
                    origin_mm = [raw[12], raw[13], raw[14]]
                    x_arr     = [raw[0],  raw[1],  raw[2]]
                    y_arr     = [raw[4],  raw[5],  raw[6]]
                end

                origin_in = Units.na_point(origin_mm)
                x_raw     = Units.na_vector(x_arr)
                y_raw     = Units.na_vector(y_arr)
                return nil if origin_in.nil? || x_raw.nil? || y_raw.nil?
                return nil if x_raw.length < NA_VEC_EPS || y_raw.length < NA_VEC_EPS

                cx = x_raw.normalize
                cy = na_project_perpendicular_unit(y_raw, cx)
                return nil if cy.nil?

                cz = cx.cross(cy).normalize
                Geom::Transformation.axes(origin_in, cx, cy, cz)
            end
            # ---------------------------------------------------------------

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Internal - Containers and Red Helper Geometry
# -----------------------------------------------------------------------------

            # HELPER FUNCTION | Non-empty string or default
            # ------------------------------------------------------------
            def self.na_non_empty(value, fallback)
                text = value.to_s.strip
                text.empty? ? fallback : text
            end
            private_class_method :na_non_empty

            # HELPER FUNCTION | Project candidate perpendicular to axis_unit and normalise
            # ------------------------------------------------------------
            def self.na_project_perpendicular_unit(candidate, axis_unit)
                return nil if candidate.nil? || candidate.length < NA_VEC_EPS

                d = candidate.dot(axis_unit)
                proj = Geom::Vector3d.new(
                    candidate.x - axis_unit.x * d,
                    candidate.y - axis_unit.y * d,
                    candidate.z - axis_unit.z * d
                )
                return nil if proj.length < NA_VEC_EPS

                proj.normalize
            end
            private_class_method :na_project_perpendicular_unit

            # HELPER FUNCTION | Resolve hinge span in mm for ROT001 helper line
            # ------------------------------------------------------------
            def self.na_resolve_hinge_span_mm(interaction, group_attributes)
                raw = interaction['HingeSpanMm']
                if !raw.is_a?(Numeric) && group_attributes.is_a?(Hash)
                    raw = group_attributes['WidthAcrossOuterBarCentresMm']
                end
                span = raw.is_a?(Numeric) ? raw.to_f : NA_DEFAULT_SPAN_MM
                [span, NA_MIN_SPAN_MM].max
            end
            private_class_method :na_resolve_hinge_span_mm

            # HELPER FUNCTION | Ensure Kerb__Stationary group exists on Layer0 at identity
            # ------------------------------------------------------------
            def self.na_ensure_kerb_group(rig)
                return rig[:KerbGroup] if rig[:KerbGroup] && rig[:KerbGroup].valid?

                grp = rig[:AdrEntities].add_group
                grp.transformation = Geom::Transformation.new
                grp.name           = rig[:KerbName]
                grp.layer          = rig[:DefaultLayer] if rig[:DefaultLayer]
                rig[:KerbGroup]    = grp
            end
            private_class_method :na_ensure_kerb_group

            # HELPER FUNCTION | Ensure MOD001 moving sash group exists on Na__Door__Closed at identity
            # ------------------------------------------------------------
            def self.na_ensure_mod_group(rig)
                return rig[:ModGroup] if rig[:ModGroup] && rig[:ModGroup].valid?

                grp = rig[:AdrEntities].add_group
                grp.transformation = Geom::Transformation.new
                grp.name           = rig[:ModName]
                grp.layer          = rig[:DoorClosedTag] if rig[:DoorClosedTag]
                rig[:ModGroup]     = grp
            end
            private_class_method :na_ensure_mod_group

            # HELPER FUNCTION | Place one mechanism part inside its canonical MCH__* group
            # ------------------------------------------------------------
            def self.na_build_mechanism_part(rig, part, options)
                mech_name = part['MechNodeName'].to_s.strip
                return false if mech_name.empty?

                canon_tr = na_parse_canonical_transform(part['MechCanonicalTransform'])
                return false if canon_tr.nil?

                entry = rig[:MechGroups][mech_name]
                unless entry && entry[:Group] && entry[:Group].valid?
                    grp = rig[:AdrEntities].add_group
                    grp.name           = mech_name
                    grp.layer          = rig[:DoorClosedTag] if rig[:DoorClosedTag]
                    grp.transformation = canon_tr
                    entry = {
                        :Group     => grp,
                        :CanonTr   => canon_tr,
                        :AllHidden => true
                    }
                    rig[:MechGroups][mech_name] = entry
                end

                entry[:AllHidden] = false unless part['HiddenClosedRuntime'] == true
                entry[:Group].hidden = (entry[:AllHidden] == true)

                if part['Kind'].to_s == NA_KIND_INSTANCE
                    part_closed_tr = MeshBuilder.na_build_transformation(part['Transform'])
                    unless part_closed_tr
                        DebugTools.na_record_failure(part['Name'].to_s, 'mechanism part transform is malformed')
                        return false
                    end
                    local_tr = entry[:CanonTr].inverse * part_closed_tr
                    !MeshBuilder.na_place_instance(entry[:Group].entities, part, local_tr).nil?
                else
                    na_dispatch_geometry(entry[:Group].entities, part, options)
                end
            end
            private_class_method :na_build_mechanism_part

            # HELPER FUNCTION | Dispatch standard prism / instance / linework geometry
            # ------------------------------------------------------------
            def self.na_dispatch_geometry(target_entities, part, options)
                case part['Kind'].to_s
                when NA_KIND_PRISM
                    !PrismBuilder.na_build_prism(target_entities, part, options).nil?
                when NA_KIND_INSTANCE
                    !MeshBuilder.na_place_instance(target_entities, part).nil?
                when NA_KIND_LINEWORK
                    !LineBuilder.na_build_linework(target_entities, part).nil?
                else
                    DebugTools.na_record_failure(part['Name'].to_s, "unknown part kind '#{part['Kind']}'")
                    false
                end
            end
            private_class_method :na_dispatch_geometry

            # HELPER FUNCTION | Build ROT001 on Layer0 with internal red helper edges
            # ------------------------------------------------------------
            def self.na_build_rot_marker(rig, interaction)
                rot_tr = na_build_rot_transformation(interaction)
                if rot_tr.nil?
                    DebugTools.na_warn("Roof vent '#{rig[:RotName]}': HingePivotMm or HingeAxisUnit missing - skipped.")
                    return nil
                end

                grp = rig[:AdrEntities].add_group
                grp.transformation = Geom::Transformation.new
                grp.name           = rig[:RotName]
                grp.layer          = rig[:DefaultLayer] if rig[:DefaultLayer]

                ents       = grp.entities
                half_span  = rig[:SpanMm] * 0.5
                cross_half = ConfigLoader.na_vent_crosshair_half_mm
                arc_radius = ConfigLoader.na_vent_arc_radius_mm
                arc_segs   = ConfigLoader.na_vent_arc_segments
                arrow_mm   = ConfigLoader.na_vent_arrowhead_mm

                # 1. Hinge axis line along local Z from -span/2 to +span/2
                na_add_helper_edge(rig, ents, [0.0, 0.0, -half_span], [0.0, 0.0, half_span])

                # 2. Crosshairs (+-50 mm in local X and Y) at z = -span/2, 0, and +span/2
                [-half_span, 0.0, half_span].each do |z_mm|
                    na_add_helper_edge(rig, ents, [-cross_half, 0.0, z_mm], [cross_half, 0.0, z_mm])
                    na_add_helper_edge(rig, ents, [0.0, -cross_half, z_mm], [0.0, cross_half, z_mm])
                end

                # 3. Outward swing arc in local X-Y plane at z = 0 from +X toward +Y (skyward)
                sweep_rad = rig[:AngleDeg].to_f * Math::PI / 180.0
                if sweep_rad.abs > 1.0e-4
                    pts = (0..arc_segs).map do |idx|
                        theta = sweep_rad * idx.to_f / arc_segs.to_f
                        [arc_radius * Math.cos(theta), arc_radius * Math.sin(theta), 0.0]
                    end
                    pts.each_cons(2) { |pt_a, pt_b| na_add_helper_edge(rig, ents, pt_a, pt_b) }
                    na_add_helper_arrowhead_xy(rig, ents, pts[-2], pts[-1], arrow_mm)
                end

                grp.transformation = rot_tr
                grp
            rescue StandardError => e
                DebugTools.na_warn("Roof vent ROT001 helper failed (#{e.class}): #{e.message}")
                nil
            end
            private_class_method :na_build_rot_marker

            # HELPER FUNCTION | Build PIV001 and PIV002 on Layer0 when Mechanism is present
            # ------------------------------------------------------------
            def self.na_build_mechanism_pivots(rig, mech)
                if mech['TrunnionPivotMm'].is_a?(Array)
                    piv1_tr = na_build_piv1_transformation(mech)
                    if piv1_tr
                        piv1_name = na_non_empty(mech['PivTrunnionName'] || mech['Piv1Name'] || mech['TrunnionGroupName'], NA_DEFAULT_PIV1_NAME)
                        piv1_grp  = rig[:AdrEntities].add_group
                        piv1_grp.transformation = Geom::Transformation.new
                        piv1_grp.name           = piv1_name
                        piv1_grp.layer          = rig[:DefaultLayer] if rig[:DefaultLayer]

                        na_add_3d_crosshair(rig, piv1_grp.entities, ConfigLoader.na_vent_pivot_crosshair_half_mm)
                        piv1_grp.transformation = piv1_tr
                        rig[:Piv1Group]         = piv1_grp
                    end
                end

                if mech['ClevisClosedMm'].is_a?(Array)
                    clevis_in = Units.na_point(mech['ClevisClosedMm'])
                    if clevis_in
                        piv2_name = na_non_empty(mech['PivClevisName'] || mech['Piv2Name'] || mech['ClevisGroupName'], NA_DEFAULT_PIV2_NAME)
                        piv2_grp  = rig[:AdrEntities].add_group
                        piv2_grp.transformation = Geom::Transformation.new
                        piv2_grp.name           = piv2_name
                        piv2_grp.layer          = rig[:DefaultLayer] if rig[:DefaultLayer]

                        na_add_3d_crosshair(rig, piv2_grp.entities, ConfigLoader.na_vent_clevis_crosshair_half_mm)
                        piv2_grp.transformation = Geom::Transformation.translation(
                            Geom::Vector3d.new(clevis_in.x, clevis_in.y, clevis_in.z)
                        )
                        rig[:Piv2Group] = piv2_grp
                    end
                end
            rescue StandardError => e
                DebugTools.na_warn("Roof vent PIV001/PIV002 helpers failed (#{e.class}): #{e.message}")
            end
            private_class_method :na_build_mechanism_pivots

            # HELPER FUNCTION | Draw a 3-axis red crosshair centred on local [0, 0, 0]
            # ------------------------------------------------------------
            def self.na_add_3d_crosshair(rig, entities, half_mm)
                na_add_helper_edge(rig, entities, [-half_mm, 0.0, 0.0], [half_mm, 0.0, 0.0])
                na_add_helper_edge(rig, entities, [0.0, -half_mm, 0.0], [0.0, half_mm, 0.0])
                na_add_helper_edge(rig, entities, [0.0, 0.0, -half_mm], [0.0, 0.0, half_mm])
            end
            private_class_method :na_add_3d_crosshair

            # HELPER FUNCTION | Add one red helper edge on 02__DoorHelpers__RotationPivots
            # ------------------------------------------------------------
            def self.na_add_helper_edge(rig, entities, from_mm, to_mm)
                pt_a = Units.na_point(from_mm)
                pt_b = Units.na_point(to_mm)
                return nil if pt_a.nil? || pt_b.nil?

                edge = entities.add_line(pt_a, pt_b)
                return nil unless edge

                edge.layer    = rig[:PivotsTag]  if rig[:PivotsTag]
                edge.material = rig[:RedEdgeMat] if rig[:RedEdgeMat]
                edge
            end
            private_class_method :na_add_helper_edge

            # HELPER FUNCTION | Draw a crisp V-arrowhead at the tip of the X-Y swing arc
            # ------------------------------------------------------------
            def self.na_add_helper_arrowhead_xy(rig, entities, prev_mm, tip_mm, barb_mm)
                dx  = tip_mm[0] - prev_mm[0]
                dy  = tip_mm[1] - prev_mm[1]
                len = Math.sqrt(dx * dx + dy * dy)
                return if len < NA_VEC_EPS

                ux = dx / len
                uy = dy / len
                scale = barb_mm / Math.sqrt(2.0)

                [1.0, -1.0].each do |side|
                    wing = [
                        tip_mm[0] + (-ux - side * uy) * scale,
                        tip_mm[1] + (-uy + side * ux) * scale,
                        tip_mm[2]
                    ]
                    na_add_helper_edge(rig, entities, tip_mm, wing)
                end
            end
            private_class_method :na_add_helper_arrowhead_xy

# endregion -------------------------------------------------------------------

        end
    end
end
