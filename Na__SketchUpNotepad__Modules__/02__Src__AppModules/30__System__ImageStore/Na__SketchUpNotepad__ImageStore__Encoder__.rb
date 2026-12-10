# =============================================================================
# NA SKETCHUP NOTEPAD - IMAGE STORE - NOTEBOOK IMAGE ENCODER
# =============================================================================
#
# FILE       : Na__SketchUpNotepad__ImageStore__Encoder__.rb
# NAMESPACE  : Na__SketchUpNotepad::Na__ImageEncoder
# MODULE     : Na__ImageEncoder (module functions, no SketchUp API)
# AUTHOR     : Adam Noble / Noble Architecture
# PURPOSE    : Turn a picture file into a compact, versioned JSON record plus
#              text chunks a SketchUp model can store, and back again, byte
#              for byte
# CREATED    : 10-Dec-2026
#
# DESCRIPTION:
# - Adam, 10-Dec-2026: "build a dedicated sketchup notebook image encoder that
#   turns an image into efficient json data that can be serialised for
#   portability within sketchup itself."
# - THE RECORD is a small JSON object: what the picture is (format, size in
#   pixels, byte count, SHA-256 of the original bytes) and how its data is
#   cut. THE DATA is the ORIGINAL file bytes in base64 (RFC 4648, no line
#   breaks), cut into 16,000-character chunks: SketchUp attribute values are
#   safe to about 20,000 characters (note 17), so the model never holds one
#   huge string.
# - Nothing is re-compressed here. PNG and JPEG are already compressed (zlib
#   over them saves almost nothing); the page chose the format when the
#   picture was pasted. So a rebuilt picture is the exact same file, proved
#   by its SHA-256.
# - Only PNG and JPEG are stored: every app that takes a pasted picture reads
#   them, and SketchUp's ImageRep can load them (WebP it cannot, note 18).
# - Pure Ruby with no SketchUp calls, so the offline suite runs it as is.
# - Schema evolution (note 17): new optional keys only; an unknown or newer
#   schema reads as "no picture", never a crash.
#
# THE RECORD (schema 1):
#   NotepadImage__Record__Schema      1
#   NotepadImage__Record__Id          'IMG_8b2d4e10'
#   NotepadImage__Record__Format      'png' | 'jpg'
#   NotepadImage__Record__MimeType    'image/png' | 'image/jpeg'
#   NotepadImage__Record__WidthPx     1920
#   NotepadImage__Record__HeightPx    1080
#   NotepadImage__Record__ByteCount   412233
#   NotepadImage__Record__Sha256      hex of the original bytes
#   NotepadImage__Record__Encoding    'base64'
#   NotepadImage__Record__ChunkChars  16000
#   NotepadImage__Record__ChunkCount  35
#   NotepadImage__Record__CreatedUtc  '2026-12-10T09:12:03Z'
#   NotepadImage__Record__SourceName  'Screenshot.png' (may be empty)
#   NotepadImage__Record__Caption     '' (may be empty)
#
# PORTABLE FORM (one JSON document, for export or tests):
#   the record's keys plus NotepadImage__Data__Chunks: [ 'base64...', ... ]
#
# =============================================================================

require 'json'
require 'digest'

module Na__SketchUpNotepad
    module Na__ImageEncoder

