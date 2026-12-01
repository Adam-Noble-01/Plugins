# =============================================================================
# NA SKETCHUP MCP - HANDLERS - BRIDGE CLAIM
# =============================================================================
#
# FILE       : Na__SketchUpMcp__Handlers__Claim__.rb
# NAMESPACE  : Na__SketchUpMcp::Na__Handlers__Claim
# PURPOSE    : bridge_claim (acquire, release, status, heartbeat, note) -
#              PID-scoped read/write claims with auto-expiring TTL for
#              concurrent multi-agent sessions on one SketchUp window.
# CREATED    : 01-Dec-2026 (1.0.49)
#
# =============================================================================

module Na__SketchUpMcp
    module Na__Handlers__Claim

# -----------------------------------------------------------------------------
# REGION | Constants
# -----------------------------------------------------------------------------

        NA_ACTIONS = %w[acquire release status heartbeat note].freeze
        NA_MODES   = %w[write read].freeze

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | bridge_claim
# -----------------------------------------------------------------------------

        def self.Na__Handlers__Claim__Manage(params, _ctx)
            action = Na__Params.Na__Params__Enum(params, 'action', NA_ACTIONS, nil, required: true)
            case action
            when 'status'
                Na__ClaimManager.Na__ClaimManager__Status
            when 'acquire'
                owner   = na_require_owner(params)
                mode    = Na__Params.Na__Params__Enum(params, 'mode', NA_MODES, 'write')
                purpose = Na__Params.Na__Params__String(params, 'purpose', '')
                ttl_s   = Na__Params.Na__Params__Number(params, 'ttl_s', Na__ClaimManager::NA_DEFAULT_TTL_S,
                                                        min: Na__ClaimManager::NA_MIN_TTL_S, max: Na__ClaimManager::NA_MAX_TTL_S)
                force   = Na__Params.Na__Params__Boolean(params, 'force', false)
                Na__ClaimManager.Na__ClaimManager__Acquire(owner: owner, purpose: purpose, mode: mode, ttl_s: ttl_s, force: force)
            when 'release'
                owner = na_require_owner(params)
                mode  = Na__Params.Na__Params__Enum(params, 'mode', NA_MODES, nil)
                Na__ClaimManager.Na__ClaimManager__Release(owner: owner, mode: mode)
            when 'heartbeat'
                owner = na_require_owner(params)
                ttl_s = Na__Params.Na__Params__Number(params, 'ttl_s', Na__ClaimManager::NA_DEFAULT_TTL_S,
                                                      min: Na__ClaimManager::NA_MIN_TTL_S, max: Na__ClaimManager::NA_MAX_TTL_S)
                Na__ClaimManager.Na__ClaimManager__Heartbeat(owner: owner, ttl_s: ttl_s)
            when 'note'
                owner   = na_require_owner(params)
                message = Na__Params.Na__Params__String(params, 'message', nil, required: true)
                Na__ClaimManager.Na__ClaimManager__Note(owner: owner, message: message)
            end
        end

        def self.na_require_owner(params)
            owner = Na__Params.Na__Params__String(params, 'owner', nil, required: true).strip
            if owner.empty?
                raise Na__McpError.new('invalid_params', 'owner must be a non-empty agent identifier.',
                                       'Pass owner such as "framework-3d", "roof-3d", "draftsman-2d", "validator", or "MANAGER".')
            end
            owner
        end
        private_class_method :na_require_owner

# endregion -------------------------------------------------------------------

    end # module Na__Handlers__Claim
end # module Na__SketchUpMcp

# =============================================================================
# END OF FILE
# =============================================================================
