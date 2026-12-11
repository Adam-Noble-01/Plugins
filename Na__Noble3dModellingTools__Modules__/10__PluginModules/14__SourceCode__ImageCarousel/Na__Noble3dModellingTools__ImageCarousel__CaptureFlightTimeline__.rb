# =============================================================================
# NA NOBLE3D MODELLING TOOLS - IMAGE VIEWER - CAPTURE FLIGHT: THE TIMELINE
# =============================================================================
#
# FILE       : Na__Noble3dModellingTools__ImageCarousel__CaptureFlightTimeline__.rb
# NAMESPACE  : Na__Noble3dModellingTools::Na__ImageCarousel__CaptureFlightTimeline
# MODULE     : Na__ImageCarousel__CaptureFlightTimeline
# AUTHOR     : Adam Noble / Noble Architecture
# PURPOSE    : What the capture animation looks like at any moment, as plain
#              numbers: no SketchUp, no window, no clock
# CREATED    : 11-Dec-2026
#
# DESCRIPTION:
# - Adam, 11-Dec-2026: "create a animation that shows like a Snapshot to
#   indicate 'Hey viewport image captured' and then fires it off to the window
#   / screen etc that has the image viewer open in so its clear image has been
#   taken and passed to the other window visually".
# - THE STORY, in viewport pixels (logical, y down, as View#draw2d takes them):
#     ARMED   the viewfinder brackets sit in the four corners while SketchUp
#             writes the picture (the view is frozen for that moment);
#     SHRINK  a white flash, then the picture itself shrinks from the whole
#             viewport to a small card, the brackets closing in on it;
#     HOLD    the card rests for a beat;
#     FLIGHT  the card leaves along a shallow arc towards the Image Viewer,
#             a short trail behind it.
# - ONE PATH, TWO PAINTERS: the card's centre is one function of time. The
#   overlay paints it inside the viewport; outside the viewport the native
#   card (CaptureFlightNative) is put at the same point, mapped to the screen
#   by a scale and an offset, so the two never disagree.
# - A FRAME is a list of plain primitives ('image', 'quad', 'lines'), so the
#   overlay draws them with View#draw2d and the offline renderer
#   (tests/capture_flight_render.py) draws the very same list with no SketchUp.
#
# =============================================================================

module Na__Noble3dModellingTools
    module Na__ImageCarousel__CaptureFlightTimeline