# -----------------------------------------------------------------------------
# REGION | Constants
# -----------------------------------------------------------------------------

        NA_SCHEMA       = 1                                                  unless defined?(NA_SCHEMA)
        NA_CHUNK_CHARS  = 16_000                                             unless defined?(NA_CHUNK_CHARS)       # <-- Under the ~20,000 character safe value size (note 17)
        NA_MAX_BYTES    = 12_000_000                                         unless defined?(NA_MAX_BYTES)         # <-- Provisional: about 16 MB in the model (config sidecar overrides)
        NA_ID_PATTERN   = /\AIMG_[0-9a-f]{8}\z/                              unless defined?(NA_ID_PATTERN)
        NA_MIME_TYPES   = { 'png' => 'image/png', 'jpg' => 'image/jpeg' }.freeze unless defined?(NA_MIME_TYPES)
        NA_PNG_MAGIC    = "\x89PNG\r\n\x1A\n".b.freeze                      unless defined?(NA_PNG_MAGIC)
        NA_JPEG_MAGIC   = "\xFF\xD8\xFF".b.freeze                            unless defined?(NA_JPEG_MAGIC)
        NA_KEY_PREFIX   = 'NotepadImage__Record__'.freeze                    unless defined?(NA_KEY_PREFIX)
        NA_CHUNKS_KEY   = 'NotepadImage__Data__Chunks'.freeze                unless defined?(NA_CHUNKS_KEY)

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Public API
# -----------------------------------------------------------------------------

        # FUNCTION | Encode Picture Bytes Into a Record and Its Chunks
        # ------------------------------------------------------------
        # @param bytes       [String]  the original PNG or JPEG file bytes
        # @param id          [String]  'IMG_' plus 8 lower-case hex
        # @param source_name [String]  the pasted or dropped file name, if any
        # @param caption     [String]
        # @param created_utc [String]  ISO 8601 UTC; now when nil
        # @param max_bytes   [Integer] refuse anything larger
        # @return [Hash] { 'record' => {...}, 'chunks' => [String, ...] }
        # @raise  [ArgumentError] with a reason a person can read
        def self.encode_bytes(bytes, id:, source_name: '', caption: '', created_utc: nil, max_bytes: NA_MAX_BYTES)
            raise ArgumentError, "Not a notepad picture id: #{id}" unless id.to_s =~ NA_ID_PATTERN
            data = bytes.to_s.b
            raise ArgumentError, 'The picture is empty.' if data.empty?
            if data.bytesize > max_bytes
                raise ArgumentError, "The picture is #{self.na_megabytes(data.bytesize)} MB; the notepad keeps pictures up to #{self.na_megabytes(max_bytes)} MB."
            end
            format = self.sniff_format(data)
            raise ArgumentError, 'Only PNG and JPEG pictures can be stored.' unless format
            width, height = self.dimensions(data, format)
            raise ArgumentError, 'The picture header could not be read.' unless width && height

            base64 = [data].pack('m0')                                       # <-- RFC 4648, no line breaks (no base64 gem: it is a bundled gem in 2027)
            chunks = self.na_cut(base64, NA_CHUNK_CHARS)
            record = {
                "#{NA_KEY_PREFIX}Schema"     => NA_SCHEMA,
                "#{NA_KEY_PREFIX}Id"         => id.to_s,
                "#{NA_KEY_PREFIX}Format"     => format,
                "#{NA_KEY_PREFIX}MimeType"   => NA_MIME_TYPES[format],
                "#{NA_KEY_PREFIX}WidthPx"    => width,
                "#{NA_KEY_PREFIX}HeightPx"   => height,
                "#{NA_KEY_PREFIX}ByteCount"  => data.bytesize,
                "#{NA_KEY_PREFIX}Sha256"     => Digest::SHA256.hexdigest(data),
                "#{NA_KEY_PREFIX}Encoding"   => 'base64',
                "#{NA_KEY_PREFIX}ChunkChars" => NA_CHUNK_CHARS,
                "#{NA_KEY_PREFIX}ChunkCount" => chunks.length,
                "#{NA_KEY_PREFIX}CreatedUtc" => (created_utc || Time.now.utc.strftime('%Y-%m-%dT%H:%M:%SZ')).to_s,
                "#{NA_KEY_PREFIX}SourceName" => self.na_utf8(source_name).slice(0, 200),
                "#{NA_KEY_PREFIX}Caption"    => self.na_utf8(caption).slice(0, 500)
            }
            { 'record' => record, 'chunks' => chunks }
        end
        # ---------------------------------------------------------------

        # FUNCTION | Encode a Picture File
        # ------------------------------------------------------------
        def self.encode(path, id:, source_name: nil, caption: '', created_utc: nil, max_bytes: NA_MAX_BYTES)
            bytes = File.binread(path)
            self.encode_bytes(bytes, id: id, source_name: source_name || File.basename(path.to_s),
                                     caption: caption, created_utc: created_utc, max_bytes: max_bytes)
        end
        # ---------------------------------------------------------------

        # FUNCTION | Decode a Record and Its Chunks Back to the Original Bytes
        # ------------------------------------------------------------
        # @return [String] binary bytes, proved by byte count and SHA-256
        # @raise  [ArgumentError] when anything does not add up
        def self.decode_bytes(record, chunks)
            rec = self.validate_record(record)
            raise ArgumentError, "Picture #{rec[:id]} has a newer layout (schema #{rec[:schema]})." if rec[:schema] > NA_SCHEMA
            list = Array(chunks)
            if list.length != rec[:chunk_count]
                raise ArgumentError, "Picture #{rec[:id]} has #{list.length} of #{rec[:chunk_count]} data chunks."
            end
            missing = list.index { |c| !c.is_a?(String) || c.empty? }
            raise ArgumentError, "Picture #{rec[:id]} is missing data chunk #{missing + 1}." if missing
            base64 = list.join
            raise ArgumentError, "Picture #{rec[:id]} data is not base64." unless base64.match?(/\A[A-Za-z0-9+\/]*={0,2}\z/)
            bytes = base64.unpack1('m0')
            if bytes.bytesize != rec[:byte_count]
                raise ArgumentError, "Picture #{rec[:id]} rebuilt to #{bytes.bytesize} bytes, not #{rec[:byte_count]}."
            end
            if Digest::SHA256.hexdigest(bytes) != rec[:sha256]
                raise ArgumentError, "Picture #{rec[:id]} failed its SHA-256 check."
            end
            bytes
        end
        # ---------------------------------------------------------------

        # FUNCTION | Decode to a File, Written Atomically (.writing, Then Rename)
        # ------------------------------------------------------------
        # @return [String] out_path
        def self.decode(record, chunks, out_path)
            bytes   = self.decode_bytes(record, chunks)
            writing = "#{out_path}.writing"
            File.binwrite(writing, bytes)
            File.delete(out_path) if File.file?(out_path)                    # <-- File.rename does not replace on every Windows Ruby
            File.rename(writing, out_path)
            out_path
        ensure
            File.delete(writing) if writing && File.file?(writing) rescue nil
        end
        # ---------------------------------------------------------------

        # FUNCTION | Read a Record Into Plain Ruby Values, Checked
        # ------------------------------------------------------------
        # Accepts the Hash or its JSON text.
        # @return [Hash] { schema:, id:, format:, mime_type:, width:, height:,
        #                  byte_count:, sha256:, chunk_count:, created_utc:,
        #                  source_name:, caption: }
        # @raise  [ArgumentError]
        def self.validate_record(record)
            rec = record.is_a?(String) ? JSON.parse(self.na_utf8(record)) : record
            raise ArgumentError, 'A picture record must be a JSON object.' unless rec.is_a?(Hash)
            get = ->(k) { rec["#{NA_KEY_PREFIX}#{k}"] }
            id  = get.call('Id').to_s
            raise ArgumentError, "Bad picture id in record: #{id}" unless id =~ NA_ID_PATTERN
            format = get.call('Format').to_s
            raise ArgumentError, "Picture #{id} has an unknown format: #{format}" unless NA_MIME_TYPES.key?(format)
            raise ArgumentError, "Picture #{id} is not base64 encoded." unless get.call('Encoding').to_s == 'base64'
            sha = get.call('Sha256').to_s
            raise ArgumentError, "Picture #{id} has no SHA-256." unless sha =~ /\A[0-9a-f]{64}\z/
            {
                schema:      get.call('Schema').to_i,
                id:          id,
                format:      format,
                mime_type:   NA_MIME_TYPES[format],
                width:       get.call('WidthPx').to_i,
                height:      get.call('HeightPx').to_i,
                byte_count:  get.call('ByteCount').to_i,
                sha256:      sha,
                chunk_count: get.call('ChunkCount').to_i,
                created_utc: get.call('CreatedUtc').to_s,
                source_name: get.call('SourceName').to_s,
                caption:     get.call('Caption').to_s
            }
        end
        # ---------------------------------------------------------------

        # FUNCTION | One JSON Document Holding the Record and Its Chunks
        # ------------------------------------------------------------
        def self.to_portable_json(encoded)
            doc = encoded['record'].dup
            doc[NA_CHUNKS_KEY] = encoded['chunks']
            JSON.pretty_generate(doc)
        end
        # ---------------------------------------------------------------

        # FUNCTION | Read the Portable JSON Document Back
        # ------------------------------------------------------------
        def self.from_portable_json(json)
            doc    = JSON.parse(self.na_utf8(json))
            chunks = Array(doc.delete(NA_CHUNKS_KEY))
            { 'record' => doc, 'chunks' => chunks }
        end
        # ---------------------------------------------------------------

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Picture Headers (Pure Ruby: SketchUp's Ruby Has No Image Decoder)
# -----------------------------------------------------------------------------

        # FUNCTION | PNG or JPEG From the First Bytes
        # ------------------------------------------------------------
        def self.sniff_format(bytes)
            data = bytes.to_s.b
            return 'png' if data.start_with?(NA_PNG_MAGIC)
            return 'jpg' if data.start_with?(NA_JPEG_MAGIC)
            nil
        end
        # ---------------------------------------------------------------

        # FUNCTION | Width and Height in Pixels From the Header
        # ------------------------------------------------------------
        # PNG: the IHDR chunk straight after the signature. JPEG: walk the
        # markers to the first start-of-frame (SOF0 to SOF15, not DHT, JPG or
        # DAC). The stored size is the encoded one; an EXIF rotation is baked
        # in by the page before a JPEG is stored.
        # @return [Array(Integer, Integer), nil]
        def self.dimensions(bytes, format = nil)
            data = bytes.to_s.b
            case format || self.sniff_format(data)
            when 'png'
                return nil if data.bytesize < 24 || data[12, 4] != 'IHDR'
                data[16, 8].unpack('NN')
            when 'jpg'
                self.na_jpeg_dimensions(data)
            end
        end
        # ---------------------------------------------------------------

        # HELPER FUNCTION | JPEG Start-of-Frame Walk
        # ------------------------------------------------------------
        def self.na_jpeg_dimensions(data)
            pos = 2
            while pos + 4 <= data.bytesize
                pos += 1 while pos < data.bytesize && data.getbyte(pos) != 0xFF
                pos += 1 while pos < data.bytesize && data.getbyte(pos) == 0xFF   # <-- Fill bytes
                return nil if pos >= data.bytesize
                marker = data.getbyte(pos)
                pos += 1
                next if marker == 0x01 || (0xD0..0xD7).cover?(marker)        # <-- Markers with no length
                return nil if marker == 0xD9 || marker == 0xDA                # <-- End of image or start of scan before a frame
                return nil if pos + 2 > data.bytesize
                length = data[pos, 2].unpack1('n')
                if (0xC0..0xCF).cover?(marker) && ![0xC4, 0xC8, 0xCC].include?(marker)
                    return nil if pos + 7 > data.bytesize
                    height, width = data[pos + 3, 4].unpack('nn')
                    return [width, height]
                end
                pos += length
            end
            nil
        end
        # ---------------------------------------------------------------

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Helpers
# -----------------------------------------------------------------------------

        # HELPER FUNCTION | Cut a String Into Fixed-Size Pieces
        # ------------------------------------------------------------
        def self.na_cut(text, size)
            pieces = []
            i = 0
            while i < text.length
                pieces << text[i, size]
                i += size
            end
            pieces
        end
        # ---------------------------------------------------------------

        # HELPER FUNCTION | Megabytes to One Decimal
        # ------------------------------------------------------------
        def self.na_megabytes(bytes)
            (bytes / 1_000_000.0).round(1)
        end
        # ---------------------------------------------------------------

        # HELPER FUNCTION | A Valid UTF-8 String (Encoding Names, Not Constants)
        # ------------------------------------------------------------
        def self.na_utf8(value)
            s    = value.to_s.dup
            name = s.encoding.name
            s.force_encoding('UTF-8') if name == 'ASCII-8BIT' || name == 'US-ASCII'
            s = s.encode('UTF-8', invalid: :replace, undef: :replace, replace: '?') unless s.encoding.name == 'UTF-8'
            s.valid_encoding? ? s : s.scrub('?')
        end
        # ---------------------------------------------------------------

# endregion -------------------------------------------------------------------

    end
end
