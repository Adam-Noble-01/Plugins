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
# CREATED    : 01-Dec-2026
#
# =============================================================================

require 'json'
require 'fileutils'
require 'tmpdir'

module Na__ComponentEditorTools
    module Na__McpDetailLibrary

# -----------------------------------------------------------------------------
# REGION | Module Constants
# -----------------------------------------------------------------------------

        NA_INCH_TO_MM          = 25.4
        NA_MM_TO_INCH          = 1.0 / 25.4
        NA_DEG_TO_RAD          = Math::PI / 180.0
        NA_RAD_TO_DEG          = 180.0 / Math::PI
        NA_ORIGIN_MARKER_NAME  = '00__OriginPoint'.freeze
        NA_DETAIL_ATTR_DICT    = 'Na__DetailLibrary'.freeze
        NA_DEFAULT_LIB_ROOT    = 'D:/10_CoreLib__ValeCodebase/WebApps/Vale__VirtualServer/Vale__ValeVision__DetailLibrary/10__ObjectLibrary__ValeStandards'.freeze
        NA_MONTH_NAMES         = %w[Jan Feb Mar Apr May Jun Jul Aug Sep Oct Nov Dec].freeze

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

            identity_block = {
                'Identity__ValeId'       => vale_id,
                'Identity__Tier'         => tier,
                'Identity__Name'         => title,
                'Identity__Slug'         => slug,
                'Identity__Shelf'        => (args['shelf'] || self.Na__ComponentEditorTools__DefaultClassification(vale_id, tier)['shelf']).to_s,
                'Identity__Collection'   => (args['collection'] || self.Na__ComponentEditorTools__DefaultClassification(vale_id, tier)['collection']).to_s,
                'Identity__Range'        => (args['range'] || self.Na__ComponentEditorTools__DefaultClassification(vale_id, tier)['range']).to_s,
                'Identity__Status'       => (args['status'] || 'Approved Standard').to_s,
                'Identity__ApprovedBy'   => (args['approved_by'] || 'USR00000001').to_s,
                'Identity__ApprovedOn'   => today,
                'Identity__ThumbnailUrl' => args['thumbnail_url']
            }
            identity_block['Identity__IsSubPart'] = true if is_sub_part

            doc = {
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

            doc = {
                'DetailAssembly__Record__Meta' => {
                    'Meta__FileName'      => file_name,
                    'Meta__SchemaVersion' => 1,
                    'Meta__Version'       => (args['version'] || '0.0.1').to_s,
                    'Meta__Created'       => today,
                    'Meta__Author'        => (args['author'] || 'Adam Noble - Noble Architecture').to_s
                },
                'DetailAssembly__Record__Identity' => {
                    'Identity__ValeId'       => vale_id,
                    'Identity__Tier'         => 'assembly',
                    'Identity__Name'         => title,
                    'Identity__Subtitle'     => (args['subtitle'] || "#{title} authored in SketchUp 2027.").to_s,
                    'Identity__Shelf'        => (args['shelf'] || self.Na__ComponentEditorTools__DefaultClassification(vale_id, 'assembly')['shelf']).to_s,
                    'Identity__Collection'   => (args['collection'] || self.Na__ComponentEditorTools__DefaultClassification(vale_id, 'assembly')['collection']).to_s,
                    'Identity__Range'        => (args['range'] || self.Na__ComponentEditorTools__DefaultClassification(vale_id, 'assembly')['range']).to_s,
                    'Identity__Departments'  => Array(args['departments'] || %w[Concept Technical Production Sales]),
                    'Identity__Status'       => (args['status'] || 'Approved Standard').to_s,
                    'Identity__ApprovedBy'   => (args['approved_by'] || 'USR00000001').to_s,
                    'Identity__ApprovedOn'   => today,
                    'Identity__Keywords'     => Array(args['keywords'] || [vale_id.downcase, slug.downcase, 'detail']),
                    'Identity__ThumbnailUrl' => args['thumbnail_url']
                },
                'DetailAssembly__Record__Nodes' => nodes,
                'DetailAssembly__Record__Kinematics' => {
                    'Kinematics__HoverPromptsEnabled' => true,
                    'Kinematics__ExplodeEnabled'      => true,
                    'Kinematics__ExplodeLabel'        => (args['explode_label'] || 'Explode Detail Assembly').to_s,
                    'Kinematics__Joints'              => joints
                },
                'DetailAssembly__Record__Callouts' => Array(args['callouts'] || []),
                'DetailAssembly__Record__Scenes'   => Array(args['scenes'] || []),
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
                                  %w[Configurator__VerticalBarRefId Configurator__HorizontalBarRefId].map { |k| cfg_blk[k].to_s.strip }.reject(&:empty?)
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
                    built_defs_by_id = {}
                    part_docs.each do |ref_id, entry|
                        built_defs_by_id[ref_id] = self.Na__ComponentEditorTools__BuildAssetDefinitionInModel(
                            model, entry[:doc], palette, args.fetch('rebuild_existing', false)
                        )
                        rebuilt_parts << ref_id
                    end
                    built_def = self.Na__ComponentEditorTools__BuildAssemblyDefinitionInModel(
                        model, doc, built_defs_by_id, palette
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

                pos_mm, rot_deg, scale_xyz = self.Na__ComponentEditorTools__DecomposeTransformSu(ent.transformation, parent_uid.nil? ? origin_pt : Geom::Point3d.new(0, 0, 0))
                part_code = self.Na__ComponentEditorTools__ExtractCode(dname)
                part_code = self.Na__ComponentEditorTools__ExtractCode(ename) if part_code.empty?

                if !part_code.empty? && ent.is_a?(Sketchup::ComponentInstance)
                    if args.fetch('export_child_parts', true) && !exported_defs[part_code]
                        res = self.Na__ComponentEditorTools__ExportDetailAsset(
                            'library_root'      => lib_root,
                            'definition_object' => ent.definition,
                            'vale_id'           => part_code,
                            'shelf'             => args['shelf'] || 'Openings',
                            'collection'        => args['collection'] || 'Doors and Windows',
                            'range'             => args['range'] || 'Casement Window Details',
                            'status'            => args['status'] || 'Approved Standard',
                            'save_skp'          => args.fetch('save_skp', true)
                        )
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

        def self.Na__ComponentEditorTools__BuildAssetDefinitionInModel(model, doc, palette, rebuild_existing = false)
            ident    = doc['DetailAsset__Record__Identity'] || {}
            spec     = doc['DetailAsset__Record__Specification'] || {}
            geom     = doc['DetailAsset__Record__Geometry3d'] || {}
            vale_id  = ident['Identity__ValeId'].to_s
            slug     = ident['Identity__Slug'].to_s
            def_name = slug.empty? ? vale_id : "#{vale_id}__#{slug}__"

            existing = model.definitions[def_name]
            if existing && !rebuild_existing && existing.entities.length > 0
                return existing
            end

            definition = existing || model.definitions.add(def_name)
            definition.entities.clear! if existing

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
                        su_face = definition.entities.add_face(pt_loop)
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
            definition.entities.grep(Sketchup::Edge).each do |su_edge|
                k = self.Na__ComponentEditorTools__EdgeEndsKey(su_edge.start.position, su_edge.end.position)
                edge_lookup[k] = su_edge
            end

            # Soften internal triangulation diagonals created between coplanar triangle pairs if not in Geometry__Edges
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
                    su_edge = definition.entities.add_line(p1, p2)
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

            # Hide pure triangulation diagonals that were not in the authored edge table
            unless authored_keys.empty?
                definition.entities.grep(Sketchup::Edge).each do |su_edge|
                    k = self.Na__ComponentEditorTools__EdgeEndsKey(su_edge.start.position, su_edge.end.position)
                    next if authored_keys[k]
                    if su_edge.faces.length == 2 && su_edge.faces[0].normal.parallel?(su_edge.faces[1].normal)
                        su_edge.soft   = true
                        su_edge.smooth = true
                    end
                end
            end

            # 3. Add 00__OriginPoint marker group and stamp string attributes (Trap 43)
            self.Na__ComponentEditorTools__AddOriginMarker(definition.entities)
            definition.set_attribute(NA_DETAIL_ATTR_DICT, 'ValeId', vale_id)
            definition.set_attribute(NA_DETAIL_ATTR_DICT, 'Tier',   ident['Identity__Tier'].to_s)
            definition.set_attribute(NA_DETAIL_ATTR_DICT, 'Name',   ident['Identity__Name'].to_s)
            definition
        end


        def self.Na__ComponentEditorTools__BuildAssemblyDefinitionInModel(model, doc, built_defs_by_id, palette)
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

            # Pass 2: Place ComponentInstance & ProductInstance nodes
            Array(doc['DetailAssembly__Record__Nodes']).each do |node|
                kind = node['Node__Kind'].to_s
                next if %w[SubAssemblyGroup AnimatedSubAssembly].include?(kind)
                ref_id    = node['Node__RefValeId'].to_s
                child_def = built_defs_by_id[ref_id]
                next unless child_def

                parent_uid = node['Node__ParentUid']
                host_ents  = group_entities_by_uid[parent_uid] || definition.entities
                xf         = self.Na__ComponentEditorTools__ComposeTransformSu(
                    node['Node__PositionSuMm'],
                    node['Node__RotationSuDeg'],
                    node['Node__Scale']
                )
                inst      = host_ents.add_instance(child_def, xf)
                inst.name = "#{node['Node__Uid']}__#{node['Node__Label'].to_s.gsub(/\s+/, '_')}"
                inst.set_attribute(NA_DETAIL_ATTR_DICT, 'NodeUid',   node['Node__Uid'].to_s)
                inst.set_attribute(NA_DETAIL_ATTR_DICT, 'RefValeId', ref_id)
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
            return p if p.start_with?('\\\\?\\')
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
                        %w[ComponentData__.json ProductData__.json AssemblyData__.json FamilyData__.json].each do |sfx|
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
            m = text.to_s.strip.match(/\A(\d{2}_\d{4}|(?:CMP|PRD|ASM|FAM)-[A-Z0-9-]+)/)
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


        def self.Na__ComponentEditorTools__DefaultSeriesFolder(vale_id, tier)
            vid = vale_id.to_s
            return '52_1000__RainwaterComponents' if vid.start_with?('52_')
            return '53_1000__RainwaterAssemblies' if vid.start_with?('53_')
            return '50_1000__RoofFinialsCrestings' if vid.start_with?('50_')
            return '30_1000__IronmongeryHardware' if tier == 'product' || vid.start_with?('30_')
            return '21_1000__WindowArrangements'  if tier == 'assembly' || vid.start_with?('21_')
            m = vid.match(/\A(\d{2})_(\d)/)
            m ? "#{m[1]}_#{m[2]}000__WindowComponents" : '20_1000__WindowComponents'
        end


        def self.Na__ComponentEditorTools__DefaultClassification(vale_id, tier)
            vid = vale_id.to_s
            if vid.start_with?('52_', '53_')
                return { 'shelf' => 'Roof', 'collection' => 'Rainwater Goods', 'range' => 'Cast Aluminium Rainwater Systems' }
            elsif vid.start_with?('50_')
                return { 'shelf' => 'Roof', 'collection' => 'Roof Finials', 'range' => 'Roof Ornament & Finials' }
            elsif tier == 'product' || vid.start_with?('30_')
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
