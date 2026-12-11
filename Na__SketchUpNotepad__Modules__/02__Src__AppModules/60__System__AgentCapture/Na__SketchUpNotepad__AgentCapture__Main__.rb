# =============================================================================
# NA SKETCHUP NOTEPAD - AGENT CAPTURE - MAIN
# =============================================================================
#
# FILE       : Na__SketchUpNotepad__AgentCapture__Main__.rb
# NAMESPACE  : Na__SketchUpNotepad::Na__AgentCapture
# MODULE     : Na__AgentCapture (module functions)
# AUTHOR     : Adam Noble - Noble Architecture
# PURPOSE    : Capture Camera and Copy Object for Agents: world context an agent
#              can read, put into the note at the last caret
# CREATED    : 10-Dec-2026 (Notepad 1.0.1)
#
# DESCRIPTION:
# - Adam, 10-Dec-2026: "add a Capture Camera button which also pastes to the
#   last cursor location in the notepad the camera's coordinates and or scene
#   name and details as an agent readable codeblock. and add a copy object for
#   agents button too that does the same (see my agent outliner plugin use this
#   same feature) but it quickly pastes that json and instructions to the
#   notepad environment."
# - CAMERA: read from the active view. The camera is always world (coordinate
#   rule, note 02), so no transformation is applied. API lengths are inches:
#   every length is converted with .to_f first (Length#to_s would emit model
#   units). Branch on perspective? so no stale fov or height is reported.
#   The block carries a ViewSet record shaped exactly like the SketchUp MCP's
#   view_set camera argument, so an agent passes it straight back.
# - OBJECTS (1.0.4): plain SketchUp data, built here from the API. Adam,
#   11-Dec-2026: agents no longer report or talk through the Agent Outliner
#   ("it wastes time and tool calls"), so the note carries no flags, threads,
#   change history or reply instructions: name, type, persistent id,
#   definition and copies, open context, tag, size, origin, hidden, locked.
# - The page asks through the bridge (CORE's Na__Dialog__AddCallback); the
#   answer goes back through Na__Dialog__CallJs to
#   Na__Notepad.Capture.onResult(json) and the page inserts it at the last
#   caret (Editor.insertAtCaret, block). Nothing here edits the model.
# - JSON: written by Na__SketchUpNotepad::Na__JsonHouseStyle (03__AppUtils),
#   the Notepad's one house-style writer.
#
# =============================================================================

require 'json'
require File.expand_path(File.join(File.dirname(__FILE__), '..', '03__AppUtils', 'Na__SketchUpNotepad__AppUtils__JsonHouseStyle__.rb'))   # <-- The one house JSON writer

module Na__SketchUpNotepad
    module Na__AgentCapture

