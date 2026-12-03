# =============================================================================
# NA SKETCHUP MCP - HANDLERS - VIEW
# =============================================================================
#
# FILE       : Na__SketchUpMcp__Handlers__View__.rb
# NAMESPACE  : Na__SketchUpMcp::Na__Handlers__View
# PURPOSE    : view_get, view_set (camera, standard views, zoom, face style,
#              rendering options, shadows, style, sections, environment),
#              view_capture (the agent's eyes)
# CREATED    : 2026
#
# CAMERA SPACE IS WORLD SPACE:
# Camera eye/target/up are always model (world) coordinates, open group or not
# (Na__Coordinates header), so they are converted for units only.
#
# RENDERING OPTIONS AND SHADOW KEYS ARE VALIDATED, NOT GUESSED:
# A key is accepted only if the live RenderingOptions#keys / ShadowInfo#keys
# contains it (the documented lists are in the API index). Values are coerced to
# the type SketchUp currently holds for that key (Color from "#RRGGBB", Time
# from ISO 8601). Face style uses the documented send_action names
# (renderWireframe: ...), which SketchUp applies just after this call returns;
# send_action is deprecated from SketchUp 2026.2 but still works.
#
# VIEW_CAPTURE:
# View#write_image (options hash) writes a PNG/JPG to the git-ignored
# 91__UserConfig__LocalOnly/Captures folder; the Python server reads it and
# returns it to the agent as an MCP image, then deletes it unless save_path was
# given. A camera override is restored afterwards, so capturing never moves the
# user's view.
#
# HIDE_TAGS (1.0.41, Cooper 62712): tags hidden for the capture only. A tag's
# visibility is an undo step of its own, so the hiding runs inside an operation
# that is always aborted (Na__CommandRouter__WithAbortedOperation) and the tags
# are shown again in an ensure; inside a batch the batch's own operation holds it.
#
# MATCH PHOTO SCENES (1.0.41): while a Match Photo scene is active SketchUp
# draws its photo over every capture, whatever camera is set. Tested 25-Nov-2026
# in a test model: View#camera= (the view's camera or a new one), zoom_extents,
# a temporary scene added inside an aborted operation (it inherits the photo)
# and a transparent background (the photo still shows through the faces) all
# keep it, RenderingOptions has no key for it, and only another scene (Adam's
# call) or an orbit by hand ends it. So the capture says so: the result's
# match_photo, and a warning when a camera was passed and match_photo_overlay
# is not true.
#
# =============================================================================

require 'time'

module Na__SketchUpMcp
    module Na__Handlers__View

