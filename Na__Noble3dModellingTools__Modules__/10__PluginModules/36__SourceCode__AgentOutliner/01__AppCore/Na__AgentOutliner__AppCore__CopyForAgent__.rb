# =============================================================================
# NA AGENT OUTLINER - APP CORE - COPY FOR AGENT (RIGHT-CLICK MENU AND HOTKEY)
# =============================================================================
#
# FILE       : Na__AgentOutliner__AppCore__CopyForAgent__.rb
# NAMESPACE  : Na__AgentOutliner::Na__CopyForAgent
# MODULE     : Na__CopyForAgent (module functions)
# AUTHOR     : Noble Architecture
# PURPOSE    : Copy for Agent from SketchUp itself: the model's right-click
#              menu and a command Adam binds to a key, with the Outliner closed
# CREATED    : 02-Dec-2026
#
# DESCRIPTION:
# - Adam, 02-Dec-2026: put a Copy for Agent in the right-click context menu and
#   add hotkey handler support so a key can be bound like his other plugins.
# - The Outliner page builds the same text from its own store (Handoff.na_build
#   in the UiSystem__AgentHandoff__ JS). This file builds it in Ruby from the
#   SketchUp selection, so the menu and the key work whether or not the dialog
#   is open. The layout follows the page's text line for line: header, model,
#   then per object its id, type, path, tag and size, what its standard name
#   means, flag, thread and last change, then the footer from the standards.
# - Ids are persistent ids, the ones every Na SketchUp MCP tool takes.
# - SELECTION: the objects the Outliner lists (groups, components, images and
#   section planes) in the SketchUp selection. Nothing of those selected: the
#   status bar says so and nothing is copied.
# - THE MENU ITEM: UI.add_context_menu_handler has no remove, so it is added
#   once per SketchUp session (@na_menu_installed survives Reload Plugin Data)
#   and calls the current code each time.
# - THE KEY: command 'copy_for_agent' in the Noble 3D Tools command registry,
#   bound in Window > Preferences > Shortcuts under
#   Extensions/Na__Noble3dModellingTools/Copy for Agent.
# - The clipboard goes through clip.exe as UTF-16LE with a byte order mark
#   (the same route the page's fallback uses), so accents and symbols survive.
#
# =============================================================================

module Na__AgentOutliner
    module Na__CopyForAgent