# -----------------------------------------------------------------------------
# REGION | Constants
# -----------------------------------------------------------------------------

        NA_INCH_TO_MM        = 25.4                                    unless defined?(NA_INCH_TO_MM)
        NA_MATCH_TOLERANCE   = 1.0                                     unless defined?(NA_MATCH_TOLERANCE)    # <-- mm: eye and target within 1 mm of the scene's
        NA_ANGLE_TOLERANCE   = 0.01                                    unless defined?(NA_ANGLE_TOLERANCE)    # <-- degrees: fov within this of the scene's
        NA_VECTOR_TOLERANCE  = 1.0e-4                                  unless defined?(NA_VECTOR_TOLERANCE)   # <-- up vectors (unit length)
        NA_MM_DECIMALS       = 1                                       unless defined?(NA_MM_DECIMALS)
        NA_VECTOR_DECIMALS   = 6                                       unless defined?(NA_VECTOR_DECIMALS)
        NA_DATE_FORMAT       = '%d-%b-%Y %H:%M'                        unless defined?(NA_DATE_FORMAT)
        NA_JS_RESULT         = 'Na__Notepad.Capture.onResult'          unless defined?(NA_JS_RESULT)

        NA_CALLBACK__CAMERA  = 'Na__Notepad__Capture__Camera'          unless defined?(NA_CALLBACK__CAMERA)
        NA_CALLBACK__OBJECT  = 'Na__Notepad__Capture__Object'          unless defined?(NA_CALLBACK__OBJECT)
        NA_MAX_OBJECTS       = 200                                     unless defined?(NA_MAX_OBJECTS)
        NA_OBJECT_KINDS      = { 'Group' => 'Group', 'ComponentInstance' => 'Component', 'Image' => 'Image',
                                 'SectionPlane' => 'Section plane' }.freeze unless defined?(NA_OBJECT_KINDS)

        NA_AGENT_NOTE__CAMERA = 'To restore this view, call the SketchUp MCP tool view_set with camera set to the SketchUp__CameraCapture__ViewSet object (world coordinates, millimetres, the default units). Fov is SketchUp Camera#fov in degrees; Camera__FovIsHeight says whether it is vertical.'.freeze unless defined?(NA_AGENT_NOTE__CAMERA)

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Dialog Wiring (called by the Dialog Manager)
# -----------------------------------------------------------------------------

        # FUNCTION | Register the Two Bridge Callbacks
        # ------------------------------------------------------------
        # Through CORE's AddCallback (payload parsed, one rescue). The model is
        # the one the page SHOWS (Na__Dialog__Model), never active_model: on
        # 2027 another tab's model may be in front.
        def self.register_callbacks(dialog)
            manager = Na__SketchUpNotepad::Na__DialogManager
            manager.Na__Dialog__AddCallback(dialog, NA_CALLBACK__CAMERA) do |_payload|
                self.na_answer(self.Na__AgentCapture__CameraResult(manager.Na__Dialog__Model))
            end
            manager.Na__Dialog__AddCallback(dialog, NA_CALLBACK__OBJECT) do |_payload|
                self.na_answer(self.Na__AgentCapture__ObjectResult(manager.Na__Dialog__Model))
            end
            true
        end
        # ---------------------------------------------------------------

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Public Builders (pure: no dialog, no clipboard, no model change)
# -----------------------------------------------------------------------------

        # FUNCTION | Camera Capture as the Result the Page Inserts
        # ------------------------------------------------------------
        # @return [Hash] { 'ok', 'kind', 'text', 'message' }
        def self.Na__AgentCapture__CameraResult(model)
            return self.na_result(false, 'camera', nil, 'Capture Camera: no model is open.') unless model

            record = self.Na__AgentCapture__CameraRecord(model)
            scene  = record['SketchUp__CameraCapture__Record']['Scene__Name']
            title  = scene ? "Camera Capture: #{scene}" : 'Camera Capture: no scene'
            text   = "#### #{title} (#{Time.now.strftime(NA_DATE_FORMAT)})\n\n```json\n#{Na__SketchUpNotepad::Na__JsonHouseStyle.Na__Json__Dump(record)}\n```"
            self.na_result(true, 'camera', text, "#{title}: inserted in the note.")
        rescue StandardError => error
            self.na_result(false, 'camera', nil, "Capture Camera failed: #{error.class}: #{error.message}")
        end
        # ---------------------------------------------------------------

        # FUNCTION | The Camera Record (world mm)
        # ------------------------------------------------------------
        def self.Na__AgentCapture__CameraRecord(model)
            view   = model.active_view
            camera = view.camera
            persp  = camera.perspective?
            up     = self.na_safe_up(camera)
            page   = self.na_selected_page(model)
            match  = self.na_scene_match(page, camera)
            width  = view.vpwidth.to_i
            height = view.vpheight.to_i
            fov    = persp ? camera.fov.to_f : nil
            fov_h  = persp ? self.na_fov_is_height(camera) : nil

            record = {
                'Capture__Kind'                 => 'SketchUpCamera',
                'Capture__TakenAt'              => Time.now.strftime(NA_DATE_FORMAT),
                'Model__Title'                  => model.title.to_s.empty? ? 'Untitled' : model.title.to_s,
                'Model__Path'                   => model.path.to_s.empty? ? nil : model.path.to_s,
                'Scene__Name'                   => page ? page.name.to_s : nil,
                'Scene__UsesCamera'             => page ? match[:uses_camera] : nil,
                'Scene__MatchesView'            => page ? match[:matches] : nil,
                'Scene__MatchNote'              => match[:note],
                'Camera__Projection'            => persp ? 'perspective' : 'parallel',
                'Camera__EyeMm'                 => self.na_point_mm(camera.eye),
                'Camera__TargetMm'              => self.na_point_mm(camera.target),
                'Camera__Up'                    => self.na_vector(up),
                'Camera__Direction'             => self.na_vector(camera.direction),
                'Camera__DistanceMm'            => self.na_round_mm(camera.eye.distance(camera.target).to_f * NA_INCH_TO_MM),
                'Camera__FovDeg'                => fov ? fov.round(4) : nil,
                'Camera__FovIsHeight'           => fov_h,
                'Camera__VerticalFovDeg'        => persp ? self.na_vertical_fov(camera, width, height) : nil,
                'Camera__FocalLengthMm'         => persp && camera.respond_to?(:focal_length) ? camera.focal_length.to_f.round(3) : nil,
                'Camera__ImageWidthMm'          => camera.respond_to?(:image_width) ? camera.image_width.to_f.round(3) : nil,
                'Camera__OrthoHeightMm'         => persp ? nil : self.na_round_mm(camera.height.to_f * NA_INCH_TO_MM),
                'Camera__AspectRatio'           => camera.respond_to?(:aspect_ratio) ? camera.aspect_ratio.to_f.round(6) : nil,
                'Camera__AspectRatioNote'       => '0.0 means the camera follows the viewport.',
                'Camera__Shifted2d'             => camera.respond_to?(:is_2d?) ? (camera.is_2d? ? true : false) : nil,
                'View__WidthPx'                 => width,
                'View__HeightPx'                => height,
                'View__AspectRatio'             => height > 0 ? (width.to_f / height).round(4) : nil
            }
            record['Camera__Shifted2dNote'] = '2D pan or zoom is on: view_set cannot rebuild it, only the 3D camera.' if record['Camera__Shifted2d']

            view_set = {
                'eye'         => record['Camera__EyeMm'],
                'target'      => record['Camera__TargetMm'],
                'up'          => record['Camera__Up'],
                'perspective' => persp
            }
            view_set[persp ? 'fov' : 'ortho_height'] = persp ? record['Camera__FovDeg'] : record['Camera__OrthoHeightMm']

            {
                'SketchUp__CameraCapture__Record'    => record,
                'SketchUp__CameraCapture__ViewSet'   => view_set,
                'SketchUp__CameraCapture__AgentNote' => NA_AGENT_NOTE__CAMERA
            }
        end
        # ---------------------------------------------------------------

        # FUNCTION | Selected Objects as Plain SketchUp Data
        # ------------------------------------------------------------
        # @return [Hash] { 'ok', 'kind', 'text', 'message' }
        def self.Na__AgentCapture__ObjectResult(model)
            return self.na_result(false, 'object', nil, 'Copy Object for Agents: no model is open.') unless model

            targets = self.na_object_targets(model)
            if targets.empty?
                return self.na_result(false, 'object', nil, 'Copy Object for Agents: select a group, component, image or section plane first.')
            end

            body  = self.na_object_text(model, targets)
            fence = self.na_fence_for(body)
            count = "#{targets.length} object#{targets.length == 1 ? '' : 's'}"
            text  = "#### Objects for Agents: #{count} (#{Time.now.strftime(NA_DATE_FORMAT)})\n\n#{fence}text\n#{body}\n#{fence}"
            self.na_result(true, 'object', text, "#{count} for agents: inserted in the note.")
        rescue StandardError => error
            self.na_result(false, 'object', nil, "Copy Object for Agents failed: #{error.class}: #{error.message}")
        end
        # ---------------------------------------------------------------

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Private Helpers
# -----------------------------------------------------------------------------

        def self.na_result(ok, kind, text, message)
            { 'ok' => ok, 'kind' => kind, 'text' => text, 'message' => message }
        end

        # Send the result to the page through CORE's one road, and say it on the status bar too.
        def self.na_answer(result)
            Sketchup.status_text = result['message'].to_s if Sketchup.respond_to?(:status_text=)
            Na__SketchUpNotepad::Na__DialogManager.Na__Dialog__CallJs(NA_JS_RESULT, result)
        end

        # The selected objects worth reporting, in selection order.
        def self.na_object_targets(model)
            model.selection.to_a.select do |entity|
                entity.respond_to?(:typename) && NA_OBJECT_KINDS.key?(entity.typename) &&
                    (!entity.respond_to?(:valid?) || entity.valid?)
            end.first(NA_MAX_OBJECTS)
        end

        # The model line, the open context, then a few lines per object.
        def self.na_object_text(model, targets)
            title = model.title.to_s.empty? ? 'Untitled' : model.title.to_s
            lines = ["Model: #{title}#{model.path.to_s.empty? ? '   (not saved yet)' : "   #{model.path}"}"]
            open  = model.respond_to?(:active_path) ? Array(model.active_path) : []
            lines << "Open context: #{open.map { |e| self.na_shown_name(e) }.join(' > ')} (positions are world)" unless open.empty?
            lines << ''
            targets.each_with_index { |entity, index| lines.concat(self.na_object_lines(entity, index + 1)) }
            lines.join("\n").rstrip
        end

        def self.na_object_lines(entity, number)
            kind = NA_OBJECT_KINDS[entity.typename]
            id   = entity.respond_to?(:persistent_id) ? entity.persistent_id : entity.entityID
            head = "#{number}. #{self.na_shown_name(entity)}   [#{kind}, id #{id}]"
            defn = entity.respond_to?(:definition) ? entity.definition : nil
            if kind == 'Component' && defn
                copies = defn.respond_to?(:count_used_instances) ? defn.count_used_instances : defn.instances.length
                head  += "   definition #{defn.name} (#{copies} cop#{copies == 1 ? 'y' : 'ies'})"
            end
            facts = []
            facts << "Tag: #{entity.layer.name}" if entity.respond_to?(:layer) && entity.layer
            if entity.respond_to?(:bounds) && !(entity.bounds.respond_to?(:empty?) && entity.bounds.empty?)
                box = entity.bounds
                facts << "Size: #{[box.width, box.height, box.depth].map { |v| self.na_mm_text(v) }.join(' x ')} mm"
            end
            if kind != 'Section plane' && entity.respond_to?(:transformation)
                origin = entity.transformation.origin
                facts << "Origin: #{[origin.x, origin.y, origin.z].map { |v| self.na_mm_text(v) }.join(', ')} mm"
            end
            facts << 'hidden' if entity.respond_to?(:hidden?) && entity.hidden?
            facts << 'locked' if entity.respond_to?(:locked?) && entity.locked?
            [head, "   #{facts.join('   ')}"]
        end

        # The name the Outliner shows: the instance name, else the definition name.
        def self.na_shown_name(entity)
            name = entity.respond_to?(:name) ? entity.name.to_s : ''
            return name unless name.empty?

            defn = entity.respond_to?(:definition) ? entity.definition : nil
            defn ? defn.name.to_s : NA_OBJECT_KINDS.fetch(entity.respond_to?(:typename) ? entity.typename : '', 'Object')
        end

        # A length in inches as mm to 0.1, with no trailing .0.
        def self.na_mm_text(inches)
            self.na_round_mm(inches.to_f * NA_INCH_TO_MM).to_s.sub(/\.0\z/, '')
        end

        # A fence longer than any backtick run inside the text, so it never closes early.
        def self.na_fence_for(text)
            longest = text.scan(/`+/).map(&:length).max.to_i
            '`' * [3, longest + 1].max
        end

        def self.na_selected_page(model)
            pages = model.respond_to?(:pages) ? model.pages : nil
            return nil unless pages && pages.respond_to?(:selected_page)

            pages.selected_page
        end

        # Does the live view still show the selected scene's camera?
        def self.na_scene_match(page, camera)
            return { uses_camera: nil, matches: nil, note: 'The model has no scenes, or none is selected.' } unless page

            uses = page.respond_to?(:use_camera?) ? (page.use_camera? ? true : false) : true
            unless uses
                return { uses_camera: false, matches: nil, note: 'The selected scene does not save a camera, so it cannot match the view.' }
            end

            stored = page.camera
            return { uses_camera: true, matches: nil, note: 'The selected scene holds no camera.' } unless stored

            matches = self.na_same_camera?(stored, camera)
            note = matches ? 'The view is still the selected scene\'s camera.' : 'The view has moved since the scene was selected: the camera here is the live view, not the scene.'
            { uses_camera: true, matches: matches, note: note }
        end

        def self.na_same_camera?(a, b)
            return false unless (a.perspective? ? true : false) == (b.perspective? ? true : false)
            return false unless a.eye.distance(b.eye).to_f * NA_INCH_TO_MM <= NA_MATCH_TOLERANCE
            return false unless a.target.distance(b.target).to_f * NA_INCH_TO_MM <= NA_MATCH_TOLERANCE

            ua = self.na_safe_up(a)
            ub = self.na_safe_up(b)
            return false unless (ua.x.to_f - ub.x.to_f).abs <= NA_VECTOR_TOLERANCE && (ua.y.to_f - ub.y.to_f).abs <= NA_VECTOR_TOLERANCE && (ua.z.to_f - ub.z.to_f).abs <= NA_VECTOR_TOLERANCE

            if a.perspective?
                (a.fov.to_f - b.fov.to_f).abs <= NA_ANGLE_TOLERANCE
            else
                (a.height.to_f - b.height.to_f).abs * NA_INCH_TO_MM <= NA_MATCH_TOLERANCE
            end
        end

        # Up can be degenerate (note 16): fall back to the camera's y axis.
        def self.na_safe_up(camera)
            up  = camera.up
            dir = camera.direction
            if up.nil? || up.length.to_f < 1.0e-9 || (dir && up.normalize.cross(dir.normalize).length.to_f < 1.0e-6)
                return camera.yaxis if camera.respond_to?(:yaxis)
            end
            up.normalize
        rescue StandardError
            camera.respond_to?(:yaxis) ? camera.yaxis : camera.up                    # <-- A zero direction (eye on target) cannot be normalised
        end

        def self.na_fov_is_height(camera)
            return (camera.fov_is_height? ? true : false) if camera.respond_to?(:fov_is_height?)

            camera.respond_to?(:aspect_ratio) ? camera.aspect_ratio.to_f.zero? : true
        end

        # The vertical field of view in degrees, whichever way fov is held.
        def self.na_vertical_fov(camera, width, height)
            fov = camera.fov.to_f
            return fov.round(4) if self.na_fov_is_height(camera)

            aspect = camera.respond_to?(:aspect_ratio) && camera.aspect_ratio.to_f > 0 ? camera.aspect_ratio.to_f : (height > 0 ? width.to_f / height : 1.0)
            half   = fov * Math::PI / 360.0
            (2.0 * Math.atan(Math.tan(half) / aspect) * 180.0 / Math::PI).round(4)
        end

        def self.na_round_mm(value)
            value.to_f.round(NA_MM_DECIMALS) + 0.0                     # <-- + 0.0 turns -0.0 into 0.0
        end

        def self.na_point_mm(point)
            [point.x, point.y, point.z].map { |v| self.na_round_mm(v.to_f * NA_INCH_TO_MM) }
        end

        def self.na_vector(vector)
            [vector.x, vector.y, vector.z].map { |v| v.to_f.round(NA_VECTOR_DECIMALS) + 0.0 }
        end

# endregion -------------------------------------------------------------------

    end # module Na__AgentCapture
end # module Na__SketchUpNotepad

# =============================================================================
# END OF FILE
# =============================================================================
