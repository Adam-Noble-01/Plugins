# =============================================================================
# NA COMPONENT EDITOR TOOLS - MCP OPERATIONS | VALE DETAIL LIBRARY (TWO-WAY)
# =============================================================================
#
# FILE       : Na__ComponentEditorTools__McpOperations__DetailLibrary__.rb
# NAMESPACE  : Na__ComponentEditorTools::Na__McpDetailLibrary
# AUTHOR     : Adam Noble - Noble Architecture
# PURPOSE    : Two-way authoring bridge between SketchUp 2027 and ValeVision
#              Detail Library (Object Library 2.1):
#                1. Export a SketchUp Component or Product to column-aligned
#                   DetailAsset__Record JSON + co-located .skp master.
#                2. Export a nested SketchUp Assembly (with ROT### hinge axes
#                   and child parts) to DetailAssembly__Record JSON + .skp.
#                3. Reconstruct any Detail Library Component, Product, or
#                   Assembly JSON back into editable SketchUp definitions,
#                   materials, styled edges, and nested instances (one undo).
#                4. Place any Detail Library Component, Product, Profile, or
#                   Assembly directly into SketchUp via short temp-path .skp
#                   staging (Windows MAX_PATH safe) or JSON fallback, with full
#                   transform, multi-placement, parent_id, and tag controls.
# CREATED    : 01-Dec-2026
#
# =============================================================================

require 'json'
require 'fileutils'
require 'tmpdir'
require 'securerandom'

module Na__ComponentEditorTools
    module Na__McpDetailLibrary

# -----------------------------------------------------------------------------
# REGION | Module Constants
# -----------------------------------------------------------------------------

        unless const_defined?(:NA_INCH_TO_MM, false)
            NA_INCH_TO_MM          = 25.4
            NA_MM_TO_INCH          = 1.0 / 25.4
            NA_DEG_TO_RAD          = Math::PI / 180.0
            NA_RAD_TO_DEG          = 180.0 / Math::PI
            NA_ORIGIN_MARKER_NAME  = '00__OriginPoint'.freeze
            NA_DETAIL_ATTR_DICT    = 'Na__DetailLibrary'.freeze
            NA_DEFAULT_LIB_ROOT    = 'D:/10_CoreLib__ValeCodebase/WebApps/Vale__VirtualServer/Vale__ValeVision__DetailLibrary/10__ObjectLibrary__ValeStandards'.freeze
            NA_MONTH_NAMES         = %w[Jan Feb Mar Apr May Jun Jul Aug Sep Oct Nov Dec].freeze
        end

# endregion -------------------------------------------------------------------


