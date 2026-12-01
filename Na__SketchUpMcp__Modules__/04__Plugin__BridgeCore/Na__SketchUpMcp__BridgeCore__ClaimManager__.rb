# =============================================================================
# NA SKETCHUP MCP - BRIDGE CORE - PID-SCOPED CLAIM MANAGER
# =============================================================================
#
# FILE       : Na__SketchUpMcp__BridgeCore__ClaimManager__.rb
# NAMESPACE  : Na__SketchUpMcp::Na__ClaimManager
# PURPOSE    : Native PID-scoped read/write claim queue with auto-expiring TTL
#              inside the MCP bridge, replacing ad-hoc Ruby loading of
#              na_agent_coord.rb across concurrent multi-agent sessions.
# CREATED    : 01-Dec-2026 (1.0.49)
#
# LOCK SEMANTICS:
# - Scoped to this SketchUp process (Process.pid) in memory; survives Reload
#   Plugin Data without losing active claims or raising constant warnings.
# - Multiple concurrent "read" claims are allowed when no "write" claim is
#   active and no writer is waiting ahead in the FIFO queue.
# - Exclusive "write" claims require zero active writers (other than re-entrant
#   same owner) and zero other-owner readers; callers waiting enter a FIFO queue
#   with auto-expiring TTL. Waiting happens in the Python MCP server via short
#   polls, never by blocking SketchUp's main thread.
#
# =============================================================================

module Na__SketchUpMcp
    module Na__ClaimManager