# -----------------------------------------------------------------------------
# REGION | Constants
# -----------------------------------------------------------------------------

        NA_MENU_LABEL  = 'Copy for Agent'.freeze  unless defined?(NA_MENU_LABEL)
        NA_MAX_OBJECTS = 200                      unless defined?(NA_MAX_OBJECTS)   # <-- The page's limit too
        NA_THREAD_TAIL = 6                        unless defined?(NA_THREAD_TAIL)   # <-- Latest entries of a thread, as the page

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Public Entry Points
# -----------------------------------------------------------------------------

        # FUNCTION | Copy the Selected Objects for an Agent (the hotkey and the menu item)
        # ------------------------------------------------------------
        # @return [Hash] { success:, message: }
        def self.Na__CopyForAgent__Run
            model   = Sketchup.active_model
            targets = self.Na__CopyForAgent__Targets(model)
            if targets.empty?
                message = 'Copy for Agent: select a group, component, image or section plane first.'
                Sketchup.status_text = message
                return { success: false, message: message }
            end

            text = self.Na__CopyForAgent__Text(model, targets)
            self.na_write_clipboard(text)
            count   = "#{targets.length} object#{targets.length == 1 ? '' : 's'}"
            message = "Copied #{count} for the agent: paste into Claude."
            self.na_tell(message)
            { success: true, message: message }
        rescue StandardError => error
            Na__AgentOutliner::Na__DebugTools.Na__Debug__Error('Copy for Agent failed.', error)
            Sketchup.status_text = "Copy for Agent failed: #{error.message}"
            { success: false, message: "Copy for Agent failed: #{error.class}: #{error.message}" }
        end
        # ---------------------------------------------------------------

        # FUNCTION | The Selected Objects the Outliner Lists
        # ------------------------------------------------------------
        def self.Na__CopyForAgent__Targets(model)
            return [] unless model

            model.selection.to_a.select { |entity| entity.valid? && Na__AgentOutliner::Na__Walker.Na__Walker__Kind(entity) }.first(NA_MAX_OBJECTS)
        end
        # ---------------------------------------------------------------

        # FUNCTION | The Text Adam Pastes Into a Claude Chat
        # ------------------------------------------------------------
        # @param targets [Array<Sketchup::Entity>]
        # @return [String]
        def self.Na__CopyForAgent__Text(model, targets)
            payloads = Na__AgentOutliner::Na__Payloads
            context  = payloads.Na__Payload__Context(model)
            lines    = []
            lines << "SketchUp Agent Outliner: #{targets.length} object#{targets.length == 1 ? '' : 's'} for the agent (#{Time.now.strftime('%d-%b-%Y %H:%M')})"
            title = model.title.to_s.empty? ? 'Untitled' : model.title
            lines << "Model: #{title}   #{model.path.to_s.empty? ? '(not saved yet)' : model.path}"
            lines << ''
            targets.each_with_index do |entity, index|
                self.na_object_lines(payloads.Na__Payload__Object(model, entity, context), index + 1, lines)
            end
            footer = Na__AgentOutliner::Na__ConfigStore.Na__Standards__All.dig('handoff', 'footer').to_s
            lines << footer unless footer.empty?
            lines.join("\n")
        end
        # ---------------------------------------------------------------

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | The Right-Click Menu
# -----------------------------------------------------------------------------

        # FUNCTION | Add the Item Once per SketchUp Session
        # ------------------------------------------------------------
        def self.Na__Menu__Install
            return false if @na_menu_installed

            UI.add_context_menu_handler do |menu|
                Na__AgentOutliner::Na__CopyForAgent.Na__Menu__Build(menu)
            end
            @na_menu_installed = true
        end
        # ---------------------------------------------------------------

        # FUNCTION | Fill the Menu When Something the Outliner Lists Is Selected
        # ------------------------------------------------------------
        def self.Na__Menu__Build(menu)
            return unless Sketchup.active_model && !self.Na__CopyForAgent__Targets(Sketchup.active_model).empty?

            menu.add_separator
            menu.add_item(NA_MENU_LABEL) { Na__AgentOutliner::Na__CopyForAgent.Na__CopyForAgent__Run }
        rescue StandardError => error
            Na__AgentOutliner::Na__DebugTools.Na__Debug__Error('The Copy for Agent menu item failed.', error)
        end
        # ---------------------------------------------------------------

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Private Helpers
# -----------------------------------------------------------------------------

        # One object's lines, in the page's layout.
        def self.na_object_lines(item, number, lines)
            head = "#{number}. #{item['shown_as']}   [#{item['type']}, id #{item['id']}]"
            head += "   definition #{item['definition']} (#{item['copies']} copies)" if item['definition']
            lines << head
            path = Array(item['path']).map { |step| step['name'] }
            lines << "   Path: #{path.join(' > ')}" if path.length > 1
            facts = ["Tag: #{item['tag']}"]
            facts << "Size: #{self.na_size(item['size_mm'])} mm" if item['size_mm']
            facts << 'hidden' if item['hidden']
            facts << 'locked' if item['locked']
            lines << "   #{facts.join('   ')}"
            lines << "   Standard name #{item['prefix']['label']}: #{item['prefix']['meaning']}" if item['prefix']
            if item['flag']
                flag = item['flag']
                lines << "   Flag: #{flag['label']}#{flag['by'] == 'agent' ? ' (set by an agent)' : ''}: #{flag['meaning']}"
            end
            self.na_thread_lines(item['thread'], lines) if item['thread']
            lines << "   #{self.na_change_line(item['change'])}" if item['change']
            lines << ''
        end

        def self.na_thread_lines(thread, lines)
            lines << "   Thread (#{thread['status'] || 'open'}):"
            thread['entries'].last(NA_THREAD_TAIL).each do |entry|
                by = entry['author'] || entry['by']
                lines << "     #{by}, #{self.na_when(entry['at'])}: #{entry['text'].to_s.gsub(/\n+/, ' / ')}"
            end
        end

        def self.na_change_line(change)
            made    = change['updated_at'] && change['created_at'] && change['updated_at'] > change['created_at']
            by      = made ? change['updated_by'] : change['created_by']
            at      = made ? change['updated_at'] : change['created_at']
            who     = by == 'agent' ? 'an agent' : 'Adam'
            fields  = Array(change['fields'])
            "Last change: #{made ? 'changed' : 'made'} #{self.na_when(at)} by #{who}#{fields.empty? ? '' : " (#{fields.join(', ')})"}"
        end

        # An ISO time as day-month hour:minute in local time (the text as it came when it does not read).
        def self.na_when(iso)
            Time.iso8601(iso.to_s).localtime.strftime('%d-%b %H:%M')
        rescue ArgumentError
            iso.to_s
        end

        # Sizes the way the page shows them: whole mm, no trailing zeros.
        def self.na_size(size)
            Array(size).map { |value| value.is_a?(Numeric) ? value.round(1).to_s.sub(/\.0\z/, '') : value.to_s }.join(' x ')
        end

        # Windows clipboard through clip.exe (UTF-16LE with a byte order mark).
        def self.na_write_clipboard(text)
            if RUBY_PLATFORM =~ /mswin|mingw|cygwin/
                IO.popen(['clip'], 'wb') { |pipe| pipe.write("\xFF\xFE".b + text.encode('UTF-16LE').b) }
            else
                IO.popen(['pbcopy'], 'w') { |pipe| pipe.write(text) }
            end
        end

        # Say so: the status bar, and the page's toast when the dialog is open.
        def self.na_tell(message)
            Sketchup.status_text = message
            dialogs = Na__AgentOutliner::Na__DialogManager
            dialogs.Na__Dialog__Send('toast', { 'message' => message, 'level' => 'success' }) if dialogs.Na__Dialog__Visible?
        end

# endregion -------------------------------------------------------------------

    end # module Na__CopyForAgent
end # module Na__AgentOutliner

# -----------------------------------------------------------------------------
# REGION | Install the Menu Item (once per session)
# -----------------------------------------------------------------------------

begin
    Na__AgentOutliner::Na__CopyForAgent.Na__Menu__Install
rescue StandardError, ScriptError => error
    puts "[Na__AgentOutliner] Copy for Agent menu skipped: #{error.class}: #{error.message}"
end

# endregion -------------------------------------------------------------------

# =============================================================================
# END OF FILE
# =============================================================================