# -----------------------------------------------------------------------------
# REGION | Public Seam (Called by Detail Library MCP, ruby_eval, or UI)
# -----------------------------------------------------------------------------

        # FUNCTION | Read-Only Pre-Flight Audit of a SketchUp Container Before Detail Export
        # ------------------------------------------------------------
        def self.Na__ComponentEditorTools__AuditForDetailLibrary(params = {})
            args       = self.Na__ComponentEditorTools__StringKeys(params)
            model      = Sketchup.active_model
            raise Na__McpOperationsError.new('context_error', 'No active SketchUp model.') unless model

            target_ent = self.Na__ComponentEditorTools__ResolveEntityOrDefinition(model, args)
            definition = target_ent.is_a?(Sketchup::ComponentDefinition) ? target_ent : target_ent.definition
            raw_name   = self.Na__ComponentEditorTools__EntityLabel(target_ent, definition)
            vale_id    = self.Na__ComponentEditorTools__ExtractCode(raw_name)

            origin_pt, origin_warnings = self.Na__ComponentEditorTools__ResolveDefinitionOrigin(definition)
            has_origin_marker = origin_warnings.empty?

            coded_parts       = []
            uncoded_groups    = []
            mirrored_parts    = []
            rot_markers       = []
            face_mats         = Hash.new(0)
            edge_mats         = Hash.new(0)
            unpainted_faces   = 0
            unpainted_edges   = 0

            audit_walk = lambda do |ents, depth, xf|
                a = xf.to_a
                det = a[0] * (a[5] * a[10] - a[6] * a[9]) -
                      a[1] * (a[4] * a[10] - a[6] * a[8]) +
                      a[2] * (a[4] * a[9]  - a[5] * a[8])

                ents.each do |ent|
                    if ent.is_a?(Sketchup::Group) || ent.is_a?(Sketchup::ComponentInstance)
                        ename = ent.name.to_s.strip
                        dname = ent.is_a?(Sketchup::ComponentInstance) ? ent.definition.name.to_s.strip : ename
                        lbl   = ename.empty? ? dname : ename
                        next if lbl == NA_ORIGIN_MARKER_NAME || dname.start_with?(NA_ORIGIN_MARKER_NAME)

                        if lbl.start_with?('ROT') || dname.start_with?('ROT')
                            jnt = self.Na__ComponentEditorTools__ExtractRotJoint(ent, origin_pt, nil, rot_markers.length + 1)
                            if jnt
                                ax = jnt['Joint__AxisSuVector']
                                swing_hint = if ax[2] <= -0.7
                                                 'Left side-hung outward (-Y exterior) for positive angle'
                                             elsif ax[2] >= 0.7
                                                 'Right side-hung outward (-Y exterior) for positive angle'
                                             elsif ax[0] <= -0.7
                                                 'Top-hung outward (-Y exterior) for positive angle'
                                             elsif ax[0] >= 0.7
                                                 'Bottom-hung inward or top-hung reversed; verify swing sign'
                                             else
                                                 'Custom oblique axis; verify swing direction in sandbox'
                                             end
                                rot_markers << jnt.merge('SwingHint' => swing_hint, 'SourceName' => lbl)
                            else
                                rot_markers << { 'SourceName' => lbl, 'Error' => 'ROT container holds no valid axis edge' }
                            end
                            next
                        end

                        code = self.Na__ComponentEditorTools__ExtractCode(dname)
                        code = self.Na__ComponentEditorTools__ExtractCode(ename) if code.empty?
                        child_xf = xf * ent.transformation
                        child_a  = child_xf.to_a
                        child_det = child_a[0] * (child_a[5] * child_a[10] - child_a[6] * child_a[9]) -
                                    child_a[1] * (child_a[4] * child_a[10] - child_a[6] * child_a[8]) +
                                    child_a[2] * (child_a[4] * child_a[9]  - child_a[5] * child_a[8])

                        if !code.empty? && ent.is_a?(Sketchup::ComponentInstance)
                            _, c_warn = self.Na__ComponentEditorTools__ResolveDefinitionOrigin(ent.definition)
                            coded_parts << {
                                'vale_id'           => code,
                                'instance_name'     => ename,
                                'definition_name'   => dname,
                                'has_origin_marker' => c_warn.empty?,
                                'mirrored'          => child_det < 0.0
                            }
                            mirrored_parts << lbl if child_det < 0.0
                            audit_walk.call(ent.definition.entities, depth + 1, child_xf)
                        else
                            uncoded_groups << { 'name' => lbl.empty? ? '(unnamed)' : lbl, 'depth' => depth, 'kind' => ent.is_a?(Sketchup::Group) ? 'Group' : 'ComponentInstance' }
                            sub_e = ent.is_a?(Sketchup::Group) ? ent.entities : ent.definition.entities
                            audit_walk.call(sub_e, depth + 1, child_xf)
                        end
                    elsif ent.is_a?(Sketchup::Face)
                        if ent.material
                            face_mats[ent.material.name.to_s] += 1
                        else
                            unpainted_faces += 1
                        end
                    elsif ent.is_a?(Sketchup::Edge)
                        next if ent.soft? || ent.hidden?
                        if ent.material
                            edge_mats[ent.material.name.to_s] += 1
                        else
                            unpainted_edges += 1
                        end
                    end
                end
            end

            audit_walk.call(definition.entities, 1, Geom::Transformation.new)
            non_ssot_mats = face_mats.keys.reject { |m| m.start_with?('MAT') }
            non_ssot_edge = edge_mats.keys.reject { |m| m.start_with?('MTE') }

            issues = []
            issues << "Root container '#{raw_name}' has no NN_NNNN Vale__Id prefix." if vale_id.empty?
            issues << "Root container has no #{NA_ORIGIN_MARKER_NAME} helper group (will fall back to bbox min)." unless has_origin_marker
            issues << "#{unpainted_faces} face(s) have nil material (will fall back to MAT310 Vale White)." if unpainted_faces > 0
            issues << "#{unpainted_edges} displayed hard edge(s) have nil material (will fall back to MTE102 SoftBlack)." if unpainted_edges > 0
            issues << "Non-DataLib face material name(s): #{non_ssot_mats.join(', ')}" unless non_ssot_mats.empty?
            issues << "Non-DataLib edge material name(s): #{non_ssot_edge.join(', ')}" unless non_ssot_edge.empty?

            {
                'ok'                => true,
                'ready_for_export'  => vale_id != '' && non_ssot_mats.empty?,
                'target_name'       => raw_name,
                'detected_vale_id'  => vale_id,
                'has_origin_marker' => has_origin_marker,
                'coded_part_count'  => coded_parts.length,
                'unique_part_codes' => coded_parts.map { |p| p['vale_id'] }.uniq.sort,
                'coded_parts'       => coded_parts,
                'uncoded_containers'=> uncoded_groups,
                'mirrored_instances'=> mirrored_parts,
                'rot_hinge_markers' => rot_markers,
                'face_materials'    => face_mats,
                'edge_materials'    => edge_mats,
                'unpainted_faces'   => unpainted_faces,
                'unpainted_edges'   => unpainted_edges,
                'issues'            => issues
            }
        end
        # ------------------------------------------------------------


        # FUNCTION | Export Single Component or Product to Object Library 2.1
        # ------------------------------------------------------------
        def self.Na__ComponentEditorTools__ExportDetailAsset(params = {})
            args       = self.Na__ComponentEditorTools__StringKeys(params)
            model      = Sketchup.active_model
            raise Na__McpOperationsError.new('context_error', 'No active SketchUp model.') unless model

            lib_root   = self.Na__ComponentEditorTools__ResolveLibraryRoot(args['library_root'])
            target_ent = self.Na__ComponentEditorTools__ResolveEntityOrDefinition(model, args)
            definition = target_ent.is_a?(Sketchup::ComponentDefinition) ? target_ent : target_ent.definition

            raw_name   = self.Na__ComponentEditorTools__EntityLabel(target_ent, definition)
            vale_id    = (args['vale_id'] || self.Na__ComponentEditorTools__ExtractCode(raw_name)).to_s.strip
            if vale_id.empty?
                raise Na__McpOperationsError.new('invalid_params',
                                                 "No Vale__Id found on '#{raw_name}'.",
                                                 'Pass vale_id (for example 20_1001) or prefix the component name with NN_NNNN__.')
            end

            tier       = (args['tier'] || (vale_id.start_with?('30_', 'PRD-') ? 'product' : 'component')).to_s.downcase
            tier       = 'component' unless %w[component product].include?(tier)
            slug       = (args['slug'] || self.Na__ComponentEditorTools__ExtractSlug(raw_name, vale_id)).to_s
            title      = (args['name'] || self.Na__ComponentEditorTools__HumanizeSlug(slug)).to_s
            series_dir = (args['series_folder'] || self.Na__ComponentEditorTools__DefaultSeriesFolder(vale_id, tier)).to_s

            tier_folder = tier == 'product' ? '03__Products' : '02__Components'
            suffix      = tier == 'product' ? 'ProductData__.json' : 'ComponentData__.json'
            folder_name = "#{vale_id}__#{slug}"
            file_name   = "#{folder_name}__#{suffix}"
            record_dir  = File.join(lib_root, tier_folder, series_dir, folder_name)
            json_path   = File.join(record_dir, file_name)
            cad_rel     = "ServerData__SourceCadFiles/#{folder_name}__.skp"
            cad_abs     = File.join(record_dir, cad_rel)

            origin_pt, warnings = self.Na__ComponentEditorTools__ResolveDefinitionOrigin(definition)
            geom_block, bounds_min, bounds_max, default_mat, default_edge = self.Na__ComponentEditorTools__ExtractGeometry3d(definition, origin_pt)
            views_2d = self.Na__ComponentEditorTools__ExtractViews2d(definition, origin_pt)

            width_mm  = ((bounds_max[0] - bounds_min[0])).round(2)
            depth_mm  = ((bounds_max[1] - bounds_min[1])).round(2)
            height_mm = ((bounds_max[2] - bounds_min[2])).round(2)
            today     = self.Na__ComponentEditorTools__TodayUk

            existing_doc = self.Na__ComponentEditorTools__ReadJsonSafe(json_path)
            is_sub_part  = if args.key?('is_sub_part')
                               !!args['is_sub_part']
                           else
                               !!(existing_doc && existing_doc.dig('DetailAsset__Record__Identity', 'Identity__IsSubPart'))
                           end

            cls_def    = self.Na__ComponentEditorTools__DefaultClassification(vale_id, tier)
            shelf_val  = self.Na__ComponentEditorTools__NormaliseShelf(args['shelf'] || cls_def['shelf'])

            identity_block = {
                'Identity__ValeId'       => vale_id,
                'Identity__Tier'         => tier,
                'Identity__Name'         => title,
                'Identity__Slug'         => slug,
                'Identity__Shelf'        => shelf_val,
                'Identity__Collection'   => (args['collection'] || cls_def['collection']).to_s,
                'Identity__Range'        => (args['range'] || cls_def['range']).to_s,
                'Identity__Status'       => (args['status'] || 'Under Review').to_s,
                'Identity__ApprovedBy'   => (args['approved_by'] || 'USR00000001').to_s,
                'Identity__ApprovedOn'   => today,
                'Identity__ThumbnailUrl' => args['thumbnail_url']
            }
            identity_block['Identity__Keywords']  = Array(args['keywords']) if args['keywords']
            identity_block['Identity__IsSubPart'] = true if is_sub_part

            doc = {
                'DetailAsset__Record__Schema' => 'ObjectLibrary__Schema__UnifiedAsset__0.0.2',
                'DetailAsset__Record__Meta' => {
                    'Meta__FileName'      => file_name,
                    'Meta__SchemaVersion' => 1,
                    'Meta__Version'       => (args['version'] || '0.0.1').to_s,
                    'Meta__Created'       => today,
                    'Meta__Author'        => (args['author'] || 'Adam Noble - Noble Architecture').to_s
                },
                'DetailAsset__Record__Identity' => identity_block,
                'DetailAsset__Record__Specification' => {
                    'Spec__Summary'          => (args['summary'] || "#{title} exported from SketchUp 2027.").to_s,
                    'Spec__GeometryNote'     => (args['geometry_note'] || 'Authored in SketchUp 2027 and exported via Na__ComponentEditorTools.').to_s,
                    'Spec__ResourceIds'      => Array(args['resource_ids'] || []),
                    'Spec__DefaultFaceMat'   => (args['default_face_mat'] || default_mat).to_s,
                    'Spec__DefaultEdgeMat'   => (args['default_edge_mat'] || default_edge).to_s,
                    'Spec__WidthMm'          => width_mm,
                    'Spec__DepthMm'          => depth_mm,
                    'Spec__HeightMm'         => height_mm,
                    'Spec__Parameters'       => Array(args['parameters'] || []),
                    'Spec__SectionProfileMm' => "#{depth_mm.round} x #{height_mm.round}"
                },
                'DetailAsset__Record__OriginAndBounds' => {
                    'Origin__MarkerName' => NA_ORIGIN_MARKER_NAME,
                    'Origin__Frame'      => 'SketchUpMm_ZUp',
                    'Bounds__MinMm'      => bounds_min,
                    'Bounds__MaxMm'      => bounds_max
                },
                'DetailAsset__Record__Views2d'    => views_2d,
                'DetailAsset__Record__Geometry3d' => geom_block,
                'DetailAsset__Record__SourceFiles' => {
                    'Source__FolderNote'   => 'ServerData__SourceCadFiles is 404-shielded from direct public URLs and Client Share Links; downloadable by signed-in Employees via API X-Accel-Redirect.',
                    'Source__SketchUpFile' => cad_rel,
                    'Source__Cad2dFile'    => "ServerData__SourceCadFiles/#{folder_name}__.dxf"
                }
            }

            self.Na__ComponentEditorTools__EnsureDir(File.dirname(cad_abs))
            File.write(self.Na__ComponentEditorTools__IoPath(json_path), self.Na__ComponentEditorTools__FormatHouseJson(doc) + "\n", mode: 'w:UTF-8')

            skp_saved = false
            if args.fetch('save_skp', true) && definition.respond_to?(:save_as) && !definition.group?
                skp_saved = self.Na__ComponentEditorTools__SaveSkpSafe(definition, cad_abs)
            end

            rel_record_path = "#{tier_folder}/#{series_dir}/#{folder_name}/#{file_name}"
            has_skp         = skp_saved || self.Na__ComponentEditorTools__DirHasExt?(File.dirname(cad_abs), %w[.skp], [folder_name])
            has_cad         = self.Na__ComponentEditorTools__DirHasExt?(File.dirname(cad_abs), %w[.dxf .dwg], [folder_name])
            thumb_rel       = args['thumbnail_url'] || self.Na__ComponentEditorTools__DetectThumbnailRel(record_dir, lib_root, vale_id)

            self.Na__ComponentEditorTools__UpsertMasterIndex(lib_root, {
                'Item__ValeId'       => vale_id,
                'Item__Tier'         => tier,
                'Item__Name'         => title,
                'Item__Subtitle'     => doc['DetailAsset__Record__Specification']['Spec__Summary'],
                'Item__Shelf'        => doc['DetailAsset__Record__Identity']['Identity__Shelf'],
                'Item__Collection'   => doc['DetailAsset__Record__Identity']['Identity__Collection'],
                'Item__Range'        => doc['DetailAsset__Record__Identity']['Identity__Range'],
                'Item__Status'       => doc['DetailAsset__Record__Identity']['Identity__Status'],
                'Item__ApprovedOn'   => today,
                'Item__DataPath'     => rel_record_path,
                'Item__ThumbnailUrl' => thumb_rel,
                'Item__SizeMm'       => [width_mm, depth_mm, height_mm],
                'Item__ResourceIds'  => Array(doc['DetailAsset__Record__Specification']['Spec__ResourceIds'] || []),
                'Item__PartCount'    => 1,
                'Item__JointCount'   => 0,
                'Item__IsSubPart'    => is_sub_part,
                'Item__HasSkpSource' => has_skp,
                'Item__HasCadSource' => has_cad,
                'Item__Keywords'     => Array(args['keywords'] || [vale_id.downcase, slug.downcase])
            })

            {
                'ok'          => true,
                'vale_id'     => vale_id,
                'tier'        => tier,
                'json_path'   => json_path,
                'record_path' => rel_record_path,
                'skp_saved'   => skp_saved,
                'skp_path'    => skp_saved ? cad_abs : nil,
                'face_count'  => geom_block['Geometry__Faces'].length,
                'edge_count'  => geom_block['Geometry__Edges'].length,
                'warnings'    => warnings
            }
        end
        # ------------------------------------------------------------


        # FUNCTION | Export 2D Cross-Section Profile (Flat Z=0 or +Z Stub) to 06__Profiles
        # ------------------------------------------------------------
        def self.Na__ComponentEditorTools__ExportDetailProfile(params = {})
            args       = self.Na__ComponentEditorTools__StringKeys(params)
            model      = Sketchup.active_model
            raise Na__McpOperationsError.new('context_error', 'No active SketchUp model.') unless model

            lib_root   = self.Na__ComponentEditorTools__ResolveLibraryRoot(args['library_root'])
            target_ent = self.Na__ComponentEditorTools__ResolveEntityOrDefinition(model, args)
            definition = target_ent.is_a?(Sketchup::ComponentDefinition) ? target_ent : target_ent.definition

            raw_name   = self.Na__ComponentEditorTools__EntityLabel(target_ent, definition)
            vale_id    = (args['vale_id'] || self.Na__ComponentEditorTools__ExtractCode(raw_name)).to_s.strip
            if vale_id.empty?
                raise Na__McpOperationsError.new('invalid_params',
                                                 "No Profile Vale__Id found on '#{raw_name}'.",
                                                 'Pass vale_id (for example 44_2001 or 45_2011) or prefix the profile container with NN_NNNN__.')
            end

            tier       = 'profile'
            slug       = (args['slug'] || self.Na__ComponentEditorTools__ExtractSlug(raw_name, vale_id)).to_s
            title      = (args['name'] || self.Na__ComponentEditorTools__HumanizeSlug(slug)).to_s
            series_dir = (args['series_folder'] || self.Na__ComponentEditorTools__DefaultSeriesFolder(vale_id, tier)).to_s

            folder_name = "#{vale_id}__#{slug}"
            file_name   = "#{folder_name}__ProfileData__.json"
            record_dir  = File.join(lib_root, '06__Profiles', series_dir, folder_name)
            json_path   = File.join(record_dir, file_name)
            cad_rel     = "ServerData__SourceCadFiles/#{folder_name}__.skp"
            cad_abs     = File.join(record_dir, cad_rel)

            origin_pt, warnings = self.Na__ComponentEditorTools__ResolveDefinitionOrigin(definition)
            profile_2d, lantern_plan_top, default_mat, default_edge, prof_warns = self.Na__ComponentEditorTools__ExtractProfile2d(definition, origin_pt, args)
            warnings.concat(prof_warns)

            stub_len_mm = (args['reference_stub_mm'] || profile_2d['Profile__ReferenceStubLengthMm'] || 300.0).to_f
            stub_len_mm = 300.0 if stub_len_mm < 1.0
            profile_2d['Profile__ReferenceStubLengthMm'] = stub_len_mm.round(2)

            temp_doc_for_stub = {
                'DetailAsset__Record__Specification' => {
                    'Spec__DefaultFaceMat' => (args['default_face_mat'] || default_mat).to_s,
                    'Spec__DefaultEdgeMat' => (args['default_edge_mat'] || default_edge).to_s
                },
                'DetailAsset__Record__Profile2d' => profile_2d
            }
            geom_block = self.Na__ComponentEditorTools__BuildGeometry3dFromProfileSweep(
                temp_doc_for_stub,
                {
                    'Sweep__StartSuMm'         => [0.0, 0.0, 0.0],
                    'Sweep__EndSuMm'           => [0.0, 0.0, stub_len_mm],
                    'Sweep__UpSuVector'        => [0.0, 1.0, 0.0],
                    'Sweep__ShowStartCapEdges' => true,
                    'Sweep__ShowEndCapEdges'   => true
                }
            )

            p_bounds  = profile_2d['Profile__BoundsMm'] || {}
            min_xy    = Array(p_bounds['MinMm'] || [0.0, 0.0])
            max_xy    = Array(p_bounds['MaxMm'] || [0.0, 0.0])
            width_mm  = (p_bounds['WidthAcrossMm']  || (max_xy[0].to_f - min_xy[0].to_f)).to_f.round(2)
            depth_mm  = (p_bounds['DepthOutwardMm'] || (max_xy[1].to_f - min_xy[1].to_f)).to_f.round(2)
            height_mm = stub_len_mm.round(2)
            bounds_min = [min_xy[0].to_f.round(3), min_xy[1].to_f.round(3), 0.0]
            bounds_max = [max_xy[0].to_f.round(3), max_xy[1].to_f.round(3), height_mm]

            top_segs   = Array(profile_2d['Profile__PerimeterEdges']).reject { |pe| pe['Edge__IsHidden'] }.map { |pe| [pe['Edge__StartMm'], pe['Edge__EndMm']] }
            front_segs = []
            right_segs = []
            Array(geom_block['Geometry__Edges']).each do |ed|
                next unless ed['Edge__IsDisplayed']
                s3 = ed['Edge__StartMm']
                e3 = ed['Edge__EndMm']
                front_segs << [[s3[0].round(2), s3[2].round(2)], [e3[0].round(2), e3[2].round(2)]] unless (s3[0] - e3[0]).abs < 1.0e-4 && (s3[2] - e3[2]).abs < 1.0e-4
                right_segs << [[s3[1].round(2), s3[2].round(2)], [e3[1].round(2), e3[2].round(2)]] unless (s3[1] - e3[1]).abs < 1.0e-4 && (s3[2] - e3[2]).abs < 1.0e-4
            end
            views_2d = {
                'Views2d__FrontElevation' => self.Na__ComponentEditorTools__BuildView2dEntry('Front Elevation', 'Screen X = +X, Screen Y = +Z', front_segs),
                'Views2d__RightElevation' => self.Na__ComponentEditorTools__BuildView2dEntry('Right Elevation', 'Screen X = +Y, Screen Y = +Z', right_segs),
                'Views2d__TopPlan'        => self.Na__ComponentEditorTools__BuildView2dEntry('Top Plan (1:1 Section)', 'Screen X = +X (Across), Screen Y = +Y (Outward)', top_segs)
            }

            today        = self.Na__ComponentEditorTools__TodayUk
            existing_doc = self.Na__ComponentEditorTools__ReadJsonSafe(json_path)
            is_sub_part  = if args.key?('is_sub_part')
                               !!args['is_sub_part']
                           else
                               !!(existing_doc && existing_doc.dig('DetailAsset__Record__Identity', 'Identity__IsSubPart'))
                           end

            cls_def   = self.Na__ComponentEditorTools__DefaultClassification(vale_id, tier)
            shelf_val = self.Na__ComponentEditorTools__NormaliseShelf(args['shelf'] || cls_def['shelf'])
            summary_txt = (args['summary'] || "#{title} 2D cross-section profile anchored to 00__OriginPoint (03 - Datum).").to_s

            identity_block = {
                'Identity__ValeId'       => vale_id,
                'Identity__Tier'         => tier,
                'Identity__Name'         => title,
                'Identity__Slug'         => slug,
                'Identity__Summary'      => summary_txt,
                'Identity__Shelf'        => shelf_val,
                'Identity__Collection'   => (args['collection'] || cls_def['collection']).to_s,
                'Identity__Range'        => (args['range'] || cls_def['range']).to_s,
                'Identity__Status'       => (args['status'] || 'Under Review').to_s,
                'Identity__Version'      => (args['version'] || '1.0.0').to_s,
                'Identity__ApprovedBy'   => (args['approved_by'] || 'USR00000001').to_s,
                'Identity__ApprovedOn'   => today,
                'Identity__ThumbnailUrl' => args['thumbnail_url']
            }
            identity_block['Identity__Keywords']  = Array(args['keywords']) if args['keywords']
            identity_block['Identity__IsSubPart'] = true if is_sub_part

            doc = {
                'DetailAsset__Record__Schema' => 'ObjectLibrary__Schema__UnifiedAsset__0.0.2',
                'DetailAsset__Record__Meta' => {
                    'Meta__FileName'      => file_name,
                    'Meta__SchemaVersion' => 2,
                    'Meta__Version'       => (args['version'] || '1.0.0').to_s,
                    'Meta__Created'       => today,
                    'Meta__Author'        => (args['author'] || 'Adam Noble - Noble Architecture').to_s
                },
                'DetailAsset__Record__Identity' => identity_block,
                'DetailAsset__Record__Specification' => {
                    'Spec__Summary'          => summary_txt,
                    'Spec__GeometryNote'     => (args['geometry_note'] || '2D cross-section profile anchored to 03 - Datum with deterministic 300 mm +Z reference extrusion.').to_s,
                    'Spec__ResourceIds'      => Array(args['resource_ids'] || []),
                    'Spec__DefaultFaceMat'   => (args['default_face_mat'] || default_mat).to_s,
                    'Spec__DefaultEdgeMat'   => (args['default_edge_mat'] || default_edge).to_s,
                    'Spec__WidthMm'          => width_mm,
                    'Spec__DepthMm'          => depth_mm,
                    'Spec__HeightMm'         => height_mm,
                    'Spec__Parameters'       => Array(args['parameters'] || []),
                    'Spec__SectionProfileMm' => "#{width_mm.round(1)} x #{depth_mm.round(1)}"
                },
                'DetailAsset__Record__OriginAndBounds' => {
                    'Origin__MarkerName' => NA_ORIGIN_MARKER_NAME,
                    'Origin__Frame'      => 'SketchUpMm_ZUp',
                    'Bounds__MinMm'      => bounds_min,
                    'Bounds__MaxMm'      => bounds_max
                },
                'DetailAsset__Record__Profile2d'  => profile_2d,
                'DetailAsset__Record__Views2d'    => views_2d,
                'DetailAsset__Record__Geometry3d' => geom_block,
                'Na__Asset__Plan2D__Top'          => lantern_plan_top,
                'DetailAsset__Record__SourceFiles' => {
                    'Source__FolderNote'   => 'ServerData__SourceCadFiles is 404-shielded from direct public URLs and Client Share Links; downloadable by signed-in Employees via API X-Accel-Redirect.',
                    'Source__SketchUpFile' => cad_rel,
                    'Source__Cad2dFile'    => "ServerData__SourceCadFiles/#{folder_name}__.dxf"
                }
            }

            self.Na__ComponentEditorTools__EnsureDir(File.dirname(cad_abs))
            File.write(self.Na__ComponentEditorTools__IoPath(json_path), self.Na__ComponentEditorTools__FormatHouseJson(doc) + "\n", mode: 'w:UTF-8')

            skp_saved = false
            if args.fetch('save_skp', true) && definition.respond_to?(:save_as) && !definition.group?
                skp_saved = self.Na__ComponentEditorTools__SaveSkpSafe(definition, cad_abs)
            end

            rel_record_path = "06__Profiles/#{series_dir}/#{folder_name}/#{file_name}"
            has_skp         = skp_saved || self.Na__ComponentEditorTools__DirHasExt?(File.dirname(cad_abs), %w[.skp], [folder_name])
            has_cad         = self.Na__ComponentEditorTools__DirHasExt?(File.dirname(cad_abs), %w[.dxf .dwg], [folder_name])
            thumb_rel       = args['thumbnail_url'] || self.Na__ComponentEditorTools__DetectThumbnailRel(record_dir, lib_root, vale_id)

            self.Na__ComponentEditorTools__UpsertMasterIndex(lib_root, {
                'Item__ValeId'       => vale_id,
                'Item__Tier'         => tier,
                'Item__Name'         => title,
                'Item__Subtitle'     => summary_txt,
                'Item__Shelf'        => shelf_val,
                'Item__Collection'   => identity_block['Identity__Collection'],
                'Item__Range'        => identity_block['Identity__Range'],
                'Item__Status'       => identity_block['Identity__Status'],
                'Item__ApprovedOn'   => today,
                'Item__DataPath'     => rel_record_path,
                'Item__ThumbnailUrl' => thumb_rel,
                'Item__SizeMm'       => [width_mm, depth_mm, height_mm],
                'Item__ResourceIds'  => Array(doc['DetailAsset__Record__Specification']['Spec__ResourceIds'] || []),
                'Item__PartCount'    => 1,
                'Item__JointCount'   => 0,
                'Item__IsSubPart'    => is_sub_part,
                'Item__HasSkpSource' => has_skp,
                'Item__HasCadSource' => has_cad,
                'Item__Keywords'     => Array(args['keywords'] || [vale_id.downcase, slug.downcase, 'profile'])
            })

            {
                'ok'           => true,
                'vale_id'      => vale_id,
                'tier'         => tier,
                'json_path'    => json_path,
                'record_path'  => rel_record_path,
                'skp_saved'    => skp_saved,
                'skp_path'     => skp_saved ? cad_abs : nil,
                'region_count' => profile_2d['Profile__Regions'].length,
                'edge_count'   => profile_2d['Profile__PerimeterEdges'].length,
                'warnings'     => warnings
            }
        end
        # ------------------------------------------------------------


        # FUNCTION | Export Nested SketchUp Assembly to Object Library 2.1
        # ------------------------------------------------------------
        def self.Na__ComponentEditorTools__ExportDetailAssembly(params = {})
            args       = self.Na__ComponentEditorTools__StringKeys(params)
            model      = Sketchup.active_model
            raise Na__McpOperationsError.new('context_error', 'No active SketchUp model.') unless model

            lib_root   = self.Na__ComponentEditorTools__ResolveLibraryRoot(args['library_root'])
            target_ent = self.Na__ComponentEditorTools__ResolveEntityOrDefinition(model, args)
            definition = target_ent.is_a?(Sketchup::ComponentDefinition) ? target_ent : target_ent.definition

            raw_name   = self.Na__ComponentEditorTools__EntityLabel(target_ent, definition)
            vale_id    = (args['vale_id'] || self.Na__ComponentEditorTools__ExtractCode(raw_name)).to_s.strip
            if vale_id.empty?
                raise Na__McpOperationsError.new('invalid_params',
                                                 "No Assembly Vale__Id found on '#{raw_name}'.",
                                                 'Pass vale_id (for example 21_1001) or prefix the assembly container with NN_NNNN__.')
            end

            slug       = (args['slug'] || self.Na__ComponentEditorTools__ExtractSlug(raw_name, vale_id)).to_s
            title      = (args['name'] || self.Na__ComponentEditorTools__HumanizeSlug(slug)).to_s
            series_dir = (args['series_folder'] || self.Na__ComponentEditorTools__DefaultSeriesFolder(vale_id, 'assembly')).to_s
            folder_name = "#{vale_id}__#{slug}"
            file_name   = "#{folder_name}__AssemblyData__.json"
            record_dir  = File.join(lib_root, '04__Assemblies', series_dir, folder_name)
            json_path   = File.join(record_dir, file_name)
            cad_rel     = "ServerData__SourceCadFiles/#{folder_name}__.skp"
            cad_abs     = File.join(record_dir, cad_rel)

            origin_pt, warnings = self.Na__ComponentEditorTools__ResolveDefinitionOrigin(definition)
            asm_centre_mm = self.Na__ComponentEditorTools__BoundsCentreMm(definition.bounds, origin_pt)

            nodes         = []
            joints        = []
            exported_defs = {}
            uid_counts    = Hash.new(0)

            self.Na__ComponentEditorTools__WalkAssemblyChildren(
                definition.entities,
                nil,
                origin_pt,
                asm_centre_mm,
                lib_root,
                args,
                nodes,
                joints,
                exported_defs,
                uid_counts,
                warnings
            )

            today        = self.Na__ComponentEditorTools__TodayUk
            existing_doc = self.Na__ComponentEditorTools__ReadJsonSafe(json_path)
            cfg_blk      = if args['configurator'].is_a?(Hash)
                               args['configurator']
                           elsif existing_doc && existing_doc['DetailAssembly__Record__Configurator'].is_a?(Hash)
                               existing_doc['DetailAssembly__Record__Configurator']
                           end

            cls_def   = self.Na__ComponentEditorTools__DefaultClassification(vale_id, 'assembly')
            shelf_val = self.Na__ComponentEditorTools__NormaliseShelf(args['shelf'] || cls_def['shelf'])
            mechs     = if args['mechanisms'].is_a?(Array)
                            args['mechanisms']
                        elsif existing_doc && existing_doc.dig('DetailAssembly__Record__Kinematics', 'Kinematics__Mechanisms').is_a?(Array)
                            existing_doc.dig('DetailAssembly__Record__Kinematics', 'Kinematics__Mechanisms')
                        end

            kin_block = {
                'Kinematics__HoverPromptsEnabled' => true,
                'Kinematics__ExplodeEnabled'      => true,
                'Kinematics__ExplodeLabel'        => (args['explode_label'] || 'Explode Detail Assembly').to_s,
                'Kinematics__Joints'              => joints
            }
            kin_block['Kinematics__Mechanisms'] = mechs if mechs

            doc = {
                'DetailAssembly__Record__Schema' => 'ObjectLibrary__Schema__AssemblyDetail__0.0.2',
                'DetailAssembly__Record__Meta' => {
                    'Meta__FileName'      => file_name,
                    'Meta__SchemaVersion' => 2,
                    'Meta__Version'       => (args['version'] || '0.0.1').to_s,
                    'Meta__Created'       => today,
                    'Meta__Author'        => (args['author'] || 'Adam Noble - Noble Architecture').to_s
                },
                'DetailAssembly__Record__Identity' => {
                    'Identity__ValeId'       => vale_id,
                    'Identity__Tier'         => 'assembly',
                    'Identity__Name'         => title,
                    'Identity__Subtitle'     => (args['subtitle'] || "#{title} authored in SketchUp 2027.").to_s,
                    'Identity__Shelf'        => shelf_val,
                    'Identity__Collection'   => (args['collection'] || cls_def['collection']).to_s,
                    'Identity__Range'        => (args['range'] || cls_def['range']).to_s,
                    'Identity__Departments'  => Array(args['departments'] || %w[Concept Technical Production Sales]),
                    'Identity__Status'       => (args['status'] || 'Under Review').to_s,
                    'Identity__ApprovedBy'   => (args['approved_by'] || 'USR00000001').to_s,
                    'Identity__ApprovedOn'   => today,
                    'Identity__Keywords'     => Array(args['keywords'] || [vale_id.downcase, slug.downcase, 'detail']),
                    'Identity__ThumbnailUrl' => args['thumbnail_url']
                },
                'DetailAssembly__Record__Nodes'      => nodes,
                'DetailAssembly__Record__Kinematics' => kin_block,
                'DetailAssembly__Record__Callouts'   => Array(args['callouts'] || []),
                'DetailAssembly__Record__Scenes'     => Array(args['scenes'] || []),
                'DetailAssembly__Record__SourceFiles' => {
                    'Source__SketchUpFile' => cad_rel,
                    'Source__Cad2dFile'    => "ServerData__SourceCadFiles/#{folder_name}__.dxf"
                }
            }
            doc['DetailAssembly__Record__Configurator'] = cfg_blk if cfg_blk

            self.Na__ComponentEditorTools__EnsureDir(File.dirname(cad_abs))
            File.write(self.Na__ComponentEditorTools__IoPath(json_path), self.Na__ComponentEditorTools__FormatHouseJson(doc) + "\n", mode: 'w:UTF-8')

            skp_saved = false
            if args.fetch('save_skp', true) && definition.respond_to?(:save_as) && !definition.group?
                skp_saved = self.Na__ComponentEditorTools__SaveSkpSafe(definition, cad_abs)
            end

            rel_record_path = "04__Assemblies/#{series_dir}/#{folder_name}/#{file_name}"
            part_nodes      = nodes.select { |n| n.is_a?(Hash) && !n['Node__RefValeId'].to_s.strip.empty? }
            cfg_refs        = if cfg_blk
                                  (%w[Configurator__VerticalBarRefId Configurator__HorizontalBarRefId].map { |k| cfg_blk[k].to_s.strip } +
                                   Array(cfg_blk['Configurator__ExtraAssetRefs']).map { |r| r.to_s.strip }).reject(&:empty?)
                              else
                                  []
                              end
            unique_refs     = (part_nodes.map { |n| n['Node__RefValeId'].to_s.strip } + cfg_refs).uniq.sort
            part_count      = part_nodes.sum { |n| (n['Node__Quantity'] || 1).to_i }
            has_skp         = skp_saved || self.Na__ComponentEditorTools__DirHasExt?(File.dirname(cad_abs), %w[.skp], [folder_name])
            has_cad         = self.Na__ComponentEditorTools__DirHasExt?(File.dirname(cad_abs), %w[.dxf .dwg], [folder_name])
            thumb_rel       = args['thumbnail_url'] || self.Na__ComponentEditorTools__DetectThumbnailRel(record_dir, lib_root, vale_id)

            self.Na__ComponentEditorTools__UpsertMasterIndex(lib_root, {
                'Item__ValeId'          => vale_id,
                'Item__Tier'            => 'assembly',
                'Item__Name'            => title,
                'Item__Subtitle'        => doc['DetailAssembly__Record__Identity']['Identity__Subtitle'],
                'Item__Shelf'           => doc['DetailAssembly__Record__Identity']['Identity__Shelf'],
                'Item__Collection'      => doc['DetailAssembly__Record__Identity']['Identity__Collection'],
                'Item__Range'           => doc['DetailAssembly__Record__Identity']['Identity__Range'],
                'Item__Departments'     => Array(doc['DetailAssembly__Record__Identity']['Identity__Departments'] || []),
                'Item__Status'          => doc['DetailAssembly__Record__Identity']['Identity__Status'],
                'Item__ApprovedOn'      => today,
                'Item__DataPath'        => rel_record_path,
                'Item__ThumbnailUrl'    => thumb_rel,
                'Item__PartCount'       => part_count,
                'Item__UniqueRefs'      => unique_refs,
                'Item__JointCount'      => joints.length,
                'Item__HasExplode'      => !!doc.dig('DetailAssembly__Record__Kinematics', 'Kinematics__ExplodeEnabled'),
                'Item__HasConfigurator' => !!(cfg_blk && cfg_blk['Configurator__Enabled']),
                'Item__HasSkpSource'    => has_skp,
                'Item__HasCadSource'    => has_cad,
                'Item__Keywords'        => doc['DetailAssembly__Record__Identity']['Identity__Keywords']
            })

            {
                'ok'             => true,
                'vale_id'        => vale_id,
                'json_path'      => json_path,
                'record_path'    => rel_record_path,
                'node_count'     => nodes.length,
                'joint_count'    => joints.length,
                'exported_parts' => exported_defs.keys,
                'skp_saved'      => skp_saved,
                'warnings'       => warnings
            }
        end
        # ------------------------------------------------------------


        # FUNCTION | Reconstruct Detail Asset or Assembly Into SketchUp (Two-Way Parity)
        # ------------------------------------------------------------
        def self.Na__ComponentEditorTools__ImportDetailToSketchUp(params = {})
            args     = self.Na__ComponentEditorTools__StringKeys(params)
            model    = Sketchup.active_model
            raise Na__McpOperationsError.new('context_error', 'No active SketchUp model.') unless model

            lib_root = self.Na__ComponentEditorTools__ResolveLibraryRoot(args['library_root'])
            vale_id  = (args['vale_id'] || '').to_s.strip
            rec_path = args['json_path'] ? args['json_path'].to_s : self.Na__ComponentEditorTools__FindRecordPath(lib_root, vale_id)

            unless rec_path && File.file?(self.Na__ComponentEditorTools__IoPath(rec_path))
                raise Na__McpOperationsError.new('not_found',
                                                 "Detail Library record not found for '#{vale_id.empty? ? rec_path : vale_id}'.",
                                                 'Pass vale_id (such as 21_1001 or 20_1001) or an existing json_path.')
            end

            doc         = JSON.parse(File.read(self.Na__ComponentEditorTools__IoPath(rec_path), encoding: 'UTF-8'))
            is_assembly = doc.key?('DetailAssembly__Record__Nodes')
            palette     = self.Na__ComponentEditorTools__LoadDataLibColours

            # Pre-load all child part documents BEFORE opening the SketchUp operation (Trap 13)
            part_docs = {}
            if is_assembly
                Array(doc['DetailAssembly__Record__Nodes']).each do |node|
                    ref_id = node['Node__RefValeId'].to_s.strip
                    next if ref_id.empty? || part_docs.key?(ref_id)
                    part_file = self.Na__ComponentEditorTools__FindRecordPath(lib_root, ref_id)
                    if part_file && File.file?(self.Na__ComponentEditorTools__IoPath(part_file))
                        part_docs[ref_id] = { :path => part_file, :doc => JSON.parse(File.read(self.Na__ComponentEditorTools__IoPath(part_file), encoding: 'UTF-8')) }
                    end
                end
            end

            place_in_model  = args.fetch('place_in_model', true)
            save_source_skp = args.fetch('save_source_skp', false)
            origin_mm       = Array(args['origin_mm'] || [0.0, 0.0, 0.0]).map(&:to_f)
            op_started      = false
            built_def       = nil
            placed_inst     = nil
            rebuilt_parts   = []

            begin
                model.start_operation('Import Vale Detail Library Asset', true)
                op_started = true

                if is_assembly
                    discrete_refs = {}
                    Array(doc['DetailAssembly__Record__Nodes']).each do |node|
                        next if node['Node__Kind'].to_s == 'ProfileSweepInstance'
                        r_id = node['Node__RefValeId'].to_s.strip
                        discrete_refs[r_id] = true unless r_id.empty?
                    end
                    built_defs_by_id = {}
                    part_docs.each do |ref_id, entry|
                        if discrete_refs[ref_id]
                            built_defs_by_id[ref_id] = self.Na__ComponentEditorTools__BuildAssetDefinitionInModel(
                                model, entry[:doc], palette, args.fetch('rebuild_existing', false)
                            )
                        end
                        rebuilt_parts << ref_id
                    end
                    built_def = self.Na__ComponentEditorTools__BuildAssemblyDefinitionInModel(
                        model, doc, built_defs_by_id, palette, part_docs
                    )
                else
                    built_def = self.Na__ComponentEditorTools__BuildAssetDefinitionInModel(
                        model, doc, palette, args.fetch('rebuild_existing', true)
                    )
                    rebuilt_parts << (doc.dig('DetailAsset__Record__Identity', 'Identity__ValeId') || vale_id)
                end

                if place_in_model && built_def
                    pt = Geom::Point3d.new(
                        origin_mm[0] * NA_MM_TO_INCH,
                        origin_mm[1] * NA_MM_TO_INCH,
                        origin_mm[2] * NA_MM_TO_INCH
                    )
                    placed_inst = model.active_entities.add_instance(built_def, Geom::Transformation.translation(pt))
                    placed_inst.name = built_def.name
                end

                model.commit_operation
                op_started = false
            rescue StandardError => error
                model.abort_operation if op_started
                raise Na__McpOperationsError.new('operation_failed', "Import into SketchUp failed: #{error.class}: #{error.message}")
            end

            saved_skp_path = nil
            if save_source_skp && built_def && built_def.respond_to?(:save_as)
                src_block = doc['DetailAssembly__Record__SourceFiles'] || doc['DetailAsset__Record__SourceFiles'] || {}
                rel_skp   = src_block['Source__SketchUpFile'].to_s
                unless rel_skp.empty?
                    abs_skp = File.join(File.dirname(rec_path), rel_skp)
                    self.Na__ComponentEditorTools__EnsureDir(File.dirname(abs_skp))
                    saved_skp_path = abs_skp if self.Na__ComponentEditorTools__SaveSkpSafe(built_def, abs_skp)
                end
            end

            {
                'ok'              => true,
                'kind'            => is_assembly ? 'assembly' : 'asset',
                'definition_name' => built_def ? built_def.name : nil,
                'placed_id'       => (placed_inst && placed_inst.respond_to?(:entityID)) ? placed_inst.entityID : nil,
                'rebuilt_parts'   => rebuilt_parts,
                'saved_skp_path'  => saved_skp_path
            }
        end
        # ------------------------------------------------------------


        # FUNCTION | Direct Detail Library Placer (MAX_PATH Short Temp-Path .skp Staging + JSON Fallback)
        # ------------------------------------------------------------
        # Places one or many instances of a Detail Library asset/assembly into
        # SketchUp in ONE undo operation. When loading a .skp whose path may
        # exceed Windows MAX_PATH (260-330+ chars), reads via IoPath (\\?\) and
        # stages a short copy (<80 chars) under Dir.tmpdir/vvdl_<hex>/a.skp for
        # model.definitions.load, renames the definition to definition_name or
        # source stem (reusing any already-loaded matching definition), and
        # deletes the temp staging directory in ensure.
        # ------------------------------------------------------------
        def self.place_from_library(opts = {})
            self.Na__ComponentEditorTools__PlaceFromLibrary(opts)
        end


        def self.Na__ComponentEditorTools__PlaceFromLibrary(opts = {})
            args  = self.Na__ComponentEditorTools__StringKeys(opts)
            model = Sketchup.active_model
            raise Na__McpOperationsError.new('context_error', 'No active SketchUp model.') unless model

            vale_id = (args['vale_id'] || '').to_s.strip
            source  = (args['source'] || 'auto').to_s.strip.downcase
            unless %w[auto skp json].include?(source)
                raise Na__McpOperationsError.new('invalid_params', "Invalid source '#{source}'.", 'Use "auto", "skp", or "json".')
            end

            reuse_existing = args.fetch('reuse_existing', true) ? true : false
            raw_skp_path   = args['skp_path'].to_s.strip
            raw_json_path  = args['json_path'].to_s.strip
            raw_def_name   = args['definition_name'].to_s.strip

            # Validate & pre-compute all placement matrices BEFORE any disk I/O or undo transaction
            placements = self.Na__ComponentEditorTools__NormalizePlacements(args)
            parent_ctx = self.Na__ComponentEditorTools__ResolvePlacementParent(model, args['parent_id'])

            lib_root_cache = nil
            resolve_lib = lambda do
                lib_root_cache ||= self.Na__ComponentEditorTools__ResolveLibraryRoot(args['library_root'])
            end

            json_path = raw_json_path
            skp_path  = raw_skp_path

            # Resolve paths lazily from library_root + vale_id when not passed explicitly
            if skp_path.empty? && source != 'json' && !vale_id.empty?
                if json_path.empty?
                    begin
                        json_path = self.Na__ComponentEditorTools__FindRecordPath(resolve_lib.call, vale_id).to_s
                    rescue Na__McpOperationsError
                        json_path = ''
                    end
                end
                unless json_path.empty?
                    detected_skp = self.Na__ComponentEditorTools__FindSkpForRecord(json_path)
                    skp_path = detected_skp.to_s if detected_skp
                end
            end

            skp_exists = !skp_path.empty? && File.file?(self.Na__ComponentEditorTools__IoPath(skp_path))

            source_used = if source == 'skp'
                              unless skp_exists
                                  raise Na__McpOperationsError.new(
                                      'not_found',
                                      "Source .skp file not found for '#{vale_id.empty? ? skp_path : vale_id}'.",
                                      'Provide an existing skp_path or pass source: "auto" / "json" to rebuild from JSON.'
                                  )
                              end
                              'skp'
                          elsif source == 'json'
                              'json'
                          else
                              skp_exists ? 'skp' : 'json'
                          end

            # Pre-load JSON metadata/parts BEFORE opening the SketchUp operation (Trap 13)
            doc         = nil
            is_assembly = false
            part_docs   = {}
            palette     = {}
            display_skp = ''

            if source_used == 'skp'
                display_skp = self.Na__ComponentEditorTools__StripExtendedPrefix(skp_path)
                stem        = File.basename(display_skp, '.*')
                target_def_name = raw_def_name.empty? ? stem : raw_def_name
                vale_id = self.Na__ComponentEditorTools__ExtractCode(target_def_name) if vale_id.empty?
            else
                if json_path.empty? && !vale_id.empty?
                    json_path = self.Na__ComponentEditorTools__FindRecordPath(resolve_lib.call, vale_id).to_s
                end
                unless !json_path.empty? && File.file?(self.Na__ComponentEditorTools__IoPath(json_path))
                    raise Na__McpOperationsError.new(
                        'not_found',
                        "Detail Library record not found for '#{vale_id.empty? ? json_path : vale_id}'.",
                        'Pass a valid vale_id, skp_path, or json_path.'
                    )
                end
                doc         = JSON.parse(File.read(self.Na__ComponentEditorTools__IoPath(json_path), encoding: 'UTF-8'))
                is_assembly = doc.key?('DetailAssembly__Record__Nodes')
                palette     = self.Na__ComponentEditorTools__LoadDataLibColours
                if is_assembly
                    ident     = doc['DetailAssembly__Record__Identity'] || {}
                    vid       = ident['Identity__ValeId'].to_s
                    vale_id   = vid if vale_id.empty?
                    raw_title = ident['Identity__Name'].to_s.gsub(/[^A-Za-z0-9]+/, '')
                    default_name = "#{vid}__#{raw_title}__"
                else
                    ident = doc['DetailAsset__Record__Identity'] || {}
                    vid   = ident['Identity__ValeId'].to_s
                    vale_id = vid if vale_id.empty?
                    slug  = ident['Identity__Slug'].to_s
                    default_name = slug.empty? ? vid : "#{vid}__#{slug}__"
                end
                target_def_name = raw_def_name.empty? ? default_name : raw_def_name
            end

            existing_def = reuse_existing ? self.Na__ComponentEditorTools__FindExistingDefinition(model, target_def_name) : nil
            if existing_def && source_used == 'json' && existing_def.respond_to?(:entities) && existing_def.entities.respond_to?(:length) && existing_def.entities.length == 0
                existing_def = nil
            end

            # Pre-load assembly child JSON documents only when JSON rebuild is actually required
            if source_used == 'json' && existing_def.nil? && is_assembly
                lib_r = resolve_lib.call
                Array(doc['DetailAssembly__Record__Nodes']).each do |node|
                    ref_id = node['Node__RefValeId'].to_s.strip
                    next if ref_id.empty? || part_docs.key?(ref_id)
                    part_file = self.Na__ComponentEditorTools__FindRecordPath(lib_r, ref_id)
                    if part_file && File.file?(self.Na__ComponentEditorTools__IoPath(part_file))
                        part_docs[ref_id] = {
                            :path => part_file,
                            :doc  => JSON.parse(File.read(self.Na__ComponentEditorTools__IoPath(part_file), encoding: 'UTF-8'))
                        }
                    end
                end
            end

            stage_dir             = nil
            load_path             = display_skp
            staged_via_short_path = false
            reused_definition     = !existing_def.nil?
            definition            = existing_def
            placed_instances      = []
            op_label              = vale_id.empty? ? target_def_name : vale_id

            begin
                # Stage .skp via short temp path (<80 chars) to defeat Windows MAX_PATH in SketchUp's C++ loader
                if source_used == 'skp' && existing_def.nil?
                    needs_short_stage = display_skp.length >= 200 ||
                                        raw_skp_path.start_with?('\\\\?\\', '//?/') ||
                                        !!args['stage_short_path']
                    if needs_short_stage
                        hex       = SecureRandom.hex(4)
                        stage_dir = File.join(Dir.tmpdir, "vvdl_#{hex}").tr('\\', '/')
                        FileUtils.mkdir_p(stage_dir)
                        load_path = File.join(stage_dir, 'a.skp')
                        io_src    = self.Na__ComponentEditorTools__IoPath(skp_path)
                        File.open(io_src, 'rb') do |src_io|
                            File.open(load_path, 'wb') do |dst_io|
                                IO.copy_stream(src_io, dst_io)
                            end
                        end
                        staged_via_short_path = true
                    end
                end

                op_started = false
                begin
                    model.start_operation("Vale Detail Library: Place #{op_label}", true)
                    op_started = true

                    unless definition
                        if source_used == 'skp'
                            definition = model.definitions.load(load_path)
                            unless definition
                                raise Na__McpOperationsError.new('operation_failed', "SketchUp failed to load .skp definition from '#{display_skp}'.")
                            end
                            if !target_def_name.empty? && definition.name.to_s != target_def_name
                                definition.name = target_def_name
                            end
                            if definition.respond_to?(:set_attribute)
                                definition.set_attribute(NA_DETAIL_ATTR_DICT, 'ValeId', vale_id) unless vale_id.empty?
                                definition.set_attribute(NA_DETAIL_ATTR_DICT, 'SourceUsed', 'skp')
                            end
                        else
                            if is_assembly
                                discrete_refs = {}
                                Array(doc['DetailAssembly__Record__Nodes']).each do |node|
                                    next if node['Node__Kind'].to_s == 'ProfileSweepInstance'
                                    r_id = node['Node__RefValeId'].to_s.strip
                                    discrete_refs[r_id] = true unless r_id.empty?
                                end
                                built_defs_by_id = {}
                                part_docs.each do |ref_id, entry|
                                    if discrete_refs[ref_id]
                                        built_defs_by_id[ref_id] = self.Na__ComponentEditorTools__BuildAssetDefinitionInModel(
                                            model, entry[:doc], palette, false
                                        )
                                    end
                                end
                                definition = self.Na__ComponentEditorTools__BuildAssemblyDefinitionInModel(
                                    model, doc, built_defs_by_id, palette, part_docs
                                )
                            else
                                definition = self.Na__ComponentEditorTools__BuildAssetDefinitionInModel(
                                    model, doc, palette, false
                                )
                            end
                            if definition && !raw_def_name.empty? && definition.name.to_s != raw_def_name
                                definition.name = raw_def_name
                            end
                        end
                    end

                    inv_parent      = parent_ctx[:reported_to_world].inverse
                    target_entities = parent_ctx[:entities]

                    placements.each_with_index do |spec, idx|
                        world_xf = self.Na__ComponentEditorTools__MatrixToTransform(spec[:matrix])
                        local_xf = parent_ctx[:parent_entity] ? (inv_parent * world_xf) : world_xf
                        inst     = target_entities.add_instance(definition, local_xf)
                        unless inst
                            raise Na__McpOperationsError.new('operation_failed', "SketchUp failed to add instance #{idx} for '#{definition.name}'.")
                        end

                        inst_name = spec[:name].to_s.strip
                        inst_name = definition.name.to_s if inst_name.empty?
                        inst.name = inst_name if inst.respond_to?(:name=)

                        tag_name = spec[:tag].to_s.strip
                        if !tag_name.empty? && inst.respond_to?(:layer=) && model.respond_to?(:layers)
                            layer = self.Na__ComponentEditorTools__EnsureLayer(model, tag_name)
                            inst.layer = layer if layer
                        end

                        placed_instances << {
                            'persistent_id' => inst.respond_to?(:persistent_id) ? inst.persistent_id : nil,
                            'entity_id'     => inst.respond_to?(:entityID) ? inst.entityID : nil,
                            'name'          => inst.respond_to?(:name) ? inst.name.to_s : inst_name,
                            'tag'           => (inst.respond_to?(:layer) && inst.layer) ? inst.layer.name.to_s : nil,
                            'bounds_mm'     => self.Na__ComponentEditorTools__InstanceWorldBoundsMm(
                                inst,
                                parent_ctx[:parent_entity] ? parent_ctx[:reported_to_world] : nil
                            )
                        }
                    end

                    model.commit_operation
                    op_started = false
                rescue Na__McpOperationsError
                    model.abort_operation if op_started
                    raise
                rescue StandardError => error
                    model.abort_operation if op_started
                    raise Na__McpOperationsError.new('operation_failed', "Place from Detail Library failed: #{error.class}: #{error.message}")
                end
            ensure
                if stage_dir && File.exist?(stage_dir)
                    FileUtils.rm_rf(stage_dir)
                end
            end

            {
                'ok'                    => true,
                'vale_id'               => vale_id,
                'source_used'           => source_used,
                'staged_via_short_path' => staged_via_short_path,
                'definition_name'       => definition ? definition.name.to_s : nil,
                'reused_definition'     => reused_definition,
                'instances'             => placed_instances
            }
        end
        # ------------------------------------------------------------