# -----------------------------------------------------------------------------
# REGION | Constants
# -----------------------------------------------------------------------------

        NA_DEFAULT_TTL_S   = 300.0
        NA_MIN_TTL_S       = 5.0
        NA_MAX_TTL_S       = 3600.0
        NA_QUEUE_TTL_S     = 600.0
        NA_MAX_LOG_ENTRIES = 60

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Public Claim Operations
# -----------------------------------------------------------------------------

        def self.Na__ClaimManager__Acquire(owner:, purpose: '', mode: 'write', ttl_s: NA_DEFAULT_TTL_S, force: false, now: nil)
            na_ensure_state
            t = now.nil? ? na_mono_clock : now.to_f
            na_sweep_expired(t)

            owner_str = owner.to_s.strip
            mode_str  = mode.to_s.downcase
            ttl       = ttl_s.to_f
            purpose_s = purpose.to_s

            if force && mode_str == 'write'
                evicted = []
                if @na_write_claim && @na_write_claim[:owner] != owner_str
                    evicted << @na_write_claim[:owner]
                    @na_write_claim = nil
                end
                unless @na_read_claims.empty?
                    evicted.concat(@na_read_claims.keys.reject { |k| k == owner_str })
                    @na_read_claims.delete_if { |k, _| k != owner_str }
                end
                na_log_event(owner_str, "FORCE CLAIM #{purpose_s} (evicted: #{evicted.join(', ')})", t) unless evicted.empty?
            end

            if mode_str == 'read'
                na_acquire_read(owner_str, purpose_s, ttl, t)
            else
                na_acquire_write(owner_str, purpose_s, ttl, t)
            end
        end

        def self.Na__ClaimManager__Release(owner:, mode: nil, now: nil)
            na_ensure_state
            t = now.nil? ? na_mono_clock : now.to_f
            na_sweep_expired(t)

            owner_str = owner.to_s.strip
            mode_str  = mode ? mode.to_s.downcase : nil
            released  = false
            released_modes = []

            if (mode_str.nil? || mode_str == 'write') && @na_write_claim && @na_write_claim[:owner] == owner_str
                purpose_s = @na_write_claim[:purpose]
                @na_write_claim = nil
                released = true
                released_modes << 'write'
                na_log_event(owner_str, "RELEASE write #{purpose_s}", t)
            end

            if (mode_str.nil? || mode_str == 'read') && @na_read_claims.key?(owner_str)
                purpose_s = @na_read_claims.delete(owner_str)[:purpose]
                released = true
                released_modes << 'read'
                na_log_event(owner_str, "RELEASE read #{purpose_s}", t)
            end

            before_q = @na_queue.length
            @na_queue.reject! { |entry| entry[:owner] == owner_str && (mode_str.nil? || entry[:mode] == mode_str) }
            removed_from_queue = @na_queue.length < before_q

            next_entry = @na_queue.first
            {
                'released'           => released,
                'released_modes'     => released_modes,
                'removed_from_queue' => removed_from_queue,
                'next_in_queue'      => next_entry ? next_entry[:owner] : nil,
                'pid'                => Process.pid,
                'summary'            => released ? "Released #{released_modes.join('/')} claim for #{owner_str}." : "No active claim held by #{owner_str}."
            }
        end

        def self.Na__ClaimManager__Heartbeat(owner:, ttl_s: NA_DEFAULT_TTL_S, now: nil)
            na_ensure_state
            t = now.nil? ? na_mono_clock : now.to_f
            na_sweep_expired(t)

            owner_str = owner.to_s.strip
            ttl = ttl_s.to_f
            refreshed = []

            if @na_write_claim && @na_write_claim[:owner] == owner_str
                @na_write_claim[:expires_mono] = t + ttl
                @na_write_claim[:ttl_s] = ttl
                refreshed << 'write'
            end
            if @na_read_claims.key?(owner_str)
                @na_read_claims[owner_str][:expires_mono] = t + ttl
                @na_read_claims[owner_str][:ttl_s] = ttl
                refreshed << 'read'
            end
            @na_queue.each do |entry|
                if entry[:owner] == owner_str
                    entry[:expires_mono] = t + NA_QUEUE_TTL_S
                    refreshed << 'queue'
                end
            end

            if refreshed.empty?
                raise Na__McpError.new('not_found', "Owner '#{owner_str}' holds no active or queued claim on pid #{Process.pid}.",
                                       'Acquire a claim first with bridge_claim action "acquire".')
            end

            {
                'ok'           => true,
                'owner'        => owner_str,
                'refreshed'    => refreshed,
                'expires_in_s' => ttl.round(1),
                'pid'          => Process.pid,
                'summary'      => "Refreshed #{refreshed.join('/')} claim for #{owner_str} (+#{ttl.round(0)} s)."
            }
        end

        def self.Na__ClaimManager__Note(owner:, message:, now: nil)
            na_ensure_state
            t = now.nil? ? na_mono_clock : now.to_f
            na_sweep_expired(t)

            owner_str = owner.to_s.strip
            msg_str   = message.to_s
            na_log_event(owner_str, msg_str, t)
            {
                'ok'      => true,
                'owner'   => owner_str,
                'message' => msg_str,
                'pid'     => Process.pid,
                'summary' => "Logged note for #{owner_str}."
            }
        end

        def self.Na__ClaimManager__Status(now: nil)
            na_ensure_state
            t = now.nil? ? na_mono_clock : now.to_f
            na_sweep_expired(t)

            w = @na_write_claim ? na_serialize_claim(@na_write_claim, t) : nil
            r = @na_read_claims.values.map { |entry| na_serialize_claim(entry, t) }
            q = @na_queue.each_with_index.map { |entry, idx| na_serialize_queue(entry, idx + 1, t) }

            state_text = if w
                             "write held by #{w['owner']} (#{w['expires_in_s']} s left)"
                         elsif !r.empty?
                             "#{r.length} active reader(s): #{r.map { |x| x['owner'] }.join(', ')}"
                         else
                             'idle (no active claims)'
                         end

            {
                'pid'         => Process.pid,
                'write_claim' => w,
                'read_claims' => r,
                'queue'       => q,
                'agents'      => @na_agents.dup,
                'log'         => @na_log.dup,
                'summary'     => "Bridge claims on pid #{Process.pid}: #{state_text}; queue #{q.length}."
            }
        end

        def self.Na__ClaimManager__Reset!
            @na_write_claim = nil
            @na_read_claims = {}
            @na_queue       = []
            @na_log         = []
            @na_agents      = {}
            true
        end

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Private Helpers
# -----------------------------------------------------------------------------

        def self.na_ensure_state
            @na_write_claim = nil unless defined?(@na_write_claim)
            @na_read_claims ||= {}
            @na_queue       ||= []
            @na_log         ||= []
            @na_agents      ||= {}
        end
        private_class_method :na_ensure_state

        def self.na_mono_clock
            Process.clock_gettime(Process::CLOCK_MONOTONIC)
        end
        private_class_method :na_mono_clock

        def self.na_wall_stamp
            Time.now.strftime('%H:%M:%S')
        end
        private_class_method :na_wall_stamp

        def self.na_sweep_expired(t)
            if @na_write_claim && t >= @na_write_claim[:expires_mono]
                expired_owner = @na_write_claim[:owner]
                @na_write_claim = nil
                na_log_event('BRIDGE', "EXPIRED write claim of #{expired_owner}", t)
            end
            @na_read_claims.keys.each do |k|
                if t >= @na_read_claims[k][:expires_mono]
                    @na_read_claims.delete(k)
                    na_log_event('BRIDGE', "EXPIRED read claim of #{k}", t)
                end
            end
            @na_queue.reject! { |entry| t >= entry[:expires_mono] }
        end
        private_class_method :na_sweep_expired

        def self.na_acquire_write(owner, purpose, ttl, t)
            # Re-entrant write claim by same owner refreshes TTL and purpose.
            if @na_write_claim && @na_write_claim[:owner] == owner
                @na_write_claim[:purpose] = purpose unless purpose.empty?
                @na_write_claim[:expires_mono] = t + ttl
                @na_write_claim[:ttl_s] = ttl
                @na_queue.reject! { |entry| entry[:owner] == owner && entry[:mode] == 'write' }
                na_log_event(owner, "RENEW write #{purpose}", t)
                return {
                    'granted'      => true,
                    'mode'         => 'write',
                    'owner'        => owner,
                    'purpose'      => @na_write_claim[:purpose],
                    'expires_in_s' => ttl.round(1),
                    'reentrant'    => true,
                    'pid'          => Process.pid,
                    'summary'      => "Renewed write claim for #{owner} (#{ttl.round(0)} s TTL)."
                }
            end

            other_readers = @na_read_claims.keys.reject { |k| k == owner }
            first_q = @na_queue.first
            turn_ok = first_q.nil? || first_q[:owner] == owner

            if @na_write_claim.nil? && other_readers.empty? && turn_ok
                @na_queue.reject! { |entry| entry[:owner] == owner && entry[:mode] == 'write' }
                @na_read_claims.delete(owner) # upgrade reader to exclusive writer
                @na_write_claim = {
                    owner: owner,
                    purpose: purpose,
                    mode: 'write',
                    acquired_at: na_wall_stamp,
                    acquired_mono: t,
                    expires_mono: t + ttl,
                    ttl_s: ttl
                }
                na_log_event(owner, "CLAIM write #{purpose}", t)
                return {
                    'granted'      => true,
                    'mode'         => 'write',
                    'owner'        => owner,
                    'purpose'      => purpose,
                    'expires_in_s' => ttl.round(1),
                    'pid'          => Process.pid,
                    'summary'      => "Granted exclusive write claim to #{owner} (#{ttl.round(0)} s TTL)."
                }
            end

            pos = na_enqueue(owner, 'write', purpose, t)
            {
                'granted'      => false,
                'mode'         => 'write',
                'owner'        => owner,
                'position'     => pos,
                'held_by'      => @na_write_claim ? @na_write_claim[:owner] : nil,
                'held_purpose' => @na_write_claim ? @na_write_claim[:purpose] : nil,
                'readers'      => other_readers,
                'pid'          => Process.pid,
                'summary'      => "Write claim queued at position #{pos} for #{owner} (held by #{@na_write_claim ? @na_write_claim[:owner] : other_readers.join(', ')})."
            }
        end
        private_class_method :na_acquire_write

        def self.na_acquire_read(owner, purpose, ttl, t)
            # Re-entrant read claim refreshes TTL.
            if @na_read_claims.key?(owner)
                entry = @na_read_claims[owner]
                entry[:purpose] = purpose unless purpose.empty?
                entry[:expires_mono] = t + ttl
                entry[:ttl_s] = ttl
                return {
                    'granted'      => true,
                    'mode'         => 'read',
                    'owner'        => owner,
                    'purpose'      => entry[:purpose],
                    'expires_in_s' => ttl.round(1),
                    'reentrant'    => true,
                    'pid'          => Process.pid,
                    'summary'      => "Renewed read claim for #{owner} (#{ttl.round(0)} s TTL)."
                }
            end

            writer_blocks = @na_write_claim && @na_write_claim[:owner] != owner
            writer_queued = @na_queue.any? { |q| q[:mode] == 'write' && q[:owner] != owner }
            if !writer_blocks && !writer_queued
                @na_queue.reject! { |entry| entry[:owner] == owner && entry[:mode] == 'read' }
                @na_read_claims[owner] = {
                    owner: owner,
                    purpose: purpose,
                    mode: 'read',
                    acquired_at: na_wall_stamp,
                    acquired_mono: t,
                    expires_mono: t + ttl,
                    ttl_s: ttl
                }
                na_log_event(owner, "CLAIM read #{purpose}", t)
                return {
                    'granted'      => true,
                    'mode'         => 'read',
                    'owner'        => owner,
                    'purpose'      => purpose,
                    'expires_in_s' => ttl.round(1),
                    'active_reads' => @na_read_claims.length,
                    'pid'          => Process.pid,
                    'summary'      => "Granted shared read claim to #{owner} (#{@na_read_claims.length} active reader(s))."
                }
            end

            pos = na_enqueue(owner, 'read', purpose, t)
            {
                'granted'      => false,
                'mode'         => 'read',
                'owner'        => owner,
                'position'     => pos,
                'held_by'      => @na_write_claim ? @na_write_claim[:owner] : @na_queue.first[:owner],
                'held_purpose' => @na_write_claim ? @na_write_claim[:purpose] : 'queued writer',
                'pid'          => Process.pid,
                'summary'      => "Read claim queued at position #{pos} for #{owner}."
            }
        end
        private_class_method :na_acquire_read

        def self.na_enqueue(owner, mode, purpose, t)
            existing = @na_queue.find { |entry| entry[:owner] == owner && entry[:mode] == mode }
            if existing
                existing[:purpose] = purpose unless purpose.empty?
                existing[:expires_mono] = t + NA_QUEUE_TTL_S
            else
                @na_queue << {
                    owner: owner,
                    mode: mode,
                    purpose: purpose,
                    queued_at: na_wall_stamp,
                    expires_mono: t + NA_QUEUE_TTL_S
                }
            end
            @na_queue.index { |entry| entry[:owner] == owner && entry[:mode] == mode } + 1
        end
        private_class_method :na_enqueue

        def self.na_log_event(owner, text, _t)
            stamp = na_wall_stamp
            @na_agents[owner] = { 'last' => text, 'at' => stamp } unless owner == 'BRIDGE'
            @na_log << "#{stamp} #{owner}: #{text}"
            @na_log.shift while @na_log.length > NA_MAX_LOG_ENTRIES
        end
        private_class_method :na_log_event

        def self.na_serialize_claim(entry, t)
            rem = [entry[:expires_mono] - t, 0.0].max.round(1)
            {
                'owner'        => entry[:owner],
                'mode'         => entry[:mode],
                'purpose'      => entry[:purpose],
                'acquired_at'  => entry[:acquired_at],
                'ttl_s'        => entry[:ttl_s].round(1),
                'expires_in_s' => rem
            }
        end
        private_class_method :na_serialize_claim

        def self.na_serialize_queue(entry, position, t)
            rem = [entry[:expires_mono] - t, 0.0].max.round(1)
            {
                'position'     => position,
                'owner'        => entry[:owner],
                'mode'         => entry[:mode],
                'purpose'      => entry[:purpose],
                'queued_at'    => entry[:queued_at],
                'expires_in_s' => rem
            }
        end
        private_class_method :na_serialize_queue

# endregion -------------------------------------------------------------------

    end # module Na__ClaimManager
end # module Na__SketchUpMcp

# =============================================================================
# END OF FILE
# =============================================================================
