# =============================================================================
# NA SKETCHUP MCP - HANDLERS - MATERIALS
# =============================================================================
#
# FILE       : Na__SketchUpMcp__Handlers__Materials__.rb
# NAMESPACE  : Na__SketchUpMcp::Na__Handlers__Materials
# PURPOSE    : material_manage (upsert, delete, rename; colour, alpha, texture,
#              PBR maps) and material_apply (paint entities or the faces inside)
# CREATED    : 2026
#
# PBR (SketchUp 2025+):
# Metallic/roughness/normal/AO properties exist only from 2025.0 (normal and AO
# enable flags from 2025.0.2), so each is guarded with respond_to? and refused
# with the version named on older SketchUp. Normal mapping needs its texture
# set BEFORE normal_enabled (the setter raises otherwise).
#
# PAINTING ("faces_inside"):
# Like the Na__ Paint Deep Nested Faces tool: every face inside the given
# groups/components (recursively) is painted. Shared definitions are painted
# once and the result says how many copies that changed; make_unique:true
# paints only the targeted instances.
#
# =============================================================================

module Na__SketchUpMcp
    module Na__Handlers__Materials

# -----------------------------------------------------------------------------
# REGION | Constants
# -----------------------------------------------------------------------------

        NA_PBR_TEXTURE_KEYS = {
            'metallic_texture_path'  => :metallic_texture=,
            'roughness_texture_path' => :roughness_texture=,
            'normal_texture_path'    => :normal_texture=,
            'ao_texture_path'        => :ao_texture=
        }.freeze

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | material_manage
# -----------------------------------------------------------------------------

        def self.Na__Handlers__Materials__Manage(params, ctx)
            model = ctx[:model]
            action = Na__Params.Na__Params__Enum(params, 'action', %w[upsert delete rename], 'upsert')
            name = Na__Params.Na__Params__String(params, 'name', nil, required: true)

            case action
            when 'delete' then na_delete(model, name)
            when 'rename' then na_rename(model, name, Na__Params.Na__Params__String(params, 'new_name', nil, required: true), ctx)
            else na_upsert(model, name, params, ctx)
            end
        end

        def self.na_upsert(model, name, params, ctx)
            material = model.materials[name]
            created = material.nil?
            material ||= model.materials.add(name)

            material.color = Na__EntityResolver.Na__EntityResolver__ParseColour(params['color']) if params.key?('color')
            material.alpha = Na__Params.Na__Params__Number(params, 'alpha', nil, min: 0.0, max: 1.0) if params.key?('alpha')
            na_set_texture(material, params, ctx) if params.key?('texture_path')
            na_set_pbr(material, params)

            item = Na__Handlers__Collections.Na__Handlers__Collections__MaterialItem(material, model, ctx, true, nil)
            item.merge('created' => created, 'summary' => "#{created ? 'Created' : 'Updated'} material '#{material.name}'.")
        end

        def self.na_set_texture(material, params, ctx)
            if params['texture_path'].nil? || params['texture_path'].to_s.empty?
                # Material#texture= documents a path, [path, w, h] or an ImageRep; clearing is not documented.
                raise Na__McpError.new('invalid_params', 'texture_path must be an image file path.',
                                       'To drop a texture, create a plain colour material (material_manage with color only) and paint with it.')
            end

            path = File.expand_path(params['texture_path'].to_s)
            raise Na__McpError.new('file_error', "Texture not found: #{path}.", nil) unless File.file?(path)

            unit = ctx[:unit]
            width = Na__Params.Na__Params__Has(params, 'texture_width') ? Na__Units.Na__Units__PositiveLength(params['texture_width'], unit, 'texture_width') : nil
            height = Na__Params.Na__Params__Has(params, 'texture_height') ? Na__Units.Na__Units__PositiveLength(params['texture_height'], unit, 'texture_height') : nil
            if width && height
                material.texture = [path, width, height]
            else
                material.texture = path
                material.texture.size = width if width # a single value keeps the image's aspect ratio
            end
        end

        def self.na_set_pbr(material, params)
            requested = %w[metallic roughness normal_scale ao_strength] + NA_PBR_TEXTURE_KEYS.keys
            return unless requested.any? { |key| params.key?(key) }

            unless material.respond_to?(:metalness_enabled=)
                raise Na__McpError.new('unsupported', 'PBR material properties need SketchUp 2025 or newer.', 'Use color, alpha and texture only.')
            end

            NA_PBR_TEXTURE_KEYS.each do |key, setter|
                next unless params.key?(key)

                path = File.expand_path(params[key].to_s)
                raise Na__McpError.new('file_error', "#{key} not found: #{path}.", nil) unless File.file?(path)

                begin
                    material.public_send(setter, path)
                rescue ArgumentError => error
                    raise Na__McpError.new('invalid_params', "SketchUp refused #{key}: #{error.message}", 'Normal maps need 24-bit colour or more.')
                end
            end

            if params.key?('metallic')
                material.metalness_enabled = true
                material.metallic_factor = Na__Params.Na__Params__Number(params, 'metallic', nil, min: 0.0, max: 1.0)
            end
            if params.key?('roughness')
                material.roughness_enabled = true
                material.roughness_factor = Na__Params.Na__Params__Number(params, 'roughness', nil, min: 0.0, max: 1.0)
            end
            material.normal_enabled = true if params.key?('normal_texture_path') && material.respond_to?(:normal_enabled=)
            material.normal_scale = Na__Params.Na__Params__Number(params, 'normal_scale', nil, min: 0.0) if params.key?('normal_scale')
            material.ao_enabled = true if params.key?('ao_texture_path') && material.respond_to?(:ao_enabled=)
            material.ao_strength = Na__Params.Na__Params__Number(params, 'ao_strength', nil, min: 0.0, max: 1.0) if params.key?('ao_strength')
        end

        def self.na_delete(model, name)
            material = na_require_material(model, name)
            model.materials.remove(material)
            { 'deleted' => name, 'summary' => "Deleted material '#{name}'; anything painted with it is now default." }
        end

        def self.na_rename(model, name, new_name, ctx)
            material = na_require_material(model, name)
            begin
                material.name = new_name
            rescue ArgumentError => error
                raise Na__McpError.new('invalid_params', "SketchUp refused the name '#{new_name}': #{error.message}", 'Names must be unique; choose another.')
            end
            { 'renamed' => name, 'name' => material.name }
        end

        def self.na_require_material(model, name)
            material = model.materials[name]
            return material if material

            raise Na__McpError.new('not_found', "No material named '#{name}'.", 'List them with collection_list collection="materials".')
        end

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | material_apply
# -----------------------------------------------------------------------------

        NA_UV_FIT_MODES = %w[none stretch cover contain].freeze

        def self.Na__Handlers__Materials__Apply(params, ctx)
            model = ctx[:model]
            material = Na__EntityResolver.Na__EntityResolver__ResolveMaterial(model, Na__Params.Na__Params__Required(params, 'material'), ctx[:warnings])
            targets = Na__EntityResolver.Na__EntityResolver__RequireEntities(model, Na__Params.Na__Params__IdArray(params, 'ids'))
            side = Na__Params.Na__Params__Enum(params, 'side', %w[front back both], 'front')
            mode = Na__Params.Na__Params__Enum(params, 'mode', %w[entity faces_inside], 'entity')
            uv_fit = Na__Params.Na__Params__Enum(params, 'uv_fit', NA_UV_FIT_MODES, 'none')

            uv_fitted = 0
            if mode == 'faces_inside'
                painted, uv_fitted = na_paint_inside(targets, material, side, uv_fit, params, ctx)
            else
                painted = targets.count do |target|
                    ok = na_paint(target, material, side)
                    if ok && uv_fit != 'none' && target.is_a?(Sketchup::Face)
                        uv_fitted += 1 if na_fit_face_uv(target, material, side, uv_fit)
                    end
                    ok
                end
            end

            if uv_fit != 'none'
                if material.nil? || material.texture.nil?
                    ctx[:warnings] << "uv_fit '#{uv_fit}' skipped: material has no texture."
                elsif uv_fitted == 0
                    ctx[:warnings] << "uv_fit '#{uv_fit}' affected 0 faces (pass face ids, or mode: \"faces_inside\" for groups/components)."
                end
            end

            result = {
                'painted' => painted,
                'material' => material ? material.name : 'default',
                'mode' => mode,
                'side' => side,
                'summary' => "Painted #{painted} element(s) with #{material ? material.name : 'the default material'}#{uv_fitted > 0 ? " (uv_fit=#{uv_fit} on #{uv_fitted} face(s))" : ''}."
            }
            result['uv_fit'] = uv_fit unless uv_fit == 'none'
            result['uv_fitted'] = uv_fitted unless uv_fit == 'none'
            result
        end

        def self.na_paint(entity, material, side)
            if entity.is_a?(Sketchup::Face)
                entity.material = material if side != 'back'
                entity.back_material = material if side != 'front'
                return true
            end
            return false unless entity.respond_to?(:material=)

            entity.material = material
            true
        end

        def self.na_paint_inside(targets, material, side, uv_fit, params, ctx)
            if Na__Params.Na__Params__Boolean(params, 'make_unique', false)
                targets = targets.map do |target|
                    target.make_unique if Na__EntityResolver.Na__EntityResolver__IsInstance(target) && target.definition.count_instances > 1
                    target
                end
            end
            faces, _edges, definitions = Na__Handlers__GeometryEdit.Na__Handlers__GeometryEdit__Collect(targets, true)
            shared = definitions.select { |definition| definition.count_instances > 1 }
            unless shared.empty?
                ctx[:warnings] << "#{shared.length} painted definition(s) are used more than once; every copy changed. Pass make_unique:true to limit it."
            end
            uv_fitted = 0
            painted = faces.count do |face|
                ok = na_paint(face, material, side)
                uv_fitted += 1 if ok && uv_fit != 'none' && na_fit_face_uv(face, material, side, uv_fit)
                ok
            end
            [painted, uv_fitted]
        end

        # Pure 2D UV rectangle calculation (tested offline without SketchUp).
        # Given face width/height and texture width/height, returns [u0, u1, v0, v1]
        # mapped onto the face's bounding rectangle corners:
        #   bottom-left -> [u0, v0], bottom-right -> [u1, v0], top-right -> [u1, v1].
        def self.Na__Handlers__Materials__UvBounds(face_w, face_h, tex_w, tex_h, uv_fit)
            return [0.0, 1.0, 0.0, 1.0] if uv_fit == 'stretch' || tex_w <= 0.0 || tex_h <= 0.0 || face_w <= 0.0 || face_h <= 0.0

            face_aspect = face_w.to_f / face_h.to_f
            tex_aspect = tex_w.to_f / tex_h.to_f
            case uv_fit
            when 'cover'
                if face_aspect >= tex_aspect
                    v_span = tex_aspect / face_aspect
                    dv = (1.0 - v_span) * 0.5
                    [0.0, 1.0, dv, 1.0 - dv]
                else
                    u_span = face_aspect / tex_aspect
                    du = (1.0 - u_span) * 0.5
                    [du, 1.0 - du, 0.0, 1.0]
                end
            when 'contain'
                if face_aspect >= tex_aspect
                    u_span = face_aspect / tex_aspect
                    du = (1.0 - u_span) * 0.5
                    [du, 1.0 - du, 0.0, 1.0]
                else
                    v_span = tex_aspect / face_aspect
                    dv = (1.0 - v_span) * 0.5
                    [0.0, 1.0, dv, 1.0 - dv]
                end
            else
                [0.0, 1.0, 0.0, 1.0]
            end
        end

        def self.na_fit_face_uv(face, material, side, uv_fit)
            return false if material.nil? || material.texture.nil?

            normal = face.normal
            return false unless normal.valid?

            # Upright planar basis in the face's own definition coordinate system.
            if normal.z.abs < 0.999
                u_axis = Z_AXIS.cross(normal).normalize
                v_axis = normal.cross(u_axis).normalize
            else
                u_axis = X_AXIS.clone
                v_axis = normal.z > 0.0 ? Y_AXIS.clone : Y_AXIS.reverse
            end

            verts = face.outer_loop.vertices
            return false if verts.length < 3

            origin = verts[0].position
            us = []
            vs = []
            verts.each do |vertex|
                rel = vertex.position - origin
                us << rel.dot(u_axis)
                vs << rel.dot(v_axis)
            end
            u_min, u_max = us.minmax
            v_min, v_max = vs.minmax
            face_w = u_max - u_min
            face_h = v_max - v_min
            return false if face_w < 1.0e-5 || face_h < 1.0e-5

            tex = material.texture
            u0, u1, v0, v1 = self.Na__Handlers__Materials__UvBounds(face_w, face_h, tex.width.to_f, tex.height.to_f, uv_fit)

            p_bl = origin.offset(u_axis, u_min).offset(v_axis, v_min)
            p_br = origin.offset(u_axis, u_max).offset(v_axis, v_min)
            p_tr = origin.offset(u_axis, u_max).offset(v_axis, v_max)
            p_tl = origin.offset(u_axis, u_min).offset(v_axis, v_max)
            uv_pts = [
                p_bl, Geom::Point3d.new(u0, v0, 0.0),
                p_br, Geom::Point3d.new(u1, v0, 0.0),
                p_tr, Geom::Point3d.new(u1, v1, 0.0),
                p_tl, Geom::Point3d.new(u0, v1, 0.0)
            ]

            face.position_material(material, uv_pts, true) if side != 'back'
            face.position_material(material, uv_pts, false) if side != 'front'
            true
        end

# endregion -------------------------------------------------------------------

    end # module Na__Handlers__Materials
end # module Na__SketchUpMcp

# =============================================================================
# END OF FILE
# =============================================================================