# endregion -------------------------------------------------------------------


# -----------------------------------------------------------------------------
# REGION | Direct Placer Helpers (Transforms, Parent Resolution, Bounds, Staging)
# -----------------------------------------------------------------------------

        def self.Na__ComponentEditorTools__NormalizePlacements(args)
            raw_list = if args.key?('positions') && !args['positions'].nil?
                           list = args['positions']
                           unless list.is_a?(Array) && !list.empty?
                               raise Na__McpOperationsError.new('invalid_params', 'positions must be a non-empty array of placement objects or [x, y, z] coordinates.')
                           end
                           list
                       else
                           [{
                               'position'   => args['position'] || [0.0, 0.0, 0.0],
                               'rotation_z' => args.fetch('rotation_z', 0.0),
                               'x_axis'     => args['x_axis'],
                               'z_axis'     => args['z_axis'],
                               'scale'      => args.fetch('scale', 1.0),
                               'name'       => args['name'],
                               'tag'        => args['tag']
                           }]
                       end

            raw_list.each_with_index.map do |entry, idx|
                item = if entry.is_a?(Hash)
                           h = self.Na__ComponentEditorTools__StringKeys(entry)
                           {
                               'position'   => h.key?('position')   ? h['position']   : (args['position'] || [0.0, 0.0, 0.0]),
                               'rotation_z' => h.key?('rotation_z') ? h['rotation_z'] : args.fetch('rotation_z', 0.0),
                               'x_axis'     => h.key?('x_axis')     ? h['x_axis']     : args['x_axis'],
                               'z_axis'     => h.key?('z_axis')     ? h['z_axis']     : args['z_axis'],
                               'scale'      => h.key?('scale')      ? h['scale']      : args.fetch('scale', 1.0),
                               'name'       => h.key?('name')       ? h['name']       : args['name'],
                               'tag'        => h.key?('tag')        ? h['tag']        : args['tag']
                           }
                       elsif entry.is_a?(Array)
                           {
                               'position'   => entry,
                               'rotation_z' => args.fetch('rotation_z', 0.0),
                               'x_axis'     => args['x_axis'],
                               'z_axis'     => args['z_axis'],
                               'scale'      => args.fetch('scale', 1.0),
                               'name'       => args['name'],
                               'tag'        => args['tag']
                           }
                       else
                           raise Na__McpOperationsError.new('invalid_params', "positions[#{idx}] must be a placement object or [x, y, z] array.")
                       end

                matrix = self.Na__ComponentEditorTools__BuildPlacementMatrix(item, idx)
                {
                    :matrix => matrix,
                    :name   => item['name'],
                    :tag    => item['tag']
                }
            end
        end


        def self.Na__ComponentEditorTools__BuildPlacementMatrix(spec, idx = 0)
            pos = spec['position'] || [0.0, 0.0, 0.0]
            unless pos.is_a?(Array) && pos.length == 3 && pos.all? { |v| v.is_a?(Numeric) }
                raise Na__McpOperationsError.new('invalid_params', "position (index #{idx}) must be a 3-number [x, y, z] array in mm.")
            end
            pos_in = [pos[0].to_f * NA_MM_TO_INCH, pos[1].to_f * NA_MM_TO_INCH, pos[2].to_f * NA_MM_TO_INCH]

            z_vec = if spec['z_axis'].nil?
                        [0.0, 0.0, 1.0]
                    else
                        self.Na__ComponentEditorTools__NormalizeUnitVector(spec['z_axis'], "z_axis (index #{idx})")
                    end

            x_vec = if spec['x_axis'].nil?
                        if z_vec[2].abs > 1.0 - 1.0e-6
                            [1.0, 0.0, 0.0]
                        else
                            raw_x = self.Na__ComponentEditorTools__CrossVec3([0.0, 0.0, 1.0], z_vec)
                            self.Na__ComponentEditorTools__NormalizeUnitVector(raw_x, "x_axis (index #{idx})")
                        end
                    else
                        raw_x = self.Na__ComponentEditorTools__NormalizeUnitVector(spec['x_axis'], "x_axis (index #{idx})")
                        dot_xz = raw_x[0] * z_vec[0] + raw_x[1] * z_vec[1] + raw_x[2] * z_vec[2]
                        orth_x = [
                            raw_x[0] - z_vec[0] * dot_xz,
                            raw_x[1] - z_vec[1] * dot_xz,
                            raw_x[2] - z_vec[2] * dot_xz
                        ]
                        len_x = Math.sqrt(orth_x[0] * orth_x[0] + orth_x[1] * orth_x[1] + orth_x[2] * orth_x[2])
                        if len_x < 1.0e-9
                            raise Na__McpOperationsError.new('invalid_params', "x_axis is parallel to z_axis (index #{idx}).", 'Provide an x_axis not parallel to z_axis.')
                        end
                        [orth_x[0] / len_x, orth_x[1] / len_x, orth_x[2] / len_x]
                    end

            y_vec = self.Na__ComponentEditorTools__CrossVec3(z_vec, x_vec)

            rot_z = spec['rotation_z'].nil? ? 0.0 : spec['rotation_z']
            unless rot_z.is_a?(Numeric)
                raise Na__McpOperationsError.new('invalid_params', "rotation_z (index #{idx}) must be a number in degrees.")
            end
            rad   = rot_z.to_f * NA_DEG_TO_RAD
            cos_a = Math.cos(rad)
            sin_a = Math.sin(rad)
            rot_x = [
                x_vec[0] * cos_a + y_vec[0] * sin_a,
                x_vec[1] * cos_a + y_vec[1] * sin_a,
                x_vec[2] * cos_a + y_vec[2] * sin_a
            ]
            rot_y = self.Na__ComponentEditorTools__CrossVec3(z_vec, rot_x)

            scale_val = spec['scale'].nil? ? 1.0 : spec['scale']
            factors = if scale_val.is_a?(Array)
                          scale_val
                      elsif scale_val.is_a?(Numeric)
                          [scale_val, scale_val, scale_val]
                      else
                          nil
                      end
            unless factors && factors.length == 3 && factors.all? { |f| f.is_a?(Numeric) && f.to_f.abs > 1.0e-9 }
                raise Na__McpOperationsError.new('invalid_params', "scale (index #{idx}) must be a non-zero number or [sx, sy, sz].")
            end
            sx, sy, sz = factors.map(&:to_f)

            [
                rot_x[0] * sx, rot_x[1] * sx, rot_x[2] * sx, 0.0,
                rot_y[0] * sy, rot_y[1] * sy, rot_y[2] * sy, 0.0,
                z_vec[0] * sz, z_vec[1] * sz, z_vec[2] * sz, 0.0,
                pos_in[0],     pos_in[1],     pos_in[2],     1.0
            ]
        end


        def self.Na__ComponentEditorTools__NormalizeUnitVector(vec, label)
            unless vec.is_a?(Array) && vec.length == 3 && vec.all? { |v| v.is_a?(Numeric) }
                raise Na__McpOperationsError.new('invalid_params', "#{label} must be a 3-number [x, y, z] array.")
            end
            x, y, z = vec.map(&:to_f)
            len = Math.sqrt(x * x + y * y + z * z)
            if len < 1.0e-9
                raise Na__McpOperationsError.new('invalid_params', "#{label} must not be the zero vector.")
            end
            [x / len, y / len, z / len]
        end


        def self.Na__ComponentEditorTools__CrossVec3(a, b)
            [
                a[1] * b[2] - a[2] * b[1],
                a[2] * b[0] - a[0] * b[2],
                a[0] * b[1] - a[1] * b[0]
            ]
        end


        def self.Na__ComponentEditorTools__IdentityTransform
            Geom::Transformation.new
        end


        def self.Na__ComponentEditorTools__MatrixToTransform(matrix_16)
            Geom::Transformation.new(matrix_16)
        end


        def self.Na__ComponentEditorTools__ResolvePlacementParent(model, parent_id)
            if parent_id.nil? || parent_id.to_s.strip.empty? || parent_id.to_i == 0
                return {
                    :entities          => model.entities,
                    :reported_to_world => self.Na__ComponentEditorTools__IdentityTransform,
                    :parent_entity     => nil
                }
            end

            pid_int = begin
                Integer(parent_id)
            rescue ArgumentError, TypeError
                raise Na__McpOperationsError.new('invalid_params', "parent_id must be an integer persistent_id, got '#{parent_id}'.")
            end

            parent_ent, path = self.Na__ComponentEditorTools__FindContainerByPersistentId(model.entities, pid_int, [], 0)
            if parent_ent.nil? && model.respond_to?(:find_entity_by_persistent_id)
                found = model.find_entity_by_persistent_id(pid_int)
                if found
                    parent_ent = found
                    path = [found]
                end
            end

            unless parent_ent
                raise Na__McpOperationsError.new('not_found', "Parent entity with persistent_id #{pid_int} not found.")
            end

            target_entities = if (defined?(Sketchup::Group) && parent_ent.is_a?(Sketchup::Group)) ||
                                 (!parent_ent.respond_to?(:definition) && parent_ent.respond_to?(:entities))
                                  parent_ent.entities
                              elsif (defined?(Sketchup::ComponentInstance) && parent_ent.is_a?(Sketchup::ComponentInstance)) ||
                                    (parent_ent.respond_to?(:definition) && parent_ent.definition && parent_ent.definition.respond_to?(:entities))
                                  parent_ent.definition.entities
                              else
                                  raise Na__McpOperationsError.new('wrong_type', "Parent entity #{pid_int} (#{parent_ent.class}) is not a Group or ComponentInstance.")
                              end

            active_path = (model.respond_to?(:active_path) && model.active_path) || []
            open_placements = {}
            active_path.each do |inst|
                if inst.respond_to?(:definition) && inst.definition && inst.respond_to?(:transformation)
                    open_placements[inst.definition] = inst.transformation
                end
            end

            placement  = self.Na__ComponentEditorTools__IdentityTransform
            parent_def = nil
            path.each do |inst|
                xf          = (inst.respond_to?(:transformation) && inst.transformation) ? inst.transformation : self.Na__ComponentEditorTools__IdentityTransform
                parent_corr = parent_def ? open_placements[parent_def] : nil
                true_xf     = parent_corr ? (parent_corr.inverse * xf) : xf
                placement   = placement * true_xf
                parent_def  = inst.respond_to?(:definition) ? inst.definition : nil
            end
            last_def          = path.last && path.last.respond_to?(:definition) ? path.last.definition : nil
            last_corr         = last_def ? open_placements[last_def] : nil
            reported_to_world = last_corr ? (placement * last_corr.inverse) : placement

            {
                :entities          => target_entities,
                :reported_to_world => reported_to_world,
                :parent_entity     => parent_ent
            }
        end


        def self.Na__ComponentEditorTools__FindContainerByPersistentId(entities, pid_int, cur_path, depth)
            return [nil, nil] unless entities && depth < 64
            entities.each do |ent|
                next unless ent
                if ent.respond_to?(:persistent_id) && ent.persistent_id == pid_int
                    return [ent, cur_path + [ent]]
                end
                sub = if (defined?(Sketchup::Group) && ent.is_a?(Sketchup::Group)) ||
                         (!ent.respond_to?(:definition) && ent.respond_to?(:entities))
                          ent.entities
                      elsif (defined?(Sketchup::ComponentInstance) && ent.is_a?(Sketchup::ComponentInstance)) ||
                            (ent.respond_to?(:definition) && ent.definition && ent.definition.respond_to?(:entities))
                          ent.definition.entities
                      end
                next unless sub
                hit, hit_path = self.Na__ComponentEditorTools__FindContainerByPersistentId(sub, pid_int, cur_path + [ent], depth + 1)
                return [hit, hit_path] if hit
            end
            [nil, nil]
        end


        def self.Na__ComponentEditorTools__FindExistingDefinition(model, target_name)
            clean = target_name.to_s
            return nil if clean.empty?
            model.definitions.find do |defn|
                next false if defn.respond_to?(:valid?) && !defn.valid?
                next false if defn.respond_to?(:group?) && defn.group?
                next false if defn.respond_to?(:image?) && defn.image?
                defn.name.to_s == clean
            end
        end


        def self.Na__ComponentEditorTools__FindSkpForRecord(rec_path)
            rec_dir = File.dirname(rec_path.to_s)
            doc     = self.Na__ComponentEditorTools__ReadJsonSafe(rec_path)
            if doc.is_a?(Hash)
                src_block = doc['DetailAsset__Record__SourceFiles'] || doc['DetailAssembly__Record__SourceFiles'] || {}
                rel_skp   = src_block['Source__SketchUpFile'].to_s.strip
                unless rel_skp.empty?
                    cand = File.join(rec_dir, rel_skp)
                    return cand if File.file?(self.Na__ComponentEditorTools__IoPath(cand))
                end
            end
            src_dir     = File.join(rec_dir, 'ServerData__SourceCadFiles')
            folder_stem = File.basename(rec_dir)
            # Check deterministic filename via File.file?(IoPath) first (avoids Ruby 3.2 Dir.children ENAMETOOLONG >248 chars)
            ["#{folder_stem}__.skp", "#{folder_stem}.skp"].each do |fname|
                cand = File.join(src_dir, fname)
                return cand if File.file?(self.Na__ComponentEditorTools__IoPath(cand))
            end
            io_dir = self.Na__ComponentEditorTools__IoPath(src_dir)
            return nil unless File.directory?(io_dir)
            skps = Dir.children(io_dir).sort.select { |n| File.extname(n).downcase == '.skp' }
            chosen = skps.find { |n| n.start_with?(folder_stem) } || skps.first
            return nil unless chosen
            full = File.join(src_dir, chosen)
            File.file?(self.Na__ComponentEditorTools__IoPath(full)) ? full : nil
        rescue StandardError
            nil
        end


        def self.Na__ComponentEditorTools__EnsureLayer(model, tag_name)
            clean = tag_name.to_s.strip
            return nil if clean.empty?
            layers = model.layers
            return nil unless layers
            existing = if layers.respond_to?(:[])
                           layers[clean]
                       else
                           layers.find { |l| l.respond_to?(:name) && l.name.to_s == clean }
                       end
            return existing if existing
            layers.add(clean)
        end


        def self.Na__ComponentEditorTools__InstanceWorldBoundsMm(inst, reported_to_world = nil)
            return nil unless inst && inst.respond_to?(:bounds)
            bb = inst.bounds
            return nil unless bb
            return nil if bb.respond_to?(:empty?) && bb.empty?

            pts = if reported_to_world && bb.respond_to?(:corner)
                      (0..7).map { |i| bb.corner(i).transform(reported_to_world) }
                  elsif bb.respond_to?(:min) && bb.respond_to?(:max)
                      pmin = bb.min
                      pmax = bb.max
                      if reported_to_world && defined?(Geom::Point3d) && pmin.respond_to?(:transform)
                          [
                              [pmin.x, pmin.y, pmin.z], [pmax.x, pmin.y, pmin.z],
                              [pmin.x, pmax.y, pmin.z], [pmax.x, pmax.y, pmin.z],
                              [pmin.x, pmin.y, pmax.z], [pmax.x, pmin.y, pmax.z],
                              [pmin.x, pmax.y, pmax.z], [pmax.x, pmax.y, pmax.z]
                          ].map { |c| Geom::Point3d.new(*c).transform(reported_to_world) }
                      else
                          [pmin, pmax]
                      end
                  else
                      return nil
                  end

            xs = pts.map { |p| p.x.to_f * NA_INCH_TO_MM }
            ys = pts.map { |p| p.y.to_f * NA_INCH_TO_MM }
            zs = pts.map { |p| p.z.to_f * NA_INCH_TO_MM }
            min_mm = [xs.min.round(2), ys.min.round(2), zs.min.round(2)]
            max_mm = [xs.max.round(2), ys.max.round(2), zs.max.round(2)]
            {
                'min'  => min_mm,
                'max'  => max_mm,
                'size' => [
                    (max_mm[0] - min_mm[0]).round(2),
                    (max_mm[1] - min_mm[1]).round(2),
                    (max_mm[2] - min_mm[2]).round(2)
                ]
            }
        rescue StandardError
            nil
        end


        def self.Na__ComponentEditorTools__StripExtendedPrefix(path_str)
            p = path_str.to_s
            if p.start_with?('\\\\?\\UNC\\')
                return '\\\\' + p[8..].tr('\\', '/')
            elsif p.start_with?('\\\\?\\')
                return p[4..].tr('\\', '/')
            elsif p.start_with?('//?/UNC/')
                return '//' + p[8..]
            elsif p.start_with?('//?/')
                return p[4..]
            end
            p.tr('\\', '/')
        end