# -----------------------------------------------------------------------------
# REGION | Constants
# -----------------------------------------------------------------------------

        # A capture slower than this is reported with advice (a 30.8 s capture seen 30-Sep-2026).
        NA_SLOW_RENDER_SECONDS = 10.0

        NA_STANDARD_VIEWS = {
            'top'             => [[0, 0, 1], [0, 1, 0]],
            'bottom'          => [[0, 0, -1], [0, 1, 0]],
            'front'           => [[0, -1, 0], [0, 0, 1]],
            'back'            => [[0, 1, 0], [0, 0, 1]],
            'left'            => [[-1, 0, 0], [0, 0, 1]],
            'right'           => [[1, 0, 0], [0, 0, 1]],
            'iso'             => [[1, -1, 1], [0, 0, 1]],
            'iso_front_left'  => [[-1, -1, 1], [0, 0, 1]],
            'iso_back_right'  => [[1, 1, 1], [0, 0, 1]],
            'iso_back_left'   => [[-1, 1, 1], [0, 0, 1]]
        }.freeze

        NA_FACE_STYLE_ACTIONS = {
            'wireframe'            => 'renderWireframe:',
            'hidden_line'          => 'renderHiddenLine:',
            'shaded'               => 'renderShaded:',
            'shaded_with_textures' => 'renderTextures:',
            'monochrome'           => 'renderMonochrome:'
        }.freeze

        # A Match Photo scene's name (the scene lexicon's PM01__<View>__, held loosely: PM02__ is enough).
        NA_MATCH_PHOTO_SCENE = /\APM\d{2,3}__/.freeze

        NA_SHADOW_SHORTCUTS = {
            'on' => 'DisplayShadows', 'light' => 'Light', 'dark' => 'Dark',
            'use_sun_for_shading' => 'UseSunForAllShading', 'on_ground' => 'DisplayOnGroundPlane', 'on_faces' => 'DisplayOnAllFaces'
        }.freeze

        # clean_capture (1.0.48, resolves L564): clears hide-rest-of-model, fade (Float 0.0) and fog for one capture only.
        NA_CLEAN_CAPTURE_OPTIONS = {
            'DisplayFog'     => false,
            'InactiveHidden' => false,
            'InactiveFade'   => 0.0
        }.freeze

        NA_TURNAROUND_DEFAULT_VIEWS = %w[iso front right top bottom bottom_hidden].freeze
        NA_TURNAROUND_ALLOWED_VIEWS = (NA_STANDARD_VIEWS.keys + %w[iso_hidden front_hidden right_hidden left_hidden back_hidden top_hidden bottom_hidden]).freeze

        NA_JUNCTION_SKIP_RE = /\A00__OriginPoint|__HELPER|2D__CAD|(?:^|[^a-z0-9])cad(?:$|[^a-z0-9])|cad__|Reference__CAD|PhotoMatch|\APM\d{2}__|Topography|Terrain|Site__Ground/i.freeze
        NA_JUNCTION_WRAP_RE = /chimneys|wallsandchimneys|walls_and_chimneys|downpipes|dormers|rooflights|dentils/i.freeze
        NA_JUNCTION_PATTERNS = [
            ['CHIMNEY',    /chimney|(?:^|[^a-z0-9])ch\d+(?:$|[^a-z0-9])|flue/i,           /(?:^|[^a-z0-9_])pots?(?:$|[^a-z0-9_])|_pots?(?:$|_)|cowl|flashing|gutter|rwp_|_rwp|downpipe/i, [1.0, -1.1, 0.55], 1.7, 0.65],
            ['DORMER',     /dormer/i,                                                      /win__|window|bargeboard|body|roof/i,                                       [-0.9, -1.1, 0.45], 1.8, 0.50],
            ['VELUX',      /velux|rooflight|skylight/i,                                    /lantern|orangery|proposed/i,                                                [1.0, -1.2, 0.35], 2.0, 0.50],
            ['RWP PLINTH', /(?:^|[^a-z0-9])rwp(?:$|[^a-z0-9])|rwp_|_rwp|downpipe/i,        /gutter|clip|bracket|pipe|hopper/i,                                          [0.85, -1.0, 0.30], 2.0, 0.25],
            ['LANTERN',    /lantern/i,                                                     /eavesplate|lantern__roof/i,                                                 [1.0, -1.0, 0.70], 1.7, 0.65],
            ['PARAPET',    /parapet|flat_roof/i,                                           nil,                                                                         [1.0, -1.0, 0.55], 1.9, 0.70],
            ['VERGE/EAVE', /corbel|verge|barge/i,                                          /chimney|dormer/i,                                                           [1.0, -1.0, 0.45], 1.8, 0.50]
        ].freeze

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | view_get
# -----------------------------------------------------------------------------

        def self.Na__Handlers__View__Get(params, ctx)
            model = ctx[:model]
            view = model.active_view
            include = Na__Params.Na__Params__Array(params, 'include', %w[camera style shadows])
            result = { 'units' => ctx[:unit], 'viewport' => { 'width' => view.vpwidth, 'height' => view.vpheight } }
            result['camera'] = self.Na__Handlers__View__CameraHash(view.camera, ctx[:unit]) if include.include?('camera')
            result['active_scene'] = model.pages.selected_page ? model.pages.selected_page.name : nil
            result['style'] = model.styles.selected_style ? model.styles.selected_style.name : nil if include.include?('style')
            result['shadows'] = na_shadow_summary(model) if include.include?('shadows')
            result['rendering_options'] = na_options_hash(model.rendering_options) if include.include?('rendering_options')
            result['shadow_info'] = na_options_hash(model.shadow_info) if include.include?('shadow_info')
            result['section_planes'] = na_active_sections(model) if include.include?('sections')
            result
        end

        def self.Na__Handlers__View__CameraHash(camera, unit)
            hash = {
                'eye'         => Na__Units.Na__Units__PointOut(camera.eye, unit),
                'target'      => Na__Units.Na__Units__PointOut(camera.target, unit),
                'up'          => Na__Units.Na__Units__DirectionOut(camera.up),
                'direction'   => Na__Units.Na__Units__DirectionOut(camera.direction),
                'perspective' => camera.perspective?
            }
            if camera.perspective?
                hash['fov'] = camera.fov.round(4)
            else
                hash['ortho_height'] = Na__Units.Na__Units__FromInches(camera.height, unit)
            end
            hash
        end

        def self.na_shadow_summary(model)
            info = model.shadow_info
            summary = {}
            %w[DisplayShadows ShadowTime Light Dark UseSunForAllShading].each { |key| summary[key] = Na__Serializer.Na__Serializer__JsonSafe(info[key]) }
            summary
        end

        def self.na_options_hash(provider)
            provider.keys.each_with_object({}) { |key, hash| hash[key] = Na__Serializer.Na__Serializer__JsonSafe(provider[key]) }
        end

        def self.na_active_sections(model)
            return model.active_section_planes.map(&:persistent_id) if model.respond_to?(:active_section_planes)

            active = model.active_entities.active_section_plane
            active ? [active.persistent_id] : []
        end

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | view_set
# -----------------------------------------------------------------------------

        def self.Na__Handlers__View__Set(params, ctx)
            model = ctx[:model]
            changed = []

            if na_camera_requested?(params)
                self.Na__Handlers__View__ApplyCamera(params, ctx)
                changed << 'camera'
            end
            changed << na_face_style(params) if params['face_style']
            changed.concat(na_set_options(model.rendering_options, na_rendering_changes(params), 'rendering_options'))
            changed.concat(na_set_options(model.shadow_info, na_shadow_changes(params), 'shadows'))
            changed << na_style(model, params) if params['style'] || params['style_file'] || params['update_style']
            changed << na_environment(model, params) if params['environment']

            if changed.empty?
                raise Na__McpError.new('invalid_params', 'Nothing to change.',
                                       'Pass camera / standard_view / zoom, face_style, rendering_options, shadows, style, section_display or environment.')
            end
            { 'changed' => changed, 'camera' => self.Na__Handlers__View__CameraHash(model.active_view.camera, ctx[:unit]), 'units' => ctx[:unit] }
        end

        # A key sent as null is not given (1.0.20): camera: null asks for no camera.
        def self.na_camera_requested?(params)
            %w[camera standard_view zoom zoom_ids].any? { |key| Na__Params.Na__Params__Has(params, key) }
        end

        # camera {eye,target,up,perspective,fov,ortho_height}, standard_view, zoom, zoom_ids.
        def self.Na__Handlers__View__ApplyCamera(params, ctx)
            model = ctx[:model]
            view = model.active_view
            camera = view.camera
            unit = ctx[:unit]
            zoom_entities = params['zoom_ids'] ? Na__EntityResolver.Na__EntityResolver__RequireEntities(model, Na__Params.Na__Params__IdArray(params, 'zoom_ids'), 'zoom_ids') : nil

            if params['standard_view']
                na_standard_camera(camera, Na__Params.Na__Params__Enum(params, 'standard_view', NA_STANDARD_VIEWS.keys), zoom_entities, model, ctx)
            end

            settings = Na__Params.Na__Params__Hash(params, 'camera', {}) || {}
            if settings['eye'] || settings['target'] || settings['up']
                eye = settings['eye'] ? Na__Units.Na__Units__Point(settings['eye'], unit, 'camera.eye') : camera.eye
                target = settings['target'] ? Na__Units.Na__Units__Point(settings['target'], unit, 'camera.target') : camera.target
                up = settings['up'] ? Na__Units.Na__Units__Direction(settings['up'], 'camera.up') : camera.up
                na_set_camera(camera, eye, target, up)
            end
            camera.perspective = settings['perspective'] ? true : false if settings.key?('perspective')
            camera.fov = Na__Params.Na__Params__Number(settings, 'fov', nil, min: 1.0, max: 120.0) if settings.key?('fov') && camera.perspective?
            if settings.key?('ortho_height') && !camera.perspective?
                camera.height = Na__Units.Na__Units__PositiveLength(settings['ortho_height'], unit, 'camera.ortho_height')
            end
            view.camera = camera

            case params['zoom']
            when 'extents' then view.zoom_extents
            when 'selection' then view.zoom(model.selection) unless model.selection.empty?
            end
            view.zoom(zoom_entities) if zoom_entities
            view.invalidate
            camera
        end

        # A standard or iso view centred on the given entities (or the whole model).
        def self.na_standard_camera(camera, view_name, entities, model, ctx)
            bounds = entities ? Na__Serializer.Na__Serializer__WorldBoundsOfMany(entities, ctx) : nil
            bounds ||= Na__Coordinates.Na__Coordinates__WorldBoundsArrays(model.bounds, Na__Coordinates.Na__Coordinates__Identity)
            bounds ||= [[0.0, 0.0, 0.0], [1000.0, 1000.0, 1000.0]]
            minimum, maximum = bounds
            centre = Geom::Point3d.new(*[0, 1, 2].map { |axis| (minimum[axis] + maximum[axis]) / 2.0 })
            diagonal = Math.sqrt([0, 1, 2].sum { |axis| (maximum[axis] - minimum[axis])**2 })
            direction, up = NA_STANDARD_VIEWS.fetch(view_name)
            unit_direction = Na__LinearMath.Na__LinearMath__Normalize(direction.map(&:to_f))
            eye = centre.offset(Geom::Vector3d.new(*unit_direction), [diagonal * 2.0, 100.0].max)
            na_set_camera(camera, eye, centre, Geom::Vector3d.new(*up))
            model.active_view.zoom_extents if entities.nil?
        end

        def self.na_set_camera(camera, eye, target, up)
            view_direction = eye.vector_to(target)
            if view_direction.length < 1.0e-6
                raise Na__McpError.new('invalid_params', 'camera eye and target are the same point.', nil)
            end
            up = view_direction.axes[1] if view_direction.parallel?(up)
            camera.set(eye, target, up)
        end

        def self.na_face_style(params)
            style = Na__Params.Na__Params__Enum(params, 'face_style', NA_FACE_STYLE_ACTIONS.keys)
            Sketchup.send_action(NA_FACE_STYLE_ACTIONS.fetch(style))
            "face_style:#{style}"
        end

        def self.na_rendering_changes(params)
            changes = (Na__Params.Na__Params__Hash(params, 'rendering_options', {}) || {}).dup
            # A key sent as null is not given (1.0.20): xray: null used to switch X-ray off.
            changes['ModelTransparency'] = params['xray'] ? true : false if Na__Params.Na__Params__Has(params, 'xray')
            changes['DrawHidden'] = params['show_hidden_geometry'] ? true : false if Na__Params.Na__Params__Has(params, 'show_hidden_geometry')
            section_display = Na__Params.Na__Params__Hash(params, 'section_display', nil)
            if section_display
                changes['DisplaySectionPlanes'] = section_display['planes'] ? true : false if Na__Params.Na__Params__Has(section_display, 'planes')
                changes['DisplaySectionCuts'] = section_display['cuts'] ? true : false if Na__Params.Na__Params__Has(section_display, 'cuts')
            end
            changes
        end

        def self.na_shadow_changes(params)
            shadows = Na__Params.Na__Params__Hash(params, 'shadows', nil)
            return {} unless shadows

            changes = {}
            shadows.each do |key, value|
                next if value.nil?   # 1.0.20: a key sent as null is not given
                if key == 'time'
                    changes['ShadowTime'] = na_parse_time(value)
                elsif NA_SHADOW_SHORTCUTS.key?(key)
                    changes[NA_SHADOW_SHORTCUTS[key]] = value
                else
                    changes[key] = value
                end
            end
            changes
        end

        def self.na_parse_time(value)
            Time.parse(value.to_s)
        rescue ArgumentError
            raise Na__McpError.new('invalid_params', "shadows.time '#{value}' is not a date/time.", 'Use ISO 8601, e.g. "2026-06-21T14:00:00".')
        end

        # Sets validated keys; values coerced to the current value's type. Returns changed labels.
        def self.na_set_options(provider, changes, label)
            changes = changes.reject { |_key, value| value.nil? }   # 1.0.20: a key sent as null is not given (it used to read as false)
            return [] if changes.empty?

            valid_keys = provider.keys
            changes.map do |key, value|
                unless valid_keys.include?(key)
                    raise Na__McpError.new('invalid_params', "#{label}: '#{key}' is not a key this SketchUp has.",
                                           "Valid keys: #{valid_keys.first(80).join(', ')}.")
                end

                begin
                    provider[key] = na_coerce(provider[key], value, key)
                rescue ArgumentError, KeyError, TypeError => error
                    raise Na__McpError.new('invalid_params', "#{label}: SketchUp refused #{key} = #{value.inspect}: #{error.message}", nil)
                end
                "#{label}.#{key}"
            end
        end

        def self.na_coerce(current, value, key)
            case current
            when Sketchup::Color then Na__EntityResolver.Na__EntityResolver__ParseColour(value, key)
            when Time then value.is_a?(Time) ? value : na_parse_time(value)
            when Float then value.is_a?(Numeric) ? value.to_f : value
            when Integer then value.is_a?(Numeric) ? value.to_i : value
            when true, false then value ? true : false
            else value
            end
        end

        def self.na_style(model, params)
            if params['style_file']
                path = File.expand_path(params['style_file'].to_s)
                raise Na__McpError.new('file_error', "Style file not found: #{path}.", nil) unless File.file?(path)

                model.styles.add_style(path, true)
                return 'style_file'
            end
            if params['style']
                style = model.styles[params['style'].to_s]
                unless style
                    raise Na__McpError.new('not_found', "No style named '#{params['style']}'.", 'List styles with collection_list collection="styles".')
                end

                model.styles.selected_style = style
            end
            model.styles.update_selected_style if params['update_style']
            'style'
        end

        def self.na_environment(model, params)
            unless model.respond_to?(:environments)
                raise Na__McpError.new('unsupported', 'Environments need SketchUp 2025 or newer.', nil)
            end

            environment = model.environments[params['environment'].to_s]
            raise Na__McpError.new('not_found', "No environment named '#{params['environment']}'.", 'List them with collection_list collection="environments".') unless environment

            model.environments.current = environment
            'environment'
        end

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | view_capture
# -----------------------------------------------------------------------------

        def self.Na__Handlers__View__Capture(params, ctx)
            model = ctx[:model]
            view = model.active_view
            max_pixels = Na__ConfigLoader.Na__ConfigLoader__Get('defaults', 'capture_max_pixels', 16_000).to_i
            width = Na__Params.Na__Params__Integer(params, 'width', Na__ConfigLoader.Na__ConfigLoader__Get('defaults', 'capture_width', 1280).to_i, min: 64, max: max_pixels)
            height = Na__Params.Na__Params__Integer(params, 'height', Na__ConfigLoader.Na__ConfigLoader__Get('defaults', 'capture_height', 800).to_i, min: 64, max: max_pixels)
            format = Na__Params.Na__Params__Enum(params, 'format', %w[png jpg], 'png')
            path = na_capture_path(params, format)
            # Refused before anything changes: an unknown tag, Untagged, or invalid rendering_options key.
            tags_to_hide = na_tags_to_hide(model, params)
            capture_rendering = self.Na__Handlers__View__CaptureRenderingChanges(params)
            na_validate_rendering_keys(model.rendering_options, capture_rendering) unless capture_rendering.empty?

            na_activate_scene(model, params['scene']) if params['scene']
            saved_camera = na_camera_copy(view.camera)
            overridden = na_camera_requested?(params)
            # After the scene: it sets the tags' visibility, and it may be a Match Photo scene.
            hidden_layers, already_hidden = tags_to_hide.partition(&:visible?)
            photo_scene = na_match_photo_scene(model)
            render_seconds = 0.0
            begin
                self.Na__Handlers__View__ApplyCamera(params, ctx) if overridden
                options = {
                    filename: path, width: width, height: height,
                    antialias: Na__Params.Na__Params__Boolean(params, 'antialias', true),
                    compression: Na__Params.Na__Params__Number(params, 'jpeg_quality', 0.9, min: 0.1, max: 1.0),
                    transparent: format == 'png' && Na__Params.Na__Params__Boolean(params, 'transparent', false)
                }
                options[:scale_factor] = Na__Params.Na__Params__Number(params, 'line_scale', 1.0, min: 0.1, max: 10.0) if Na__Params.Na__Params__Has(params, 'line_scale')
                ok = na_with_tags_hidden(hidden_layers, ctx) do
                    na_with_rendering_options(model, capture_rendering, ctx) do
                        render_started = Process.clock_gettime(Process::CLOCK_MONOTONIC)
                        written = view.write_image(options)
                        render_seconds = Process.clock_gettime(Process::CLOCK_MONOTONIC) - render_started
                        written
                    end
                end
                raise Na__McpError.new('operation_failed', 'SketchUp could not write the image.', 'Try a smaller width/height.') unless ok && File.exist?(path)

                if Na__Params.Na__Params__Boolean(params, 'include_point_cloud', false)
                    follow = Na__Params.Na__Params__Has(params, 'scene')
                    if follow && ctx[:in_operation]
                        # The viewer writes a scene's cloud look in its own undo operation, and
                        # SketchUp does not nest them: inside a batch it follows after the batch.
                        follow = false
                        ctx[:warnings] << "Inside batch_execute the clouds are drawn as they were before the scene changed; the viewer applies the scene's cloud look after the batch."
                    end
                    cloud = na_point_cloud_over(path, width, height, view, ctx, follow)
                end
                camera = self.Na__Handlers__View__CameraHash(view.camera, ctx[:unit])
            ensure
                view.camera = saved_camera if overridden && Na__Params.Na__Params__Boolean(params, 'restore_view', true)
            end

            if render_seconds > NA_SLOW_RENDER_SECONDS
                ctx[:slow_reported] = true
                ctx[:warnings] << "SketchUp took #{render_seconds.round(1)} s to render this #{width} x #{height} image. Use a smaller size " \
                                  '(800 x 500 is enough to check work) or antialias:false. Shadows, ambient occlusion and transparency ' \
                                  'in the style also slow rendering.'
            end
            bytes = File.size(path)
            keep_file = !na_requested_save_path(params).nil?
            with_cloud = cloud && cloud['composited'] ? ", with #{cloud['names'].join(' and ')} drawn over it" : ''
            with_tags = hidden_layers.empty? ? '' : ", #{hidden_layers.length} tag#{hidden_layers.length == 1 ? '' : 's'} hidden for it"
            with_ro = capture_rendering.empty? ? '' : ", #{capture_rendering.length} rendering option#{capture_rendering.length == 1 ? '' : 's'} overridden"
            with_photo = photo_scene ? ", under the Match Photo scene's photo" : ''
            result = {
                'image_file' => path, 'mime_type' => format == 'png' ? 'image/png' : 'image/jpeg',
                'keep_file'  => keep_file, 'width' => width, 'height' => height,
                'bytes' => bytes, 'render_seconds' => render_seconds.round(2), 'camera' => camera, 'units' => ctx[:unit],
                'summary' => "Captured #{width} x #{height} #{format} (#{(bytes / 1024.0).round} KB) in #{render_seconds.round(1)} s#{with_tags}#{with_ro}#{with_cloud}#{with_photo}."
            }
            result['saved_to'] = path if keep_file
            result['point_cloud'] = cloud if cloud
            result['rendering_overrides'] = capture_rendering.keys unless capture_rendering.empty?
            unless tags_to_hide.empty?
                result['hidden_tags'] = hidden_layers.map { |layer| Na__EntityResolver.Na__EntityResolver__TagDisplayName(layer) }
                result['already_hidden'] = already_hidden.map { |layer| Na__EntityResolver.Na__EntityResolver__TagDisplayName(layer) } unless already_hidden.empty?
            end
            na_report_match_photo(result, photo_scene, model, params, overridden, ctx) if photo_scene
            result
        end

        # Capture multiple standard angles (including underside and Hidden Geometry ON)
        # in one bridge round-trip for pure-Python contact-sheet stitching (1.0.52).
        def self.Na__Handlers__View__CaptureTurnaround(params, ctx)
            model = ctx[:model]
            view = model.active_view
            views = Na__Params.Na__Params__Array(params, 'views', NA_TURNAROUND_DEFAULT_VIEWS, min_items: 1, max_items: 12)
            views.each do |vname|
                unless NA_TURNAROUND_ALLOWED_VIEWS.include?(vname.to_s)
                    raise Na__McpError.new('invalid_params', "Unknown turnaround view '#{vname}'.",
                                           "Allowed views: #{NA_TURNAROUND_ALLOWED_VIEWS.join(', ')}.")
                end
            end
            panel_w = Na__Params.Na__Params__Integer(params, 'panel_width', 640, min: 160, max: 1600)
            panel_h = Na__Params.Na__Params__Integer(params, 'panel_height', 400, min: 120, max: 1200)
            columns = Na__Params.Na__Params__Integer(params, 'columns', 3, min: 1, max: 4)
            clean = Na__Params.Na__Params__Boolean(params, 'clean_capture', true)
            antialias = Na__Params.Na__Params__Boolean(params, 'antialias', true)
            tags_to_hide = na_tags_to_hide(model, params)
            hidden_layers, _already = tags_to_hide.partition(&:visible?)
            zoom_entities = if Na__Params.Na__Params__Has(params, 'zoom_ids')
                                Na__EntityResolver.Na__EntityResolver__RequireEntities(model, Na__Params.Na__Params__IdArray(params, 'zoom_ids'), 'zoom_ids')
                            else
                                nil
                            end
            save_path = na_requested_save_path(params)
            if save_path
                expanded = File.expand_path(save_path)
                expanded += '.png' if File.extname(expanded).empty?
                if File.exist?(expanded) && !Na__Params.Na__Params__Boolean(params, 'overwrite', false)
                    raise Na__McpError.new('file_error', "#{expanded} already exists.", 'Pass overwrite: true or choose another save_path.')
                end
                save_path = expanded
            end

            saved_camera = na_camera_copy(view.camera)
            tmp_dir = Na__PathResolver.Na__PathResolver__EnsureDirectory(Na__PathResolver.Na__PathResolver__CapturesDirectory)
            panels = []
            started = Process.clock_gettime(Process::CLOCK_MONOTONIC)
            begin
                na_with_tags_hidden(hidden_layers, ctx) do
                    views.each_with_index do |vname, idx|
                        base_view, is_hidden = self.Na__Handlers__View__ParseTurnaroundView(vname)
                        cam = na_camera_copy(saved_camera)
                        cam.perspective = true
                        na_standard_camera(cam, base_view, zoom_entities, model, ctx)
                        view.camera = cam
                        zoom_entities ? view.zoom(zoom_entities) : view.zoom_extents
                        ro = clean ? NA_CLEAN_CAPTURE_OPTIONS.dup : {}
                        ro['DrawHidden'] = is_hidden ? true : false
                        panel_path = File.join(tmp_dir, "Na__SketchUpMcp__Turn__#{Time.now.strftime('%Y%m%d_%H%M%S')}_#{Random.rand(1_000_000)}_#{idx}.png")
                        ok = na_with_rendering_options(model, ro, ctx) do
                            view.write_image(filename: panel_path, width: panel_w, height: panel_h, antialias: antialias, transparent: false)
                        end
                        raise Na__McpError.new('operation_failed', "SketchUp could not render turnaround panel '#{vname}'.", 'Try smaller panel_width/panel_height.') unless ok && File.exist?(panel_path)

                        label = is_hidden ? "#{base_view.upcase.tr('_', ' ')} (HIDDEN)" : base_view.upcase.tr('_', ' ')
                        panels << { 'view' => vname.to_s, 'label' => label, 'path' => panel_path, 'width' => panel_w, 'height' => panel_h, 'hidden_geometry' => is_hidden }
                    end
                end
            ensure
                view.camera = saved_camera
                view.invalidate
            end
            elapsed = (Process.clock_gettime(Process::CLOCK_MONOTONIC) - started).round(2)
            {
                '_turnaround_panels' => panels,
                '_turnaround_columns' => columns,
                '_turnaround_save_path' => save_path,
                'views' => views.map(&:to_s),
                'panel_size' => [panel_w, panel_h],
                'render_seconds' => elapsed,
                'summary' => "Captured #{panels.length}-panel turnaround contact sheet (#{views.join(', ')}) in #{elapsed} s."
            }
        end

        # Pure parser for turnaround view tokens: 'bottom_hidden' -> ['bottom', true].
        def self.Na__Handlers__View__ParseTurnaroundView(vname)
            text = vname.to_s
            if text.end_with?('_hidden')
                [text.sub(/_hidden\z/, ''), true]
            else
                [text, false]
            end
        end

        # Capture close-up views of key architectural junctions (explicit targets/ids or
        # auto-detected chimneys, dormers, veluxes, RWP plinths, lanterns, parapets) in one
        # call, restoring the user's camera and tags cleanly with zero undo steps (1.0.53).
        def self.Na__Handlers__View__JunctionCloseupAudit(params, ctx)
            model = ctx[:model]
            view  = model.active_view
            panel_w = Na__Params.Na__Params__Integer(params, 'panel_width', 640, min: 160, max: 1600)
            panel_h = Na__Params.Na__Params__Integer(params, 'panel_height', 440, min: 120, max: 1200)
            columns = Na__Params.Na__Params__Has(params, 'columns') ? Na__Params.Na__Params__Integer(params, 'columns', 3, min: 1, max: 4) : nil
            fov     = Na__Params.Na__Params__Number(params, 'fov', 35.0, min: 10.0, max: 90.0)
            clean   = Na__Params.Na__Params__Boolean(params, 'clean_capture', true)
            antialias = Na__Params.Na__Params__Boolean(params, 'antialias', true)
            max_auto  = Na__Params.Na__Params__Integer(params, 'max_auto', 6, min: 1, max: 12)
            include_plan_default = Na__Params.Na__Params__Boolean(params, 'include_top_down_plan', false)
            tags_to_hide = na_tags_to_hide(model, params)
            hidden_layers, _already = tags_to_hide.partition(&:visible?)

            save_path = na_requested_save_path(params)
            if save_path
                expanded = File.expand_path(save_path)
                expanded += '.png' if File.extname(expanded).empty?
                if File.exist?(expanded) && !Na__Params.Na__Params__Boolean(params, 'overwrite', false)
                    raise Na__McpError.new('file_error', "#{expanded} already exists.", 'Pass overwrite: true or choose another save_path.')
                end
                save_path = expanded
            end

            specs = na_resolve_junction_specs(model, params, max_auto, ctx, include_plan_default)
            if specs.empty?
                raise Na__McpError.new('not_found', 'No architectural junctions were found to shoot.',
                                       'Pass an explicit junctions array with target/ids, or pass auto_detect: true on a named model.')
            end

            saved_camera = na_camera_copy(view.camera)
            tmp_dir = Na__PathResolver.Na__PathResolver__EnsureDirectory(Na__PathResolver.Na__PathResolver__CapturesDirectory)
            panels = []
            shot_meta = []
            started = Process.clock_gettime(Process::CLOCK_MONOTONIC)
            begin
                na_with_tags_hidden(hidden_layers, ctx) do
                    specs.each_with_index do |spec, idx|
                        cam = na_junction_camera(spec, fov)
                        view.camera = cam
                        ro = clean ? NA_CLEAN_CAPTURE_OPTIONS.dup : {}
                        ro['DrawHidden'] = spec[:hidden_geometry] ? true : false
                        panel_path = File.join(tmp_dir, "Na__SketchUpMcp__Junc__#{Time.now.strftime('%Y%m%d_%H%M%S')}_#{Random.rand(1_000_000)}_#{idx}.png")
                        ok = na_with_rendering_options(model, ro, ctx) do
                            view.write_image(filename: panel_path, width: panel_w, height: panel_h, antialias: antialias, transparent: false)
                        end
                        raise Na__McpError.new('operation_failed', "SketchUp could not render junction panel '#{spec[:label]}'.", 'Try smaller panel_width/panel_height.') unless ok && File.exist?(panel_path)

                        panel_entry = {
                            'label'  => spec[:label],
                            'path'   => panel_path,
                            'width'  => panel_w,
                            'height' => panel_h
                        }
                        if spec[:include_top_down_plan]
                            plan_cam = na_junction_top_down_camera(spec)
                            view.camera = plan_cam
                            plan_path = File.join(tmp_dir, "Na__SketchUpMcp__JuncPlan__#{Time.now.strftime('%Y%m%d_%H%M%S')}_#{Random.rand(1_000_000)}_#{idx}.png")
                            plan_ok = na_with_rendering_options(model, ro, ctx) do
                                view.write_image(filename: plan_path, width: panel_w, height: panel_h, antialias: antialias, transparent: false)
                            end
                            raise Na__McpError.new('operation_failed', "SketchUp could not render top-down plan panel '#{spec[:label]}'.", 'Try smaller panel_width/panel_height.') unless plan_ok && File.exist?(plan_path)

                            panel_entry['plan_path']  = plan_path
                            panel_entry['plan_label'] = "TOP-DOWN PLAN: #{spec[:label]}"
                        end
                        panel_entry['photo_path']  = spec[:photo_path]  if spec[:photo_path]
                        panel_entry['photo_label'] = spec[:photo_label] if spec[:photo_label]
                        panels << panel_entry

                        shot_meta << {
                            'label'             => spec[:label],
                            'category'          => spec[:category],
                            'target_mm'         => [spec[:target].x.to_f * 25.4, spec[:target].y.to_f * 25.4, spec[:target].z.to_f * 25.4].map { |v| v.round(1) },
                            'eye_mm'            => [cam.eye.x.to_f * 25.4, cam.eye.y.to_f * 25.4, cam.eye.z.to_f * 25.4].map { |v| v.round(1) },
                            'has_top_down_plan' => spec[:include_top_down_plan] == true,
                            'has_photo'         => !spec[:photo_path].nil?
                        }
                    end
                end
            ensure
                view.camera = saved_camera
                view.invalidate
            end
            elapsed = (Process.clock_gettime(Process::CLOCK_MONOTONIC) - started).round(2)
            plan_count = panels.count { |entry| !entry['plan_path'].nil? }
            {
                '_junction_panels'    => panels,
                '_junction_columns'   => columns,
                '_junction_save_path' => save_path,
                'junctions'           => shot_meta,
                'panel_size'          => [panel_w, panel_h],
                'render_seconds'      => elapsed,
                'summary'             => "Captured #{panels.length} junction close-up(s)#{plan_count > 0 ? " + #{plan_count} top-down plan(s)" : ''} in #{elapsed} s."
            }
        end

        def self.na_resolve_junction_specs(model, params, max_auto, ctx, include_plan_default = false)
            raw_list = Na__Params.Na__Params__Array(params, 'junctions', nil, min_items: 1, max_items: 12)
            if raw_list && !raw_list.empty?
                return raw_list.each_with_index.map do |item, idx|
                    unless item.is_a?(Hash)
                        raise Na__McpError.new('invalid_params', "junctions[#{idx}] must be an object.", nil)
                    end

                    label = (item['label'] || "JUNCTION #{idx + 1}").to_s
                    dist_factor = item['distance_factor'] ? item['distance_factor'].to_f : 1.8
                    dist_factor = 0.5 if dist_factor < 0.5
                    dist_factor = 6.0 if dist_factor > 6.0

                    target_pt = nil
                    top_z_in = nil
                    radius_in = Na__Units.Na__Units__ToInches(item['radius'] || 1400.0, ctx[:unit])
                    if item['ids'].is_a?(Array) && !item['ids'].empty?
                        ents = Na__EntityResolver.Na__EntityResolver__RequireEntities(model, item['ids'].map(&:to_i), "junctions[#{idx}].ids")
                        bb = Geom::BoundingBox.new
                        ents.each { |e| bb.add(e.bounds) if e.respond_to?(:bounds) }
                        target_pt = bb.center
                        top_z_in = bb.max.z.to_f
                        radius_in = [bb.diagonal * 0.5, 12.0].max
                    end
                    if item['target'].is_a?(Array) && item['target'].length == 3
                        t_in = item['target'].map { |v| Na__Units.Na__Units__ToInches(v, ctx[:unit]) }
                        target_pt = Geom::Point3d.new(t_in[0], t_in[1], t_in[2])
                    end
                    unless target_pt
                        raise Na__McpError.new('invalid_params', "junctions[#{idx}] needs either ids or target [x, y, z].", nil)
                    end
                    top_z_in ||= target_pt.z.to_f + radius_in

                    eye_pt = nil
                    if item['eye'].is_a?(Array) && item['eye'].length == 3
                        e_in = item['eye'].map { |v| Na__Units.Na__Units__ToInches(v, ctx[:unit]) }
                        eye_pt = Geom::Point3d.new(e_in[0], e_in[1], e_in[2])
                    end

                    dir_arr = if item['direction'].is_a?(Array) && item['direction'].length == 3
                                  item['direction'].map(&:to_f)
                              elsif item['view'] && NA_STANDARD_VIEWS.key?(item['view'].to_s)
                                  NA_STANDARD_VIEWS[item['view'].to_s].first
                              else
                                  [1.0, -1.1, 0.55]
                              end

                    want_plan = Na__Params.Na__Params__Has(item, 'include_top_down_plan') ? (item['include_top_down_plan'] == true) : include_plan_default

                    {
                        label: label,
                        category: 'EXPLICIT',
                        target: target_pt,
                        top_z_in: top_z_in,
                        eye: eye_pt,
                        radius_in: radius_in,
                        direction: dir_arr,
                        distance_factor: dist_factor,
                        hidden_geometry: item['hidden_geometry'] == true,
                        include_top_down_plan: want_plan,
                        photo_path: item['photo_path'] ? File.expand_path(item['photo_path'].to_s) : nil,
                        photo_label: item['photo_label'] ? item['photo_label'].to_s : nil
                    }
                end
            end

            # Auto-detect mode: walk visible containers and collect key architectural junctions.
            roots = if Na__Params.Na__Params__Has(params, 'ids')
                        Na__Params.Na__Params__IdArray(params, 'ids').map { |id| Na__EntityResolver.Na__EntityResolver__RequireInstance(model, id, 'ids') }
                    else
                        model.entities.select { |e| Na__EntityResolver.Na__EntityResolver__IsInstance(e) }
                    end

            found = []
            na_auto_detect_junctions(roots, Geom::Transformation.new, '', 0, 12, found)

            # Deduplicate nearby hits of the same category, then select round-robin across
            # categories so auto-detect covers Chimney, Dormer, Velux, RWP, Lantern, Parapet.
            by_cat = Hash.new { |h, k| h[k] = [] }
            found.each do |cand|
                list = by_cat[cand[:category]]
                dup = list.any? { |prev| prev[:target].distance(cand[:target]) < (600.0 / 25.4) }
                list << cand unless dup
            end
            cat_order = NA_JUNCTION_PATTERNS.map { |pat| pat[0] }
            cat_order.each { |cat| by_cat[cat].sort_by! { |c| c[:label] } }
            selected = []
            round = 0
            while selected.length < max_auto
                added = false
                cat_order.each do |cat|
                    cand = by_cat[cat][round]
                    next unless cand

                    cand[:include_top_down_plan] = include_plan_default
                    selected << cand
                    added = true
                    break if selected.length >= max_auto
                end
                break unless added
                round += 1
            end
            selected
        end
        private_class_method :na_resolve_junction_specs

        def self.na_auto_detect_junctions(instances, parent_tr, prefix, depth, max_depth, out)
            return if depth > max_depth

            instances.each do |inst|
                next unless inst && inst.valid? && !inst.hidden?
                next if inst.layer && !inst.layer.visible?

                defn = inst.definition
                next unless defn

                display = inst.name.to_s.empty? ? defn.name.to_s : inst.name.to_s
                tag     = Na__EntityResolver.Na__EntityResolver__TagDisplayName(inst.layer)
                next if NA_JUNCTION_SKIP_RE.match?(display) || NA_JUNCTION_SKIP_RE.match?(tag)

                tr = parent_tr * inst.transformation
                children = defn.entities.select { |e| Na__EntityResolver.Na__EntityResolver__IsInstance(e) }
                is_wrapper = NA_JUNCTION_WRAP_RE.match?(display) && !children.empty?

                matched = if is_wrapper
                              nil
                          else
                              NA_JUNCTION_PATTERNS.find do |_cat, inc_re, exc_re, _dir, _df, _zfrac|
                                  inc_re.match?(display) && (exc_re.nil? || !exc_re.match?(display))
                              end
                          end

                if matched
                    cat, _inc, _exc, dir_arr, df, zfrac = matched
                    bb = na_world_bounds_for_instance(inst, parent_tr)
                    if bb && !bb.empty? && bb.diagonal > 4.0
                        cx = (bb.min.x + bb.max.x) * 0.5
                        cy = (bb.min.y + bb.max.y) * 0.5
                        cz = bb.min.z + (bb.max.z - bb.min.z) * zfrac
                        rad = [bb.diagonal * 0.45, 24.0].max
                        rad = 95.0 if rad > 95.0
                        short_name = display.gsub(/\A(?:SUB|EXISTING|PROPOSED)__(?:HostDwelling|Orangery|MainBuilding)?__?/i, '')
                                            .gsub(/\A(?:Chimney|Rooflight|Roof)__/i, '')
                                            .tr('_', ' ').strip[0, 22]
                        out << {
                            label: "#{cat}: #{short_name}",
                            category: cat,
                            target: Geom::Point3d.new(cx, cy, cz),
                            top_z_in: bb.max.z.to_f,
                            eye: nil,
                            radius_in: rad,
                            direction: dir_arr,
                            distance_factor: df,
                            hidden_geometry: false,
                            include_top_down_plan: false,
                            photo_path: nil,
                            photo_label: nil
                        }
                    end
                    next if %w[CHIMNEY DORMER VELUX RWP\ PLINTH LANTERN].include?(cat)
                end

                children = defn.entities.select { |e| Na__EntityResolver.Na__EntityResolver__IsInstance(e) }
                na_auto_detect_junctions(children, tr, prefix.empty? ? display : "#{prefix} > #{display}", depth + 1, max_depth, out) unless children.empty?
            end
        end
        private_class_method :na_auto_detect_junctions

        def self.na_world_bounds_for_instance(inst, parent_tr)
            bb = Geom::BoundingBox.new
            b = inst.bounds
            return bb if b.empty?

            8.times { |i| bb.add(parent_tr * b.corner(i)) }
            bb
        end
        private_class_method :na_world_bounds_for_instance

        def self.na_junction_camera(spec, fov)
            target = spec[:target]
            if spec[:eye]
                eye = spec[:eye]
                dir = eye - target
                up = (dir.length > 1.0e-6 && dir.parallel?(Z_AXIS)) ? Y_AXIS : Z_AXIS
                return Sketchup::Camera.new(eye, target, up, true, fov)
            end
            dx, dy, dz = spec[:direction]
            dlen = Math.sqrt(dx * dx + dy * dy + dz * dz)
            dx, dy, dz = [1.0, -1.1, 0.55] if dlen < 1.0e-6
            vec = Geom::Vector3d.new(dx, dy, dz)
            vec.normalize!
            dist = [spec[:radius_in] * spec[:distance_factor] * 2.1, 20.0].max
            eye = target.offset(vec, dist)
            up = vec.parallel?(Z_AXIS) ? Y_AXIS : Z_AXIS
            Sketchup::Camera.new(eye, target, up, true, fov)
        end
        private_class_method :na_junction_camera

        # Pure helper for orthographic Top-Down Plan camera geometry (1.0.54, tested offline).
        # Returns world inches for eye, target, up (+Y Plan North) and orthographic viewport height.
        def self.Na__Handlers__View__TopDownPlanCameraSpec(target_in, radius_in, distance_factor, top_z_in = nil)
            tx = target_in[0].to_f
            ty = target_in[1].to_f
            tz = target_in[2].to_f
            rad = [radius_in.to_f, 12.0].max
            df = [[distance_factor.to_f, 0.5].max, 6.0].min
            height_in = [rad * df * 1.6, 24.0].max
            clearance = [height_in * 3.0, 400.0].max
            roof_top = [top_z_in ? top_z_in.to_f : (tz + rad), tz].max
            {
                eye_in: [tx, ty, roof_top + clearance],
                target_in: [tx, ty, tz],
                up: [0.0, 1.0, 0.0],
                height_in: height_in,
                perspective: false
            }
        end

        def self.na_junction_top_down_camera(spec)
            t = spec[:target]
            plan = self.Na__Handlers__View__TopDownPlanCameraSpec(
                [t.x.to_f, t.y.to_f, t.z.to_f], spec[:radius_in], spec[:distance_factor], spec[:top_z_in]
            )
            cam = Sketchup::Camera.new(
                Geom::Point3d.new(*plan[:eye_in]),
                Geom::Point3d.new(*plan[:target_in]),
                Geom::Vector3d.new(*plan[:up]),
                false
            )
            cam.height = plan[:height_in]
            cam
        end
        private_class_method :na_junction_top_down_camera

        # Build merged capture-only rendering_options hash (pure helper, tested offline).
        # clean_capture sets DisplayFog/InactiveHidden/InactiveFade false; explicit rendering_options override on top.
        def self.Na__Handlers__View__CaptureRenderingChanges(params)
            changes = {}
            changes.merge!(NA_CLEAN_CAPTURE_OPTIONS) if Na__Params.Na__Params__Boolean(params, 'clean_capture', false)
            explicit = Na__Params.Na__Params__Hash(params, 'rendering_options', nil)
            if explicit
                explicit.each { |key, value| changes[key.to_s] = value unless value.nil? }
            end
            changes
        end

        def self.na_validate_rendering_keys(provider, changes)
            valid_keys = provider.keys
            changes.each_key do |key|
                unless valid_keys.include?(key)
                    raise Na__McpError.new('invalid_params', "rendering_options: '#{key}' is not a key this SketchUp has.",
                                           "Valid keys: #{valid_keys.first(80).join(', ')}.")
                end
            end
        end

        # Temporary RenderingOptions override for one capture only: restores every touched key in ensure,
        # wrapped in an always-aborted operation so SketchUp's undo stack stays untouched (1.0.48).
        def self.na_with_rendering_options(model, changes, ctx)
            return yield if changes.empty?

            provider = model.rendering_options
            saved = {}
            changes.each_key { |key| saved[key] = provider[key] }
            Na__CommandRouter.Na__CommandRouter__WithAbortedOperation(ctx, 'MCP: Capture View (rendering options)') do
                begin
                    na_set_options(provider, changes, 'rendering_options')
                    model.active_view.refresh
                    yield
                ensure
                    saved.each { |key, value| provider[key] = value }
                    model.active_view.refresh
                end
            end
        end

        # hide_tags (1.0.41): the tags named (a * or ? matches any characters), refused
        # when one is unknown or is Untagged, which can never be hidden.
        def self.na_tags_to_hide(model, params)
            names = Na__Params.Na__Params__Array(params, 'hide_tags', nil, max_items: 500)
            return [] if names.nil?

            untagged = model.layers[0]
            layers = names.flat_map do |name|
                name = name.to_s
                if Na__EntityResolver.Na__EntityResolver__IsUntagged(name)
                    raise Na__McpError.new('invalid_params', 'hide_tags: Untagged cannot be hidden.',
                                           'Name the tags to hide; objects on Untagged stay visible.')
                end
                matches = if name.include?('*') || name.include?('?')
                              model.layers.select { |layer| layer != untagged && File.fnmatch(name, layer.name) }
                          else
                              [model.layers[name]].compact
                          end
                if matches.empty?
                    raise Na__McpError.new('not_found', "hide_tags: no tag #{name.include?('*') || name.include?('?') ? 'matches' : 'is named'} '#{name}'.",
                                           'List tags with collection_list collection="tags" (in hide_tags a * matches any characters).')
                end
                matches
            end
            layers.uniq
        end

        # The tags are hidden for the block only, in an operation that is always aborted, and
        # shown again in an ensure (inside a batch that is what puts them back).
        def self.na_with_tags_hidden(layers, ctx)
            return yield if layers.empty?

            Na__CommandRouter.Na__CommandRouter__WithAbortedOperation(ctx, 'MCP: Capture View (tags hidden)') do
                begin
                    layers.each { |layer| layer.visible = false }
                    yield
                ensure
                    layers.each { |layer| layer.visible = true if layer.valid? }
                end
            end
        end

        # How the active scene shows as a Match Photo scene, or nil: its name (PMnn__), the
        # record match_photo_edit keeps on its scenes, or a 2D camera kept at a photo's
        # aspect ratio (what Pages#add_matchphoto_page leaves).
        def self.na_match_photo_scene(model)
            page = model.pages.selected_page
            return nil unless page
            return 'name' if page.name =~ NA_MATCH_PHOTO_SCENE
            return 'record' if page.attribute_dictionary(Na__Handlers__MatchPhoto::NA_MP_DICTIONARY, false)

            camera = page.camera
            camera && camera.is_2d? && camera.aspect_ratio.to_f > 0.0 ? 'camera' : nil
        end

        # match_photo_overlay defaults to false when a camera is passed (the agent wants the
        # model) and true without one (the view as Adam sees it, photo and all).
        def self.na_report_match_photo(result, photo_scene, model, params, overridden, ctx)
            scene = model.pages.selected_page.name
            wanted = Na__Params.Na__Params__Has(params, 'match_photo_overlay') ? Na__Params.Na__Params__Boolean(params, 'match_photo_overlay', false) : !overridden
            result['match_photo'] = { 'scene' => scene, 'detected_by' => photo_scene, 'photo_drawn' => true, 'camera_passed' => overridden }
            return if wanted

            ctx[:warnings] << "The active scene '#{scene}' is a Match Photo scene, so SketchUp drew its photo over this capture: it does so " \
                              'whatever camera is set, and its Ruby API cannot hide the photo (tested 25-Nov-2026). Switching scenes is ' \
                              "Adam's call: ask him to click a plain scene tab (or orbit once by hand) before you check geometry, or pass " \
                              'match_photo_overlay: true when you want the photo.'
        end

        # include_point_cloud (1.0.13): the Point Cloud Viewer's seam draws the
        # clouds on show over the capture, in place, for the camera it was just
        # taken with (still set: this runs before the view is restored). A
        # problem never costs the capture: it becomes a warning, whatever it is
        # (1.0.17). follow_scene (1.0.17): the call activated a scene, so the
        # viewer applies that scene's cloud look first; its own timer would do
        # it 0.1 s later, after the capture (and then finds nothing to change).
        def self.na_point_cloud_over(path, width, height, view, ctx, follow_scene = false)
            operations = Na__Handlers__PointCloud.na_operations
            unless operations.const_defined?(:NA_READ_ACTIONS) && operations::NA_READ_ACTIONS.include?('composite')
                ctx[:warnings] << 'include_point_cloud needs Na Point Cloud Viewer 0.14.1 or newer (its Reload Plugin), so the capture has no point cloud.'
                return { 'composited' => false }
            end
            result = Na__Handlers__PointCloud.na_forward(ctx) do
                operations.Na__PointCloudViewer__McpRead('composite', 'camera_object' => view.camera, 'path' => path, 'width' => width, 'height' => height,
                                                         'follow_scene' => follow_scene)
            end
            result.delete('units')
            ctx[:warnings] << result['note'] if result['note']
            result
        rescue Na__McpError => error
            ctx[:warnings] << "The point clouds were not drawn: #{error.message} #{error.na_hint}".strip
            { 'composited' => false }
        rescue StandardError => error
            ctx[:warnings] << "The point clouds were not drawn (#{error.class}: #{error.message}); the image is SketchUp's own capture."
            { 'composited' => false }
        end

        NA_CAPTURE_EXTENSIONS = { 'png' => %w[.png], 'jpg' => %w[.jpg .jpeg] }.freeze

        # save_path (or alias output_path; 1.0.43 creates parent folders
        # automatically, keeps the file and returns saved_to alongside
        # image_file). Extension must match format (1.0.17) as write_image picks
        # its encoder from the extension. Without save_path, writes a capture
        # that the server deletes once it has returned it.
        def self.na_requested_save_path(params)
            has_save = Na__Params.Na__Params__Has(params, 'save_path')
            has_out = Na__Params.Na__Params__Has(params, 'output_path')
            return nil unless has_save || has_out

            save_val = has_save ? Na__Params.Na__Params__String(params, 'save_path', nil, required: true) : nil
            out_val = has_out ? Na__Params.Na__Params__String(params, 'output_path', nil, required: true) : nil
            if has_save && has_out && File.expand_path(save_val) != File.expand_path(out_val)
                raise Na__McpError.new('invalid_params', 'Both save_path and output_path were passed with different paths.',
                                       'Pass save_path only.')
            end
            save_val || out_val
        end

        def self.na_capture_path(params, format)
            requested = na_requested_save_path(params)
            if requested
                path = File.expand_path(requested)
                extension = File.extname(path)
                if extension.empty?
                    path += ".#{format}"
                elsif !NA_CAPTURE_EXTENSIONS.fetch(format, [".#{format}"]).any? { |allowed| extension.casecmp?(allowed) }
                    raise Na__McpError.new('invalid_params', "save_path ends #{extension}, but the image is a #{format.upcase}.",
                                           format == 'png' ? 'Give save_path a .png name (view_capture also saves .jpg with format: "jpg").' : 'Give save_path a .jpg name, or use format: "png".')
                end
                if File.exist?(path) && !Na__Params.Na__Params__Boolean(params, 'overwrite', false)
                    raise Na__McpError.new('file_error', "#{path} already exists.", 'Pass overwrite: true or choose another save_path.')
                end
                parent_dir = File.dirname(path)
                begin
                    Na__PathResolver.Na__PathResolver__EnsureDirectory(parent_dir)
                rescue SystemCallError => error
                    raise Na__McpError.new('file_error', "Could not create folder #{parent_dir}: #{error.message}",
                                           'Check the drive letter and folder permissions.')
                end

                return path
            end

            directory = Na__PathResolver.Na__PathResolver__EnsureDirectory(Na__PathResolver.Na__PathResolver__CapturesDirectory)
            File.join(directory, "Na__SketchUpMcp__Capture__#{Time.now.strftime('%Y%m%d_%H%M%S')}_#{Random.rand(1_000_000)}.#{format}")
        end

        def self.na_camera_copy(camera)
            copy = Sketchup::Camera.new(camera.eye, camera.target, camera.up, camera.perspective?, camera.fov)
            copy.height = camera.height unless camera.perspective?
            copy
        end

        # Activate a scene instantly (its transition time is zeroed for the switch).
        def self.na_activate_scene(model, name)
            page = model.pages[name.to_s]
            raise Na__McpError.new('not_found', "No scene named '#{name}'.", 'List scenes with collection_list collection="scenes".') unless page

            Na__Handlers__Scenes.Na__Handlers__Scenes__ActivateInstantly(model, page)
        end

# endregion -------------------------------------------------------------------

    end # module Na__Handlers__View
end # module Na__SketchUpMcp

# =============================================================================
# END OF FILE
# =============================================================================
