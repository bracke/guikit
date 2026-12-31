with AUnit;
with AUnit.Assertions;
with AUnit.Test_Cases;

with Ada.Strings.Unbounded;

with Guikit.Utf8;
with Guikit.Utf8.Editing;

--  Display-width tests for Guikit.Utf8.Display_Units. UTF-8 sequences are
--  built from explicit bytes (Character'Val) so the assertions do not depend on
--  the source-file encoding: ASCII counts one cell per character, two- and
--  three-byte codepoints count one cell, combining and zero-width codepoints
--  count zero, and wide (CJK/emoji) codepoints count two.
package body Guikit_Suite.Utf8 is

   use AUnit.Assertions;

   type Utf8_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding function Name (T : Utf8_Test_Case) return AUnit.Message_String;
   overriding procedure Register_Tests (T : in out Utf8_Test_Case);

   procedure Test_Ascii_And_Empty (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Multibyte_Narrow (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Zero_Width (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Wide_And_Mixed (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Encode (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Joiners_And_Planes (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Cluster_Boundaries (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Fit_With_Ellipsis (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Delete_At (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Insert_At (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Editing_Boundaries (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Column_Offsets_And_Validity (T : in out AUnit.Test_Cases.Test_Case'Class);

   type Byte_Values is array (Positive range <>) of Natural;

   --  Build a String from a list of byte values.
   function Bytes (Values : Byte_Values) return String;

   function Bytes (Values : Byte_Values) return String is
      Result : String (Values'Range);
   begin
      for I in Values'Range loop
         Result (I) := Character'Val (Values (I));
      end loop;
      return Result;
   end Bytes;

   overriding function Name (T : Utf8_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("guikit utf8 display-width measurement");
   end Name;

   procedure Test_Edit_Roundtrip (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      use Guikit.Utf8.Editing;
      type Codes is array (Positive range <>) of Natural;
      Samples : constant Codes := [16#61#, 16#E5#, 16#754C#, 16#1F600#];
      Base : constant String := "left right";
      Result : Ada.Strings.Unbounded.Unbounded_String;
      Cursor : Natural;
   begin
      for Code of Samples loop
         for Offset in 0 .. Base'Length loop
            declare
               Unit : constant String := Guikit.Utf8.Encode (Code);
               Edited : constant String := Insert_At (Base, Offset, Unit);
            begin
               Assert (Next_Boundary (Edited, Offset) = Offset + Unit'Length, "one encoded character");
               Delete_At (Edited, Offset + Unit'Length, True, False, Result, Cursor);
               Assert (Ada.Strings.Unbounded.To_String (Result) = Base and then Cursor = Offset, "delete inverse");
            end;
         end loop;
      end loop;
   end Test_Edit_Roundtrip;

   --  A word of a script whose letters join is as many cells as its letters
   --  are wide together; the cursor stops at its characters, a consonant with
   --  its signs and what a virama joins to it, and every measure agrees.
   procedure Test_Joined_Words (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      use Guikit.Utf8;
      function E (Code : Natural) return String renames Encode;
      --  "Hindi": ha and sign i, then na, virama, da and sign ii.
      Hindi : constant String :=
        E (16#0939#) & E (16#093F#) & E (16#0928#) & E (16#094D#) & E (16#0926#) & E (16#0940#);
      --  "Tamil", whose letters are broad.
      Tamil : constant String := E (16#0BA4#) & E (16#0BAE#) & E (16#0BBF#) & E (16#0BB4#) & E (16#0BCD#);
      Line  : constant String := "a" & Hindi & " " & Tamil & "b";
      Last  : Natural := 0;
   begin
      Assert (Display_Units (Hindi) = 3, "the Hindi word is three cells wide, got" & Display_Units (Hindi)'Image);
      Assert (Display_Units (Tamil) in 4 .. 5, "the Tamil word is broad, got" & Display_Units (Tamil)'Image);
      Assert (Editing.Next_Boundary (Hindi, 0) = 6 and then Editing.Next_Boundary (Hindi, 6) = Hindi'Length,
              "the word is two characters");
      Assert (Editing.Previous_Boundary (Hindi, Hindi'Length) = 6, "and is so from its end");
      for Cursor in 0 .. Line'Length loop
         declare
            Before : constant Natural := Display_Units_Before (Line, Cursor);
         begin
            Assert (Before >= Last, "the caret never goes back");
            Last := Before;
         end;
      end loop;
      Assert (Last = Display_Units (Line), "the caret at the end is as far as the text is wide");
      for Room in 0 .. Last loop
         Assert (Display_Units (Prefix_By_Units (Line, Room)) <= Room, "a cut text fits its room");
      end loop;
      Assert (Display_Units (E (16#093F#)) in 1 .. 3, "a sign on nothing has room for its dotted circle");
   end Test_Joined_Words;

   overriding procedure Register_Tests (T : in out Utf8_Test_Case) is
   begin
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Ascii_And_Empty'Access, "ASCII counts one cell per character; empty is zero");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Multibyte_Narrow'Access, "two- and three-byte narrow codepoints count one cell");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Zero_Width'Access, "combining and zero-width codepoints count zero cells");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Wide_And_Mixed'Access, "wide codepoints count two cells; mixed runs sum");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Encode'Access, "codepoints encode to 1-4 UTF-8 bytes and round-trip through decode");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Joiners_And_Planes'Access,
         "joiners and other format characters take no cell; CJK Extension B is wide; a ZWJ emoji "
         & "sequence measures as the glyphs drawn");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Joined_Words'Access, "a word of a joined script measures as its letters are wide together");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Cluster_Boundaries'Access,
         "truncation and caret measurement never split a ZWJ sequence or strand a combining mark");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Fit_With_Ellipsis'Access,
         "Fit_With_Ellipsis keeps text that fits, trims a dangling '.'/' ' before the ellipsis, hard-cuts tiny widths");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Delete_At'Access,
         "Delete_At removes a whole character, a base with its mark, or a word, and nothing at the edges");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Insert_At'Access,
         "Insert_At splices text at the caret, at either edge, and clamps a caret past the end");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Editing_Boundaries'Access,
         "caret boundaries step whole characters and words; malformed bytes stay separate units");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Column_Offsets_And_Validity'Access,
         "a display column maps back to its byte offset; well-formed UTF-8 is told from malformed");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Edit_Roundtrip'Access, "encoded character insertions and deletions round trip");
   end Register_Tests;

   procedure Test_Ascii_And_Empty (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Assert (Guikit.Utf8.Display_Units ("") = 0, "an empty string measures zero cells");
      Assert (Guikit.Utf8.Display_Units ("hello") = 5, "5 ASCII characters measure five cells");
      Assert (Guikit.Utf8.Display_Units ("a b") = 3, "ASCII with a space measures three cells");
      --  A lone invalid byte counts as one replacement cell.
      Assert (Guikit.Utf8.Display_Units (Bytes ([1 => 16#FF#])) = 1,
              "a lone invalid byte counts as one replacement cell");
   end Test_Ascii_And_Empty;

   procedure Test_Multibyte_Narrow (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      --  U+00E9 (e-acute), a two-byte sequence.
      Two_Byte : constant String := Bytes ([16#C3#, 16#A9#]);
      --  U+20AC (euro sign), a three-byte sequence.
      Three_Byte : constant String := Bytes ([16#E2#, 16#82#, 16#AC#]);
   begin
      Assert (Guikit.Utf8.Display_Units (Two_Byte) = 1,
              "a two-byte narrow codepoint measures one cell");
      Assert (Guikit.Utf8.Display_Units (Three_Byte) = 1,
              "a three-byte narrow codepoint measures one cell");
   end Test_Multibyte_Narrow;

   procedure Test_Zero_Width (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      --  U+0301 combining acute accent.
      Combining : constant String := Bytes ([16#CC#, 16#81#]);
      --  U+FE00 variation selector, a required zero-width codepoint.
      Zero_Width : constant String := Bytes ([16#EF#, 16#B8#, 16#80#]);
   begin
      Assert (Guikit.Utf8.Display_Units (Combining) = 0,
              "a combining mark measures zero cells");
      Assert (Guikit.Utf8.Display_Units (Zero_Width) = 0,
              "a zero-width codepoint measures zero cells");
      --  A base character followed by a combining mark measures one cell.
      Assert (Guikit.Utf8.Display_Units ("a" & Combining) = 1,
              "a base character plus a combining mark measures one cell");
   end Test_Zero_Width;

   procedure Test_Wide_And_Mixed (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      --  U+4E00 CJK ideograph, a wide three-byte sequence.
      Wide : constant String := Bytes ([16#E4#, 16#B8#, 16#80#]);
   begin
      Assert (Guikit.Utf8.Display_Units (Wide) = 2,
              "a wide CJK codepoint measures two cells");
      Assert (Guikit.Utf8.Display_Units ("a" & Wide) = 3,
              "one ASCII cell plus one wide (two) cell measures three");
      Assert (Guikit.Utf8.Display_Units (Wide & Wide) = 4,
              "two wide codepoints measure four cells");
   end Test_Wide_And_Mixed;

   procedure Test_Encode (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Assert (Guikit.Utf8.Encode (Character'Pos ('A')) = "A",
              "an ASCII codepoint encodes to one byte");
      Assert (Guikit.Utf8.Encode (16#E9#) = Bytes ([16#C3#, 16#A9#]),
              "U+00E9 encodes to two bytes");
      Assert (Guikit.Utf8.Encode (16#20AC#) = Bytes ([16#E2#, 16#82#, 16#AC#]),
              "U+20AC encodes to three bytes");
      Assert (Guikit.Utf8.Encode (16#1F600#) = Bytes ([16#F0#, 16#9F#, 16#98#, 16#80#]),
              "U+1F600 encodes to four bytes");
      Assert (Guikit.Utf8.Encode (16#D800#) = "",
              "a surrogate codepoint has no UTF-8 encoding");
      Assert (Guikit.Utf8.Encode (16#11_0000#) = "",
              "a codepoint above U+10FFFF has no UTF-8 encoding");

      --  Encoding then decoding returns the original codepoint.
      declare
         Encoded : constant String := Guikit.Utf8.Encode (16#20AC#);
         Index   : Integer := Encoded'First;
         Decoded : Natural;
      begin
         Guikit.Utf8.Decode_Next_Codepoint (Encoded, Index, Decoded);
         Assert (Decoded = 16#20AC# and then Index = Encoded'Last + 1,
                 "encode then decode round-trips the codepoint");
      end;
   end Test_Encode;

   --  U+1F468 MAN, U+1F469 WOMAN, U+1F467 GIRL joined by U+200D ZERO WIDTH
   --  JOINER: the "family" emoji ZWJ sequence. It is one character of two
   --  cells: the one picture a font makes of it, or its first emoji.
   function Family return String is
     (Guikit.Utf8.Encode (16#1F468#) & Guikit.Utf8.Encode (16#200D#)
      & Guikit.Utf8.Encode (16#1F469#) & Guikit.Utf8.Encode (16#200D#)
      & Guikit.Utf8.Encode (16#1F467#));

   procedure Test_Joiners_And_Planes (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      function E (Codepoint : Natural) return String renames Guikit.Utf8.Encode;
      --  ZWSP, ZWNJ, ZWJ, word joiner, byte-order mark, VS15, VS16.
      Invisible : constant array (Positive range 1 .. 7) of Natural :=
        [16#200B#, 16#200C#, 16#200D#, 16#2060#, 16#FEFF#, 16#FE0E#, 16#FE0F#];
   begin
      for Codepoint of Invisible loop
         Assert (Guikit.Utf8.Codepoint_Display_Units (Codepoint) = 0,
                 "U+" & Codepoint'Image & " (decimal) takes no cell");
      end loop;
      Assert (Guikit.Utf8.Display_Units ("a" & E (16#200B#) & "b") = 2,
              "a zero-width space between two letters adds nothing");
      --  U+2764 HEAVY BLACK HEART + VS16 (emoji presentation): one glyph.
      Assert (Guikit.Utf8.Display_Units (E (16#2764#) & E (16#FE0F#)) = 2,
              "a symbol asked to be a picture takes a picture's two cells");
      Assert (Guikit.Utf8.Display_Units (E (16#2764#) & E (16#FE0E#)) = 1,
              "one asked to be text stays as it is");
      Assert (Guikit.Utf8.Display_Units (E (16#1F600#) & E (16#FE0F#)) = 2,
              "an emoji of two cells grows no further");
      --  Hebrew shin + shin dot, Arabic beh + fatha: the marks add nothing.
      Assert (Guikit.Utf8.Display_Units (E (16#05E9#) & E (16#05C1#)) = 1,
              "a Hebrew point adds nothing to its letter");
      Assert (Guikit.Utf8.Display_Units (E (16#0628#) & E (16#064E#)) = 1,
              "an Arabic haraka adds nothing to its letter");

      Assert (Guikit.Utf8.Codepoint_Display_Units (16#20000#) = 2,
              "U+20000, the first CJK Extension B ideograph, is wide");
      Assert (Guikit.Utf8.Codepoint_Display_Units (16#2A6DF#) = 2,
              "U+2A6DF, the last CJK Extension B ideograph, is wide");
      Assert (Guikit.Utf8.Codepoint_Display_Units (16#30000#) = 2,
              "U+30000, the first CJK Extension G ideograph, is wide");

      Assert (Guikit.Utf8.Display_Units (Family) = 2,
              "a ZWJ family sequence is one picture of two cells");
      Assert (Guikit.Utf8.Display_Units ("co" & E (16#AD#) & "op") = 4,
              "a soft hyphen inside a word takes no cell");
      --  Denmark, then Denmark and Germany, then a thumb with a skin tone.
      Assert (Guikit.Utf8.Display_Units (E (16#1F1E9#) & E (16#1F1F0#)) = 2,
              "a flag is one picture of two cells");
      Assert (Guikit.Utf8.Display_Units
                (E (16#1F1E9#) & E (16#1F1F0#) & E (16#1F1E9#) & E (16#1F1EA#)) = 4,
              "two flags in a row are two pictures");
      Assert (Guikit.Utf8.Display_Units (E (16#1F44D#) & E (16#1F3FD#)) = 2,
              "a skin tone changes its emoji and adds nothing");
      Assert (Guikit.Utf8.Display_Units ("a" & E (16#1F3FD#)) = 3,
              "a skin tone after a letter stands for itself");
      Assert (Guikit.Utf8.Display_Units ("1" & E (16#FE0F#) & E (16#20E3#) & "1") = 3,
              "a digit on a key is one picture of two cells, a digit alone one cell");
      Assert (Guikit.Utf8.Display_Units (E (16#12A0#) & E (16#13B3#) & E (16#1D504#)) = 6,
              "an Ethiopic, a Cherokee and a mathematical letter take two cells each");
      --  Hangul "han" as its three letters, and as a syllable and a final.
      Assert (Guikit.Utf8.Display_Units (E (16#1112#) & E (16#1161#) & E (16#11AB#)) = 2,
              "a Korean syllable stored as its letters is one of two cells");
      Assert (Guikit.Utf8.Display_Units (E (16#D558#) & E (16#11AB#)) = 2,
              "a final joins the syllable before it");
      Assert (Guikit.Utf8.Display_Units (E (16#0628#) & E (16#200D#) & E (16#0628#)) = 2,
              "a joiner between letters leaves each its cell");
   end Test_Joiners_And_Planes;

   type Two_Texts is array (1 .. 2) of Ada.Strings.Unbounded.Unbounded_String;

   procedure Test_Cluster_Boundaries (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Acute  : constant String := Guikit.Utf8.Encode (16#0301#);
      Man    : constant String := Guikit.Utf8.Encode (16#1F468#);
   begin
      Assert (Guikit.Utf8.Prefix_By_Units ("a" & Family & "b", 2) = "a",
              "a ZWJ sequence that does not fit whole is left out whole, not cut after its first emoji");
      Assert (Guikit.Utf8.Prefix_By_Units ("a" & Family & "b", 3) = "a" & Family,
              "a ZWJ sequence that fits is kept whole");
      Assert (Guikit.Utf8.Prefix_By_Units ("e" & Acute & "x", 1) = "e" & Acute,
              "a combining mark stays with its base at the cut");
      Assert (Guikit.Utf8.Prefix_By_Units (Man & Man, 3) = Man,
              "unjoined emoji are separate clusters");

      --  The cursor steps over a flag, and over a family, as over one letter.
      declare
         use Guikit.Utf8.Editing;
         Flag : constant String := Guikit.Utf8.Encode (16#1F1E9#) & Guikit.Utf8.Encode (16#1F1F0#);
      begin
         for Whole of Two_Texts'[Ada.Strings.Unbounded.To_Unbounded_String (Flag),
                                 Ada.Strings.Unbounded.To_Unbounded_String (Family)]
         loop
            declare
               One  : constant String := Ada.Strings.Unbounded.To_String (Whole);
               Text : constant String := "a" & One & One & "b";
            begin
               Assert (Next_Boundary (Text, 1) = 1 + One'Length, "forward over the first");
               Assert (Next_Boundary (Text, 1 + One'Length) = 1 + 2 * One'Length, "and over the second");
               Assert (Previous_Boundary (Text, 1 + 2 * One'Length) = 1 + One'Length, "back over the second");
               Assert (Boundary_At_Or_Before (Text, 1 + One'Length / 2) = 1, "never inside one");
            end;
         end loop;
      end;

      Assert (Guikit.Utf8.Display_Units_Before (Family, Man'Length) = 2,
              "a caret inside a ZWJ sequence measures to the sequence's end");
      Assert (Guikit.Utf8.Display_Units_Before ("e" & Acute & "x", 1) = 1,
              "a caret between a base and its mark measures to the mark's end");
      Assert (Guikit.Utf8.Display_Units_Before ("ab" & Family, 2) = 2,
              "a caret before a ZWJ sequence measures only what precedes it");
   end Test_Cluster_Boundaries;

   procedure Test_Fit_With_Ellipsis (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Ellipsis : constant String := Guikit.Utf8.Encode (16#2026#);
   begin
      Assert (Guikit.Utf8.Fit_With_Ellipsis ("Hello", 5) = "Hello", "text that fits is unchanged");
      Assert (Guikit.Utf8.Fit_With_Ellipsis ("Hello", 0) = "", "no room fits nothing");
      Assert (Guikit.Utf8.Fit_With_Ellipsis ("Hello", 1) = "H", "one column hard-cuts without an ellipsis");
      Assert (Guikit.Utf8.Fit_With_Ellipsis ("Hello", 4) = "Hel" & Ellipsis,
              "a long text keeps one column for the ellipsis");
      Assert (Guikit.Utf8.Fit_With_Ellipsis ("Hello world", 7) = "Hello" & Ellipsis,
              "a dangling space before the ellipsis is trimmed");
      Assert (Guikit.Utf8.Fit_With_Ellipsis ("Done. More", 6) = "Done" & Ellipsis,
              "a dangling full stop before the ellipsis is trimmed");
      Assert (Guikit.Utf8.Fit_With_Ellipsis ("a" & Family & "bc", 3) = "a" & Ellipsis,
              "the ellipsis never splits a ZWJ sequence");
   end Test_Fit_With_Ellipsis;

   procedure Test_Delete_At (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      use Ada.Strings.Unbounded;
      --  "a", e-acute (two bytes), "b".
      Accented : constant String := "a" & Guikit.Utf8.Encode (16#E9#) & "b";
      --  "e" with a combining acute accent (two bytes), then "x".
      Combined : constant String := "e" & Guikit.Utf8.Encode (16#301#) & "x";
      Words    : constant String := "alpha beta-gamma";
      New_Text   : Unbounded_String;
      New_Cursor : Natural;

      procedure Check
        (Text            : String;
         Cursor          : Natural;
         Backward        : Boolean;
         By_Word         : Boolean;
         Expected_Text   : String;
         Expected_Cursor : Natural;
         Context         : String) is
      begin
         Guikit.Utf8.Editing.Delete_At (Text, Cursor, Backward, By_Word, New_Text, New_Cursor);
         Assert (To_String (New_Text) = Expected_Text, Context & ": text");
         Assert (New_Cursor = Expected_Cursor, Context & ": cursor");
      end Check;
   begin
      Check ("ab", 2, True, False, "a", 1, "Backspace deletes the character before the caret");
      Check ("ab", 0, True, False, "ab", 0, "Backspace at the start deletes nothing");
      Check ("ab", 0, False, False, "b", 0, "Delete deletes the character after the caret");
      Check ("ab", 2, False, False, "ab", 2, "Delete at the end deletes nothing");
      Check ("", 0, True, True, "", 0, "an empty field deletes nothing");
      Check (Accented, 3, True, False, "ab", 1, "Backspace deletes a whole multibyte character");
      Check (Accented, 1, False, False, "ab", 1, "Delete deletes a whole multibyte character");
      Check (Combined, 3, True, False, "x", 0, "Backspace deletes a base character with its combining mark");
      Check (Words, Words'Length, True, True, "alpha beta-", 11, "word Backspace deletes the word before the caret");
      Check (Words, 0, False, True, " beta-gamma", 0, "word Delete deletes to the next word boundary");
      Assert (Guikit.Utf8.Editing.Remove_Range ("abcdef", 1, 3) = "adef", "Remove_Range removes [First, Last)");
      Assert (Guikit.Utf8.Editing.Remove_Range ("abc", 2, 1) = "abc", "an empty range removes nothing");
      Assert (Guikit.Utf8.Editing.Remove_Range ("abc", 1, 99) = "a", "a range past the end is clamped");
   end Test_Delete_At;

   procedure Test_Insert_At (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Offset : constant String (5 .. 7) := "abc";
   begin
      Assert (Guikit.Utf8.Editing.Insert_At ("abc", 0, "X") = "Xabc", "insert at the start");
      Assert (Guikit.Utf8.Editing.Insert_At ("abc", 1, "XY") = "aXYbc", "insert in the middle");
      Assert (Guikit.Utf8.Editing.Insert_At ("abc", 3, "X") = "abcX", "insert at the end");
      Assert (Guikit.Utf8.Editing.Insert_At ("abc", 9, "X") = "abcX", "a caret past the end appends");
      Assert (Guikit.Utf8.Editing.Insert_At ("", 0, "X") = "X", "insert into empty text");
      Assert (Guikit.Utf8.Editing.Insert_At ("abc", 2, "") = "abc", "inserting nothing changes nothing");
      Assert (Guikit.Utf8.Editing.Insert_At (Offset, 1, "X") = "aXbc", "a slice not starting at 1");
   end Test_Insert_At;

   procedure Test_Editing_Boundaries (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Words     : constant String := "alpha beta-gamma";
      Combined  : constant String := "e" & Guikit.Utf8.Encode (16#301#) & "x";
      --  An overlong encoding: three bytes that are not one character.
      Malformed : constant String := Bytes ([16#E0#, 16#80#, 16#80#]);
      NEL       : constant Character := Character'Val (16#85#);
   begin
      Assert (Guikit.Utf8.Editing.Next_Boundary (Combined, 0) = 3, "a base and its mark are one step forward");
      Assert (Guikit.Utf8.Editing.Previous_Boundary (Combined, 3) = 0, "and one step back");
      Assert (Guikit.Utf8.Editing.Boundary_At_Or_Before (Combined, 1) = 0,
              "a caret before a combining mark snaps back to its base");
      Assert (Guikit.Utf8.Editing.Next_Boundary (Malformed, 0) = 1,
              "overlong UTF-8 bytes remain separate units (next from 0)");
      Assert (Guikit.Utf8.Editing.Next_Boundary (Malformed, 1) = 2,
              "overlong UTF-8 bytes remain separate units (next from 1)");
      Assert (Guikit.Utf8.Editing.Previous_Boundary (Malformed, 3) = 2,
              "overlong UTF-8 bytes remain separate units (previous from 3)");
      Assert (Guikit.Utf8.Editing.Previous_Word_Boundary (Words, Words'Length) = 11,
              "the previous word boundary stops after punctuation");
      Assert (Guikit.Utf8.Editing.Next_Word_Boundary (Words, 0) = 5, "the next word boundary is the word's end");
      Assert (Guikit.Utf8.Editing.Word_Separator_Length ("x", Natural'Last) = 0,
              "an extreme out-of-range offset is no separator and does not raise");
      Assert (Guikit.Utf8.Editing.Previous_Word_Boundary ("alpha" & NEL & "beta", 10) = 6,
              "a stray next-line byte separates words");
   end Test_Editing_Boundaries;

   procedure Test_Column_Offsets_And_Validity (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Wide : constant String := Guikit.Utf8.Encode (16#4E2D#);   --  a CJK ideograph, two columns
   begin
      Assert (Guikit.Utf8.Byte_Offset_For_Display_Column ("abc", 2) = 2, "ASCII columns are bytes");
      Assert (Guikit.Utf8.Byte_Offset_For_Display_Column ("abc", 9) = 3, "a column past the end is the end");
      Assert (Guikit.Utf8.Byte_Offset_For_Display_Column ("a" & Wide & "b", 2) = 1,
              "a column inside a wide character stays before it");
      Assert (Guikit.Utf8.Byte_Offset_For_Display_Column ("a" & Wide & "b", 3) = 4,
              "the column after a wide character is past its bytes");
      Assert (Guikit.Utf8.Is_Valid ("a" & Wide), "well-formed UTF-8 is valid");
      Assert (not Guikit.Utf8.Is_Valid (Bytes ([16#E0#, 16#80#, 16#80#])), "an overlong encoding is not");
      Assert (not Guikit.Utf8.Is_Valid (Bytes ([16#C3#])), "a truncated sequence is not");
   end Test_Column_Offsets_And_Validity;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := new AUnit.Test_Suites.Test_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Utf8_Test_Case));
      return Result;
   end Suite;

end Guikit_Suite.Utf8;