# endregion -------------------------------------------------------------------


# -----------------------------------------------------------------------------
# REGION | Forward Export Helpers (SketchUp -> Detail Library JSON)
# -----------------------------------------------------------------------------

        def self.Na__ComponentEditorTools__ResolveDefinitionOrigin(definition)
            warnings = []
            definition.entities.each do |ent|
                next unless ent.is_a?(Sketchup::Group) || ent.is_a?(Sketchup::ComponentInstance)
                ename = ent.name.to_s
                dname = ent.respond_to?(:definition) && ent.definition ? ent.definition.name.to_s : ''
                if ename == NA_ORIGIN_MARKER_NAME || dname.start_with?(NA_ORIGIN_MARKER_NAME)
                    return [ent.bounds.center, warnings]
                end
            end
            bb = definition.bounds
            warnings << "No #{NA_ORIGIN_MARKER_NAME} marker found; used bounding-box min corner."
            [Geom::Point3d.new(bb.min.x, bb.min.y, bb.min.z), warnings]
        end


        def self.Na__ComponentEditorTools__HelperContainer?(ent)
            return false unless ent.is_a?(Sketchup::Group) || ent.is_a?(Sketchup::ComponentInstance)
            n = ent.name.to_s
            d = ent.respond_to?(:definition) && ent.definition ? ent.definition.name.to_s : ''
            [n, d].any? do |s|
                s == NA_ORIGIN_MARKER_NAME ||
                    s.start_with?('00__OriginPoint', '01__ClearanceLines', '02__ClearanceLines', 'ROT')
            end
        end


        def self.Na__ComponentEditorTools__ExtractGeometry3d(definition, origin_pt)
            vertices_mm = []
            normals_out = []
            uvs_out     = []
            faces_out   = []
            edges_out   = []
            seen_edges  = {}
            mat_counts  = Hash.new(0)
            edge_mats   = Hash.new(0)

            self.Na__ComponentEditorTools__WalkMeshEntities(
                definition.entities,
                Geom::Transformation.new,
                origin_pt,
                vertices_mm,
                normals_out,
                uvs_out,
                faces_out,
                edges_out,
                seen_edges,
                mat_counts,
                edge_mats
            )

            if vertices_mm.empty?
                bounds_min = [0.0, 0.0, 0.0]
                bounds_max = [0.0, 0.0, 0.0]
            else
                xs = vertices_mm.map { |v| v[0] }
                ys = vertices_mm.map { |v| v[1] }
                zs = vertices_mm.map { |v| v[2] }
                bounds_min = [xs.min, ys.min, zs.min]
                bounds_max = [xs.max, ys.max, zs.max]
            end

            default_mat  = mat_counts.empty?  ? 'MAT310__Paint__ValeCard__ValeWhite'  : mat_counts.max_by { |_, c| c }[0]
            default_edge = edge_mats.empty?   ? 'MTE102__LineColour__SoftBlack__L20' : edge_mats.max_by { |_, c| c }[0]

            geom = {
                'Geometry__Mode'        => 'InlineMesh3d',
                'Geometry__GlbMeshUrl'  => nil,
                'Geometry__GlbLinesUrl' => nil,
                'Geometry__VerticesMm'  => vertices_mm,
                'Geometry__Normals'     => normals_out,
                'Geometry__Uvs'         => uvs_out,
                'Geometry__Faces'       => faces_out,
                'Geometry__Edges'       => edges_out
            }
            [geom, bounds_min, bounds_max, default_mat, default_edge]
        end


        # HELPER FUNCTION | True Signed Volume of a Closed Face Container
        # ------------------------------------------------------------
        # SketchUp's Group#volume is unsigned (always >= 0 even when every face
        # normal points inward). Signed tetrahedron volume detects wholly
        # inside-out manifold solids cleanly without mutating the source .skp.
        # ------------------------------------------------------------
        def self.Na__ComponentEditorTools__SignedVolume(entities)
            sv = 0.0
            entities.each do |ent|
                next unless ent.is_a?(Sketchup::Face)
                pm = ent.mesh(0)
                next unless pm && pm.count_polygons > 0
                (1..pm.count_polygons).each do |poly_i|
                    poly = pm.polygon_at(poly_i)
                    next unless poly && poly.length >= 3
                    p0 = pm.point_at(poly[0].abs)
                    p1 = pm.point_at(poly[1].abs)
                    p2 = pm.point_at(poly[2].abs)
                    cx = p1.y * p2.z - p1.z * p2.y
                    cy = p1.z * p2.x - p1.x * p2.z
                    cz = p1.x * p2.y - p1.y * p2.x
                    sv += p0.x * cx + p0.y * cy + p0.z * cz
                end
            end
            sv / 6.0
        end
        # ------------------------------------------------------------

        def self.Na__ComponentEditorTools__WalkMeshEntities(entities, xf, origin_pt, vertices_mm, normals_out, uvs_out, faces_out, edges_out, seen_edges, mat_counts, edge_mats, flip_faces = false)
            a = xf.to_a
            det = a[0] * (a[5] * a[10] - a[6] * a[9]) -
                  a[1] * (a[4] * a[10] - a[6] * a[8]) +
                  a[2] * (a[4] * a[9]  - a[5] * a[8])
            mirrored = det < 0.0
            effective_flip = mirrored ^ flip_faces

            entities.each do |ent|
                if ent.is_a?(Sketchup::Group) || ent.is_a?(Sketchup::ComponentInstance)
                    next if self.Na__ComponentEditorTools__HelperContainer?(ent)
                    sub_ents = ent.is_a?(Sketchup::Group) ? ent.entities : ent.definition.entities
                    sub_flip = false
                    if ent.is_a?(Sketchup::Group) && ent.manifold?
                        su_vol = ent.volume.to_f
                        if su_vol > 1.0e-6
                            sv = self.Na__ComponentEditorTools__SignedVolume(sub_ents)
                            sub_flip = (sv < -0.5 * su_vol)
                        end
                    end
                    self.Na__ComponentEditorTools__WalkMeshEntities(
                        sub_ents, xf * ent.transformation, origin_pt,
                        vertices_mm, normals_out, uvs_out, faces_out, edges_out, seen_edges, mat_counts, edge_mats, sub_flip
                    )
                elsif ent.is_a?(Sketchup::Face)
                    pm = ent.mesh(7)
                    next unless pm && pm.count_polygons > 0

                    local_map = {}
                    (1..pm.count_points).each do |pi|
                        pt_w = pm.point_at(pi).transform(xf)
                        vx = ((pt_w.x - origin_pt.x) * NA_INCH_TO_MM).round(3)
                        vy = ((pt_w.y - origin_pt.y) * NA_INCH_TO_MM).round(3)
                        vz = ((pt_w.z - origin_pt.z) * NA_INCH_TO_MM).round(3)

                        n_local = pm.normal_at(pi) || ent.normal
                        n_local = n_local.reverse if n_local.dot(ent.normal) < 0.0
                        nw = n_local.transform(xf)
                        nw.reverse! if effective_flip
                        nw.normalize! if nw.length > 1.0e-8

                        uv_pt = pm.uv_at(pi, true)
                        u_val = uv_pt ? uv_pt.x.to_f.round(4) : (vx * 0.001).round(4)
                        v_val = uv_pt ? uv_pt.y.to_f.round(4) : (vz * 0.001).round(4)

                        g_idx = vertices_mm.length
                        vertices_mm << [vx, vy, vz]
                        normals_out << [nw.x.to_f.round(6), nw.y.to_f.round(6), nw.z.to_f.round(6)]
                        uvs_out     << [u_val, v_val]
                        local_map[pi] = g_idx
                    end

                    tri_indices = []
                    (1..pm.count_polygons).each do |poly_i|
                        poly = pm.polygon_at(poly_i)
                        next unless poly && poly.length >= 3
                        i0 = local_map[poly[0].abs]
                        i1 = local_map[poly[1].abs]
                        i2 = local_map[poly[2].abs]
                        next unless i0 && i1 && i2
                        if effective_flip
                            tri_indices.concat([i0, i2, i1])
                        else
                            tri_indices.concat([i0, i1, i2])
                        end
                    end
                    next if tri_indices.empty?

                    mat_name = ent.material ? ent.material.name.to_s : 'MAT310__Paint__ValeCard__ValeWhite'
                    mat_counts[mat_name] += 1 unless mat_name.empty?
                    faces_out << {
                        'Face__Indices'  => tri_indices,
                        'Face__Material' => mat_name,
                        'Face__IsHidden' => ent.hidden?
                    }
                elsif ent.is_a?(Sketchup::Edge)
                    p1 = ent.start.position.transform(xf)
                    p2 = ent.end.position.transform(xf)
                    s_mm = [
                        ((p1.x - origin_pt.x) * NA_INCH_TO_MM).round(3),
                        ((p1.y - origin_pt.y) * NA_INCH_TO_MM).round(3),
                        ((p1.z - origin_pt.z) * NA_INCH_TO_MM).round(3)
                    ]
                    e_mm = [
                        ((p2.x - origin_pt.x) * NA_INCH_TO_MM).round(3),
                        ((p2.y - origin_pt.y) * NA_INCH_TO_MM).round(3),
                        ((p2.z - origin_pt.z) * NA_INCH_TO_MM).round(3)
                    ]
                    next if s_mm == e_mm
                    ekey = [s_mm, e_mm].sort.inspect
                    next if seen_edges[ekey]
                    seen_edges[ekey] = true

                    emat = ent.material ? ent.material.name.to_s : 'MTE102__LineColour__SoftBlack__L20'
                    edge_mats[emat] += 1 unless emat.empty?
                    chex = if ent.material && ent.material.color
                               c = ent.material.color
                               format('#%02x%02x%02x', c.red.to_i, c.green.to_i, c.blue.to_i)
                           else
                               '#333333'
                           end

                    is_soft   = ent.soft?
                    is_smooth = ent.smooth?
                    is_hidden = ent.hidden?
                    edges_out << {
                        'Edge__StartMm'     => s_mm,
                        'Edge__EndMm'       => e_mm,
                        'Edge__Material'    => emat,
                        'Edge__ColourHex'   => chex,
                        'Edge__IsSoft'      => is_soft,
                        'Edge__IsSmooth'    => is_smooth,
                        'Edge__IsHidden'    => is_hidden,
                        'Edge__IsDisplayed' => (!is_soft && !is_hidden)
                    }
                end
            end
        end


        def self.Na__ComponentEditorTools__ExtractViews2d(definition, origin_pt)
            segs_front = []
            segs_right = []
            segs_top   = []

            collect = lambda do |ents, xf|
                ents.each do |e|
                    if e.is_a?(Sketchup::Group) || e.is_a?(Sketchup::ComponentInstance)
                        next if self.Na__ComponentEditorTools__HelperContainer?(e)
                        sub = e.is_a?(Sketchup::Group) ? e.entities : e.definition.entities
                        collect.call(sub, xf * e.transformation)
                    elsif e.is_a?(Sketchup::Edge)
                        next if e.soft? || e.hidden?
                        p1 = e.start.position.transform(xf)
                        p2 = e.end.position.transform(xf)
                        x1 = ((p1.x - origin_pt.x) * NA_INCH_TO_MM).round(2)
                        y1 = ((p1.y - origin_pt.y) * NA_INCH_TO_MM).round(2)
                        z1 = ((p1.z - origin_pt.z) * NA_INCH_TO_MM).round(2)
                        x2 = ((p2.x - origin_pt.x) * NA_INCH_TO_MM).round(2)
                        y2 = ((p2.y - origin_pt.y) * NA_INCH_TO_MM).round(2)
                        z2 = ((p2.z - origin_pt.z) * NA_INCH_TO_MM).round(2)

                        segs_front << [[x1, z1], [x2, z2]] unless x1 == x2 && z1 == z2
                        segs_right << [[y1, z1], [y2, z2]] unless y1 == y2 && z1 == z2
                        segs_top   << [[x1, y1], [x2, y2]] unless x1 == x2 && y1 == y2
                    end
                end
            end
            collect.call(definition.entities, Geom::Transformation.new)

            {
                'Views2d__FrontElevation' => self.Na__ComponentEditorTools__BuildView2dEntry('Front Elevation', 'Screen X = +X, Screen Y = +Z', segs_front),
                'Views2d__RightElevation' => self.Na__ComponentEditorTools__BuildView2dEntry('Right Elevation', 'Screen X = +Y, Screen Y = +Z', segs_right),
                'Views2d__TopPlan'        => self.Na__ComponentEditorTools__BuildView2dEntry('Top Plan',        'Screen X = +X, Screen Y = +Y', segs_top)
            }
        end


        def self.Na__ComponentEditorTools__BuildView2dEntry(label, axes_note, segs)
            if segs.empty?
                bmin = [0.0, 0.0]
                bmax = [0.0, 0.0]
            else
                xs = segs.flat_map { |s| [s[0][0], s[1][0]] }
                ys = segs.flat_map { |s| [s[0][1], s[1][1]] }
                bmin = [xs.min, ys.min]
                bmax = [xs.max, ys.max]
            end
            {
                'View__Label'       => label,
                'View__AxesNote'    => axes_note,
                'View__BoundsMinMm' => bmin,
                'View__BoundsMaxMm' => bmax,
                'View__SegmentsMm'  => segs,
                'View__ArcsMm'      => []
            }
        end


        def self.Na__ComponentEditorTools__WalkAssemblyChildren(entities, parent_uid, origin_pt, asm_centre_mm, lib_root, args, nodes, joints, exported_defs, uid_counts, warnings)
            entities.each do |ent|
                next unless ent.is_a?(Sketchup::Group) || ent.is_a?(Sketchup::ComponentInstance)
                ename = ent.name.to_s.strip
                dname = ent.is_a?(Sketchup::ComponentInstance) ? ent.definition.name.to_s.strip : ename
                label_raw = ename.empty? ? dname : ename
                next if label_raw == NA_ORIGIN_MARKER_NAME || dname.start_with?(NA_ORIGIN_MARKER_NAME)

                # ROT### hinge axis helper -> HingePivot joint record
                if label_raw.start_with?('ROT') || dname.start_with?('ROT')
                    joint = self.Na__ComponentEditorTools__ExtractRotJoint(ent, origin_pt, parent_uid, joints.length + 1)
                    joints << joint if joint
                    next
                end

                local_ref_pt = parent_uid.nil? ? origin_pt : Geom::Point3d.new(0, 0, 0)
                pos_mm, rot_deg, scale_xyz = self.Na__ComponentEditorTools__DecomposeTransformSu(ent.transformation, local_ref_pt)
                attr_ref  = ent.respond_to?(:get_attribute) ? ent.get_attribute(NA_DETAIL_ATTR_DICT, 'RefValeId').to_s.strip : ''
                part_code = attr_ref
                part_code = self.Na__ComponentEditorTools__ExtractCode(dname) if part_code.empty?
                part_code = self.Na__ComponentEditorTools__ExtractCode(ename) if part_code.empty?

                raw_swp_attr = ent.respond_to?(:get_attribute) ? ent.get_attribute(NA_DETAIL_ATTR_DICT, 'Node__Sweep') : nil
                is_profile_sweep = (!raw_swp_attr.to_s.strip.empty?) ||
                                   (!part_code.empty? && self.Na__ComponentEditorTools__ProfileCodeOrIndexed?(lib_root, part_code))

                if is_profile_sweep && !part_code.empty?
                    if args.fetch('export_child_parts', true) && !exported_defs[part_code]
                        existing_prf = self.Na__ComponentEditorTools__FindRecordPath(lib_root, part_code)
                        if existing_prf
                            exported_defs[part_code] = existing_prf
                        elsif ent.is_a?(Sketchup::ComponentInstance)
                            prf_opts = {
                                'library_root'      => lib_root,
                                'definition_object' => ent.definition,
                                'vale_id'           => part_code,
                                'status'            => args['status'] || 'Under Review',
                                'save_skp'          => args.fetch('save_skp', true)
                            }
                            prf_opts['shelf']      = args['shelf']      if args['shelf']
                            prf_opts['collection'] = args['collection'] if args['collection']
                            prf_opts['range']      = args['range']      if args['range']
                            res = self.Na__ComponentEditorTools__ExportDetailProfile(prf_opts)
                            exported_defs[part_code] = res['record_path']
                        end
                    end

                    sweep_spec = self.Na__ComponentEditorTools__ResolveOrExtractSweep(ent, raw_swp_attr, local_ref_pt)
                    saved_uid  = ent.respond_to?(:get_attribute) ? ent.get_attribute(NA_DETAIL_ATTR_DICT, 'NodeUid').to_s.strip : ''
                    if !saved_uid.empty? && !saved_uid.start_with?('CFG-') && nodes.none? { |n| n['Node__Uid'] == saved_uid }
                        uid = saved_uid
                    else
                        uid_counts[part_code] += 1
                        uid = "SWP-#{part_code}-#{format('%02d', uid_counts[part_code])}"
                    end

                    c_pt = ent.bounds.center
                    c_mm = [
                        (c_pt.x - origin_pt.x) * NA_INCH_TO_MM,
                        (c_pt.y - origin_pt.y) * NA_INCH_TO_MM,
                        (c_pt.z - origin_pt.z) * NA_INCH_TO_MM
                    ]
                    ex_mm = [
                        ((c_mm[0] - asm_centre_mm[0]) * 0.35).round(1),
                        ((c_mm[1] - asm_centre_mm[1]) * 0.35).round(1),
                        ((c_mm[2] - asm_centre_mm[2]) * 0.35).round(1)
                    ]

                    nodes << {
                        'Node__Uid'             => uid,
                        'Node__ParentUid'       => parent_uid,
                        'Node__Kind'            => 'ProfileSweepInstance',
                        'Node__RefValeId'       => part_code,
                        'Node__Label'           => self.Na__ComponentEditorTools__HumanizeSlug(self.Na__ComponentEditorTools__ExtractSlug(label_raw, part_code)),
                        'Node__Quantity'        => 1,
                        'Node__PositionSuMm'    => [0.0, 0.0, 0.0],
                        'Node__RotationSuDeg'   => [0.0, 0.0, 0.0],
                        'Node__Scale'           => [1.0, 1.0, 1.0],
                        'Node__ExplodeOffsetMm' => ex_mm,
                        'Node__Sweep'           => sweep_spec
                    }
                elsif !part_code.empty? && ent.is_a?(Sketchup::ComponentInstance)
                    if args.fetch('export_child_parts', true) && !exported_defs[part_code]
                        child_opts = {
                            'library_root'      => lib_root,
                            'definition_object' => ent.definition,
                            'vale_id'           => part_code,
                            'status'            => args['status'] || 'Under Review',
                            'save_skp'          => args.fetch('save_skp', true)
                        }
                        child_opts['shelf']      = args['shelf']      if args['shelf']
                        child_opts['collection'] = args['collection'] if args['collection']
                        child_opts['range']      = args['range']      if args['range']
                        res = self.Na__ComponentEditorTools__ExportDetailAsset(child_opts)
                        exported_defs[part_code] = res['record_path']
                    end

                    uid_counts[part_code] += 1
                    uid  = "PRT-#{part_code}-#{format('%02d', uid_counts[part_code])}"
                    kind = part_code.start_with?('30_', 'PRD-') ? 'ProductInstance' : 'ComponentInstance'
                    c_pt = ent.bounds.center
                    c_mm = [
                        (c_pt.x - origin_pt.x) * NA_INCH_TO_MM,
                        (c_pt.y - origin_pt.y) * NA_INCH_TO_MM,
                        (c_pt.z - origin_pt.z) * NA_INCH_TO_MM
                    ]
                    ex_mm = [
                        ((c_mm[0] - asm_centre_mm[0]) * 0.35).round(1),
                        ((c_mm[1] - asm_centre_mm[1]) * 0.35).round(1),
                        ((c_mm[2] - asm_centre_mm[2]) * 0.35).round(1)
                    ]

                    nodes << {
                        'Node__Uid'             => uid,
                        'Node__ParentUid'       => parent_uid,
                        'Node__Kind'            => kind,
                        'Node__RefValeId'       => part_code,
                        'Node__Label'           => self.Na__ComponentEditorTools__HumanizeSlug(self.Na__ComponentEditorTools__ExtractSlug(label_raw, part_code)),
                        'Node__Quantity'        => 1,
                        'Node__PositionSuMm'    => pos_mm,
                        'Node__RotationSuDeg'   => rot_deg,
                        'Node__Scale'           => scale_xyz,
                        'Node__ExplodeOffsetMm' => ex_mm
                    }
                else
                    uid_counts['GRP'] += 1
                    grp_uid = "GRP-#{format('%02d', uid_counts['GRP'])}-#{label_raw.gsub(/[^A-Za-z0-9]+/, '-').upcase[0, 18]}"
                    sub_ents = ent.is_a?(Sketchup::Group) ? ent.entities : ent.definition.entities
                    has_rot  = sub_ents.any? { |c| (c.is_a?(Sketchup::Group) || c.is_a?(Sketchup::ComponentInstance)) && (c.name.to_s.start_with?('ROT') || (c.respond_to?(:definition) && c.definition.name.to_s.start_with?('ROT'))) }

                    grp_node = {
                        'Node__Uid'             => grp_uid,
                        'Node__ParentUid'       => parent_uid,
                        'Node__Kind'            => has_rot ? 'AnimatedSubAssembly' : 'SubAssemblyGroup',
                        'Node__Label'           => self.Na__ComponentEditorTools__HumanizeSlug(label_raw),
                        'Node__PositionSuMm'    => pos_mm,
                        'Node__RotationSuDeg'   => rot_deg,
                        'Node__Scale'           => scale_xyz,
                        'Node__ExplodeOffsetMm' => [0.0, 0.0, 0.0]
                    }
                    nodes << grp_node

                    before_joints = joints.length
                    self.Na__ComponentEditorTools__WalkAssemblyChildren(
                        sub_ents, grp_uid, origin_pt, asm_centre_mm, lib_root, args,
                        nodes, joints, exported_defs, uid_counts, warnings
                    )
                    if joints.length > before_joints
                        grp_node['Node__JointId'] = joints[before_joints]['Joint__Id']
                        joints[before_joints]['Joint__TargetNodeUid'] = grp_uid
                    end
                end
            end
        end


        # ---------------------------------------------------------------------
        # REGION | 2D Profile Extraction, Ear-Clipping & 3D Manifold Sweep (Ruby)
        # ---------------------------------------------------------------------

        def self.Na__ComponentEditorTools__ProfileCodeOrIndexed?(lib_root, part_code)
            vid = part_code.to_s.strip
            return false if vid.empty?
            return true if vid.start_with?('PRF-', '44_2', '45_2', '46_1', '47_2', '48_2', '49_1')
            rec = self.Na__ComponentEditorTools__FindRecordPath(lib_root, vid)
            return true if rec && rec.to_s.end_with?('__ProfileData__.json')
            false
        end


        def self.Na__ComponentEditorTools__ResolveOrExtractSweep(ent, raw_swp_attr, ref_origin_pt)
            xf = ent.transformation
            if raw_swp_attr && !raw_swp_attr.to_s.strip.empty?
                parsed = JSON.parse(raw_swp_attr.to_s) rescue nil
                if parsed.is_a?(Hash) && parsed['Sweep__StartSuMm'].is_a?(Array) && parsed['Sweep__EndSuMm'].is_a?(Array)
                    return self.Na__ComponentEditorTools__TransformSweepSpec(parsed, xf, ref_origin_pt)
                end
            end
            self.Na__ComponentEditorTools__ExtractSweepFromEntity(ent, ref_origin_pt)
        end


        def self.Na__ComponentEditorTools__TransformSweepSpec(swp, xf, ref_origin_pt)
            a = xf.to_a
            is_ident_rot = (a[0] - 1.0).abs < 1e-6 && (a[5] - 1.0).abs < 1e-6 && (a[10] - 1.0).abs < 1e-6 &&
                           a[1].abs < 1e-6 && a[2].abs < 1e-6 && a[4].abs < 1e-6 && a[6].abs < 1e-6 && a[8].abs < 1e-6 && a[9].abs < 1e-6
            dx_mm = ((a[12] - ref_origin_pt.x) * NA_INCH_TO_MM)
            dy_mm = ((a[13] - ref_origin_pt.y) * NA_INCH_TO_MM)
            dz_mm = ((a[14] - ref_origin_pt.z) * NA_INCH_TO_MM)
            return swp if is_ident_rot && dx_mm.abs < 1e-4 && dy_mm.abs < 1e-4 && dz_mm.abs < 1e-4

            xform_pt = lambda do |pt_mm|
                pt_in = Geom::Point3d.new(pt_mm[0].to_f * NA_MM_TO_INCH, pt_mm[1].to_f * NA_MM_TO_INCH, pt_mm[2].to_f * NA_MM_TO_INCH).transform(xf)
                [
                    ((pt_in.x - ref_origin_pt.x) * NA_INCH_TO_MM).round(3),
                    ((pt_in.y - ref_origin_pt.y) * NA_INCH_TO_MM).round(3),
                    ((pt_in.z - ref_origin_pt.z) * NA_INCH_TO_MM).round(3)
                ]
            end
            xform_vec = lambda do |vec|
                v = Geom::Vector3d.new(vec[0].to_f, vec[1].to_f, vec[2].to_f).transform(xf)
                v.normalize! if v.length > 1e-8
                [v.x.round(6), v.y.round(6), v.z.round(6)]
            end

            out = Marshal.load(Marshal.dump(swp))
            out['Sweep__StartSuMm']  = xform_pt.call(out['Sweep__StartSuMm'])
            out['Sweep__EndSuMm']    = xform_pt.call(out['Sweep__EndSuMm'])
            out['Sweep__UpSuVector'] = xform_vec.call(out['Sweep__UpSuVector']) if out['Sweep__UpSuVector'].is_a?(Array)
            %w[Sweep__StartCutPlane Sweep__EndCutPlane].each do |pk|
                next unless out[pk].is_a?(Hash)
                out[pk]['PointSuMm']      = xform_pt.call(out[pk]['PointSuMm']) if out[pk]['PointSuMm'].is_a?(Array)
                out[pk]['NormalSuVector'] = xform_vec.call(out[pk]['NormalSuVector']) if out[pk]['NormalSuVector'].is_a?(Array)
            end
            out
        end


        def self.Na__ComponentEditorTools__ExtractSweepFromEntity(ent, ref_origin_pt)
            xf       = ent.transformation
            sub_ents = ent.is_a?(Sketchup::Group) ? ent.entities : ent.definition.entities
            along_v  = Geom::Vector3d.new(0, 0, 1).transform(xf)
            along_v.normalize! if along_v.length > 1e-8
            up_v     = Geom::Vector3d.new(0, 1, 0).transform(xf)
            up_v.normalize! if up_v.length > 1e-8

            local_o_w = Geom::Point3d.new(0, 0, 0).transform(xf)
            base_mm   = [
                (local_o_w.x - ref_origin_pt.x) * NA_INCH_TO_MM,
                (local_o_w.y - ref_origin_pt.y) * NA_INCH_TO_MM,
                (local_o_w.z - ref_origin_pt.z) * NA_INCH_TO_MM
            ]
            ax = [along_v.x.to_f, along_v.y.to_f, along_v.z.to_f]

            t_vals    = []
            cap_faces = []
            sub_ents.each do |child|
                next unless child.is_a?(Sketchup::Face)
                pm = child.mesh(0)
                next unless pm && pm.count_points > 0
                ft = []
                (1..pm.count_points).each do |pi|
                    pw = pm.point_at(pi).transform(xf)
                    pmm = [
                        (pw.x - ref_origin_pt.x) * NA_INCH_TO_MM,
                        (pw.y - ref_origin_pt.y) * NA_INCH_TO_MM,
                        (pw.z - ref_origin_pt.z) * NA_INCH_TO_MM
                    ]
                    d = (pmm[0] - base_mm[0]) * ax[0] + (pmm[1] - base_mm[1]) * ax[1] + (pmm[2] - base_mm[2]) * ax[2]
                    t_vals << d
                    ft << [d, pmm]
                end
                fn = child.normal.transform(xf)
                fn.normalize! if fn.length > 1e-8
                dot_a = fn.x * ax[0] + fn.y * ax[1] + fn.z * ax[2]
                if dot_a.abs >= 0.20 && !ft.empty?
                    avg_t = ft.sum { |pair| pair[0] } / ft.length.to_f
                    cap_faces << { :t => avg_t, :pt => ft[0][1], :n => [fn.x.round(6), fn.y.round(6), fn.z.round(6)], :dot => dot_a }
                end
            end

            t_min = t_vals.empty? ? 0.0   : t_vals.min
            t_max = t_vals.empty? ? 300.0 : t_vals.max
            t_max = t_min + 300.0 if (t_max - t_min) < 0.5

            start_mm = [(base_mm[0] + ax[0] * t_min).round(3), (base_mm[1] + ax[1] * t_min).round(3), (base_mm[2] + ax[2] * t_min).round(3)]
            end_mm   = [(base_mm[0] + ax[0] * t_max).round(3), (base_mm[1] + ax[1] * t_max).round(3), (base_mm[2] + ax[2] * t_max).round(3)]

            swp = {
                'Sweep__StartSuMm'         => start_mm,
                'Sweep__EndSuMm'           => end_mm,
                'Sweep__UpSuVector'        => [up_v.x.round(6), up_v.y.round(6), up_v.z.round(6)],
                'Sweep__DatumOffsetMm'     => [0.0, 0.0],
                'Sweep__FlipAcrossX'       => false,
                'Sweep__ShowStartCapEdges' => true,
                'Sweep__ShowEndCapEdges'   => true
            }

            if cap_faces.length >= 2
                f_start = cap_faces.min_by { |cf| cf[:t] }
                f_end   = cap_faces.max_by { |cf| cf[:t] }
                if f_start && f_start[:dot].abs < 0.9995
                    swp['Sweep__StartCutPlane'] = { 'PointSuMm' => f_start[:pt].map { |v| v.round(3) }, 'NormalSuVector' => f_start[:n] }
                end
                if f_end && f_end[:dot].abs < 0.9995
                    swp['Sweep__EndCutPlane']   = { 'PointSuMm' => f_end[:pt].map { |v| v.round(3) }, 'NormalSuVector' => f_end[:n] }
                end
            end
            swp
        end


        def self.Na__ComponentEditorTools__SignedArea2d(ring)
            return 0.0 if ring.length < 3
            sum = 0.0
            ring.each_with_index do |p0, idx|
                p1 = ring[(idx + 1) % ring.length]
                sum += p0[0] * p1[1] - p1[0] * p0[1]
            end
            sum * 0.5
        end


        def self.Na__ComponentEditorTools__CleanRing2d(raw_pts, want_ccw)
            pts = []
            Array(raw_pts).each do |p|
                x = p[0].to_f.round(3)
                y = p[1].to_f.round(3)
                if !pts.empty? && Math.hypot(x - pts.last[0], y - pts.last[1]) <= 0.005
                    next
                end
                pts << [x, y]
            end
            if pts.length > 2 && Math.hypot(pts.first[0] - pts.last[0], pts.first[1] - pts.last[1]) <= 0.005
                pts.pop
            end
            return [] if pts.length < 3
            area = self.Na__ComponentEditorTools__SignedArea2d(pts)
            pts.reverse! if (want_ccw && area < 0.0) || (!want_ccw && area > 0.0)
            pts
        end


        def self.Na__ComponentEditorTools__TriangulateProfileRegion2d(outer_ring, hole_rings)
            outer = self.Na__ComponentEditorTools__CleanRing2d(outer_ring, true)
            return [[], []] if outer.length < 3

            verts_2d = outer.map { |p| [p[0], p[1]] }
            poly_ix  = (0...outer.length).to_a

            holes = []
            Array(hole_rings).each do |hr|
                ch = self.Na__ComponentEditorTools__CleanRing2d(hr, false)
                next if ch.length < 3
                start_ix = verts_2d.length
                max_x    = -1.0e18
                rm_local = 0
                ch.each_with_index do |pt, k|
                    verts_2d << [pt[0], pt[1]]
                    if pt[0] > max_x
                        max_x    = pt[0]
                        rm_local = k
                    end
                end
                holes << { :start => start_ix, :count => ch.length, :max_x => max_x, :rm => rm_local }
            end

            orient_2d = lambda do |pa, pb, pc|
                (pb[0] - pa[0]) * (pc[1] - pa[1]) - (pb[1] - pa[1]) * (pc[0] - pa[0])
            end
            proper_isect = lambda do |a, b, c, d|
                o1 = orient_2d.call(a, b, c)
                o2 = orient_2d.call(a, b, d)
                o3 = orient_2d.call(c, d, a)
                o4 = orient_2d.call(c, d, b)
                (o1 * o2 < -1.0e-9) && (o3 * o4 < -1.0e-9)
            end
            pt_in_tri = lambda do |p, a, b, c|
                orient_2d.call(a, b, p) >= -1.0e-8 &&
                    orient_2d.call(b, c, p) >= -1.0e-8 &&
                    orient_2d.call(c, a, p) >= -1.0e-8
            end

            holes.sort_by { |h| -h[:max_x] }.each do |hole|
                hv_ix = hole[:start] + hole[:rm]
                hp    = verts_2d[hv_ix]
                best_pos  = 0
                best_dist = 1.0e18
                poly_ix.each_with_index do |cand_ix, pos_i|
                    cp   = verts_2d[cand_ix]
                    dist = Math.hypot(cp[0] - hp[0], cp[1] - hp[1])
                    blocked = false
                    poly_ix.each_with_index do |e0, j|
                        e1 = poly_ix[(j + 1) % poly_ix.length]
                        next if e0 == cand_ix || e1 == cand_ix
                        if proper_isect.call(hp, cp, verts_2d[e0], verts_2d[e1])
                            blocked = true
                            break
                        end
                    end
                    if !blocked && dist < best_dist
                        best_dist = dist
                        best_pos  = pos_i
                    end
                end

                bridged = poly_ix[0..best_pos]
                (0..hole[:count]).each do |k|
                    bridged << (hole[:start] + ((hole[:rm] + k) % hole[:count]))
                end
                bridged << poly_ix[best_pos]
                bridged.concat(poly_ix[(best_pos + 1)..] || [])
                poly_ix = bridged
            end

            tris  = []
            work  = poly_ix.dup
            guard = work.length * work.length + 32

            while work.length >= 3 && (guard -= 1) > 0
                if work.length == 3
                    a = verts_2d[work[0]]; b = verts_2d[work[1]]; c = verts_2d[work[2]]
                    tris.concat([work[0], work[1], work[2]]) if orient_2d.call(a, b, c).abs > 1.0e-7
                    break
                end

                clipped = false
                work.each_index do |i|
                    ia = work[(i - 1) % work.length]
                    ib = work[i]
                    ic = work[(i + 1) % work.length]
                    a  = verts_2d[ia]; b = verts_2d[ib]; c = verts_2d[ic]
                    next if orient_2d.call(a, b, c) <= 1.0e-7

                    inside = work.any? do |ij|
                        next false if ij == ia || ij == ib || ij == ic
                        p = verts_2d[ij]
                        next false if Math.hypot(p[0] - a[0], p[1] - a[1]) < 1.0e-5 ||
                                      Math.hypot(p[0] - b[0], p[1] - b[1]) < 1.0e-5 ||
                                      Math.hypot(p[0] - c[0], p[1] - c[1]) < 1.0e-5
                        pt_in_tri.call(p, a, b, c)
                    end
                    next if inside

                    tris.concat([ia, ib, ic])
                    work.delete_at(i)
                    clipped = true
                    break
                end

                unless clipped
                    drop_i = work.each_index.find do |i|
                        a = verts_2d[work[(i - 1) % work.length]]
                        b = verts_2d[work[i]]
                        c = verts_2d[work[(i + 1) % work.length]]
                        orient_2d.call(a, b, c).abs <= 1.0e-7
                    end
                    break unless drop_i
                    work.delete_at(drop_i)
                end
            end

            [verts_2d, tris]
        end


        def self.Na__ComponentEditorTools__ExtractProfile2d(definition, origin_pt, args = {})
            warnings      = []
            horiz_faces   = []
            chord_2d_meta = {}
            vert_edge_meta = {}
            mat_counts    = Hash.new(0)
            edge_counts   = Hash.new(0)

            pt2_key  = lambda { |x, y| "#{(x * 50.0).round}:#{(y * 50.0).round}" }
            seg2_key = lambda do |p0, p1|
                k0 = pt2_key.call(p0[0], p0[1])
                k1 = pt2_key.call(p1[0], p1[1])
                k0 < k1 ? "#{k0}|#{k1}" : "#{k1}|#{k0}"
            end

            walk = lambda do |ents, xf|
                ents.each do |ent|
                    if ent.is_a?(Sketchup::Group) || ent.is_a?(Sketchup::ComponentInstance)
                        next if self.Na__ComponentEditorTools__HelperContainer?(ent)
                        sub = ent.is_a?(Sketchup::Group) ? ent.entities : ent.definition.entities
                        walk.call(sub, xf * ent.transformation)
                    elsif ent.is_a?(Sketchup::Face)
                        next if ent.hidden?
                        nw = ent.normal.transform(xf)
                        nw.normalize! if nw.length > 1.0e-8
                        next unless nw.z.abs >= 0.92

                        raw_outer = if ent.respond_to?(:outer_loop) && ent.outer_loop
                                        ent.outer_loop.vertices.map do |v|
                                            pw = v.position.transform(xf)
                                            [
                                                ((pw.x - origin_pt.x) * NA_INCH_TO_MM).round(3),
                                                ((pw.y - origin_pt.y) * NA_INCH_TO_MM).round(3),
                                                ((pw.z - origin_pt.z) * NA_INCH_TO_MM).round(3)
                                            ]
                                        end
                                    else
                                        pm = ent.mesh(0)
                                        (1..(pm ? pm.count_points : 0)).map do |pi|
                                            pw = pm.point_at(pi).transform(xf)
                                            [
                                                ((pw.x - origin_pt.x) * NA_INCH_TO_MM).round(3),
                                                ((pw.y - origin_pt.y) * NA_INCH_TO_MM).round(3),
                                                ((pw.z - origin_pt.z) * NA_INCH_TO_MM).round(3)
                                            ]
                                        end
                                    end
                        next if raw_outer.length < 3
                        avg_z = raw_outer.sum { |p| p[2] } / raw_outer.length.to_f

                        raw_holes = []
                        if ent.respond_to?(:loops) && ent.loops && ent.loops.length > 1
                            (ent.loops - [ent.outer_loop]).each do |hlp|
                                hpts = hlp.vertices.map do |v|
                                    pw = v.position.transform(xf)
                                    [
                                        ((pw.x - origin_pt.x) * NA_INCH_TO_MM).round(3),
                                        ((pw.y - origin_pt.y) * NA_INCH_TO_MM).round(3)
                                    ]
                                end
                                raw_holes << hpts if hpts.length >= 3
                            end
                        end

                        horiz_faces << {
                            :face  => ent,
                            :z_mm  => avg_z,
                            :outer => raw_outer.map { |p| [p[0], p[1]] },
                            :holes => raw_holes
                        }
                    elsif ent.is_a?(Sketchup::Edge)
                        p1 = ent.start.position.transform(xf)
                        p2 = ent.end.position.transform(xf)
                        x1 = ((p1.x - origin_pt.x) * NA_INCH_TO_MM).round(3)
                        y1 = ((p1.y - origin_pt.y) * NA_INCH_TO_MM).round(3)
                        z1 = ((p1.z - origin_pt.z) * NA_INCH_TO_MM).round(3)
                        x2 = ((p2.x - origin_pt.x) * NA_INCH_TO_MM).round(3)
                        y2 = ((p2.y - origin_pt.y) * NA_INCH_TO_MM).round(3)
                        z2 = ((p2.z - origin_pt.z) * NA_INCH_TO_MM).round(3)

                        emat = ent.material ? ent.material.name.to_s : 'MTE102__LineColour__SoftBlack__L20'
                        edge_counts[emat] += 1 unless emat.empty?
                        chex = if ent.material && ent.material.color
                                   c = ent.material.color
                                   format('#%02x%02x%02x', c.red.to_i, c.green.to_i, c.blue.to_i)
                               else
                                   '#333333'
                               end
                        info = {
                            :mat    => emat,
                            :hex    => chex,
                            :soft   => ent.soft?,
                            :smooth => ent.smooth?,
                            :hidden => ent.hidden?
                        }

                        if Math.hypot(x2 - x1, y2 - y1) <= 0.15 && (z2 - z1).abs >= 0.5
                            vert_edge_meta[pt2_key.call(x1, y1)] = info
                        elsif (z2 - z1).abs <= 0.25 && Math.hypot(x2 - x1, y2 - y1) > 0.01
                            chord_2d_meta[seg2_key.call([x1, y1], [x2, y2])] ||= info
                        end
                    end
                end
            end

            walk.call(definition.entities, Geom::Transformation.new)

            if horiz_faces.empty?
                raise Na__McpOperationsError.new(
                    'invalid_params',
                    'No horizontal XY cross-section face found in profile definition.',
                    'Author a flat Z=0 cross-section face or a vertical +Z extruded reference stub anchored at 00__OriginPoint.'
                )
            end

            z_min = horiz_faces.map { |f| f[:z_mm] }.min
            z_max = horiz_faces.map { |f| f[:z_mm] }.max
            stub_detected = (z_max - z_min) >= 0.5 ? (z_max - z_min).round(2) : 300.0

            selected_faces = if (z_max - z_min) >= 0.5
                                 low_grp  = horiz_faces.select { |f| (f[:z_mm] - z_min).abs <= 0.5 }
                                 high_grp = horiz_faces.select { |f| (f[:z_mm] - z_max).abs <= 0.5 }
                                 low_area  = low_grp.sum  { |f| self.Na__ComponentEditorTools__SignedArea2d(f[:outer]).abs }
                                 high_area = high_grp.sum { |f| self.Na__ComponentEditorTools__SignedArea2d(f[:outer]).abs }
                                 if (low_area - high_area).abs <= 1.0e-2
                                     z_min.abs <= z_max.abs ? low_grp : high_grp
                                 else
                                     low_area >= high_area ? low_grp : high_grp
                                 end
                             else
                                 horiz_faces
                             end

            slot_map = args['slot_tags'].is_a?(Hash) ? self.Na__ComponentEditorTools__StringKeys(args['slot_tags']) : {}
            regions         = []
            perim_edges     = []
            seen_perim      = {}
            lantern_paths   = []
            all_xs          = []
            all_ys          = []

            selected_faces.each_with_index do |f_entry, idx|
                outer_ccw = self.Na__ComponentEditorTools__CleanRing2d(f_entry[:outer], true)
                next if outer_ccw.length < 3
                holes_cw = f_entry[:holes].map { |hr| self.Na__ComponentEditorTools__CleanRing2d(hr, false) }.reject { |hr| hr.length < 3 }

                verts_2d, tris = self.Na__ComponentEditorTools__TriangulateProfileRegion2d(outer_ccw, holes_cw)
                area_sq_mm = (self.Na__ComponentEditorTools__SignedArea2d(outer_ccw) +
                              holes_cw.sum { |hr| self.Na__ComponentEditorTools__SignedArea2d(hr) }).round(3)

                su_face  = f_entry[:face]
                reg_id   = "REG-#{format('%02d', idx + 1)}"
                mat_name = su_face.material ? su_face.material.name.to_s : (args['default_face_mat'] || 'MAT622__Metal__Extrusion__MillAluminium').to_s
                mat_counts[mat_name] += 1 unless mat_name.empty?

                face_slot = su_face.respond_to?(:get_attribute) ? su_face.get_attribute(NA_DETAIL_ATTR_DICT, 'SlotTag') : nil
                slot_tag  = slot_map[reg_id] || slot_map[mat_name] || face_slot || args['slot_tag']

                reg_hash = {
                    'Region__Id'          => reg_id,
                    'Region__Material'    => mat_name,
                    'Region__SlotTag'     => slot_tag ? slot_tag.to_s : nil,
                    'Region__OuterRingMm' => outer_ccw,
                    'Region__HoleRingsMm' => holes_cw,
                    'Region__VerticesMm'  => verts_2d,
                    'Region__Triangles'   => tris,
                    'Region__AreaSqMm'    => area_sq_mm
                }
                regions << reg_hash

                ([outer_ccw] + holes_cw).each do |ring|
                    ring.each_with_index do |p0, k|
                        p1 = ring[(k + 1) % ring.length]
                        all_xs << p0[0]
                        all_ys << p0[1]

                        lantern_paths << {
                            'PathType'   => 'Line',
                            'VertexName' => '',
                            'Start_mm'   => { 'X' => p0[0], 'Y' => p0[1] },
                            'End_mm'     => { 'X' => p1[0], 'Y' => p1[1] }
                        }

                        skey = seg2_key.call(p0, p1)
                        next if seen_perim[skey]
                        seen_perim[skey] = true

                        c_info = chord_2d_meta[skey] || {}
                        v_info = vert_edge_meta[pt2_key.call(p0[0], p0[1])]
                        is_soft   = v_info ? v_info[:soft]   : !!c_info[:soft]
                        is_smooth = v_info ? v_info[:smooth] : !!c_info[:smooth]
                        is_hidden = !!c_info[:hidden]

                        pe = {
                            'Edge__StartMm'     => p0,
                            'Edge__EndMm'       => p1,
                            'Edge__Material'    => (c_info[:mat] || (v_info && v_info[:mat]) || 'MTE102__LineColour__SoftBlack__L20').to_s,
                            'Edge__ColourHex'   => (c_info[:hex] || (v_info && v_info[:hex]) || '#333333').to_s,
                            'Edge__IsDisplayed' => !is_hidden,
                            'Edge__IsSoft'      => is_soft,
                            'Edge__IsSmooth'    => is_smooth,
                            'Edge__IsHidden'    => is_hidden
                        }
                        if v_info
                            pe['Edge__StartVertexIsSoft']    = !!v_info[:soft]
                            pe['Edge__StartVertexIsSmooth']  = !!v_info[:smooth]
                            pe['Edge__StartVertexIsHidden']  = !!v_info[:hidden]
                            pe['Edge__StartVertexMaterial']  = v_info[:mat].to_s
                            pe['Edge__StartVertexColourHex'] = v_info[:hex].to_s
                        end
                        perim_edges << pe
                    end
                end
            end

            min_x = all_xs.empty? ? 0.0 : all_xs.min.round(3)
            max_x = all_xs.empty? ? 0.0 : all_xs.max.round(3)
            min_y = all_ys.empty? ? 0.0 : all_ys.min.round(3)
            max_y = all_ys.empty? ? 0.0 : all_ys.max.round(3)
            w_mm  = (max_x - min_x).round(3)
            d_mm  = (max_y - min_y).round(3)

            default_mat  = mat_counts.empty?  ? 'MAT622__Metal__Extrusion__MillAluminium' : mat_counts.max_by { |_, c| c }[0]
            default_edge = edge_counts.empty? ? 'MTE102__LineColour__SoftBlack__L20'      : edge_counts.max_by { |_, c| c }[0]

            profile_2d = {
                'Profile__SectionFrame'          => 'AcrossX_OutwardY_DatumOrigin',
                'Profile__Units'                 => 'mm',
                'Profile__OriginPointMm'         => [0.0, 0.0],
                'Profile__ReferenceStubLengthMm' => stub_detected,
                'Profile__BoundsMm'              => {
                    'MinMm'          => [min_x, min_y],
                    'MaxMm'          => [max_x, max_y],
                    'WidthAcrossMm'  => w_mm,
                    'DepthOutwardMm' => d_mm
                },
                'Profile__Regions'               => regions,
                'Profile__PerimeterEdges'        => perim_edges,
                'LanternCompat__Plan2dPaths'     => lantern_paths
            }

            lantern_plan_top = {
                'Na__View__SourceSceneName' => 'FixedAxis__TopPlan',
                'Na__View__ViewDirection'   => '-Z',
                'Na__Geometry__OriginNote'  => 'Local 0,0 = 00__OriginPoint centre on shared Vale 03 - Datum.',
                'Na__Geometry__CoordSystem' => 'View plane | X=Across, Y=Outward | Units=mm',
                'Na__Geometry__BoundingBox' => {
                    'Na__Geometry__MinX_mm'   => min_x,
                    'Na__Geometry__MaxX_mm'   => max_x,
                    'Na__Geometry__MinY_mm'   => min_y,
                    'Na__Geometry__MaxY_mm'   => max_y,
                    'Na__Geometry__Width_mm'  => w_mm,
                    'Na__Geometry__Height_mm' => d_mm
                },
                'Na__Geometry__Counts' => {
                    'Na__Geometry__EdgeCount'    => lantern_paths.length,
                    'Na__Geometry__ArcCount'     => 0,
                    'Na__Geometry__LineCount'    => lantern_paths.length,
                    'Na__Geometry__PolygonCount' => regions.length,
                    'Na__Geometry__CircleCount'  => 0
                },
                'Na__Geometry__Paths' => lantern_paths
            }

            [profile_2d, lantern_plan_top, default_mat, default_edge, warnings]
        end


        def self.Na__ComponentEditorTools__BuildGeometry3dFromProfileSweep(profile_doc, sweep_spec, slot_overrides = nil)
            empty_geom = {
                'Geometry__Mode'        => 'InlineMesh3d',
                'Geometry__GlbMeshUrl'  => nil,
                'Geometry__GlbLinesUrl' => nil,
                'Geometry__VerticesMm'  => [],
                'Geometry__Normals'     => [],
                'Geometry__Uvs'         => [],
                'Geometry__Faces'       => [],
                'Geometry__Edges'       => []
            }
            return empty_geom unless profile_doc.is_a?(Hash)

            prof = profile_doc['DetailAsset__Record__Profile2d']
            return empty_geom unless prof.is_a?(Hash) && prof['Profile__Regions'].is_a?(Array) && !prof['Profile__Regions'].empty?

            spec       = profile_doc['DetailAsset__Record__Specification'] || {}
            swp        = sweep_spec.is_a?(Hash) ? self.Na__ComponentEditorTools__StringKeys(sweep_spec) : {}
            stub_len   = (prof['Profile__ReferenceStubLengthMm'] || 300.0).to_f
            start_mm   = Array(swp['Sweep__StartSuMm'] || [0.0, 0.0, 0.0]).map(&:to_f)
            end_mm     = Array(swp['Sweep__EndSuMm']   || [0.0, 0.0, stub_len]).map(&:to_f)
            dx         = end_mm[0] - start_mm[0]
            dy         = end_mm[1] - start_mm[1]
            dz         = end_mm[2] - start_mm[2]
            len_mm     = Math.sqrt(dx * dx + dy * dy + dz * dz)
            return empty_geom if len_mm < 0.5

            vec_cross = lambda { |a, b| [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]] }
            vec_dot   = lambda { |a, b| a[0] * b[0] + a[1] * b[1] + a[2] * b[2] }
            vec_norm  = lambda do |v, fb|
                l = Math.sqrt(v[0] * v[0] + v[1] * v[1] + v[2] * v[2])
                l < 1.0e-9 ? fb.dup : [v[0] / l, v[1] / l, v[2] / l]
            end

            along   = [dx / len_mm, dy / len_mm, dz / len_mm]
            raw_up  = swp['Sweep__UpSuVector'].is_a?(Array) && swp['Sweep__UpSuVector'].length == 3 ? swp['Sweep__UpSuVector'].map(&:to_f) : [0.0, 0.0, 1.0]
            up_unit = vec_norm.call(raw_up, [0.0, 0.0, 1.0])
            up_ref  = vec_dot.call(along, up_unit).abs > 0.999 ? (along[1].abs > 0.9 ? [0.0, 0.0, 1.0] : [0.0, 1.0, 0.0]) : up_unit
            across0 = vec_norm.call(vec_cross.call(up_ref, along), [1.0, 0.0, 0.0])
            outward = vec_norm.call(vec_cross.call(along, across0), [0.0, 1.0, 0.0])
            flipped = !!swp['Sweep__FlipAcrossX']
            across  = flipped ? [-across0[0], -across0[1], -across0[2]] : across0

            off_raw = swp['Sweep__DatumOffsetMm']
            off_x   = off_raw.is_a?(Array) ? off_raw[0].to_f : 0.0
            off_y   = off_raw.is_a?(Array) ? off_raw[1].to_f : off_raw.to_f

            parse_plane = lambda do |pl, is_end|
                next nil unless pl.is_a?(Hash)
                pl_s = self.Na__ComponentEditorTools__StringKeys(pl)
                pt   = pl_s['PointSuMm'] || pl_s['Point']
                nv   = pl_s['NormalSuVector'] || pl_s['Normal']
                next nil unless pt.is_a?(Array) && pt.length == 3 && nv.is_a?(Array) && nv.length == 3
                un    = vec_norm.call(nv.map(&:to_f), along)
                denom = vec_dot.call(along, un)
                next nil if denom.abs < 0.05
                out_n = ((denom > 0.0) == is_end) ? un : [-un[0], -un[1], -un[2]]
                { :pt => pt.map(&:to_f), :un => un, :denom => denom, :out_n => out_n }
            end

            start_pl    = parse_plane.call(swp['Sweep__StartCutPlane'], false)
            end_pl      = parse_plane.call(swp['Sweep__EndCutPlane'],   true)
            n_start_out = start_pl ? start_pl[:out_n] : [-along[0], -along[1], -along[2]]
            n_end_out   = end_pl   ? end_pl[:out_n]   : [along[0],  along[1],  along[2]]

            proj_pt = lambda do |orig, sx, sy, pl|
                px = orig[0] + across[0] * sx + outward[0] * sy
                py = orig[1] + across[1] * sx + outward[1] * sy
                pz = orig[2] + across[2] * sx + outward[2] * sy
                if pl
                    num   = (pl[:pt][0] - px) * pl[:un][0] + (pl[:pt][1] - py) * pl[:un][1] + (pl[:pt][2] - pz) * pl[:un][2]
                    slide = num / pl[:denom]
                    px += along[0] * slide
                    py += along[1] * slide
                    pz += along[2] * slide
                end
                [px, py, pz]
            end

            pt2_key  = lambda { |pt| "#{(pt[0].to_f * 50.0).round}:#{(pt[1].to_f * 50.0).round}" }
            seg2_key = lambda do |a, b|
                ka = pt2_key.call(a); kb = pt2_key.call(b)
                ka < kb ? "#{ka}|#{kb}" : "#{kb}|#{ka}"
            end
            seg3_key = lambda do |a, b|
                ka = "#{(a[0] * 20).round},#{(a[1] * 20).round},#{(a[2] * 20).round}"
                kb = "#{(b[0] * 20).round},#{(b[1] * 20).round},#{(b[2] * 20).round}"
                ka < kb ? "#{ka}|#{kb}" : "#{kb}|#{ka}"
            end

            perim_by_chord = {}
            perim_by_start = {}
            Array(prof['Profile__PerimeterEdges']).each do |pe|
                next unless pe.is_a?(Hash) && pe['Edge__StartMm'].is_a?(Array) && pe['Edge__EndMm'].is_a?(Array)
                perim_by_chord[seg2_key.call(pe['Edge__StartMm'], pe['Edge__EndMm'])] = pe
                perim_by_start[pt2_key.call(pe['Edge__StartMm'])] = pe
            end

            slot_map = {}
            slot_map.merge!(self.Na__ComponentEditorTools__StringKeys(swp['Sweep__SlotMaterials'])) if swp['Sweep__SlotMaterials'].is_a?(Hash)
            slot_map.merge!(self.Na__ComponentEditorTools__StringKeys(slot_overrides)) if slot_overrides.is_a?(Hash)

            def_face_mat = (spec['Spec__DefaultFaceMat'] || 'MAT310__Paint__ValeCard__ValeWhite').to_s
            def_edge_mat = (spec['Spec__DefaultEdgeMat'] || 'MTE102__LineColour__SoftBlack__L20').to_s
            show_start_e = swp.fetch('Sweep__ShowStartCapEdges', true) != false
            show_end_e   = swp.fetch('Sweep__ShowEndCapEdges',   true) != false

            verts_mm     = []
            norms_out    = []
            uvs_out      = []
            faces_by_mat = Hash.new { |h, k| h[k] = [] }
            edges_out    = []
            seen_edges3  = {}

            push_v = lambda do |pt, nrm, u, v|
                idx = verts_mm.length
                verts_mm  << [pt[0].round(3), pt[1].round(3), pt[2].round(3)]
                norms_out << [nrm[0].round(6), nrm[1].round(6), nrm[2].round(6)]
                uvs_out   << [u.round(4), v.round(4)]
                idx
            end

            push_e3 = lambda do |ps, pe, emat, ehex, soft, smooth, hid, disp|
                next if Math.sqrt((pe[0] - ps[0])**2 + (pe[1] - ps[1])**2 + (pe[2] - ps[2])**2) < 0.05
                k3 = seg3_key.call(ps, pe)
                next if seen_edges3[k3]
                seen_edges3[k3] = true
                edges_out << {
                    'Edge__StartMm'     => [ps[0].round(3), ps[1].round(3), ps[2].round(3)],
                    'Edge__EndMm'       => [pe[0].round(3), pe[1].round(3), pe[2].round(3)],
                    'Edge__Material'    => (emat || def_edge_mat).to_s,
                    'Edge__ColourHex'   => (ehex || '#333333').to_s,
                    'Edge__IsSoft'      => !!soft,
                    'Edge__IsSmooth'    => !!smooth,
                    'Edge__IsHidden'    => !!hid,
                    'Edge__IsDisplayed' => !!disp
                }
            end

            axial_m = lambda do |pt|
                ((pt[0] - start_mm[0]) * along[0] + (pt[1] - start_mm[1]) * along[1] + (pt[2] - start_mm[2]) * along[2]) * 0.001
            end

            Array(prof['Profile__Regions']).each do |reg|
                next unless reg.is_a?(Hash)
                stag     = reg['Region__SlotTag'].to_s
                mat_name = (!stag.empty? && slot_map[stag]) || reg['Region__Material'] || def_face_mat
                outer_r  = self.Na__ComponentEditorTools__CleanRing2d(reg['Region__OuterRingMm'], true)
                next if outer_r.length < 3
                holes_r  = Array(reg['Region__HoleRingsMm']).map { |hr| self.Na__ComponentEditorTools__CleanRing2d(hr, false) }.reject { |hr| hr.length < 3 }

                cap_v2 = reg['Region__VerticesMm']
                cap_tr = reg['Region__Triangles']
                if !cap_v2.is_a?(Array) || !cap_tr.is_a?(Array) || cap_v2.length < 3 || cap_tr.length < 3
                    cap_v2, cap_tr = self.Na__ComponentEditorTools__TriangulateProfileRegion2d(outer_r, holes_r)
                end

                if cap_v2.length >= 3 && cap_tr.length >= 3
                    s_cap_ix = []
                    e_cap_ix = []
                    cap_v2.each do |cv|
                        sx = cv[0].to_f + off_x
                        sy = cv[1].to_f + off_y
                        pn = proj_pt.call(start_mm, sx, sy, start_pl)
                        pf = proj_pt.call(end_mm,   sx, sy, end_pl)
                        s_cap_ix << push_v.call(pn, n_start_out, sx * 0.001, sy * 0.001)
                        e_cap_ix << push_v.call(pf, n_end_out,   sx * 0.001, sy * 0.001)
                    end
                    t = 0
                    while t + 2 < cap_tr.length
                        ia = cap_tr[t].to_i; ib = cap_tr[t + 1].to_i; ic = cap_tr[t + 2].to_i
                        if ia < cap_v2.length && ib < cap_v2.length && ic < cap_v2.length
                            if flipped
                                faces_by_mat[mat_name].concat([s_cap_ix[ia], s_cap_ix[ib], s_cap_ix[ic]])
                                faces_by_mat[mat_name].concat([e_cap_ix[ic], e_cap_ix[ib], e_cap_ix[ia]])
                            else
                                faces_by_mat[mat_name].concat([s_cap_ix[ic], s_cap_ix[ib], s_cap_ix[ia]])
                                faces_by_mat[mat_name].concat([e_cap_ix[ia], e_cap_ix[ib], e_cap_ix[ic]])
                            end
                        end
                        t += 3
                    end
                end

                ([outer_r] + holes_r).each do |ring|
                    m = ring.length
                    next if m < 3
                    near_pts    = Array.new(m)
                    far_pts     = Array.new(m)
                    perim_u     = Array.new(m + 1, 0.0)
                    chord_edges = Array.new(m)

                    m.times do |k|
                        p2 = ring[k]; pn2 = ring[(k + 1) % m]
                        sx = p2[0] + off_x; sy = p2[1] + off_y
                        near_pts[k]    = proj_pt.call(start_mm, sx, sy, start_pl)
                        far_pts[k]     = proj_pt.call(end_mm,   sx, sy, end_pl)
                        perim_u[k + 1] = perim_u[k] + Math.hypot(pn2[0] - p2[0], pn2[1] - p2[1]) * 0.001
                        chord_edges[k] = perim_by_chord[seg2_key.call(p2, pn2)]
                    end

                    quad_norms = Array.new(m)
                    m.times do |k|
                        kn   = (k + 1) % m
                        eseg = [near_pts[kn][0] - near_pts[k][0], near_pts[kn][1] - near_pts[k][1], near_pts[kn][2] - near_pts[k][2]]
                        eax  = [far_pts[k][0]   - near_pts[k][0], far_pts[k][1]   - near_pts[k][1], far_pts[k][2]   - near_pts[k][2]]
                        rn   = flipped ? vec_cross.call(eax, eseg) : vec_cross.call(eseg, eax)
                        quad_norms[k] = vec_norm.call(rn, outward)
                    end

                    v_smooth = Array.new(m, false)
                    v_meta   = Array.new(m)
                    m.times do |k|
                        kp      = (k - 1) % m
                        ep      = chord_edges[kp]
                        ec      = chord_edges[k]
                        bystart = perim_by_start[pt2_key.call(ring[k])] || ec || ep
                        v_meta[k] = bystart
                        v_smooth[k] = if bystart && (bystart['Edge__StartVertexIsSmooth'] == true || bystart['Edge__StartVertexIsSmooth'] == false)
                                          bystart['Edge__StartVertexIsSmooth']
                                      else
                                          !!(ep && ep['Edge__IsSmooth'] && ec && ec['Edge__IsSmooth'])
                                      end
                    end

                    m.times do |k|
                        kp = (k - 1) % m
                        kn = (k + 1) % m
                        nl = v_smooth[k]  ? vec_norm.call([quad_norms[kp][0] + quad_norms[k][0],  quad_norms[kp][1] + quad_norms[k][1],  quad_norms[kp][2] + quad_norms[k][2]],  quad_norms[k]) : quad_norms[k]
                        nr = v_smooth[kn] ? vec_norm.call([quad_norms[k][0]  + quad_norms[kn][0], quad_norms[k][1]  + quad_norms[kn][1], quad_norms[k][2]  + quad_norms[kn][2]], quad_norms[k]) : quad_norms[k]

                        in0 = push_v.call(near_pts[k],  nl, perim_u[k],     axial_m.call(near_pts[k]))
                        in1 = push_v.call(near_pts[kn], nr, perim_u[k + 1], axial_m.call(near_pts[kn]))
                        if1 = push_v.call(far_pts[kn],  nr, perim_u[k + 1], axial_m.call(far_pts[kn]))
                        if0 = push_v.call(far_pts[k],   nl, perim_u[k],     axial_m.call(far_pts[k]))

                        if flipped
                            faces_by_mat[mat_name].concat([in0, if1, in1, in0, if0, if1])
                        else
                            faces_by_mat[mat_name].concat([in0, in1, if1, in0, if1, if0])
                        end

                        vm       = v_meta[k]
                        ep       = chord_edges[kp]
                        both_sft = !!(ep && ep['Edge__IsSoft'] && vm && vm['Edge__IsSoft'])
                        l_soft   = (vm && (vm['Edge__StartVertexIsSoft'] == true || vm['Edge__StartVertexIsSoft'] == false)) ? vm['Edge__StartVertexIsSoft'] : (v_smooth[k] || both_sft)
                        l_hid    = (vm && (vm['Edge__StartVertexIsHidden'] == true || vm['Edge__StartVertexIsHidden'] == false)) ? vm['Edge__StartVertexIsHidden'] : !!(vm && vm['Edge__IsHidden'])
                        l_disp   = !l_soft && !l_hid && (!vm || vm['Edge__IsDisplayed'] != false)
                        l_mat    = vm && (vm['Edge__StartVertexMaterial'] || vm['Edge__Material'])
                        l_hex    = vm && (vm['Edge__StartVertexColourHex'] || vm['Edge__ColourHex'])
                        push_e3.call(near_pts[k], far_pts[k], l_mat, l_hex, l_soft, v_smooth[k], l_hid, l_disp)

                        ce      = chord_edges[k]
                        cap_hid = !!(ce && ce['Edge__IsHidden'])
                        c_mat   = ce && ce['Edge__Material']
                        c_hex   = ce && ce['Edge__ColourHex']
                        push_e3.call(near_pts[k], near_pts[kn], c_mat, c_hex, false, false, false, true) if show_start_e && !cap_hid
                        push_e3.call(far_pts[k],  far_pts[kn],  c_mat, c_hex, false, false, false, true) if show_end_e   && !cap_hid
                    end
                end
            end

            faces_out = faces_by_mat.map do |mname, idxs|
                { 'Face__Indices' => idxs, 'Face__Material' => mname, 'Face__IsHidden' => false }
            end

            {
                'Geometry__Mode'        => 'InlineMesh3d',
                'Geometry__GlbMeshUrl'  => nil,
                'Geometry__GlbLinesUrl' => nil,
                'Geometry__VerticesMm'  => verts_mm,
                'Geometry__Normals'     => norms_out,
                'Geometry__Uvs'         => uvs_out,
                'Geometry__Faces'       => faces_out,
                'Geometry__Edges'       => edges_out
            }
        end

        # endregion -------------------------------------------------------------------


        def self.Na__ComponentEditorTools__ExtractRotJoint(rot_ent, origin_pt, target_uid, index_num)
            sub = rot_ent.is_a?(Sketchup::Group) ? rot_ent.entities : rot_ent.definition.entities
            longest = sub.grep(Sketchup::Edge).max_by(&:length)
            return nil unless longest

            xf = rot_ent.transformation
            p1 = longest.start.position.transform(xf)
            p2 = longest.end.position.transform(xf)
            dx = (p2.x - p1.x).to_f
            dy = (p2.y - p1.y).to_f
            dz = (p2.z - p1.z).to_f
            len = Math.sqrt(dx * dx + dy * dy + dz * dz)
            return nil if len < 1.0e-5

            pivot_mm = [
                ((p1.x - origin_pt.x) * NA_INCH_TO_MM).round(2),
                ((p1.y - origin_pt.y) * NA_INCH_TO_MM).round(2),
                ((p1.z - origin_pt.z) * NA_INCH_TO_MM).round(2)
            ]
            axis_vec = [(dx / len).round(4), (dy / len).round(4), (dz / len).round(4)]
            raw_lbl  = rot_ent.name.to_s.empty? ? 'Hinge Opening' : self.Na__ComponentEditorTools__HumanizeSlug(rot_ent.name.to_s)

            {
                'Joint__Id'                => "JNT-ROT-#{format('%02d', index_num)}",
                'Joint__Label'             => raw_lbl,
                'Joint__PromptLabel'       => 'Click casement to open or shut',
                'Joint__Type'              => 'HingePivot',
                'Joint__TargetNodeUid'     => target_uid,
                'Joint__PivotPointSuMm'    => pivot_mm,
                'Joint__AxisSuVector'      => axis_vec,
                'Joint__MinAngleDeg'       => 0.0,
                'Joint__MaxAngleDeg'       => 80.0,
                'Joint__DefaultAngleDeg'   => 0.0,
                'Joint__DurationMs'        => 650,
                'Joint__ClientInteractive' => true
            }
        end

