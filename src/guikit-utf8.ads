--  Renderer-agnostic UTF-8 measurement helpers.
--
--  A small, domain-free copy of the UTF-8 display-width logic the GUI layout
--  needs, so Guikit stays independent of the application's Files.UTF8
--  package.
package Guikit.Utf8 is

   --  Return the display-cell count for a UTF-8 byte string.
   --
   --  Invalid bytes count as one replacement display cell.
   --
   --  @param Content UTF-8 encoded byte string.
   --  @return Number of display cells represented by Content.
   function Display_Units
     (Content : String)
      return Natural;

   --  Return the byte length of the whitespace token separator that starts at
   --  Position, or zero when the codepoint there is not whitespace.
   --
   --  Recognises ASCII spaces and controls (space, HT..CR), the C1 next-line
   --  control (encoded, or as a stray legacy byte that is not the tail of a
   --  well-formed sequence before it), and the Unicode space separators (NBSP,
   --  the U+2000..200A range, line/paragraph separators, ideographic space,
   --  etc.). Used to split a query string into search tokens; step Position by
   --  whole sequences.
   --
   --  @param Content UTF-8 encoded byte string.
   --  @param Position Byte offset into Content (zero-based) to test.
   --  @return Byte length of the separator at Position, or 0 if none.
   function Whitespace_Separator_Length
     (Content  : String;
      Position : Natural)
      return Natural;

   --  Decode the UTF-8 codepoint starting at Content (Index), advancing Index
   --  past it. Invalid sequences yield Replacement_Codepoint and advance one
   --  byte. Used by the text renderer to iterate a string's codepoints.
   --
   --  @param Content UTF-8 encoded byte string.
   --  @param Index In: first byte of the codepoint; out: first byte after it.
   --  @param Codepoint The decoded Unicode codepoint.
   --  @param Replacement_Codepoint Value used for an invalid sequence.
   procedure Decode_Next_Codepoint
     (Content               : String;
      Index                 : in out Integer;
      Codepoint             : out Natural;
      Replacement_Codepoint : Natural := 16#FFFD#);

   --  Whether a codepoint is a required zero-width combining mark (so a text
   --  renderer can count it as intentionally invisible rather than missing).
   --
   --  @param Codepoint A Unicode codepoint.
   --  @return True for the required zero-width combining ranges.
   function Is_Required_Zero_Width_Codepoint
     (Codepoint : Natural)
      return Boolean;

   --  Whether a codepoint takes no cell of its own: a required zero-width
   --  combining mark, or a variation selector.
   --
   --  @param Codepoint A Unicode codepoint.
   --  @return True when it combines with the codepoint before it.
   function Is_Combining_Codepoint
     (Codepoint : Natural)
      return Boolean;

   --  How many monospace cells a codepoint takes: 0 when it combines or is
   --  an invisible format character (zero-width space, non-joiner and joiner,
   --  directional marks, soft hyphen, word joiner, byte-order mark, emoji
   --  tags), 2 for an East Asian wide (including CJK Extension B and later) or
   --  emoji codepoint or a broad letter (Is_Broad_Letter), else 1. That is a codepoint alone: one that a character
   --  before it takes in is measured by Measure.
   --
   --  @param Codepoint A Unicode codepoint.
   --  @return Its width in cells.
   function Codepoint_Display_Units
     (Codepoint : Natural)
      return Natural;

   --  Whether a codepoint shows nothing itself: an invisible format character
   --  or a variation selector.
   --
   --  @param Codepoint A Unicode codepoint.
   --  @return True when nothing is drawn for it.
   function Is_Invisible_Codepoint (Codepoint : Natural) return Boolean;

   --  Whether a codepoint is a letter of a script whose letters are too broad
   --  for one cell: Ethiopic, Cherokee, the mathematical letters, and those of
   --  Indonesia (Javanese, Balinese and their kin) and of Guikit.Rare_Scripts
   --  whose letters are mostly wider, as hieroglyphs.
   --
   --  @param Codepoint A Unicode codepoint.
   --  @return True for a letter that takes two cells, though not East Asian.
   function Is_Broad_Letter (Codepoint : Natural) return Boolean is
     (Codepoint in 16#800# .. 16#82D# | 16#1200# .. 16#13FF# | 16#1700# .. 16#1773# | 16#1980# .. 16#19DA#
        | 16#1A00# .. 16#1AAD# | 16#1B00# .. 16#1C7D# | 16#2C00# .. 16#2C5E# | 16#2D80# .. 16#2DDF#
        | 16#A500# .. 16#A62B# | 16#A800# .. 16#A82C# | 16#A840# .. 16#A8D9# | 16#A900# .. 16#A92D#
        | 16#A980# .. 16#A9DF# | 16#AA00# .. 16#AA5F# | 16#AA80# .. 16#AB2F# | 16#AB70# .. 16#ABF9#
        | 16#10000# .. 16#10133# | 16#102A0# .. 16#102D0# | 16#10330# .. 16#1034A# | 16#10380# .. 16#103D5#
        | 16#10480# .. 16#104A9# | 16#10600# .. 16#10767# | 16#10800# .. 16#1085F# | 16#108E0# .. 16#1091B#
        | 16#10980# .. 16#109FF# | 16#10A80# .. 16#10A9F# | 16#10AC0# .. 16#10AEF# | 16#10B00# .. 16#10BAF#
        | 16#10F30# .. 16#10F54# | 16#10FE0# .. 16#10FF6# | 16#11100# .. 16#11146# | 16#11180# .. 16#111DC#
        | 16#11200# .. 16#1123E# | 16#11280# .. 16#11374# | 16#11480# .. 16#114D9# | 16#11580# .. 16#115DD#
        | 16#11600# .. 16#11659# | 16#11700# .. 16#1173B# | 16#11A00# .. 16#11A47# | 16#11AC0# .. 16#11AF8#
        | 16#11C00# .. 16#11C6C# | 16#11D00# .. 16#11DA9# | 16#12000# .. 16#12399# | 16#12400# .. 16#1342E#
        | 16#14400# .. 16#14646# | 16#16800# .. 16#16A69# | 16#16AD0# .. 16#16B8F# | 16#16E40# .. 16#16E96#
        | 16#16FE0# .. 16#18AF2# | 16#1B170# .. 16#1B2FB# | 16#1D400# .. 16#1D7FF# | 16#1E800# .. 16#1E8D6#
        | 16#1E900# .. 16#1E959# | 16#1EC71# .. 16#1ECB4#);

   --  Whether a codepoint is a regional indicator, two of which make a flag.
   --
   --  @param Codepoint A Unicode codepoint.
   --  @return True for U+1F1E6 .. U+1F1FF.
   function Is_Regional_Indicator (Codepoint : Natural) return Boolean is
     (Codepoint in 16#1F1E6# .. 16#1F1FF#);

   --  Where the measuring of a text's codepoints, one after another, is.
   type Measure_State is private;

   --  The next codepoint of a text, measured by what precedes it. Drawn as one
   --  character of two cells are a flag's two regional indicators, an emoji
   --  with a skin tone after it or others joined to it by U+200D, a digit in
   --  its key (U+FE0F U+20E3), and a Korean syllable stored as its letters;
   --  U+FE0F after a one-cell symbol widens it to the picture of two cells it
   --  asks for. A word of a script whose letters join (Guikit.Joined_Scripts)
   --  takes the cells its letters are wide together, given out as they come:
   --  a narrow one adds none when it finds room in the cell before.
   --
   --  @param State Where the measuring is; its default before the first codepoint.
   --  @param Codepoint The next codepoint.
   --  @param Units The cells it adds to the text.
   --  @param Starts Whether it begins a character of its own.
   procedure Measure
     (State     : in out Measure_State;
      Codepoint : Natural;
      Units     : out Natural;
      Starts    : out Boolean);

   --  Step Index past the character it is at, with everything drawn with it
   --  (Measure's rules, and combining marks), and tell how wide it is.
   --
   --  @param Content UTF-8 text.
   --  @param Index An index into Content where a character starts; then the next one's.
   --  @param Width The cells the character takes.
   procedure Next_Cluster
     (Content : String;
      Index   : in out Integer;
      Width   : out Natural)
   with Pre => Index in Content'Range;

   --  The same for a character that is not its text's first: how wide a letter
   --  of a joined script is depends on the letters before it.
   --
   --  @param State What was measured before; then with this character too.
   --  @param Content UTF-8 text.
   --  @param Index An index into Content where a character starts; then the next one's.
   --  @param Width The cells the character takes.
   procedure Next_Cluster
     (State   : in out Measure_State;
      Content : String;
      Index   : in out Integer;
      Width   : out Natural)
   with Pre => Index in Content'Range;

   --  Encode a Unicode codepoint as its UTF-8 byte sequence (1-4 bytes). A
   --  surrogate (U+D800..U+DFFF) or a value above U+10FFFF has no UTF-8 encoding
   --  and yields the empty string. This is the inverse of Decode_Next_Codepoint.
   --
   --  @param Codepoint A Unicode codepoint.
   --  @return The UTF-8 bytes, or "" when Codepoint is not encodable.
   function Encode (Codepoint : Natural) return String;

   --  The longest prefix of Content whose display width does not exceed
   --  Max_Units display columns, cut on a cluster boundary: never between a
   --  codepoint and the combining marks after it, nor inside an emoji
   --  zero-width-joiner sequence. Empty when Max_Units is 0 or Content is
   --  empty.
   --
   --  @param Content UTF-8 text.
   --  @param Max_Units Maximum display columns.
   --  @return The fitting prefix of Content.
   function Prefix_By_Units
     (Content   : String;
      Max_Units : Natural)
      return String;

   --  Content fitted into Max_Units display columns: unchanged when it fits;
   --  otherwise cut on a cluster boundary (see Prefix_By_Units) to leave one
   --  column for a trailing U+2026 ellipsis, dropping a dangling '.' or ' '
   --  before it. Short of two columns, or when nothing but such a dangling
   --  character would precede the ellipsis, it hard-cuts without one. The one
   --  truncation rule every guikit component that shortens a label uses.
   --
   --  @param Content UTF-8 text.
   --  @param Max_Units Maximum display columns.
   --  @return The fitted text.
   function Fit_With_Ellipsis
     (Content   : String;
      Max_Units : Natural)
      return String;

   --  The display width, in columns, of the first Cursor bytes of Content
   --  (clamped to Content's length). Used to place a text caret at a byte
   --  offset. Measured in whole clusters: a Cursor inside a combining or
   --  zero-width-joiner sequence measures to the end of that sequence.
   --
   --  @param Content UTF-8 text.
   --  @param Cursor Byte offset into Content.
   --  @return Display columns before the cursor.
   function Display_Units_Before
     (Content : String;
      Cursor  : Natural)
      return Natural;

   --  Return the byte offset corresponding to a display-cell column: the
   --  inverse of Display_Units_Before, for placing a caret where a click
   --  landed. Zero-width codepoints after the column stay with the cluster
   --  before it; a wide codepoint straddling the column is not entered.
   --
   --  Invalid bytes count as one replacement display cell.
   --
   --  @param Content UTF-8 encoded byte string.
   --  @param Column Zero-based display-cell column.
   --  @return Zero-based byte offset at the requested display-cell column.
   function Byte_Offset_For_Display_Column
     (Content : String;
      Column  : Natural)
      return Natural;

   --  Return whether Content is well-formed UTF-8.
   --
   --  @param Content UTF-8 encoded byte string.
   --  @return True when every byte belongs to a valid UTF-8 sequence.
   function Is_Valid
     (Content : String)
      return Boolean;

private

   --  What Measure keeps from one codepoint to the next.
   --
   --  @field Previous The codepoint measured last, 0 before the first.
   --  @field Emoji Whether the character begun last is an emoji.
   --  @field Regional Whether it is a lone regional indicator.
   --  @field Key Whether it is one a key is drawn around: a digit, # or *.
   --  @field Units Its cells so far; in a joined script the word's.
   --  @field Script The joined script of the word being measured.
   --  @field Parts How wide that word is, in Joined_Scripts.Cell_Parts.
   type Measure_State is record
      Previous : Natural := 0;
      Emoji    : Boolean := False;
      Regional : Boolean := False;
      Key      : Boolean := False;
      Units    : Natural := 0;
      Script   : Natural := 0;
      Parts    : Natural := 0;
   end record;

end Guikit.Utf8;
