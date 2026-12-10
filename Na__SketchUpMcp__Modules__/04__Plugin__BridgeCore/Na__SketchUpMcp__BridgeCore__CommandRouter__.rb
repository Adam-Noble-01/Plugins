# =============================================================================
# NA SKETCHUP MCP - BRIDGE CORE - COMMAND ROUTER
# =============================================================================
#
# FILE       : Na__SketchUpMcp__BridgeCore__CommandRouter__.rb
# NAMESPACE  : Na__SketchUpMcp::Na__CommandRouter
# PURPOSE    : Route each request to its handler with the safety rules applied:
#              read-only gate, API availability, one undo step per call,
#              abort on failure, atomic batches, zero-trace trial batches
# CREATED    : 2026
#
# CONFIG-FIRST DESIGN NOTE:
# Which handler a tool runs, whether it changes the model and its undo name all
# come from the tool registry JSON (handler_key, mutates, operation, title).
# This file only maps handler keys to Ruby methods.
#
# UNDO CONTRACT:
# Every model-changing call is exactly one SketchUp operation named
# "MCP: <tool title>", so the user can Ctrl+Z any agent action and read in
# Edit > Undo what it was. Any exception aborts the operation: the model is
# left exactly as it was. A batch is ONE operation for all its steps.
#
# THE AGENT OUTLINER NOTICE (1.0.28):
# While anything in Adam's Agent Outliner waits for an agent, every response
# (errors too, never ping or api_probe) carries 'outliner': the count, who
# wrote and when, the latest words, and the call that reads it. The MCP server
# puts it on the tool result. The Agent Outliner caches it, so it costs no
# scan. A server older than 1.0.28 ignores the key, so unless the request
# lists 'outliner' in its features (servers from 1.0.29) the notice also goes
# in as one warning line (a success) or error detail, which every server shows.
#
# BATCH REFERENCES:
# A string argument "$<step>.<path>" is replaced by a value from an earlier
# step's result, e.g. "$0.id" or "$1.created_ids.0". This lets an agent build
# and then transform a solid in one round trip and one undo step.
#
# =============================================================================

module Na__SketchUpMcp
    module Na__CommandRouter