# endregion -------------------------------------------------------------------


# -----------------------------------------------------------------------------
# REGION | Reverse Reconstruction Helpers (Detail Library JSON -> SketchUp)
# -----------------------------------------------------------------------------

        def self.Na__ComponentEditorTools__PopulateMeshEntities(entities, model, geom, spec, palette)
            verts = Array(geom['Geometry__VerticesMm'])
            faces = Array(geom['Geometry__Faces'])
            edges = Array(geom['Geometry__Edges'])

            pts_inch = verts.map do |v|
                Geom::Point3d.new(v[0].to_f * NA_MM_TO_INCH, v[1].to_f * NA_MM_TO_INCH, v[2].to_f * NA_MM_TO_INCH)
            end

            # 1. Build faces (merging adjacent coplanar triangle pairs when they form clean quads)
            faces.each do |f_rec|
                idx_list = Array(f_rec['Face__Indices']).map(&:to_i)
                mat_name = (f_rec['Face__Material'] || spec['Spec__DefaultFaceMat']).to_s
                su_mat   = self.Na__ComponentEditorTools__EnsureMaterial(model, mat_name, palette)
                is_hid   = !!f_rec['Face__IsHidden']

                loops = self.Na__ComponentEditorTools__TrianglesToPolygons(idx_list, pts_inch)
                loops.each do |pt_loop|
                    next if pt_loop.length < 3
                    begin
                        su_face = entities.add_face(pt_loop)
                        if su_face && su_face.valid?
                            su_face.material      = su_mat if su_mat
                            su_face.back_material = su_mat if su_mat
                            su_face.hidden        = true if is_hid
                        end
                    rescue StandardError
                        # Skip duplicate/degenerate triangle without aborting the open operation
                    end
                end
            end

            # 2. Style real edges and add any loose edges from Geometry__Edges
            edge_lookup = {}
            entities.grep(Sketchup::Edge).each do |su_edge|
                k = self.Na__ComponentEditorTools__EdgeEndsKey(su_edge.start.position, su_edge.end.position)
                edge_lookup[k] = su_edge
            end

            authored_keys = {}
            edges.each do |e_rec|
                s = Array(e_rec['Edge__StartMm'])
                e = Array(e_rec['Edge__EndMm'])
                next unless s.length == 3 && e.length == 3
                p1 = Geom::Point3d.new(s[0].to_f * NA_MM_TO_INCH, s[1].to_f * NA_MM_TO_INCH, s[2].to_f * NA_MM_TO_INCH)
                p2 = Geom::Point3d.new(e[0].to_f * NA_MM_TO_INCH, e[1].to_f * NA_MM_TO_INCH, e[2].to_f * NA_MM_TO_INCH)
                next if p1 == p2

                k = self.Na__ComponentEditorTools__EdgeEndsKey(p1, p2)
                authored_keys[k] = true
                su_edge = edge_lookup[k]
                if su_edge.nil? && e_rec.fetch('Edge__IsDisplayed', true)
                    su_edge = entities.add_line(p1, p2)
                    edge_lookup[k] = su_edge if su_edge
                end
                next unless su_edge && su_edge.valid?

                su_edge.soft   = !!e_rec['Edge__IsSoft']
                su_edge.smooth = !!e_rec['Edge__IsSmooth']
                su_edge.hidden = !!e_rec['Edge__IsHidden']
                emat_name      = (e_rec['Edge__Material'] || spec['Spec__DefaultEdgeMat']).to_s
                su_emat        = self.Na__ComponentEditorTools__EnsureMaterial(model, emat_name, palette, e_rec['Edge__ColourHex'])
                su_edge.material = su_emat if su_emat
            end

            unless authored_keys.empty?
                entities.grep(Sketchup::Edge).each do |su_edge|
                    k = self.Na__ComponentEditorTools__EdgeEndsKey(su_edge.start.position, su_edge.end.position)
                    next if authored_keys[k]
                    if su_edge.faces.length == 2 && su_edge.faces[0].normal.parallel?(su_edge.faces[1].normal)
                        su_edge.soft   = true
                        su_edge.smooth = true
                    end
                end
            end
        end


        def self.Na__ComponentEditorTools__BuildAssetDefinitionInModel(model, doc, palette, rebuild_existing = false)
            ident    = doc['DetailAsset__Record__Identity'] || {}
            spec     = doc['DetailAsset__Record__Specification'] || {}
            geom     = doc['DetailAsset__Record__Geometry3d'] || {}
            if Array(geom['Geometry__VerticesMm']).empty? && doc['DetailAsset__Record__Profile2d'].is_a?(Hash)
                stub_l = (doc.dig('DetailAsset__Record__Profile2d', 'Profile__ReferenceStubLengthMm') || 300.0).to_f
                geom   = self.Na__ComponentEditorTools__BuildGeometry3dFromProfileSweep(doc, {
                    'Sweep__StartSuMm'  => [0.0, 0.0, 0.0],
                    'Sweep__EndSuMm'    => [0.0, 0.0, stub_l],
                    'Sweep__UpSuVector' => [0.0, 1.0, 0.0]
                })
            end
            vale_id  = ident['Identity__ValeId'].to_s
            slug     = ident['Identity__Slug'].to_s
            def_name = slug.empty? ? vale_id : "#{vale_id}__#{slug}__"

            existing = model.definitions[def_name]
            if existing && !rebuild_existing && existing.entities.length > 0
                return existing
            end

            definition = existing || model.definitions.add(def_name)
            definition.entities.clear! if existing

            self.Na__ComponentEditorTools__PopulateMeshEntities(definition.entities, model, geom, spec, palette)

            # 3. Add 00__OriginPoint marker group and stamp string attributes (Trap 43)
            self.Na__ComponentEditorTools__AddOriginMarker(definition.entities)
            definition.set_attribute(NA_DETAIL_ATTR_DICT, 'ValeId', vale_id)
            definition.set_attribute(NA_DETAIL_ATTR_DICT, 'Tier',   ident['Identity__Tier'].to_s)
            definition.set_attribute(NA_DETAIL_ATTR_DICT, 'Name',   ident['Identity__Name'].to_s)
            definition
        end


        def self.Na__ComponentEditorTools__BuildAssemblyDefinitionInModel(model, doc, built_defs_by_id, palette, part_docs = {})
            ident    = doc['DetailAssembly__Record__Identity'] || {}
            vale_id  = ident['Identity__ValeId'].to_s
            raw_name = ident['Identity__Name'].to_s.gsub(/[^A-Za-z0-9]+/, '')
            def_name = "#{vale_id}__#{raw_name}__"

            existing   = model.definitions[def_name]
            definition = existing || model.definitions.add(def_name)
            definition.entities.clear! if existing

            group_entities_by_uid = { nil => definition.entities, '' => definition.entities }

            # Pass 1: Create SubAssemblyGroup / AnimatedSubAssembly containers
            Array(doc['DetailAssembly__Record__Nodes']).each do |node|
                kind = node['Node__Kind'].to_s
                next unless %w[SubAssemblyGroup AnimatedSubAssembly].include?(kind)
                uid        = node['Node__Uid'].to_s
                parent_uid = node['Node__ParentUid']
                host_ents  = group_entities_by_uid[parent_uid] || definition.entities

                grp = host_ents.add_group
                grp.name = "#{uid}__#{node['Node__Label'].to_s.gsub(/[^A-Za-z0-9_]+/, '_')}"
                grp.transformation = self.Na__ComponentEditorTools__ComposeTransformSu(
                    node['Node__PositionSuMm'],
                    node['Node__RotationSuDeg'],
                    node['Node__Scale']
                )
                group_entities_by_uid[uid] = grp.entities
            end

            # Pass 2: Place ComponentInstance, ProductInstance & ProfileSweepInstance nodes
            Array(doc['DetailAssembly__Record__Nodes']).each do |node|
                kind = node['Node__Kind'].to_s
                next if %w[SubAssemblyGroup AnimatedSubAssembly].include?(kind)
                ref_id     = node['Node__RefValeId'].to_s
                parent_uid = node['Node__ParentUid']
                host_ents  = group_entities_by_uid[parent_uid] || definition.entities
                xf         = self.Na__ComponentEditorTools__ComposeTransformSu(
                    node['Node__PositionSuMm'],
                    node['Node__RotationSuDeg'],
                    node['Node__Scale']
                )

                if kind == 'ProfileSweepInstance' && node['Node__Sweep'].is_a?(Hash)
                    p_entry = part_docs[ref_id]
                    p_doc   = p_entry && p_entry[:doc]
                    next unless p_doc.is_a?(Hash)

                    swept_geom = self.Na__ComponentEditorTools__BuildGeometry3dFromProfileSweep(
                        p_doc, node['Node__Sweep'], node['Node__SlotMaterials']
                    )
                    next if Array(swept_geom['Geometry__VerticesMm']).empty?

                    swp_def_name = "#{ref_id}__#{node['Node__Uid']}__Swept"
                    swp_def      = model.definitions[swp_def_name] || model.definitions.add(swp_def_name)
                    swp_def.entities.clear!
                    p_spec = p_doc['DetailAsset__Record__Specification'] || {}
                    self.Na__ComponentEditorTools__PopulateMeshEntities(swp_def.entities, model, swept_geom, p_spec, palette)

                    inst      = host_ents.add_instance(swp_def, xf)
                    inst.name = "#{node['Node__Uid']}__#{node['Node__Label'].to_s.gsub(/\s+/, '_')}"
                    inst.set_attribute(NA_DETAIL_ATTR_DICT, 'NodeUid',     node['Node__Uid'].to_s)
                    inst.set_attribute(NA_DETAIL_ATTR_DICT, 'NodeKind',    'ProfileSweepInstance')
                    inst.set_attribute(NA_DETAIL_ATTR_DICT, 'RefValeId',   ref_id)
                    inst.set_attribute(NA_DETAIL_ATTR_DICT, 'Node__Sweep', JSON.generate(node['Node__Sweep']))
                else
                    child_def = built_defs_by_id[ref_id]
                    next unless child_def
                    inst      = host_ents.add_instance(child_def, xf)
                    inst.name = "#{node['Node__Uid']}__#{node['Node__Label'].to_s.gsub(/\s+/, '_')}"
                    inst.set_attribute(NA_DETAIL_ATTR_DICT, 'NodeUid',   node['Node__Uid'].to_s)
                    inst.set_attribute(NA_DETAIL_ATTR_DICT, 'NodeKind',  kind)
                    inst.set_attribute(NA_DETAIL_ATTR_DICT, 'RefValeId', ref_id)
                end
            end

            # Pass 3: Add ROT### hinge axis helper groups so human SketchUp authors see pivot lines
            joints = Array(doc.dig('DetailAssembly__Record__Kinematics', 'Kinematics__Joints'))
            joints.each_with_index do |jnt, idx|
                next unless jnt['Joint__Type'].to_s == 'HingePivot'
                piv  = Array(jnt['Joint__PivotPointSuMm'] || [0.0, 0.0, 0.0]).map(&:to_f)
                axis = Array(jnt['Joint__AxisSuVector']   || [0.0, 0.0, 1.0]).map(&:to_f)
                p1   = Geom::Point3d.new(piv[0] * NA_MM_TO_INCH, piv[1] * NA_MM_TO_INCH, piv[2] * NA_MM_TO_INCH)
                p2   = Geom::Point3d.new(
                    (piv[0] + axis[0] * 180.0) * NA_MM_TO_INCH,
                    (piv[1] + axis[1] * 180.0) * NA_MM_TO_INCH,
                    (piv[2] + axis[2] * 180.0) * NA_MM_TO_INCH
                )
                rot_grp      = definition.entities.add_group
                rot_grp.name = "ROT#{format('%03d', idx + 1)}__#{jnt['Joint__Id']}"
                rot_grp.entities.add_line(p1, p2)
            end

            self.Na__ComponentEditorTools__AddOriginMarker(definition.entities)
            definition.set_attribute(NA_DETAIL_ATTR_DICT, 'ValeId', vale_id)
            definition.set_attribute(NA_DETAIL_ATTR_DICT, 'Tier',   'assembly')
            definition.set_attribute(NA_DETAIL_ATTR_DICT, 'Name',   ident['Identity__Name'].to_s)
            definition
        end


        def self.Na__ComponentEditorTools__TrianglesToPolygons(idx_list, pts_inch)
            loops = []
            i = 0
            while i + 2 < idx_list.length
                a0 = idx_list[i]
                a1 = idx_list[i + 1]
                a2 = idx_list[i + 2]
                if i + 5 < idx_list.length
                    b0 = idx_list[i + 3]
                    b1 = idx_list[i + 4]
                    b2 = idx_list[i + 5]
                    if b0 == a0 && b1 == a2 && pts_inch[a0] && pts_inch[a1] && pts_inch[a2] && pts_inch[b2]
                        quad = self.Na__ComponentEditorTools__DedupeLoop([pts_inch[a0], pts_inch[a1], pts_inch[a2], pts_inch[b2]])
                        if quad.length == 4 && self.Na__ComponentEditorTools__PlanarQuad?(quad)
                            loops << quad
                            i += 6
                            next
                        end
                    end
                end
                tri = self.Na__ComponentEditorTools__DedupeLoop([pts_inch[a0], pts_inch[a1], pts_inch[a2]].compact)
                loops << tri if tri.length == 3
                i += 3
            end
            loops
        end


        def self.Na__ComponentEditorTools__PlanarQuad?(pts)
            v1 = pts[1] - pts[0]
            v2 = pts[2] - pts[0]
            n  = v1 * v2
            return false if n.length < 1.0e-7
            n.normalize!
            ((pts[3] - pts[0]) % n).abs < 1.0e-4
        end


        def self.Na__ComponentEditorTools__DedupeLoop(pts)
            out = []
            pts.each do |pt|
                out << pt if out.empty? || (pt.x - out.last.x).abs > 0.001 || (pt.y - out.last.y).abs > 0.001 || (pt.z - out.last.z).abs > 0.001
            end
            if out.length > 2 && (out.first.x - out.last.x).abs <= 0.001 && (out.first.y - out.last.y).abs <= 0.001 && (out.first.z - out.last.z).abs <= 0.001
                out.pop
            end
            out
        end


        def self.Na__ComponentEditorTools__EdgeEndsKey(p1, p2)
            a = [(p1.x * NA_INCH_TO_MM).round(1), (p1.y * NA_INCH_TO_MM).round(1), (p1.z * NA_INCH_TO_MM).round(1)]
            b = [(p2.x * NA_INCH_TO_MM).round(1), (p2.y * NA_INCH_TO_MM).round(1), (p2.z * NA_INCH_TO_MM).round(1)]
            [a, b].sort
        end


        def self.Na__ComponentEditorTools__AddOriginMarker(entities)
            grp = entities.add_group
            grp.name = NA_ORIGIN_MARKER_NAME
            d = 5.0 * NA_MM_TO_INCH
            grp.entities.add_line(Geom::Point3d.new(-d, 0, 0), Geom::Point3d.new(d, 0, 0))
            grp.entities.add_line(Geom::Point3d.new(0, -d, 0), Geom::Point3d.new(0, d, 0))
            grp.entities.add_line(Geom::Point3d.new(0, 0, -d), Geom::Point3d.new(0, 0, d))
            grp.hidden = true
            grp
        end

