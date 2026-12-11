# =============================================================================
# NA NOBLE3D MODELLING TOOLS - IMAGE VIEWER - CAPTURE FLIGHT
# =============================================================================
#
# FILE       : Na__Noble3dModellingTools__ImageCarousel__CaptureFlight__.rb
# NAMESPACE  : Na__Noble3dModellingTools::Na__ImageCarousel__CaptureFlight
# MODULE     : Na__ImageCarousel__CaptureFlight
# AUTHOR     : Adam Noble / Noble Architecture
# PURPOSE    : The capture animation: a snapshot in the viewport, then the
#              picture flown to the Image Viewer's window, on any screen
# CREATED    : 11-Dec-2026
#
# DESCRIPTION:
# - Adam, 11-Dec-2026: "Create a custom open GL overlay animation that when the
#   hotkey for a new markup capture is triggered ... shows like a Snapshot to
#   indicate 'Hey viewport image captured' and then fires it off to the window
#   / screen etc that has the image viewer open in so its clear image has been
#   taken and passed to the other window visually".
# - A RELAY OF THREE PAINTERS, one clock, one path:
#     1. THE OVERLAY (Sketchup::Overlay, View#draw2d) paints the viewfinder
#        brackets, the flash and the picture shrinking to a card;
#     2. THE NATIVE CARD (CaptureFlightNative, a click-through layered window)
#        carries the card out of the viewport, over the trays and the desktop,
#        onto the Image Viewer wherever it is;
#     3. THE PAGE (CaptureFlightArrival.js) keeps the canvas veiled until the
#        card arrives, then lands it.
#   Without the native card (not Windows, a failure, switched off) the overlay
#   flies the card to the viewport's edge and the page still lands it.
# - THE THREE CALLS, all from CaptureDialog's one capture function:
#     Arm(model)                    before the picture is written: the brackets
#                                   are painted at once (View#refresh), because
#                                   SketchUp is busy for the next half second;
#     Launch(dialog, model, entry)  the capture is stored: fly it;
#     Abort(model)                  the capture failed: clear the viewport.
#   View#write_image leaves overlays out (plugin skill note 14), so the
#   brackets never reach the saved picture.
# - NEVER IN THE WAY OF A CAPTURE: every entry point rescues and answers
#   false; three faults in a session switch the animation off until SketchUp
#   restarts. The overlay is added to a model the first time it is needed,
#   never while extensions load (plugin skill note 14, the cold-start crash).
# - WHAT THE TIMER DOES: one repeating UI timer. While the viewport has
#   something to paint it invalidates the view; in the flight it moves the
#   native card (cheap, no redraw of the model); at the end it frees the
#   texture, the card and itself.
# - THE LOOK is CaptureFlightTimeline (pure numbers); the timings, sizes and
#   colours are in Na__Noble3dModellingTools__ImageCarousel__CaptureFlight__Config__.json.
#
# =============================================================================

require 'json'
require_relative 'Na__Noble3dModellingTools__ImageCarousel__CaptureFlightTimeline__'
require_relative 'Na__Noble3dModellingTools__ImageCarousel__CaptureFlightNative__'

module Na__Noble3dModellingTools
    module Na__ImageCarousel__CaptureFlight