# -----------------------------------------------------------------------------
# REGION | Handler Routes (handler_key -> [module, method])
# -----------------------------------------------------------------------------

        NA_HANDLER_ROUTES = {
            'ping'                  => [:Na__Handlers__Status,       :Na__Handlers__Status__Ping],
            'api_probe'             => [:Na__Handlers__Status,       :Na__Handlers__Status__ApiProbe],
            'sketchup_status'       => [:Na__Handlers__Status,       :Na__Handlers__Status__Status],
            'model_info'            => [:Na__Handlers__Model,        :Na__Handlers__Model__Info],
            'model_settings'        => [:Na__Handlers__Model,        :Na__Handlers__Model__Settings],
            'model_file'            => [:Na__Handlers__ModelFile,    :Na__Handlers__ModelFile__File],
            'dxf_import'            => [:Na__Handlers__ModelFile,    :Na__Handlers__ModelFile__DxfImport],
            'model_purge'           => [:Na__Handlers__Model,        :Na__Handlers__Model__Purge],
            'entity_query'          => [:Na__Handlers__Query,        :Na__Handlers__Query__EntityQuery],
            'list_entities'         => [:Na__Handlers__Query,        :Na__Handlers__Query__EntityQuery],
            'entity_get'            => [:Na__Handlers__Query,        :Na__Handlers__Query__EntityGet],
            'outliner_tree'         => [:Na__Handlers__Query,        :Na__Handlers__Query__OutlinerTree],
            'collection_list'       => [:Na__Handlers__Collections,  :Na__Handlers__Collections__List],
            'selection_get'         => [:Na__Handlers__Selection,    :Na__Handlers__Selection__Get],
            'selection_set'         => [:Na__Handlers__Selection,    :Na__Handlers__Selection__Set],
            'context_set'           => [:Na__Handlers__Selection,    :Na__Handlers__Selection__ContextSet],
            'geometry_measure'      => [:Na__Handlers__Measure,      :Na__Handlers__Measure__Measure],
            'geometry_faces'        => [:Na__Handlers__Measure,      :Na__Handlers__Measure__Faces],
            'geometry_draw'         => [:Na__Handlers__Geometry,     :Na__Handlers__Geometry__Draw],
            'geometry_create_solid' => [:Na__Handlers__Primitives,   :Na__Handlers__Primitives__CreateSolid],
            'geometry_create_mesh'  => [:Na__Handlers__Geometry,     :Na__Handlers__Geometry__CreateMesh],
            'geometry_create_lines' => [:Na__Handlers__Geometry,     :Na__Handlers__Geometry__CreateLines],
            'geometry_drape'        => [:Na__Handlers__Geometry,     :Na__Handlers__Geometry__Drape],
            'geometry_extrude'      => [:Na__Handlers__Geometry,     :Na__Handlers__Geometry__Extrude],
            'geometry_edit'         => [:Na__Handlers__GeometryEdit, :Na__Handlers__GeometryEdit__Edit],
            'solid_boolean'         => [:Na__Handlers__Booleans,     :Na__Handlers__Booleans__Boolean],
            'annotation_create'     => [:Na__Handlers__Annotations,  :Na__Handlers__Annotations__Create],
            'image_place'           => [:Na__Handlers__Annotations,  :Na__Handlers__Annotations__ImagePlace],
            'section_plane'         => [:Na__Handlers__Annotations,  :Na__Handlers__Annotations__SectionPlane],
            'group_create'          => [:Na__Handlers__Components,   :Na__Handlers__Components__GroupCreate],
            'component_place'       => [:Na__Handlers__Components,   :Na__Handlers__Components__Place],
            'component_manage'      => [:Na__Handlers__Components,   :Na__Handlers__Components__Manage],
            'asset_library'         => [:Na__Handlers__AssetLibrary, :Na__Handlers__AssetLibrary__Read],
            'asset_library_edit'    => [:Na__Handlers__AssetLibrary, :Na__Handlers__AssetLibrary__Edit],
            'entity_studio'         => [:Na__Handlers__EntityStudio, :Na__Handlers__EntityStudio__Read],
            'entity_studio_edit'    => [:Na__Handlers__EntityStudio, :Na__Handlers__EntityStudio__Edit],
            'assembly_run'          => [:Na__Handlers__AssemblyRun, :Na__Handlers__AssemblyRun__Read],
            'assembly_run_edit'     => [:Na__Handlers__AssemblyRun, :Na__Handlers__AssemblyRun__Edit],
            'point_cloud_state'     => [:Na__Handlers__PointCloud,   :Na__Handlers__PointCloud__State],
            'point_cloud_clip'      => [:Na__Handlers__PointCloud,   :Na__Handlers__PointCloud__Clip],
            'point_cloud_view'      => [:Na__Handlers__PointCloud,   :Na__Handlers__PointCloud__View],
            'point_cloud_slice'     => [:Na__Handlers__PointCloud,   :Na__Handlers__PointCloud__Slice],
            'point_cloud_fit'       => [:Na__Handlers__PointCloud,   :Na__Handlers__PointCloud__Fit],
            'point_cloud_check'     => [:Na__Handlers__PointCloud,   :Na__Handlers__PointCloud__Check],
            'point_cloud_heightmap' => [:Na__Handlers__PointCloud,   :Na__Handlers__PointCloud__Heightmap],
            'point_cloud_ortho_plane' => [:Na__Handlers__PointCloud, :Na__Handlers__PointCloud__OrthoPlane],
            'entity_transform'      => [:Na__Handlers__EntityEdit,   :Na__Handlers__EntityEdit__Transform],
            'entity_delete'         => [:Na__Handlers__EntityEdit,   :Na__Handlers__EntityEdit__Delete],
            'entity_set_properties' => [:Na__Handlers__EntityEdit,   :Na__Handlers__EntityEdit__SetProperties],
            'entity_reparent'       => [:Na__Handlers__EntityEdit,   :Na__Handlers__EntityEdit__Reparent],
            'truevision_structure'  => [:Na__Handlers__TrueVision,   :Na__Handlers__TrueVision__Structure],
            'truevision_export'     => [:Na__Handlers__TrueVisionExport, :Na__Handlers__TrueVisionExport__Read],
            'truevision_export_edit' => [:Na__Handlers__TrueVisionExport, :Na__Handlers__TrueVisionExport__Edit],
            'truevision_publish'    => [:Na__Handlers__TrueVisionExport, :Na__Handlers__TrueVisionExport__Publish],
            'agent_outliner'        => [:Na__Handlers__AgentOutliner, :Na__Handlers__AgentOutliner__Read],
            'agent_outliner_edit'   => [:Na__Handlers__AgentOutliner, :Na__Handlers__AgentOutliner__Edit],
            'profile_tracer'        => [:Na__Handlers__ProfileTracer, :Na__Handlers__ProfileTracer__Read],
            'profile_tracer_edit'   => [:Na__Handlers__ProfileTracer, :Na__Handlers__ProfileTracer__Edit],
            'profile_tracer_library' => [:Na__Handlers__ProfileTracer, :Na__Handlers__ProfileTracer__Library],
            'attributes_get'        => [:Na__Handlers__Attributes,   :Na__Handlers__Attributes__Get],
            'attributes_set'        => [:Na__Handlers__Attributes,   :Na__Handlers__Attributes__Set],
            'material_manage'       => [:Na__Handlers__Materials,    :Na__Handlers__Materials__Manage],
            'material_apply'        => [:Na__Handlers__Materials,    :Na__Handlers__Materials__Apply],
            'tag_manage'            => [:Na__Handlers__Tags,         :Na__Handlers__Tags__Manage],
            'scene_manage'          => [:Na__Handlers__Scenes,       :Na__Handlers__Scenes__Manage],
            'view_get'              => [:Na__Handlers__View,         :Na__Handlers__View__Get],
            'view_set'              => [:Na__Handlers__View,         :Na__Handlers__View__Set],
            'view_capture'          => [:Na__Handlers__View,         :Na__Handlers__View__Capture],
            'view_capture_turnaround' => [:Na__Handlers__View,       :Na__Handlers__View__CaptureTurnaround],
            'junction_closeup_audit'  => [:Na__Handlers__View,       :Na__Handlers__View__JunctionCloseupAudit],
            'sketchup_send_action'  => [:Na__Handlers__Actions,      :Na__Handlers__Actions__SendAction],
            'model_undo'            => [:Na__Handlers__Actions,      :Na__Handlers__Actions__Undo],
            'ruby_eval'             => [:Na__Handlers__Ruby,         :Na__Handlers__Ruby__Eval],
            'sketch_read'           => [:Na__Handlers__SketchIntake,  :Na__Handlers__SketchIntake__Read],
            'input_pick'            => [:Na__Handlers__SketchIntake,  :Na__Handlers__SketchIntake__Pick],
            'proposal_preview'      => [:Na__Handlers__SketchIntake,  :Na__Handlers__SketchIntake__Proposal],
            'geometry_offset_band'  => [:Na__Handlers__OffsetBand,    :Na__Handlers__OffsetBand__Build],
            'model_snapshot'        => [:Na__Handlers__ModelDiff,     :Na__Handlers__ModelDiff__Snapshot],
            'model_diff'            => [:Na__Handlers__ModelDiff,     :Na__Handlers__ModelDiff__Diff],
            'image_rectify'         => [:Na__Handlers__PhotoReference, :Na__Handlers__PhotoReference__Rectify],
            'image_flatten'         => [:Na__Handlers__PhotoReference, :Na__Handlers__PhotoReference__Flatten],
            'match_photo'           => [:Na__Handlers__MatchPhoto,     :Na__Handlers__MatchPhoto__Read],
            'match_photo_edit'      => [:Na__Handlers__MatchPhoto,     :Na__Handlers__MatchPhoto__Edit],
            'wall_opening_edit'     => [:Na__Handlers__WallOpening,    :Na__Handlers__WallOpening__Edit],
            'edge_colour_audit'     => [:Na__Handlers__EdgeAudit,      :Na__Handlers__EdgeAudit__Audit],
            'edge_colour_repair'    => [:Na__Handlers__EdgeAudit,      :Na__Handlers__EdgeAudit__Repair],
            'cad_fidelity_audit'    => [:Na__Handlers__CadFidelity,    :Na__Handlers__CadFidelity__Audit],
            'topology_audit'        => [:Na__Handlers__TopologyCleanup, :Na__Handlers__TopologyCleanup__Audit],
            'geometry_cleanup'      => [:Na__Handlers__TopologyCleanup, :Na__Handlers__TopologyCleanup__Cleanup],
            'bridge_claim'          => [:Na__Handlers__Claim,          :Na__Handlers__Claim__Manage],
            'pattern_texture_bake'  => [:Na__Handlers__PatternBake,    :Na__Handlers__PatternBake__Run],
            'collision_audit'       => [:Na__Handlers__CollisionAudit, :Na__Handlers__CollisionAudit__Audit],
            'whitecard_detail_audit' => [:Na__Handlers__WhitecardAudit, :Na__Handlers__WhitecardAudit__Audit],
            'terrain_ground_lines'  => [:Na__Handlers__TerrainGroundLines, :Na__Handlers__TerrainGroundLines__Generate],
            'coplanar_seam_audit'   => [:Na__Handlers__CoplanarSeams, :Na__Handlers__CoplanarSeams__Audit],
            'coplanar_seam_hide'    => [:Na__Handlers__CoplanarSeams, :Na__Handlers__CoplanarSeams__Hide],
            'door_animation_audit'  => [:Na__Handlers__DoorAudit, :Na__Handlers__DoorAudit__Audit],
            'foliage_backface_audit'  => [:Na__Handlers__FoliageBackface, :Na__Handlers__FoliageBackface__Audit],
            'foliage_backface_repair' => [:Na__Handlers__FoliageBackface, :Na__Handlers__FoliageBackface__Repair],
            'face_pattern_apply'      => [:Na__Handlers__FacePattern,     :Na__Handlers__FacePattern__Apply]
        }.freeze

        # Bridge commands that are not MCP tools in the registry.
        NA_INTERNAL_COMMANDS = {
            'ping'      => { 'name' => 'ping', 'title' => 'Ping', 'handler_key' => 'ping', 'mutates' => false },
            'api_probe' => { 'name' => 'api_probe', 'title' => 'API Probe', 'handler_key' => 'api_probe', 'mutates' => false }
        }.freeze

        # Never allowed inside batch_execute, with the reason an agent is told.
        NA_BATCH_FORBIDDEN = {
            'batch_execute' => 'batches cannot nest',
            'model_file'    => 'opening, saving, importing and exporting replace or leave the model; call model_file on its own',
            'context_set'   => 'changing the open group splits SketchUp\'s undo operation, so the batch could not be rolled back; call context_set before the batch',
            'asset_library' => 'it opens library files in its own operation, which would end the batch\'s undo operation; call it on its own',
            'asset_library_edit' => 'it changes files on disk in its own operations, which cannot be rolled back with the batch; call it on its own',
            'entity_studio_edit' => 'the Element Assembly Studio door engines open and commit their own undo operation, which would end the batch\'s; call it on its own',
            'assembly_run_edit' => 'a run is built in ONE undo operation of its own (every window, door and cabinet inside it), which would end the batch\'s; call it on its own',
            'point_cloud_clip'   => 'the Point Cloud Viewer writes the clip box in its own undo operation, which would end the batch\'s; call it on its own',
            'point_cloud_ortho_plane' => 'it captures in an undo operation it always aborts, then places the plane in its own, which would end the batch\'s; call it on its own',
            'truevision_export_edit' => 'the GLB Builder writes its settings in its own "TrueVision: ..." undo operations, which would end the batch\'s; call it on its own',
            'truevision_publish' => 'a push or purge reaches the live site and cannot be rolled back with the batch; call it on its own',
            'agent_outliner_edit' => 'the Agent Outliner writes each comment, flag or name in its own "MCP: Agent Outliner Edit" undo operation, which would end the batch\'s; call it on its own',
            'profile_tracer_library' => 'it writes the Profile Path Tracer library files, which cannot be rolled back with the batch; call it on its own',
            'input_pick'             => 'it hands SketchUp to Adam to click points and waits for him; call it on its own',
            'proposal_preview'       => 'it asks Adam in the Agent Outliner, whose own undo step would end the batch\'s; call it on its own',
            'bridge_claim'           => 'claims coordinate concurrent agents outside model undo steps and cannot be rolled back with a batch; call it on its own',
            'collision_audit'        => 'it runs zero-trace booleans inside an always-aborted operation; call it on its own'
        }.freeze

        NA_REFERENCE = /\A\$(\d+)((?:\.[A-Za-z0-9_]+)*)\z/.freeze

        # A call slower than this is reported (clients such as Claude Desktop give up near 60 s),
        # unless its handler already explained why (ctx[:slow_reported]).
        NA_SLOW_CALL_MS = 15_000

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Dispatch (one request from the socket)
# -----------------------------------------------------------------------------

        def self.Na__CommandRouter__Dispatch(request)
            started = na_clock
            command = request['command'].to_s
            params = request['params'].is_a?(Hash) ? request['params'] : {}
            ctx = na_new_context(params)

            result = if command == 'batch_execute'
                         na_run_batch(params, ctx)
                     else
                         na_run_tool(na_tool_definition(command), params, ctx, true)
                     end

            elapsed = na_elapsed_ms(started)
            if elapsed > NA_SLOW_CALL_MS && !ctx[:slow_reported]
                ctx[:warnings] << "This call ran #{(elapsed / 1000.0).round(1)} s inside SketchUp. Some clients give up at about 60 s, " \
                                  'so split heavy work into smaller calls.'
            end
            Na__ActivityLog.Na__ActivityLog__Record(command, elapsed, true, na_outcome_text(result))
            response = { 'id' => request['id'], 'ok' => true, 'result' => result, 'elapsed_ms' => elapsed }
            response['warnings'] = ctx[:warnings].uniq unless ctx[:warnings].empty?
            response['undo'] = ctx[:undo_name] if ctx[:undo_name]
            na_with_notice(response, command, ctx, request)
        rescue Na__McpError => error
            elapsed = na_elapsed_ms(started)
            Na__ActivityLog.Na__ActivityLog__Record(request['command'], elapsed, false, error.message)
            na_with_notice({ 'id' => request['id'], 'ok' => false, 'error' => error.na_to_hash, 'elapsed_ms' => elapsed }, command, ctx, request)
        rescue StandardError, ScriptError => error
            elapsed = na_elapsed_ms(started)
            Na__ActivityLog.Na__ActivityLog__Record(request['command'], elapsed, false, "#{error.class}: #{error.message}")
            na_with_notice({ 'id' => request['id'], 'ok' => false, 'elapsed_ms' => elapsed,
                             'error' => { 'code' => 'sketchup_error', 'message' => "#{error.class}: #{error.message}",
                                          'hint' => 'SketchUp raised an exception; the operation was aborted and the model is unchanged.',
                                          'details' => { 'backtrace' => na_short_backtrace(error) } } }, command, ctx, request)
        end

        # 1.0.28: what waits for an agent in the Agent Outliner, on every
        # tool's response (not the bridge's own ping and api_probe). ctx is
        # nil when no model was open; the notice itself never raises.
        # 1.0.29: a request whose features do not list 'outliner' comes from a
        # server that drops the key, so the notice is also put where that
        # server looks: a warning line, or the error's details.
        def self.na_with_notice(response, command, ctx, request = nil)
            return response if ctx.nil? || NA_INTERNAL_COMMANDS.key?(command.to_s)

            notice = Na__Handlers__AgentOutliner.Na__Handlers__AgentOutliner__Notice(ctx[:model])
            return response unless notice

            response['outliner'] = notice
            return response if request.is_a?(Hash) && Array(request['features']).include?('outliner')

            if response['ok']
                response['warnings'] = Array(response['warnings']) + [Na__Handlers__AgentOutliner.Na__Handlers__AgentOutliner__NoticeLine(notice)]
            elsif response['error'].is_a?(Hash)
                details = response['error']['details'].is_a?(Hash) ? response['error']['details'] : {}
                response['error']['details'] = details.merge('outliner' => notice)
            end
            response
        end

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Operation Wrapping (public: handlers use it for partial operations)
# -----------------------------------------------------------------------------

        # Runs the block inside one undo operation unless one is already open for this request.
        def self.Na__CommandRouter__WithOperation(ctx, operation_name)
            return yield if ctx[:in_operation]

            model = ctx[:model]
            model.start_operation(operation_name, true)
            ctx[:in_operation] = true
            begin
                result = yield
                model.commit_operation
                ctx[:undo_name] = operation_name
                result
            rescue Exception
                model.abort_operation
                raise
            ensure
                ctx[:in_operation] = false
            end
        end

        # Runs the block inside one undo operation that is ALWAYS aborted (1.0.41:
        # view_capture hide_tags), so a change made only for a moment leaves no undo
        # step: a tag's visibility is an undo step of its own (tested 25-Nov-2026).
        # Inside an operation already open for this request (a batch) the block runs
        # in it, so the caller must put back what it changed itself.
        def self.Na__CommandRouter__WithAbortedOperation(ctx, operation_name)
            return yield if ctx[:in_operation]

            model = ctx[:model]
            model.start_operation(operation_name, true)
            ctx[:in_operation] = true
            begin
                yield
            ensure
                model.abort_operation
                ctx[:in_operation] = false
            end
        end

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Tool Execution
# -----------------------------------------------------------------------------

        def self.na_tool_definition(command)
            tool = NA_INTERNAL_COMMANDS[command] || Na__ConfigLoader.Na__ConfigLoader__ToolByName(command)
            return tool if tool && tool['runs_on'] != 'server'

            raise Na__McpError.new('unknown_command', "Unknown bridge command '#{command}'.",
                                   'The MCP server and this SketchUp bridge may be different versions: reload the plugin and restart the MCP server.')
        end

        def self.na_run_tool(tool, params, ctx, wrap_operation)
            na_check_available(tool)
            na_check_safety(tool)
            method_owner, method_name = na_route(tool)

            call = -> { Na__SketchUpMcp.const_get(method_owner).public_send(method_name, params, ctx) }
            return call.call unless wrap_operation && na_tool_wraps_operation?(tool)

            self.Na__CommandRouter__WithOperation(ctx, "MCP: #{tool['title'] || tool['name']}") { call.call }
        end

        def self.na_route(tool)
            route = NA_HANDLER_ROUTES[tool['handler_key'] || tool['name']]
            return route if route

            raise Na__McpError.new('unknown_command', "No handler registered for '#{tool['name']}'.",
                                   'Reload the plugin; the registry and the bridge code are out of step.')
        end

        def self.na_tool_wraps_operation?(tool)
            tool['mutates'] == true && tool['operation'] != false
        end

        def self.na_check_available(tool)
            missing = Na__ApiSelfTest.Na__ApiSelfTest__MissingDependencyFor(tool['name'])
            return unless missing

            raise Na__McpError.new('unsupported', "#{tool['name']} is unavailable in this SketchUp: #{missing} does not exist here.",
                                   'Solid tools need SketchUp Pro/Studio; newer API features need a newer SketchUp. Use another tool or ruby_eval.')
        end

        def self.na_check_safety(tool)
            if tool['mutates'] == true && Na__ConfigLoader.Na__ConfigLoader__ReadOnlyMode
                raise Na__McpError.new('read_only', "The SketchUp bridge is in read-only mode; #{tool['name']} changes the model.",
                                       'Ask the user to switch off read-only mode in Extensions > Na SketchUp MCP > Status Dialog.')
            end
            return unless tool['name'] == 'ruby_eval' && !Na__ConfigLoader.Na__ConfigLoader__AllowRubyEval

            raise Na__McpError.new('eval_disabled', 'ruby_eval is switched off in the SketchUp bridge.',
                                   'Use the dedicated tools, or ask the user to allow Ruby evaluation in the Status Dialog.')
        end

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Batch Execution
# -----------------------------------------------------------------------------

        # Refuse if expected_model was passed and matches neither the active model title nor path (1.0.52).
        def self.Na__CommandRouter__CheckExpectedModel(params, ctx)
            expected = Na__Params.Na__Params__String(params, 'expected_model', nil)
            return if expected.nil? || expected.strip.empty?

            model = ctx[:model]
            title = model.title.to_s
            path  = model.path.to_s
            needle = expected.strip.downcase
            return if title.downcase.include?(needle) || path.downcase.include?(needle)

            label = title.empty? ? '(untitled)' : title
            raise Na__McpError.new('context_error',
                                   "Active SketchUp model is '#{label}', which does not match expected_model '#{expected}'.",
                                   'Call sketchup_status(select_pid: ...) to switch to the intended SketchUp window before retrying.')
        end

        def self.na_run_batch(params, ctx)
            self.Na__CommandRouter__CheckExpectedModel(params, ctx)
            steps = Na__Params.Na__Params__Array(params, 'steps', nil, required: true, min_items: 1, max_items: 200)
            atomic = Na__Params.Na__Params__Boolean(params, 'atomic', true)
            stop_on_error = Na__Params.Na__Params__Boolean(params, 'stop_on_error', true)
            rollback = Na__Params.Na__Params__Boolean(params, 'rollback', false)
            if rollback && !atomic
                raise Na__McpError.new('invalid_params', 'rollback needs an atomic batch: a trial undoes every step, so there is nothing for atomic:false to keep.',
                                       'Leave atomic at its default (true) when you pass rollback:true.')
            end
            tools = steps.each_with_index.map { |step, index| na_batch_tool(step, index, atomic) }
            mutating = tools.any? { |tool| tool['mutates'] == true }
            operation_name = "MCP: #{Na__Params.Na__Params__String(params, 'operation_name', "Batch (#{steps.length} steps)")}"

            na_check_safety({ 'name' => 'batch_execute', 'mutates' => mutating })
            results = []
            runner = -> { na_run_batch_steps(steps, tools, results, ctx, atomic, stop_on_error, rollback) }
            if rollback
                na_with_rollback(ctx, "#{operation_name} (trial)", &runner)
            elsif mutating
                self.Na__CommandRouter__WithOperation(ctx, operation_name, &runner)
            else
                runner.call
            end

            outcome = {
                'steps'     => results,
                'completed' => results.count { |entry| entry['ok'] },
                'failed'    => results.count { |entry| !entry['ok'] },
                'atomic'    => atomic
            }
            return outcome unless rollback

            # A trial reads as one in the activity log, not as a failure (it used to end on a step that always failed).
            outcome.merge('rolled_back' => true,
                          'summary' => "Trial: #{results.length} step(s) ran, then every step was undone; the model is unchanged.")
        end

        # A zero-trace trial: the steps run inside one operation that is always aborted, so the model is left
        # exactly as it was and no undo step is added. Camera moves and scene activation are not undone by SketchUp.
        def self.na_with_rollback(ctx, operation_name)
            model = ctx[:model]
            model.start_operation(operation_name, true)
            ctx[:in_operation] = true
            begin
                yield
            ensure
                model.abort_operation
                ctx[:in_operation] = false
            end
        end

        def self.na_batch_tool(step, index, atomic)
            unless step.is_a?(Hash) && step['tool'].is_a?(String)
                raise Na__McpError.new('invalid_params', "steps[#{index}] must be {\"tool\": \"...\", \"arguments\": {...}}.", nil)
            end

            name = step['tool']
            reason = NA_BATCH_FORBIDDEN[name]
            reason = nil if name == 'context_set' && !atomic
            raise Na__McpError.new('invalid_params', "steps[#{index}]: #{name} is not allowed in a batch: #{reason}.", nil) if reason

            na_tool_definition(name)
        end

        def self.na_run_batch_steps(steps, tools, results, ctx, atomic, stop_on_error, rollback = false)
            steps.each_with_index do |step, index|
                started = na_clock
                begin
                    arguments = na_resolve_references(step['arguments'] || {}, results, index)
                    step_ctx = na_step_context(ctx, arguments)
                    result = na_run_tool(tools[index], arguments, step_ctx, false)
                    ctx[:warnings].concat(step_ctx[:warnings].map { |text| "step #{index}: #{text}" })
                    ctx[:slow_reported] ||= step_ctx[:slow_reported]
                    entry = { 'step' => index, 'tool' => tools[index]['name'], 'ok' => true, 'result' => result,
                              'elapsed_ms' => na_elapsed_ms(started) }
                    # Kept on the step too: when an atomic batch fails, only details.steps reaches the agent.
                    entry['warnings'] = step_ctx[:warnings] unless step_ctx[:warnings].empty?
                    results << entry
                rescue Na__McpError, StandardError, ScriptError => error
                    failure = error.is_a?(Na__McpError) ? error.na_to_hash : { 'code' => 'sketchup_error', 'message' => "#{error.class}: #{error.message}" }
                    results << { 'step' => index, 'tool' => tools[index]['name'], 'ok' => false, 'error' => failure }
                    if atomic
                        label = rollback ? 'Trial step' : 'Batch step'
                        undone = rollback ? 'Nothing was changed (trial).' : 'Every step was undone (atomic batch).'
                        raise Na__McpError.new('operation_failed',
                                               "#{label} #{index} (#{tools[index]['name']}) failed: #{failure['message']} #{undone}",
                                               failure['hint'] || 'Fix that step and send the batch again, or pass atomic:false to keep the steps that succeed.',
                                               { 'steps' => results })
                    end
                    break if stop_on_error
                end
            end
        end

        def self.na_step_context(ctx, arguments)
            step_unit = arguments.key?('units') ? Na__Units.Na__Units__Resolve(arguments['units'], ctx[:model]) : ctx[:unit]
            ctx.merge(unit: step_unit, warnings: [], to_world_cache: {}, path_cache: {})
        end

        def self.na_resolve_references(value, results, current_index)
            case value
            when Hash
                value.each_with_object({}) { |(key, item), resolved| resolved[key] = na_resolve_references(item, results, current_index) }
            when Array
                value.map { |item| na_resolve_references(item, results, current_index) }
            when String
                match = NA_REFERENCE.match(value)
                match ? na_reference_value(match, results, current_index, value) : value
            else
                value
            end
        end

        def self.na_reference_value(match, results, current_index, text)
            step_index = match[1].to_i
            entry = results.find { |candidate| candidate['step'] == step_index }
            unless step_index < current_index && entry && entry['ok']
                raise Na__McpError.new('invalid_params', "Reference #{text} points at step #{step_index}, which has not succeeded before this step.",
                                       'A reference can only use an earlier, successful step.')
            end

            match[2].split('.').reject(&:empty?).reduce(entry['result']) do |node, key|
                found = node.is_a?(Array) && key =~ /\A\d+\z/ ? node[key.to_i] : (node.is_a?(Hash) ? node[key] : nil)
                if found.nil?
                    raise Na__McpError.new('invalid_params', "Reference #{text}: '#{key}' not found in step #{step_index}'s result.",
                                           "Step #{step_index} returned keys: #{node.is_a?(Hash) ? node.keys.join(', ') : node.class}.")
                end

                found
            end
        end

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Context and Small Helpers
# -----------------------------------------------------------------------------

        def self.na_new_context(params)
            model = Sketchup.active_model
            unless model
                raise Na__McpError.new('context_error', 'SketchUp has no active model.', 'Open or create a model in SketchUp first.')
            end

            {
                model: model,
                unit: Na__Units.Na__Units__Resolve(params['units'], model),
                warnings: [],
                in_operation: false,
                undo_name: nil,
                to_world_cache: {},
                path_cache: {}
            }
        end

        def self.na_clock
            Process.clock_gettime(Process::CLOCK_MONOTONIC)
        end

        def self.na_elapsed_ms(started)
            ((na_clock - started) * 1000.0).round(1)
        end

        def self.na_outcome_text(result)
            return '' unless result.is_a?(Hash)

            %w[message summary].each { |key| return result[key].to_s if result[key] }
            result['id'] ? "id #{result['id']}" : result.keys.first(6).join(', ')
        end

        def self.na_short_backtrace(error)
            (error.backtrace || []).reject { |line| line.include?('/Tools/') }.first(8)
        end

# endregion -------------------------------------------------------------------

    end # module Na__CommandRouter
end # module Na__SketchUpMcp

# =============================================================================
# END OF FILE
# =============================================================================