# endregion -------------------------------------------------------------------


# -----------------------------------------------------------------------------
# REGION | Transform, DataLib Palette, Index & Columnified JSON Helpers
# -----------------------------------------------------------------------------

        def self.Na__ComponentEditorTools__ComposeTransformSu(pos_mm, rot_deg, scale_xyz)
            pos = Array(pos_mm    || [0.0, 0.0, 0.0]).map(&:to_f)
            rot = Array(rot_deg   || [0.0, 0.0, 0.0]).map(&:to_f)
            scl = Array(scale_xyz || [1.0, 1.0, 1.0]).map(&:to_f)

            origin_o = Geom::Point3d.new(0, 0, 0)
            xf_scale = Geom::Transformation.scaling(origin_o, scl[0], scl[1], scl[2])
            xf_rx    = Geom::Transformation.rotation(origin_o, Geom::Vector3d.new(1, 0, 0), rot[0] * NA_DEG_TO_RAD)
            xf_ry    = Geom::Transformation.rotation(origin_o, Geom::Vector3d.new(0, 1, 0), rot[1] * NA_DEG_TO_RAD)
            xf_rz    = Geom::Transformation.rotation(origin_o, Geom::Vector3d.new(0, 0, 1), rot[2] * NA_DEG_TO_RAD)
            xf_tr    = Geom::Transformation.translation(Geom::Vector3d.new(pos[0] * NA_MM_TO_INCH, pos[1] * NA_MM_TO_INCH, pos[2] * NA_MM_TO_INCH))

            xf_tr * xf_rz * xf_ry * xf_rx * xf_scale
        end


        def self.Na__ComponentEditorTools__DecomposeTransformSu(xf, origin_pt)
            a = xf.to_a
            pos_mm = [
                ((a[12] - origin_pt.x) * NA_INCH_TO_MM).round(3),
                ((a[13] - origin_pt.y) * NA_INCH_TO_MM).round(3),
                ((a[14] - origin_pt.z) * NA_INCH_TO_MM).round(3)
            ]

            sx = Math.sqrt(a[0] * a[0] + a[1] * a[1] + a[2] * a[2])
            sy = Math.sqrt(a[4] * a[4] + a[5] * a[5] + a[6] * a[6])
            sz = Math.sqrt(a[8] * a[8] + a[9] * a[9] + a[10] * a[10])
            det = a[0] * (a[5] * a[10] - a[6] * a[9]) -
                  a[1] * (a[4] * a[10] - a[6] * a[8]) +
                  a[2] * (a[4] * a[9]  - a[5] * a[8])
            sx = -sx if det < 0.0

            inv_sx = sx.abs > 1.0e-8 ? (1.0 / sx) : 1.0
            inv_sy = sy.abs > 1.0e-8 ? (1.0 / sy) : 1.0
            inv_sz = sz.abs > 1.0e-8 ? (1.0 / sz) : 1.0

            r00 = a[0] * inv_sx; r10 = a[1] * inv_sx; r20 = a[2] * inv_sx
            r01 = a[4] * inv_sy; r11 = a[5] * inv_sy; r21 = a[6] * inv_sy
            r02 = a[8] * inv_sz; r12 = a[9] * inv_sz; r22 = a[10] * inv_sz

            sy_clamp = [[-r20, -1.0].max, 1.0].min
            ry = Math.asin(sy_clamp)
            if Math.cos(ry).abs > 1.0e-5
                rx = Math.atan2(r21, r22)
                rz = Math.atan2(r10, r00)
            else
                rx = Math.atan2(-r12, r11)
                rz = 0.0
            end

            rot_deg   = [(rx * NA_RAD_TO_DEG).round(3), (ry * NA_RAD_TO_DEG).round(3), (rz * NA_RAD_TO_DEG).round(3)]
            scale_xyz = [sx.round(4), sy.round(4), sz.round(4)]
            [pos_mm, rot_deg, scale_xyz]
        end


        def self.Na__ComponentEditorTools__LoadDataLibColours
            palette = {}
            plugins_dir = File.expand_path('../..', NA_PLUGIN_ROOT)
            mat_file    = File.join(plugins_dir, 'Na__Common__DataLib__CoreSuEntityStandards', 'Na__DataLib__CoreIndex__Materials__.json')
            edge_file   = File.join(plugins_dir, 'Na__Common__DataLib__CoreSuEntityStandards', 'Na__DataLib__CoreIndex__EdgeMaterials__.json')

            [mat_file, edge_file].each do |fpath|
                next unless File.file?(fpath)
                doc = JSON.parse(File.read(fpath, encoding: 'UTF-8'))
                lib = doc['Na__DataLib__CoreIndex__Materials'] || doc['Na__DataLib__CoreIndex__EdgeMaterials'] || {}
                lib.each_value do |series|
                    next unless series.is_a?(Hash)
                    series.each do |mat_key, cfg|
                        next unless cfg.is_a?(Hash)
                        rgb = cfg['SketchUpRgb'] || cfg['Rgb'] || self.Na__ComponentEditorTools__ParseRgbString(cfg['BaseColorRgb'] || cfg['ColorRgb'])
                        palette[mat_key] = { :rgb => rgb || [220, 220, 220], :opacity => (cfg['Opacity'] || 1.0).to_f }
                    end
                end
            end
            palette
        rescue StandardError
            {}
        end


        def self.Na__ComponentEditorTools__ParseRgbString(val)
            return val.map(&:to_i)[0, 3] if val.is_a?(Array) && val.length >= 3
            m = val.to_s.match(/(\d+)\s*,\s*(\d+)\s*,\s*(\d+)/)
            m ? [m[1].to_i, m[2].to_i, m[3].to_i] : nil
        end


        def self.Na__ComponentEditorTools__EnsureMaterial(model, mat_name, palette, hex_fallback = nil)
            clean = mat_name.to_s.strip
            return nil if clean.empty?
            existing = model.materials[clean]
            return existing if existing

            mat  = model.materials.add(clean)
            spec = palette[clean]
            if spec
                rgb = spec[:rgb]
                mat.color = Sketchup::Color.new(rgb[0], rgb[1], rgb[2])
                mat.alpha = spec[:opacity] if spec[:opacity] && spec[:opacity] < 1.0
            elsif hex_fallback.to_s =~ /\A#([0-9a-fA-F]{6})\z/
                h = Regexp.last_match(1)
                mat.color = Sketchup::Color.new(h[0, 2].to_i(16), h[2, 2].to_i(16), h[4, 2].to_i(16))
            else
                mat.color = Sketchup::Color.new(235, 233, 228)
            end
            mat
        end


        def self.Na__ComponentEditorTools__IoPath(path_str)
            p = path_str.to_s
            return p unless RUBY_PLATFORM =~ /mswin|mingw|cygwin/i
            return p.tr('/', '\\') if p.start_with?('\\\\?\\')
            return "\\\\?\\#{p[4..].tr('/', '\\')}" if p.start_with?('//?/')
            abs   = File.expand_path(p)
            win_p = abs.tr('/', '\\')
            return p if win_p.length < 230
            win_p.start_with?('\\\\') ? "\\\\?\\UNC\\#{win_p[2..]}" : "\\\\?\\#{win_p}"
        end


        def self.Na__ComponentEditorTools__ReadJsonSafe(path_str)
            io_p = self.Na__ComponentEditorTools__IoPath(path_str)
            return nil unless File.file?(io_p)
            JSON.parse(File.read(io_p, encoding: 'UTF-8'))
        rescue StandardError
            nil
        end


        def self.Na__ComponentEditorTools__DirHasExt?(dir_path, exts, expected_stems = [])
            Array(expected_stems).each do |stem|
                exts.each do |ext|
                    cand = File.join(dir_path, "#{stem}__#{ext}")
                    return true if File.file?(self.Na__ComponentEditorTools__IoPath(cand))
                    cand_plain = File.join(dir_path, "#{stem}#{ext}")
                    return true if File.file?(self.Na__ComponentEditorTools__IoPath(cand_plain))
                end
            end
            io_dir = self.Na__ComponentEditorTools__IoPath(dir_path)
            return false unless File.directory?(io_dir)
            Dir.children(io_dir).any? do |name|
                exts.include?(File.extname(name).downcase) &&
                    File.file?(self.Na__ComponentEditorTools__IoPath(File.join(dir_path, name)))
            end
        rescue StandardError
            false
        end


        def self.Na__ComponentEditorTools__DetectThumbnailRel(record_dir, lib_root, vale_id = nil)
            thumb_dir = File.join(record_dir, 'Content__Thumbnails')
            base = File.expand_path(lib_root).tr('\\', '/').sub(%r{/+\z}, '') + '/'
            if vale_id && !vale_id.to_s.empty?
                %w[.webp .png .svg].each do |ext|
                    cand = File.join(thumb_dir, "#{vale_id}__Thumbnail__#{ext}")
                    if File.file?(self.Na__ComponentEditorTools__IoPath(cand))
                        full = File.expand_path(cand).tr('\\', '/')
                        return full[base.length..] if full.start_with?(base)
                    end
                end
            end
            io_dir = self.Na__ComponentEditorTools__IoPath(thumb_dir)
            return nil unless File.directory?(io_dir)
            entries = Dir.children(io_dir).sort
            hit = entries.find { |n| n.downcase.end_with?('.webp') } ||
                  entries.find { |n| n.downcase.end_with?('.png') }  ||
                  entries.find { |n| n.downcase.end_with?('.svg') }
            return nil unless hit
            full = File.expand_path(File.join(thumb_dir, hit)).tr('\\', '/')
            full.start_with?(base) ? full[base.length..] : nil
        rescue StandardError
            nil
        end


        def self.Na__ComponentEditorTools__WalkForRecord(dir_path, vale_id)
            io_dir = self.Na__ComponentEditorTools__IoPath(dir_path)
            return nil unless File.directory?(io_dir)
            prefix = "#{vale_id}__"
            Dir.children(io_dir).sort.each do |name|
                child    = File.join(dir_path, name)
                io_child = self.Na__ComponentEditorTools__IoPath(child)
                if File.directory?(io_child)
                    next if name == 'ServerData__SourceCadFiles' || name == 'Content__Thumbnails'
                    if name.start_with?(prefix)
                        %w[ComponentData__.json ProductData__.json ProfileData__.json AssemblyData__.json FamilyData__.json].each do |sfx|
                            cand = File.join(child, "#{name}__#{sfx}")
                            return cand if File.file?(self.Na__ComponentEditorTools__IoPath(cand))
                        end
                    end
                    hit = self.Na__ComponentEditorTools__WalkForRecord(child, vale_id)
                    return hit if hit
                elsif name.start_with?(prefix) && name.end_with?('Data__.json')
                    return child
                end
            end
            nil
        rescue StandardError
            nil
        end


        def self.Na__ComponentEditorTools__EnsureDir(dir_path)
            norm = dir_path.to_s.tr('\\', '/').sub(%r{/+\z}, '')
            return if norm.empty?
            parts = norm.split('/')
            cur = parts.shift.to_s
            parts.each do |seg|
                next if seg.empty?
                cur = "#{cur}/#{seg}"
                io_cur = self.Na__ComponentEditorTools__IoPath(cur)
                Dir.mkdir(io_cur) unless File.directory?(io_cur)
            end
        end


        def self.Na__ComponentEditorTools__SaveSkpSafe(definition, target_path)
            return false unless definition && definition.respond_to?(:save_as)
            self.Na__ComponentEditorTools__EnsureDir(File.dirname(target_path))
            if (RUBY_PLATFORM =~ /mswin|mingw|cygwin/i) && target_path.to_s.length >= 230
                tmp_skp = File.join(Dir.tmpdir, "vvdl_#{Process.pid}_#{rand(100_000)}.skp").tr('\\', '/')
                begin
                    ok = !!definition.save_as(tmp_skp)
                    if ok && File.file?(tmp_skp)
                        File.binwrite(self.Na__ComponentEditorTools__IoPath(target_path), File.binread(tmp_skp))
                        return true
                    end
                    return false
                ensure
                    File.delete(tmp_skp) if File.file?(tmp_skp)
                end
            end
            !!definition.save_as(target_path)
        end


        def self.Na__ComponentEditorTools__ResolveLibraryRoot(custom_root = nil)
            candidate = (custom_root || ENV['VVDL_OBJECT_LIBRARY_ROOT'] || NA_DEFAULT_LIB_ROOT).to_s.tr('\\', '/')
            return candidate if File.directory?(self.Na__ComponentEditorTools__IoPath(candidate))
            raise Na__McpOperationsError.new('not_found', "Detail Library ObjectLibrary folder not found: #{candidate}")
        end


        def self.Na__ComponentEditorTools__FindRecordPath(lib_root, vale_id)
            idx_path = File.join(lib_root, 'ObjectLibrary__MasterIndex__.json')
            io_idx   = self.Na__ComponentEditorTools__IoPath(idx_path)
            if File.file?(io_idx)
                idx = JSON.parse(File.read(io_idx, encoding: 'UTF-8'))
                hit = Array(idx['ObjectLibrary__MasterIndex__Items']).find { |it| it['Item__ValeId'].to_s == vale_id }
                rel_dp = hit && (hit['Item__DataPath'] || hit['Item__RecordPath'])
                if rel_dp
                    p = File.join(lib_root, rel_dp.to_s)
                    return p if File.file?(self.Na__ComponentEditorTools__IoPath(p))
                end
            end
            self.Na__ComponentEditorTools__WalkForRecord(lib_root, vale_id)
        end


        def self.Na__ComponentEditorTools__UpsertMasterIndex(lib_root, item_entry)
            idx_path = File.join(lib_root, 'ObjectLibrary__MasterIndex__.json')
            io_idx   = self.Na__ComponentEditorTools__IoPath(idx_path)
            doc = if File.file?(io_idx)
                      JSON.parse(File.read(io_idx, encoding: 'UTF-8'))
                  else
                      {
                          'ObjectLibrary__MasterIndex__Meta'  => { 'Meta__SchemaVersion' => 1, 'Meta__Updated' => self.Na__ComponentEditorTools__TodayUk },
                          'ObjectLibrary__MasterIndex__Items' => []
                      }
                  end
            items = Array(doc['ObjectLibrary__MasterIndex__Items'])
            vid   = item_entry['Item__ValeId'].to_s
            pos   = items.index { |x| x['Item__ValeId'].to_s == vid }
            if pos
                merged = items[pos].merge(item_entry)
                if item_entry['Item__ThumbnailUrl'].nil? && !items[pos]['Item__ThumbnailUrl'].nil?
                    merged['Item__ThumbnailUrl'] = items[pos]['Item__ThumbnailUrl']
                end
                items[pos] = merged
            else
                items << item_entry
            end
            doc['ObjectLibrary__MasterIndex__Items'] = items
            if doc['ObjectLibrary__MasterIndex__Meta'].is_a?(Hash)
                doc['ObjectLibrary__MasterIndex__Meta']['Meta__Updated'] = self.Na__ComponentEditorTools__TodayUk
            end
            File.write(io_idx, self.Na__ComponentEditorTools__FormatHouseJson(doc) + "\n", mode: 'w:UTF-8')
        end


        def self.Na__ComponentEditorTools__ResolveEntityOrDefinition(model, args)
            return args['definition_object'] if args['definition_object'].is_a?(Sketchup::ComponentDefinition)
            if args['instance_id'] && model.respond_to?(:find_entity_by_id)
                ent = model.find_entity_by_id(args['instance_id'].to_i)
                return ent if ent && (ent.is_a?(Sketchup::ComponentInstance) || ent.is_a?(Sketchup::Group))
            end
            if args['definition_name']
                defn = model.definitions[args['definition_name'].to_s]
                return defn if defn
            end
            if defined?(Na__SelectionInspector)
                sel = Na__SelectionInspector.Na__ComponentEditorTools__SelectedInstance
                return sel if sel
            end
            sel_first = model.selection ? model.selection.first : nil
            return sel_first if sel_first && (sel_first.is_a?(Sketchup::ComponentInstance) || sel_first.is_a?(Sketchup::Group))

            raise Na__McpOperationsError.new('invalid_params',
                                             'No component or group specified.',
                                             'Select a component/group in SketchUp, or pass instance_id or definition_name.')
        end


        def self.Na__ComponentEditorTools__EntityLabel(ent, definition)
            if ent && !ent.is_a?(Sketchup::ComponentDefinition) && ent.respond_to?(:name) && !ent.name.to_s.strip.empty?
                return ent.name.to_s.strip
            end
            definition ? definition.name.to_s.strip : 'UntitledPart'
        end


        def self.Na__ComponentEditorTools__ExtractCode(text)
            m = text.to_s.strip.match(/\A(\d{2}_\d{4}|(?:CMP|PRD|PRF|ASM|FAM)-[A-Z0-9-]+)/)
            m ? m[1] : ''
        end


        def self.Na__ComponentEditorTools__ExtractSlug(raw_name, vale_id)
            s = raw_name.to_s.strip
            s = s.sub(/\A#{Regexp.escape(vale_id)}_+/, '') unless vale_id.empty?
            s = s.sub(/#+\d+\z/, '').sub(/_+\z/, '').gsub(/[^A-Za-z0-9_\-]/, '_')
            s.empty? ? 'DetailElement' : s
        end


        def self.Na__ComponentEditorTools__HumanizeSlug(slug)
            slug.to_s.gsub('__', ' - ').tr('_', ' ').gsub(/([a-z])([A-Z])/, '\1 \2').strip
        end


        def self.Na__ComponentEditorTools__NormaliseShelf(raw_shelf)
            s = raw_shelf.to_s.strip
            return 'Roof' if s.casecmp('Roofing & Glazing').zero? || s.casecmp('Roof').zero?
            s.empty? ? 'Openings' : s
        end


        def self.Na__ComponentEditorTools__DefaultSeriesFolder(vale_id, tier)
            vid = vale_id.to_s
            t   = tier.to_s.downcase
            return '44_3000__RoofVentAssemblies'        if vid.start_with?('44_3') || (t == 'assembly' && vid.start_with?('44_'))
            return '44_2000__RoofVentProfiles'          if vid.start_with?('44_2') || (t == 'profile'  && vid.start_with?('44_', 'PRF-'))
            return '44_1000__RoofVentComponents'        if vid.start_with?('44_')
            return '45_2000__LanternGlazeBars'          if vid.start_with?('45_2') || (t == 'profile'  && vid.start_with?('45_'))
            return '45_1000__LanternGlazeBarComponents' if vid.start_with?('45_')
            return '46_1000__LanternBaseFrame'          if vid.start_with?('46_')
            return '47_2000__LanternRidgeProfiles'      if vid.start_with?('47_2') || (t == 'profile'  && vid.start_with?('47_'))
            return '47_1000__LanternRidgeComponents'    if vid.start_with?('47_')
            return '48_2000__LanternHipProfiles'        if vid.start_with?('48_')
            return '49_1000__LanternInternalTrims'      if vid.start_with?('49_')
            return '50_1000__RoofFinialsCrestings'      if vid.start_with?('50_')
            return '52_1000__RainwaterComponents'       if vid.start_with?('52_')
            return '53_1000__RainwaterAssemblies'       if vid.start_with?('53_')
            return '30_1000__IronmongeryHardware'       if t == 'product' || vid.start_with?('30_', 'PRD-')
            return '21_1000__WindowArrangements'        if t == 'assembly' || vid.start_with?('21_', 'ASM-')
            return '44_2000__RoofVentProfiles'          if t == 'profile'
            m = vid.match(/\A(\d{2})_(\d)/)
            m ? "#{m[1]}_#{m[2]}000__WindowComponents" : '20_1000__WindowComponents'
        end


        def self.Na__ComponentEditorTools__DefaultClassification(vale_id, tier)
            vid = vale_id.to_s
            t   = tier.to_s.downcase
            if vid.start_with?('44_')
                return { 'shelf' => 'Roof', 'collection' => 'Roof Lantern', 'range' => 'Vale Roof System Opening Vents' }
            elsif vid.start_with?('45_', '46_', '47_', '48_', '49_') || t == 'profile'
                return { 'shelf' => 'Roof', 'collection' => 'Roof Lantern', 'range' => 'Lantern & Conservatory Roofs' }
            elsif vid.start_with?('52_', '53_')
                return { 'shelf' => 'Roof', 'collection' => 'Rainwater Goods', 'range' => 'Cast Aluminium Rainwater Systems' }
            elsif vid.start_with?('50_')
                return { 'shelf' => 'Roof', 'collection' => 'Roof Finials', 'range' => 'Roof Ornament & Finials' }
            elsif t == 'product' || vid.start_with?('30_', 'PRD-')
                return { 'shelf' => 'Openings', 'collection' => 'Ironmongery', 'range' => 'ValeSpec Architectural Ironmongery' }
            end
            { 'shelf' => 'Openings', 'collection' => 'Doors and Windows', 'range' => 'Casement Window Details' }
        end


        def self.Na__ComponentEditorTools__BoundsCentreMm(bb, origin_pt)
            c = bb.center
            [
                (c.x - origin_pt.x) * NA_INCH_TO_MM,
                (c.y - origin_pt.y) * NA_INCH_TO_MM,
                (c.z - origin_pt.z) * NA_INCH_TO_MM
            ]
        end


        def self.Na__ComponentEditorTools__TodayUk
            t = Time.now
            format('%02d-%s-%04d', t.day, NA_MONTH_NAMES[t.month - 1], t.year)
        end


        def self.Na__ComponentEditorTools__StringKeys(hash)
            hash.is_a?(Hash) ? hash.each_with_object({}) { |(k, v), out| out[k.to_s] = v } : {}
        end


        # FUNCTION | Format House-Style Columnified JSON (Matches DetailLibrary__Api__Core__.py)
        # ------------------------------------------------------------
        def self.Na__ComponentEditorTools__FormatHouseJson(data, indent = 0, is_root = true)
            pad       = ' ' * indent
            inner_pad = ' ' * (indent + 4)

            if data.is_a?(Hash)
                return '{}' if data.empty?
                if !is_root && indent >= 8 && self.Na__ComponentEditorTools__CompactFlatHash?(data)
                    pairs = data.map { |k, v| "#{k.to_s.to_json}: #{self.Na__ComponentEditorTools__ScalarJson(v)}" }
                    return "{ #{pairs.join(', ')} }"
                end

                keys = data.keys
                aligned_keys = keys.select do |k|
                    v = data[k]
                    next false if is_root
                    next false if v.is_a?(Hash) && !v.empty? && !(indent + 4 >= 8 && self.Na__ComponentEditorTools__CompactFlatHash?(v))
                    true
                end
                col_width = aligned_keys.map { |k| k.to_s.to_json.length }.max || 0

                lines = ['{']
                keys.each_with_index do |k, idx|
                    v     = data[k]
                    k_str = k.to_s.to_json
                    comma = idx < keys.length - 1 ? ',' : ''
                    v_str = self.Na__ComponentEditorTools__FormatHouseJson(v, indent + 4, false)
                    if aligned_keys.include?(k)
                        gap = ' ' * [1, col_width - k_str.length + 1].max
                        lines << "#{inner_pad}#{k_str}#{gap}: #{v_str}#{comma}"
                    else
                        lines << "#{inner_pad}#{k_str}: #{v_str}#{comma}"
                    end
                    lines << '' if is_root && idx < keys.length - 1
                end
                lines << "#{pad}}"
                return lines.join("\n")
            end

            if data.is_a?(Array)
                return '[]' if data.empty?
                if self.Na__ComponentEditorTools__InlineScalarArray?(data)
                    return '[' + data.map { |x| self.Na__ComponentEditorTools__ScalarJson(x) }.join(', ') + ']'
                end
                lines = ['[']
                data.each_with_index do |item, idx|
                    comma = idx < data.length - 1 ? ',' : ''
                    lines << "#{inner_pad}#{self.Na__ComponentEditorTools__FormatHouseJson(item, indent + 4, false)}#{comma}"
                end
                lines << "#{pad}]"
                return lines.join("\n")
            end

            self.Na__ComponentEditorTools__ScalarJson(data)
        end


        def self.Na__ComponentEditorTools__InlineScalarArray?(arr)
            return false if arr.length > 12
            return false unless arr.all? { |x| x.nil? || x.is_a?(Numeric) || x.is_a?(String) || x == true || x == false }
            rendered = '[' + arr.map { |x| self.Na__ComponentEditorTools__ScalarJson(x) }.join(', ') + ']'
            rendered.length <= 110
        end


        def self.Na__ComponentEditorTools__CompactFlatHash?(hash)
            return false if hash.empty? || hash.length > 5
            return false unless hash.values.all? { |v| v.nil? || v.is_a?(Numeric) || v.is_a?(String) || v == true || v == false }
            rendered = '{ ' + hash.map { |k, v| "#{k.to_s.to_json}: #{self.Na__ComponentEditorTools__ScalarJson(v)}" }.join(', ') + ' }'
            rendered.length <= 120
        end


        def self.Na__ComponentEditorTools__ScalarJson(val)
            case val
            when NilClass   then 'null'
            when TrueClass  then 'true'
            when FalseClass then 'false'
            when Float      then (val.nan? || val.infinite?) ? 'null' : val.to_json
            else val.to_json
            end
        end
        # ------------------------------------------------------------

# endregion -------------------------------------------------------------------

    end
end

# =============================================================================
# END OF FILE
# =============================================================================