# -----------------------------------------------------------------------------
# REGION | Defaults (the Config Sidecar Is Read Over These by CaptureFlight)
# -----------------------------------------------------------------------------

        NA_DEFAULTS = {
            seconds_flash:   0.18,                                           # <-- The white flash fades over this
            seconds_shrink:  0.42,                                           # <-- Whole viewport down to the card
            seconds_hold:    0.07,                                           # <-- The card rests
            seconds_flight:  0.62,                                           # <-- Card to the Image Viewer
            seconds_landing: 0.45,                                           # <-- The page's landing (CaptureFlightArrival.js)
            card_width_px:   360,                                            # <-- Logical pixels
            card_max_share:  0.34,                                           # <-- Never wider than this share of the viewport
            band_px:         5,                                              # <-- The card's white band
            line_px:         2,                                              # <-- The navy line round the band
            arc_px:          70,                                             # <-- How far the path lifts mid-flight
            flash_alpha:     150,                                            # <-- 0 to 255
            bracket_inset:   18,
            bracket_share:   0.085,                                          # <-- Arm length, as a share of the shorter side
            bracket_width:   4,
            trail_share:     0.60,                                           # <-- The trail is drawn for this share of the flight
            native_fade:     0.16,                                           # <-- The native card fades over this last share
            accent:          [0, 132, 255],                                  # <-- Brackets and trail
            ink:             [23, 43, 58],                                   # <-- House ink #172b3a
            paper:           [255, 255, 255]
        }.freeze unless const_defined?(:NA_DEFAULTS)

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | The Plan: Everything Fixed for One Flight
# -----------------------------------------------------------------------------

        # FUNCTION | Plan One Flight
        # ------------------------------------------------------------
        # @param cfg    [Hash]  NA_DEFAULTS with the sidecar read over it
        # @param vp_w   [Float] the viewport's width, logical pixels
        # @param vp_h   [Float] its height
        # @param target [Array, nil] where the card lands, in viewport pixels
        #               (usually outside the viewport); nil sends it off to the Right
        # @param native [Boolean] true when the native card flies the last part,
        #               so the overlay stops painting the card at lift-off
        # @return [Hash] the plan Frame and CardAt read
        def self.Na__ImageCarousel__CaptureFlightTimeline__Plan(cfg:, vp_w:, vp_h:, target: nil, native: false)
            c  = NA_DEFAULTS.merge(cfg || {})
            w  = [vp_w.to_f, 16.0].max
            h  = [vp_h.to_f, 16.0].max
            cw = [c[:card_width_px].to_f, w * c[:card_max_share].to_f].min
            cw = [cw, 48.0].max
            ch = cw * h / w                                                  # <-- The capture IS the viewport: same shape
            rest = [w / 2.0, h / 2.0]
            tgt  = target ? [target[0].to_f, target[1].to_f] : [w + cw, h * 0.42]
            {
                cfg:      c,
                vp:       [w, h],
                card:     [cw, ch],
                rest:     rest,
                target:   tgt,
                native:   native ? true : false,
                t_shrink: c[:seconds_shrink].to_f,
                t_hold:   c[:seconds_hold].to_f,
                t_flight: [c[:seconds_flight].to_f, 0.05].max,
                t_lift:   c[:seconds_shrink].to_f + c[:seconds_hold].to_f,
                t_total:  c[:seconds_shrink].to_f + c[:seconds_hold].to_f + [c[:seconds_flight].to_f, 0.05].max
            }
        end
        # ---------------------------------------------------------------

        # FUNCTION | When the Page Should Start Its Landing (Seconds From Launch)
        # ------------------------------------------------------------
        # A little before the card arrives, so the two overlap.
        def self.Na__ImageCarousel__CaptureFlightTimeline__LandingAt(plan)
            plan[:t_total] - plan[:t_flight] * plan[:cfg][:native_fade].to_f
        end
        # ---------------------------------------------------------------

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | The Card's Path
# -----------------------------------------------------------------------------

        # FUNCTION | The Card's Centre and Strength in the Flight (Viewport Pixels)
        # ------------------------------------------------------------
        # @param p [Float] 0 at lift-off, 1 on arrival
        # @return [Hash] { centre: [x, y], alpha: 0.0..1.0 }
        def self.Na__ImageCarousel__CaptureFlightTimeline__CardAt(plan, p)
            p    = na_clamp(p)
            e    = na_ease_in_out(p)
            rx, ry = plan[:rest]
            tx, ty = plan[:target]
            lift = Math.sin(Math::PI * e) * plan[:cfg][:arc_px].to_f       # <-- A shallow arc, up the screen
            fade = plan[:cfg][:native_fade].to_f
            alpha = fade > 0 && p > 1.0 - fade ? (1.0 - p) / fade : 1.0
            { centre: [rx + (tx - rx) * e, ry + (ty - ry) * e - lift], alpha: na_clamp(alpha) }
        end
        # ---------------------------------------------------------------

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | One Frame
# -----------------------------------------------------------------------------

        # FUNCTION | The Frame at a Moment
        # ------------------------------------------------------------
        # @param t [Float, nil] seconds since launch; nil while armed (the
        #          picture is being written)
        # @return [Hash] {
        #   phase:     :armed, :shrink, :hold, :flight or :done,
        #   prims:     the overlay's primitives, back to front,
        #   gl_active: false once the viewport has nothing left to paint,
        #   flight:    0.0..1.0 in the flight (nil before it),
        #   card:      { centre:, alpha: } in the flight (nil before it) }
        def self.Na__ImageCarousel__CaptureFlightTimeline__Frame(plan, t)
            c     = plan[:cfg]
            armed = t.nil?
            t     = armed ? 0.0 : [t.to_f, 0.0].max
            return { phase: :done, prims: [], gl_active: false, flight: 1.0, card: nil } if t >= plan[:t_total]

            w, h  = plan[:vp]
            prims = []
            if armed || t < plan[:t_lift]                                    # <-- Armed is its own state, even when the sidecar sets shrink and hold to nothing
                k     = armed || plan[:t_shrink] <= 0 ? (armed ? 0.0 : 1.0) : na_ease_in_out(na_clamp(t / plan[:t_shrink]))
                rect  = na_lerp_rect([0.0, 0.0, w, h], na_rect_about(plan[:rest], plan[:card]), k)
                phase = armed ? :armed : (t < plan[:t_shrink] ? :shrink : :hold)
                na_card_prims(prims, rect, c, k) unless armed
                na_bracket_prims(prims, rect, plan, k, armed)
                na_flash_prims(prims, w, h, c, t) unless armed
                return { phase: phase, prims: prims, gl_active: true, flight: nil, card: nil }
            end

            p    = na_clamp((t - plan[:t_lift]) / plan[:t_flight])
            card = Na__ImageCarousel__CaptureFlightTimeline__CardAt(plan, p)
            na_trail_prims(prims, plan, p)
            na_card_prims(prims, na_rect_about(card[:centre], plan[:card]), c, 1.0) unless plan[:native]
            active = plan[:native] ? p < c[:trail_share].to_f : true
            { phase: :flight, prims: prims, gl_active: active, flight: p, card: card }
        end
        # ---------------------------------------------------------------

        # HELPER FUNCTION | The Card: a Navy Line, a White Band, the Picture
        # ------------------------------------------------------------
        # The band and line grow with k, so the whole-viewport picture starts bare.
        def self.na_card_prims(prims, rect, c, k)
            band = c[:band_px].to_f * k
            line = c[:line_px].to_f * k
            if band > 0.05
                prims << { kind: 'quad', pts: na_corners(na_grow(rect, band + line)), rgba: c[:ink] + [255] }
                prims << { kind: 'quad', pts: na_corners(na_grow(rect, band)), rgba: c[:paper] + [255] }
            end
            prims << { kind: 'image', pts: na_corners(rect), alpha: 1.0 }
        end
        # ---------------------------------------------------------------

        # HELPER FUNCTION | The Viewfinder: Four Corner Brackets That Close In on the Card
        # ------------------------------------------------------------
        def self.na_bracket_prims(prims, rect, plan, k, armed)
            c     = plan[:cfg]
            w, h  = plan[:vp]
            alpha = armed ? 1.0 : na_clamp((0.85 - k) / 0.35)               # <-- Gone a little before the card rests
            return if alpha <= 0.0
            inset = c[:bracket_inset].to_f * (1.0 - k) - (c[:band_px].to_f + 6.0) * k   # <-- Inside the corners, then hugging the card
            arm   = [w, h].min * c[:bracket_share].to_f * (1.0 - k) + 14.0 * k
            x0, y0, x1, y1 = rect[0] + inset, rect[1] + inset, rect[2] - inset, rect[3] - inset
            pts = [
                [x0, y0 + arm], [x0, y0], [x0, y0], [x0 + arm, y0],
                [x1 - arm, y0], [x1, y0], [x1, y0], [x1, y0 + arm],
                [x1, y1 - arm], [x1, y1], [x1, y1], [x1 - arm, y1],
                [x0 + arm, y1], [x0, y1], [x0, y1], [x0, y1 - arm]
            ]
            width = c[:bracket_width].to_f
            prims << { kind: 'lines', pts: pts, rgba: c[:paper] + [(200 * alpha).round], width: width + 3.0 }   # <-- A halo: reads on any model
            prims << { kind: 'lines', pts: pts, rgba: c[:accent] + [(255 * alpha).round], width: width }
        end
        # ---------------------------------------------------------------

        # HELPER FUNCTION | The Flash: White Over the Whole Viewport, Fading
        # ------------------------------------------------------------
        def self.na_flash_prims(prims, w, h, c, t)
            span = c[:seconds_flash].to_f
            return if span <= 0 || t >= span
            left = 1.0 - t / span
            prims << { kind: 'quad', pts: na_corners([0.0, 0.0, w, h]), rgba: c[:paper] + [(c[:flash_alpha].to_f * left * left).round] }
        end
        # ---------------------------------------------------------------

        # HELPER FUNCTION | The Trail: Where the Card Just Was, Fading
        # ------------------------------------------------------------
        def self.na_trail_prims(prims, plan, p)
            c     = plan[:cfg]
            share = c[:trail_share].to_f
            return if share <= 0 || p >= share
            fade  = 1.0 - p / share
            steps = 9
            lag   = 0.04
            rails = [-0.32, 0.0, 0.32]                                       # <-- Three streaks: the card's middle and near its top and bottom
            (0...steps).each do |i|
                a = Na__ImageCarousel__CaptureFlightTimeline__CardAt(plan, [p - lag * i, 0.0].max)[:centre]
                b = Na__ImageCarousel__CaptureFlightTimeline__CardAt(plan, [p - lag * (i + 1), 0.0].max)[:centre]
                next if (a[0] - b[0]).abs + (a[1] - b[1]).abs < 0.5
                strength = fade * (1.0 - i.to_f / steps)
                rails.each do |rail|
                    lift = plan[:card][1] * rail
                    prims << { kind: 'lines', pts: [[a[0], a[1] + lift], [b[0], b[1] + lift]], rgba: c[:accent] + [(235 * strength).round],
                               width: (rail.zero? ? 3.0 : 2.0) + 5.0 * (1.0 - i.to_f / steps) }
                end
            end
        end
        # ---------------------------------------------------------------

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Small Maths
# -----------------------------------------------------------------------------

        def self.na_clamp(v)
            v < 0.0 ? 0.0 : (v > 1.0 ? 1.0 : v.to_f)
        end

        def self.na_ease_in_out(p)                                           # <-- Cubic: slow, fast, slow
            p < 0.5 ? 4.0 * p * p * p : 1.0 - ((-2.0 * p + 2.0)**3) / 2.0
        end

        def self.na_lerp_rect(a, b, k)
            (0..3).map { |i| a[i] + (b[i] - a[i]) * k }
        end

        def self.na_rect_about(centre, size)
            [centre[0] - size[0] / 2.0, centre[1] - size[1] / 2.0, centre[0] + size[0] / 2.0, centre[1] + size[1] / 2.0]
        end

        def self.na_grow(rect, by)
            [rect[0] - by, rect[1] - by, rect[2] + by, rect[3] + by]
        end

        def self.na_corners(rect)                                            # <-- Top left, top right, bottom right, bottom left
            [[rect[0], rect[1]], [rect[2], rect[1]], [rect[2], rect[3]], [rect[0], rect[3]]]
        end

# endregion -------------------------------------------------------------------

    end
end

# =============================================================================
# END OF FILE
# =============================================================================
