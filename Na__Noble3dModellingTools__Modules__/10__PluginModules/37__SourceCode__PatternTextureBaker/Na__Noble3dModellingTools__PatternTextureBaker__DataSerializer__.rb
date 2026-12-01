# =============================================================================
# NA NOBLE3D MODELLING TOOLS - PATTERN TEXTURE BAKER - DATA SERIALIZER
# =============================================================================
#
# FILE       : Na__Noble3dModellingTools__PatternTextureBaker__DataSerializer__.rb
# NAMESPACE  : Na__Noble3dModellingTools::Na__PatternTextureBaker__DataSerializer
# AUTHOR     : Adam Noble - Noble Architecture
# PURPOSE    : Reversible AttributeDictionary persistence for baked vector
#              patterns (NPB0001..). Compresses and chunks full nested vector
#              trees (definitions, component instances, groups, loose edges,
#              tags, transforms, and MTE materials) onto container instances so
#              any baked plane can be unbaked back to live 3D vectors or
#              rebaked with new raster parameters at any time.
# CREATED    : 01-Dec-2026
#
# DICTIONARY SCHEMA:
# - Container entity (Group, ComponentInstance, or Model when top-level):
#     Dictionary name : "Na__PatternBake__<BakeId>" (e.g. "Na__PatternBake__NPB0001")
#       BakeId                String   "NPB0001"
#       SchemaVersion         String   "1.0.0"
#       CreatedAt             String   ISO-8601 UTC timestamp
#       ContainerLabel        String   Human label of container at bake time
#       BakedFaceCount        Integer  Number of host faces painted
#       ArchivedGroupCount    Integer  Number of pattern groups archived
#       ArchivedEdgeCount     Integer  Total vector edges archived (incl. instances)
#       ArchivedInstanceCount Integer  Total tile/slate component instances archived
#       SettingsJson          String   JSON hash of raster settings used
#       MaterialNamesJson     String   JSON array of MAT000E__ material names created
#       ChunkCount            Integer  Number of 16,000-char Base64 deflate chunks
#       Chunk_0000..Chunk_NNNN String  Compressed JSON archive payload
#
# - Baked host Face entity:
#     Dictionary name : "Na__PatternBake__FaceInfo"
#       BakeId                String   "NPB0001"
#       FaceIndex             Integer  1-based face index within the bake record
#       BakedMaterialName     String   "MAT000E__BakedPattern__NPB0001__F01"
#       OrigFrontMaterial     String   Original front material name ("" = nil/default)
#       OrigBackMaterial      String   Original back material name ("" = nil/default)
#
# =============================================================================

require 'json'
require 'time'
require 'zlib'

module Na__Noble3dModellingTools
    module Na__PatternTextureBaker__DataSerializer