# -----------------------------------------------------------------------------
# REGION | Constants
# -----------------------------------------------------------------------------

        NA_LOG_PREFIX    = '[Na__ImageCarousel] Capture flight:'.freeze                          unless const_defined?(:NA_LOG_PREFIX)
        NA_OVERLAY_ID    = 'na.noble3dmodellingtools.imageviewer.captureflight'.freeze           unless const_defined?(:NA_OVERLAY_ID)
        NA_OVERLAY_NAME  = 'Image Viewer: Capture Flight'.freeze                                 unless const_defined?(:NA_OVERLAY_NAME)
        NA_OVERLAY_ABOUT = 'The snapshot animation when a viewport capture is taken.'.freeze     unless const_defined?(:NA_OVERLAY_ABOUT)
        NA_CONFIG_PATH   = File.join(__dir__, 'Na__Noble3dModellingTools__ImageCarousel__CaptureFlight__Config__.json').freeze unless const_defined?(:NA_CONFIG_PATH)
        NA_TICK_SECONDS  = 0.012                                                                 unless const_defined?(:NA_TICK_SECONDS)
        NA_ARMED_LIMIT   = 8.0                                                                   unless const_defined?(:NA_ARMED_LIMIT)    # <-- Brackets never outstay a capture that went missing
        NA_MAX_FAULTS    = 3                                                                     unless const_defined?(:NA_MAX_FAULTS)
        NA_MAX_PIXEL     = 100_000.0                                                             unless const_defined?(:NA_MAX_PIXEL)      # <-- draw2d guard (plugin skill note 14)
        NA_DEFAULT_STAGE = [0.22, 0.10, 0.98, 0.92].freeze                                       unless const_defined?(:NA_DEFAULT_STAGE)  # <-- The canvas in the dialog, until the page reports it
        NA_IMAGE_UVS     = [[0, 1, 0], [1, 1, 0], [1, 0, 0], [0, 0, 0]].freeze                   unless const_defined?(:NA_IMAGE_UVS)      # <-- Top left first; a texture's v runs up

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Module State (Survives Reload Plugin Data)
# -----------------------------------------------------------------------------

        @na_config = nil unless defined?(@na_config)
        @na_flight = nil unless defined?(@na_flight)                         # <-- The one flight armed or in the air
        @na_timer  = nil unless defined?(@na_timer)
        @na_faults = 0   unless defined?(@na_faults)
        @na_stage  = nil unless defined?(@na_stage)                          # <-- [left, top, right, bottom] of the canvas, shares of the page
        @na_last   = nil unless defined?(@na_last)                           # <-- How the last flight went (for the tests and the checklist)

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | The Overlay (It Only Asks This Module to Paint)
# -----------------------------------------------------------------------------

        if defined?(::Sketchup::Overlay) && !const_defined?(:Na__ImageCarousel__CaptureFlightOverlay)
            class Na__ImageCarousel__CaptureFlightOverlay < ::Sketchup::Overlay
                def initialize
                    super(NA_OVERLAY_ID, NA_OVERLAY_NAME, description: NA_OVERLAY_ABOUT)
                end

                def draw(view)
                    Na__ImageCarousel__CaptureFlight.na_draw(view)
                end
            end
        end

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Config
# -----------------------------------------------------------------------------

        # FUNCTION | The Animation's Tunables (the Sidecar Over the Defaults)
        # ------------------------------------------------------------
        def self.Na__ImageCarousel__CaptureFlight__Config(reload = false)
            return @na_config if @na_config && !reload
            cfg = Na__ImageCarousel__CaptureFlightTimeline::NA_DEFAULTS.dup
            cfg[:enabled]      = true
            cfg[:native_card]  = true
            cfg[:page_landing] = true
            begin
                doc      = JSON.parse(File.read(NA_CONFIG_PATH, encoding: 'bom|utf-8'))
                switches = doc['CaptureFlight__Play__Switches']  || {}
                seconds  = doc['CaptureFlight__Timing__Seconds'] || {}
                look     = doc['CaptureFlight__Card__Look']      || {}
                { enabled: 'Switches__Enabled', native_card: 'Switches__NativeCard', page_landing: 'Switches__PageLanding' }.each do |key, name|
                    cfg[key] = switches[name] == true if switches.key?(name)
                end
                { seconds_flash: 'Seconds__Flash', seconds_shrink: 'Seconds__Shrink', seconds_hold: 'Seconds__Hold',
                  seconds_flight: 'Seconds__Flight', seconds_landing: 'Seconds__Landing' }.each do |key, name|
                    cfg[key] = seconds[name].to_f.clamp(0.0, 5.0) if seconds[name].is_a?(Numeric)
                end
                { card_width_px: 'Look__CardWidthPx', band_px: 'Look__BandPx', line_px: 'Look__LinePx', arc_px: 'Look__ArcPx',
                  flash_alpha: 'Look__FlashAlpha', bracket_width: 'Look__BracketWidthPx' }.each do |key, name|
                    cfg[key] = look[name].to_f.clamp(0.0, 2000.0) if look[name].is_a?(Numeric)
                end
                { accent: 'Look__AccentColour', ink: 'Look__InkColour' }.each do |key, name|
                    value = look[name]
                    cfg[key] = value.map { |v| v.to_i.clamp(0, 255) } if value.is_a?(Array) && value.length == 3 && value.all? { |v| v.is_a?(Numeric) }
                end
            rescue StandardError => e
                puts "#{NA_LOG_PREFIX} config sidecar not read (#{e.message}); using defaults"
            end
            @na_config = cfg.freeze
        end
        # ---------------------------------------------------------------

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | The Three Calls: Arm, Launch, Abort
# -----------------------------------------------------------------------------

        # FUNCTION | Arm: the Viewfinder Brackets, Painted Before the Picture Is Written
        # ------------------------------------------------------------
        # @return [Boolean] true when the brackets are up
        def self.Na__ImageCarousel__CaptureFlight__Arm(model = ::Sketchup.active_model)
            return false unless na_playable?
            na_finish(:superseded) if @na_flight
            view    = model && model.active_view
            overlay = view && na_overlay_for(model)
            return false unless overlay
            plan = Na__ImageCarousel__CaptureFlightTimeline.Na__ImageCarousel__CaptureFlightTimeline__Plan(
                cfg: Na__ImageCarousel__CaptureFlight__Config(), vp_w: view.vpwidth, vp_h: view.vpheight
            )
            @na_flight = { model: model, view: view, overlay: overlay, phase: :armed, plan: plan, armed_at: na_now }
            overlay.enabled = true
            view.refresh                                                     # <-- Now: the next thing SketchUp does is write the picture
            na_start_timer                                                   # <-- Only to clear brackets whose capture never launched
            true
        rescue StandardError => e
            na_fault('arm', e)
            false
        end
        # ---------------------------------------------------------------

        # FUNCTION | Launch: the Capture Is Stored, Fly It to the Image Viewer
        # ------------------------------------------------------------
        # @param dialog [UI::HtmlDialog, nil] the Image Viewer (nil: no page landing)
        # @param entry  [Hash] the store's answer: 'path' is the picture's file
        # @return [Boolean] true when the flight started
        def self.Na__ImageCarousel__CaptureFlight__Launch(dialog, model, entry)
            return false unless na_playable?
            flight = @na_flight
            unless flight && flight[:phase] == :armed && flight[:model].equal?(model)
                na_finish(:superseded) if flight
                view    = model && model.active_view
                overlay = view && na_overlay_for(model)
                return false unless overlay
                flight = { model: model, view: view, overlay: overlay }
            end
            view = flight[:view]
            cfg  = Na__ImageCarousel__CaptureFlight__Config()
            path = entry.is_a?(Hash) ? entry['path'].to_s : ''
            raise ArgumentError, 'The capture has no picture file to fly.' unless File.file?(path)

            image = ::Sketchup::ImageRep.new
            image.load_file(path)
            flight[:texture] = view.load_texture(image)
            flight[:dialog]  = dialog

            timeline = Na__ImageCarousel__CaptureFlightTimeline
            native   = Na__ImageCarousel__CaptureFlightNative
            aim      = na_aim(view, cfg)
            plan     = timeline.Na__ImageCarousel__CaptureFlightTimeline__Plan(cfg: cfg, vp_w: view.vpwidth, vp_h: view.vpheight, target: aim && aim[:target], native: aim ? aim[:native] : false)
            if plan[:native]
                scale = aim[:scale]
                made  = native.Na__ImageCarousel__CaptureFlightNative__Make(
                    image, (plan[:card][0] * scale).round, (plan[:card][1] * scale).round,
                    band: (cfg[:band_px] * scale).round, line: [(cfg[:line_px] * scale).round, 1].max, ink: cfg[:ink]
                )
                plan = timeline.Na__ImageCarousel__CaptureFlightTimeline__Plan(cfg: cfg, vp_w: view.vpwidth, vp_h: view.vpheight, target: aim[:target], native: false) unless made
            end
            flight.merge!(plan: plan, phase: :flying, origin: aim && aim[:origin], scale: aim ? aim[:scale] : 1.0,
                          landing_at: timeline.Na__ImageCarousel__CaptureFlightTimeline__LandingAt(plan), landed: false, gl: true, frames: 0, moves: 0)
            @na_flight = flight
            if cfg[:page_landing]
                edge = (cfg[:band_px] + cfg[:line_px]) * 2.0                 # <-- The pad is the whole card, band and line included
                na_page(dialog, 'Na__ImageViewer__CaptureFlight__Incoming',
                        'flightMs' => (flight[:landing_at] * 1000).round, 'landingMs' => (cfg[:seconds_landing] * 1000).round,
                        'cardW' => (plan[:card][0] + edge).round, 'cardH' => (plan[:card][1] + edge).round, 'from' => aim ? aim[:side] : 'left')
            end
            flight[:overlay].enabled = true
            flight[:t0] = na_now                                             # <-- The clock starts when everything is ready
            na_start_timer
            view.invalidate
            true
        rescue StandardError => e
            na_fault('launch', e)
            false
        end
        # ---------------------------------------------------------------

        # FUNCTION | Abort: the Capture Failed, Clear the Viewport
        # ------------------------------------------------------------
        def self.Na__ImageCarousel__CaptureFlight__Abort(_model = nil)
            na_finish(:aborted)
            true
        rescue StandardError => e
            na_fault('abort', e)
            false
        end
        # ---------------------------------------------------------------

        # FUNCTION | Clear the Viewport Before Its Pixels Are Taken
        # ------------------------------------------------------------
        # A second capture pressed while the first is still on the viewport
        # (brackets, flash, the shrinking card) would have that drawing in its
        # picture. End the flight and repaint at once.
        # @return [Boolean] true when something was on the viewport and it was cleared
        def self.Na__ImageCarousel__CaptureFlight__ClearViewport
            flight = @na_flight
            return false unless flight
            view = flight[:view]
            na_finish(:superseded)
            view.refresh if view && view.respond_to?(:refresh)
            true
        rescue StandardError => e
            puts "#{NA_LOG_PREFIX} viewport not cleared before the capture: #{e.class}: #{e.message}"
            false
        end
        # ---------------------------------------------------------------

        # FUNCTION | Reset: Reload Plugin Data, or the Dialog Closed
        # ------------------------------------------------------------
        def self.Na__ImageCarousel__CaptureFlight__Reset
            na_finish(:reset)
            @na_config = nil                                                 # <-- A reload reads the sidecar again
            true
        rescue StandardError => e
            puts "#{NA_LOG_PREFIX} reset failed: #{e.class}: #{e.message}"
            false
        end
        # ---------------------------------------------------------------

        # FUNCTION | The Page Says Where Its Canvas Is (Shares of the Page, 0 to 1)
        # ------------------------------------------------------------
        # @param payload [String, Hash] { left:, top:, right:, bottom: }
        def self.Na__ImageCarousel__CaptureFlight__StageReport(payload)
            data  = payload.is_a?(String) ? JSON.parse(payload) : payload
            stage = %w[left top right bottom].map { |k| data[k] }
            return false unless stage.all? { |v| v.is_a?(Numeric) && v.to_f.finite? }
            stage = stage.map { |v| v.to_f.clamp(0.0, 1.0) }
            return false unless stage[2] - stage[0] > 0.05 && stage[3] - stage[1] > 0.05
            @na_stage = stage
            true
        rescue StandardError
            false
        end
        # ---------------------------------------------------------------

        # FUNCTION | What Is Going On (for the Tests and the Checklist)
        # ------------------------------------------------------------
        def self.Na__ImageCarousel__CaptureFlight__State
            flight = @na_flight
            { 'phase' => flight ? flight[:phase].to_s : 'idle', 'timer' => !@na_timer.nil?, 'faults' => @na_faults,
              'native' => flight && flight[:plan] ? flight[:plan][:native] : false, 'stage' => @na_stage, 'last' => @na_last }
        end
        # ---------------------------------------------------------------

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Where the Card Goes
# -----------------------------------------------------------------------------

        # HELPER FUNCTION | Aim at the Image Viewer's Canvas
        # ------------------------------------------------------------
        # @return [Hash, nil] { target: viewport pixels, origin: the viewport's
        #   top left on the screen, scale: device pixels per logical pixel,
        #   native: can the native card fly, side: where the card comes from as
        #   the dialog sees it }; nil when the windows cannot be found
        def self.na_aim(view, cfg)
            native = Na__ImageCarousel__CaptureFlightNative
            return nil unless native.Na__ImageCarousel__CaptureFlightNative__Available?
            device_w = view.respond_to?(:device_width)  ? view.device_width.to_f  : view.vpwidth.to_f
            device_h = view.respond_to?(:device_height) ? view.device_height.to_f : view.vpheight.to_f
            scale    = view.vpwidth.to_f > 0 ? device_w / view.vpwidth.to_f : 1.0
            from     = native.Na__ImageCarousel__CaptureFlightNative__ViewRect(device_w, device_h)
            to       = native.Na__ImageCarousel__CaptureFlightNative__DialogRect(na_dialog_title)
            return nil unless from && to && scale > 0
            stage = @na_stage || NA_DEFAULT_STAGE
            x = to[0] + (to[2] - to[0]) * (stage[0] + stage[2]) / 2.0
            y = to[1] + (to[3] - to[1]) * (stage[1] + stage[3]) / 2.0
            dx = x - (from[0] + from[2]) / 2.0
            dy = y - (from[1] + from[3]) / 2.0
            side = dx.abs >= dy.abs ? (dx >= 0 ? 'left' : 'right') : (dy >= 0 ? 'top' : 'bottom')
            { target: [(x - from[0]) / scale, (y - from[1]) / scale], origin: [from[0], from[1]], scale: scale,
              native: cfg[:native_card] ? true : false, side: side }
        rescue StandardError => e
            puts "#{NA_LOG_PREFIX} could not aim (#{e.class}: #{e.message}); the card leaves to the Right"
            nil
        end
        # ---------------------------------------------------------------

        # HELPER FUNCTION | The Image Viewer's Window Title
        # ------------------------------------------------------------
        def self.na_dialog_title
            manager = Na__Noble3dModellingTools.const_defined?(:Na__ImageCarousel__DialogManager) ? Na__Noble3dModellingTools.const_get(:Na__ImageCarousel__DialogManager) : nil
            manager && manager.const_defined?(:NA_DIALOG_TITLE) ? manager.const_get(:NA_DIALOG_TITLE).to_s : ''
        end
        # ---------------------------------------------------------------

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | The Timer
# -----------------------------------------------------------------------------

        # HELPER FUNCTION | One Repeating Timer, Never Two
        # ------------------------------------------------------------
        def self.na_start_timer
            return if @na_timer
            @na_timer = ::UI.start_timer(NA_TICK_SECONDS, true) { na_tick }
        end
        # ---------------------------------------------------------------

        # HELPER FUNCTION | One Tick: Repaint the Viewport, Move the Card, Land, Finish
        # ------------------------------------------------------------
        def self.na_tick
            flight = @na_flight
            return na_stop_timer unless flight
            if flight[:phase] == :armed
                na_finish(:never_launched) if na_now - flight[:armed_at] > NA_ARMED_LIMIT
                return
            end
            timeline = Na__ImageCarousel__CaptureFlightTimeline
            t        = na_now - flight[:t0]
            frame    = timeline.Na__ImageCarousel__CaptureFlightTimeline__Frame(flight[:plan], t)
            return na_finish(:landed) if frame[:phase] == :done

            if frame[:gl_active]
                flight[:view].invalidate
            elsif flight[:gl]
                flight[:gl] = false                                          # <-- The viewport's part is over: one last repaint clears it
                flight[:overlay].enabled = false
                flight[:view].invalidate
            end
            if flight[:plan][:native] && frame[:card]
                x = flight[:origin][0] + frame[:card][:centre][0] * flight[:scale]
                y = flight[:origin][1] + frame[:card][:centre][1] * flight[:scale]
                flight[:moves] += 1 if Na__ImageCarousel__CaptureFlightNative.Na__ImageCarousel__CaptureFlightNative__Place(x, y, frame[:card][:alpha])
            end
            if !flight[:landed] && t >= flight[:landing_at]
                flight[:landed] = true
                if Na__ImageCarousel__CaptureFlight__Config()[:page_landing]
                    na_page(flight[:dialog], 'Na__ImageViewer__CaptureFlight__Land', 'landingMs' => (flight[:plan][:cfg][:seconds_landing] * 1000).round)
                end
            end
        rescue StandardError => e
            na_fault('tick', e)
        end
        # ---------------------------------------------------------------

        # HELPER FUNCTION | Stop the Timer
        # ------------------------------------------------------------
        def self.na_stop_timer
            ::UI.stop_timer(@na_timer) if @na_timer
            @na_timer = nil
        end
        # ---------------------------------------------------------------

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Painting (Called by the Overlay on Every Redraw)
# -----------------------------------------------------------------------------

        # HELPER FUNCTION | Paint the Frame for Now
        # ------------------------------------------------------------
        # A paint that raises ends the flight: it must not raise on every frame.
        def self.na_draw(view)
            flight = @na_flight
            return unless flight && flight[:plan] && flight[:view].equal?(view)
            t     = flight[:phase] == :armed ? nil : na_now - flight[:t0]
            frame = Na__ImageCarousel__CaptureFlightTimeline.Na__ImageCarousel__CaptureFlightTimeline__Frame(flight[:plan], t)
            frame[:prims].each { |prim| na_paint(view, prim, flight[:texture]) }
            flight[:frames] += 1 if flight[:frames]
        rescue StandardError => e
            na_fault('draw', e)
        end
        # ---------------------------------------------------------------

        # HELPER FUNCTION | One Primitive Through View#draw2d
        # ------------------------------------------------------------
        def self.na_paint(view, prim, texture)
            points = prim[:pts].map { |x, y| [x.to_f, y.to_f, 0.0] }
            return unless points.flatten.all? { |v| v.finite? && v.abs < NA_MAX_PIXEL }
            case prim[:kind]
            when 'quad'
                view.drawing_color = ::Sketchup::Color.new(*prim[:rgba])
                view.draw2d(::GL_QUADS, points)
            when 'image'
                return unless texture
                view.drawing_color = ::Sketchup::Color.new(255, 255, 255, 255)
                view.draw2d(::GL_QUADS, points, texture: texture, uvs: NA_IMAGE_UVS)
            when 'lines'
                view.line_stipple  = ''
                view.line_width    = prim[:width].to_f
                view.drawing_color = ::Sketchup::Color.new(*prim[:rgba])
                view.draw2d(::GL_LINES, points)
            end
        end
        # ---------------------------------------------------------------

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Housekeeping
# -----------------------------------------------------------------------------

        # HELPER FUNCTION | May the Animation Play?
        # ------------------------------------------------------------
        def self.na_playable?
            @na_faults < NA_MAX_FAULTS && Na__ImageCarousel__CaptureFlight__Config()[:enabled] &&
                defined?(::Sketchup::Overlay) && const_defined?(:Na__ImageCarousel__CaptureFlightOverlay)
        end
        # ---------------------------------------------------------------

        # HELPER FUNCTION | This Model's Capture Flight Overlay (Added the First Time)
        # ------------------------------------------------------------
        # Found by id, so Reload Plugin Data and a second viewer session reuse
        # it: a model takes one overlay per id, and a removed one cannot go back.
        def self.na_overlay_for(model)
            return nil unless model.respond_to?(:overlays)
            model.overlays.each { |overlay| return overlay if overlay.respond_to?(:overlay_id) && overlay.overlay_id == NA_OVERLAY_ID }
            overlay = Na__ImageCarousel__CaptureFlightOverlay.new
            return nil unless model.overlays.add(overlay)
            overlay.enabled = false
            overlay
        end
        # ---------------------------------------------------------------

        # HELPER FUNCTION | End a Flight and Free Everything It Held
        # ------------------------------------------------------------
        def self.na_finish(reason)
            flight     = @na_flight
            @na_flight = nil
            na_stop_timer
            Na__ImageCarousel__CaptureFlightNative.Na__ImageCarousel__CaptureFlightNative__Destroy()
            return unless flight
            @na_last = { 'reason' => reason.to_s, 'frames' => flight[:frames].to_i, 'moves' => flight[:moves].to_i,
                         'native' => flight[:plan] ? flight[:plan][:native] : false, 'landed' => flight[:landed] ? true : false }
            if reason != :landed && flight[:phase] == :flying && !flight[:landed]   # <-- A veiled page must never stay veiled
                na_page(flight[:dialog], 'Na__ImageViewer__CaptureFlight__Land', 'landingMs' => 0)
            end
            view = flight[:view]
            begin
                flight[:overlay].enabled = false if flight[:overlay] && (!flight[:overlay].respond_to?(:valid?) || flight[:overlay].valid?)
                view.release_texture(flight[:texture]) if flight[:texture] && view.respond_to?(:release_texture)
                view.invalidate
            rescue StandardError => e
                puts "#{NA_LOG_PREFIX} tidy after '#{reason}' skipped: #{e.class}: #{e.message}"   # <-- The model may have closed mid-flight
            end
        end
        # ---------------------------------------------------------------

        # HELPER FUNCTION | A Fault: Log It, End the Flight, Count It
        # ------------------------------------------------------------
        def self.na_fault(where, error)
            @na_faults += 1
            puts "#{NA_LOG_PREFIX} #{where} failed (#{@na_faults} of #{NA_MAX_FAULTS}): #{error.class}: #{error.message}"
            puts "#{NA_LOG_PREFIX} switched off until SketchUp restarts; captures are not affected" if @na_faults >= NA_MAX_FAULTS
            begin
                na_finish(:fault)
            rescue StandardError => e
                puts "#{NA_LOG_PREFIX} tidy after a fault failed: #{e.class}: #{e.message}"
                @na_flight = nil
            end
        end
        # ---------------------------------------------------------------

        # HELPER FUNCTION | Call a Page Function With JSON
        # ------------------------------------------------------------
        def self.na_page(dialog, function_name, payload)
            return unless dialog && dialog.respond_to?(:execute_script)
            dialog.execute_script("window.#{function_name} && window.#{function_name}(#{payload.to_json});")
        rescue StandardError => e
            puts "#{NA_LOG_PREFIX} #{function_name} notice skipped: #{e.class}: #{e.message}"
        end
        # ---------------------------------------------------------------

        # HELPER FUNCTION | A Clock That Never Jumps
        # ------------------------------------------------------------
        def self.na_now
            Process.clock_gettime(Process::CLOCK_MONOTONIC)
        end
        # ---------------------------------------------------------------

# endregion -------------------------------------------------------------------

    end
end

# =============================================================================
# END OF FILE
# =============================================================================