# -----------------------------------------------------------------------------
# REGION | Constants
# -----------------------------------------------------------------------------

        NA_SCHEMA_VERSION = '1.0.0'.freeze
        NA_ID_PREFIX      = 'NPB'.freeze
        NA_ID_REGEX       = /\ANPB(\d{4,})\z/.freeze
        NA_DICT_PREFIX    = 'Na__PatternBake__NPB'.freeze
        NA_FACE_DICT_NAME = 'Na__PatternBake__FaceInfo'.freeze
        NA_CHUNK_CHARS    = 16_000

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | ID Allocation and Discovery
# -----------------------------------------------------------------------------

        # FUNCTION | Allocate Next Sequential Bake ID Across Model (NPB0001..)
        # ------------------------------------------------------------
        def self.Na__DataSerializer__NextBakeId(model)
            max_num = 0
            Na__DataSerializer__ListModelBakeRecords(model, include_payload: false).each do |rec|
                if rec[:bake_id].to_s =~ NA_ID_REGEX
                    num = Regexp.last_match(1).to_i
                    max_num = num if num > max_num
                end
            end

            if model && model.respond_to?(:materials) && model.materials
                model.materials.each do |mat|
                    if mat.name.to_s =~ /__NPB(\d{4,})__/
                        num = Regexp.last_match(1).to_i
                        max_num = num if num > max_num
                    end
                end
            end

            format('%s%04d', NA_ID_PREFIX, max_num + 1)
        end
        # ------------------------------------------------------------

        # FUNCTION | Dictionary Name for a Given Bake ID
        # ------------------------------------------------------------
        def self.Na__DataSerializer__DictNameFor(bake_id)
            "Na__PatternBake__#{bake_id}"
        end
        # ------------------------------------------------------------

        # FUNCTION | Enumerate All Stored Bake Records Across Model and Containers
        # ------------------------------------------------------------
        def self.Na__DataSerializer__ListModelBakeRecords(model, include_payload: false)
            return [] unless model

            records = []
            seen    = {}

            # Check model-level dictionaries first (for top-level ungrouped patterns)
            na_collect_entity_records(model, records, seen, include_payload)

            # Check every Group and ComponentInstance across all definitions
            if model.respond_to?(:definitions) && model.definitions
                model.definitions.each do |defn|
                    next if defn.respond_to?(:image?) && defn.image?

                    defn.instances.each do |inst|
                        next unless inst && (!inst.respond_to?(:valid?) || inst.valid?)

                        na_collect_entity_records(inst, records, seen, include_payload)
                    end
                end
            elsif model.respond_to?(:entities) && model.entities
                na_walk_entities_for_records(model.entities, records, seen, include_payload)
            end

            records.sort_by { |r| r[:bake_id].to_s }
        end
        # ------------------------------------------------------------

        # FUNCTION | Read All Bake Records Stored on One Specific Container Entity
        # ------------------------------------------------------------
        def self.Na__DataSerializer__ReadContainerRecords(container, include_payload: false)
            records = []
            na_collect_entity_records(container, records, {}, include_payload)
            records.sort_by { |r| r[:bake_id].to_s }
        end
        # ------------------------------------------------------------

        # FUNCTION | Read One Specific Bake Record (With Decompressed Payload)
        # ------------------------------------------------------------
        def self.Na__DataSerializer__ReadBakeRecord(container, bake_id, include_payload: true)
            return nil unless container && container.respond_to?(:attribute_dictionary)

            dict_name = Na__DataSerializer__DictNameFor(bake_id)
            dict      = container.attribute_dictionary(dict_name, false)
            return nil unless dict

            na_parse_bake_dictionary(container, dict, include_payload: include_payload)
        end
        # ------------------------------------------------------------

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Compression and Chunked AttributeDictionary Write / Delete
# -----------------------------------------------------------------------------

        # FUNCTION | Compress Arbitrary Ruby Hash/Array Into Base64 Chunks
        # ------------------------------------------------------------
        def self.Na__DataSerializer__CompressToChunks(payload_obj, chunk_size = NA_CHUNK_CHARS)
            json_bytes = JSON.generate(payload_obj).b
            deflated   = Zlib::Deflate.deflate(json_bytes, Zlib::BEST_COMPRESSION)
            b64        = [deflated].pack('m0')

            chunks = []
            offset = 0
            while offset < b64.length
                chunks << b64[offset, chunk_size]
                offset += chunk_size
            end
            chunks
        end
        # ------------------------------------------------------------

        # FUNCTION | Decompress Base64 Chunks Back Into Ruby Hash (String Keys)
        # ------------------------------------------------------------
        def self.Na__DataSerializer__DecompressFromChunks(chunks)
            joined   = Array(chunks).join
            return {} if joined.empty?

            deflated = joined.unpack1('m0')
            inflated = Zlib::Inflate.inflate(deflated)
            inflated.force_encoding('UTF-8')
            JSON.parse(inflated)
        end
        # ------------------------------------------------------------

        # FUNCTION | Write Complete Bake Archive Record to Container Entity
        # ------------------------------------------------------------
        def self.Na__DataSerializer__WriteBakeRecord(container:, bake_id:, metadata:, payload:)
            dict_name = Na__DataSerializer__DictNameFor(bake_id)
            dict      = container.attribute_dictionary(dict_name, true)

            # Clear any stale chunks if rewriting an existing BakeId during Rebake
            old_count = dict['ChunkCount'].to_i
            old_count.times do |idx|
                dict.delete_key(format('Chunk_%04d', idx)) if dict.respond_to?(:delete_key)
            end

            chunks = Na__DataSerializer__CompressToChunks(payload)

            dict['BakeId']                = bake_id.to_s
            dict['SchemaVersion']         = NA_SCHEMA_VERSION
            dict['CreatedAt']             = (metadata[:created_at] || Time.now.utc.iso8601).to_s
            dict['ContainerLabel']        = metadata[:container_label].to_s
            dict['BakedFaceCount']        = metadata[:baked_face_count].to_i
            dict['ArchivedGroupCount']    = metadata[:archived_group_count].to_i
            dict['ArchivedEdgeCount']     = metadata[:archived_edge_count].to_i
            dict['ArchivedInstanceCount'] = metadata[:archived_instance_count].to_i
            dict['SettingsJson']          = JSON.generate(metadata[:settings] || {})
            dict['MaterialNamesJson']     = JSON.generate(metadata[:material_names] || [])
            dict['ChunkCount']            = chunks.length

            chunks.each_with_index do |chunk_str, idx|
                dict[format('Chunk_%04d', idx)] = chunk_str
            end

            {
                bake_id:     bake_id,
                dict_name:   dict_name,
                chunk_count: chunks.length,
                compressed_chars: chunks.sum(&:length)
            }
        end
        # ------------------------------------------------------------

        # FUNCTION | Delete a Stored Bake Dictionary From Its Container
        # ------------------------------------------------------------
        def self.Na__DataSerializer__DeleteBakeRecord(container, bake_id)
            return false unless container && container.respond_to?(:attribute_dictionaries)

            dicts = container.attribute_dictionaries
            return false unless dicts

            dict_name = Na__DataSerializer__DictNameFor(bake_id)
            dicts.delete(dict_name)
            true
        end
        # ------------------------------------------------------------

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Face Info Dictionary Helpers
# -----------------------------------------------------------------------------

        # FUNCTION | Stamp a Baked Host Face With Lightweight Recovery Metadata
        # ------------------------------------------------------------
        def self.Na__DataSerializer__StampBakedFace(face:, bake_id:, face_index:, baked_material_name:, orig_front_name:, orig_back_name:)
            return unless face && face.respond_to?(:attribute_dictionary)

            dict = face.attribute_dictionary(NA_FACE_DICT_NAME, true)
            dict['BakeId']            = bake_id.to_s
            dict['FaceIndex']         = face_index.to_i
            dict['BakedMaterialName'] = baked_material_name.to_s
            dict['OrigFrontMaterial'] = orig_front_name.to_s
            dict['OrigBackMaterial']  = orig_back_name.to_s
        end
        # ------------------------------------------------------------

        # FUNCTION | Read Baked Face Stamp (Nil If Face Is Not Baked)
        # ------------------------------------------------------------
        def self.Na__DataSerializer__ReadBakedFaceInfo(face)
            return nil unless face && face.respond_to?(:attribute_dictionary)

            dict = face.attribute_dictionary(NA_FACE_DICT_NAME, false)
            return nil unless dict && dict['BakeId']

            {
                bake_id:             dict['BakeId'].to_s,
                face_index:          dict['FaceIndex'].to_i,
                baked_material_name: dict['BakedMaterialName'].to_s,
                orig_front_material: dict['OrigFrontMaterial'].to_s,
                orig_back_material:  dict['OrigBackMaterial'].to_s
            }
        end
        # ------------------------------------------------------------

        # FUNCTION | Remove Baked Face Stamp During Unbake
        # ------------------------------------------------------------
        def self.Na__DataSerializer__ClearBakedFaceInfo(face)
            return unless face && face.respond_to?(:attribute_dictionaries)

            dicts = face.attribute_dictionaries
            dicts.delete(NA_FACE_DICT_NAME) if dicts
        end
        # ------------------------------------------------------------

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Private Helpers
# -----------------------------------------------------------------------------

        def self.na_collect_entity_records(entity, records, seen, include_payload)
            return unless entity && entity.respond_to?(:attribute_dictionaries)

            dicts = entity.attribute_dictionaries
            return unless dicts

            dicts.each do |dict|
                next unless dict && dict.respond_to?(:name)
                next unless dict.name.to_s.start_with?(NA_DICT_PREFIX)

                bake_id = dict['BakeId'].to_s
                next if bake_id.empty?

                dedup_key = "#{entity.object_id}:#{bake_id}"
                next if seen[dedup_key]

                seen[dedup_key] = true
                parsed = na_parse_bake_dictionary(entity, dict, include_payload: include_payload)
                records << parsed if parsed
            end
        end
        private_class_method :na_collect_entity_records

        def self.na_walk_entities_for_records(entities, records, seen, include_payload)
            entities.each do |ent|
                next unless ent.respond_to?(:attribute_dictionaries)

                na_collect_entity_records(ent, records, seen, include_payload)
                if ent.respond_to?(:entities)
                    na_walk_entities_for_records(ent.entities, records, seen, include_payload)
                elsif ent.respond_to?(:definition) && ent.definition.respond_to?(:entities)
                    na_walk_entities_for_records(ent.definition.entities, records, seen, include_payload)
                end
            end
        end
        private_class_method :na_walk_entities_for_records

        def self.na_parse_bake_dictionary(container, dict, include_payload: false)
            bake_id     = dict['BakeId'].to_s
            chunk_count = dict['ChunkCount'].to_i
            settings    = na_safe_json_parse(dict['SettingsJson'], {})
            mat_names   = na_safe_json_parse(dict['MaterialNamesJson'], [])

            container_pid = container.respond_to?(:persistent_id) ? container.persistent_id.to_i : 0
            container_name =
                if container.respond_to?(:name) && !container.name.to_s.empty?
                    container.name.to_s
                elsif container.respond_to?(:definition) && container.definition && !container.definition.name.to_s.empty?
                    container.definition.name.to_s
                else
                    dict['ContainerLabel'].to_s.empty? ? 'Model Root' : dict['ContainerLabel'].to_s
                end

            record = {
                bake_id:                 bake_id,
                schema_version:          dict['SchemaVersion'].to_s,
                created_at:              dict['CreatedAt'].to_s,
                container:               container,
                container_id:            container_pid,
                container_name:          container_name,
                baked_face_count:        dict['BakedFaceCount'].to_i,
                archived_group_count:    dict['ArchivedGroupCount'].to_i,
                archived_edge_count:     dict['ArchivedEdgeCount'].to_i,
                archived_instance_count: dict['ArchivedInstanceCount'].to_i,
                settings:                settings,
                material_names:          mat_names,
                chunk_count:             chunk_count
            }

            if include_payload
                chunks = (0...chunk_count).map { |idx| dict[format('Chunk_%04d', idx)].to_s }
                record[:payload] = Na__DataSerializer__DecompressFromChunks(chunks)
            end

            record
        end
        private_class_method :na_parse_bake_dictionary

        def self.na_safe_json_parse(raw_text, fallback)
            return fallback if raw_text.nil? || raw_text.to_s.empty?

            JSON.parse(raw_text.to_s)
        rescue JSON::ParserError
            fallback
        end
        private_class_method :na_safe_json_parse

# endregion -------------------------------------------------------------------

    end # module Na__PatternTextureBaker__DataSerializer
end # module Na__Noble3dModellingTools

# =============================================================================
# END OF FILE
# =============================================================================
