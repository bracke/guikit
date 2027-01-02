with Ada.Directories;
with Ada.Characters.Handling;
with Ada.Environment_Variables;
with Ada.Strings.Unbounded;
with Ada.Text_IO;
with Interfaces;

with AUnit;
with AUnit.Assertions;
with AUnit.Test_Cases;

with Guikit.Draw;
with Guikit.Fonts;
with Guikit.Text;
with Guikit.Utf8;

--  Glyph atlas tests for Guikit.Text.Build_Glyphs: a frame whose glyphs no
--  longer fit an atlas grown as far as it may comes out as if built on an
--  empty atlas, not with glyphs pointing at places reused partway through.
package body Guikit_Suite.Text is

   use AUnit.Assertions;
   use Guikit.Draw;

   type Text_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding function Name (T : Text_Test_Case) return AUnit.Message_String;
   overriding procedure Register_Tests (T : in out Text_Test_Case);

   procedure Test_Full_Atlas_Rebuilds_Frame (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Oversized_Frame_Drops_Stale_Glyphs (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Two_Sizes (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Font_Discovery (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Monospace_Families (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Text_Families (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Right_To_Left_Glyphs (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Align_End (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Empty_Box_Draws_Nothing (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Marks_Sit_On_Their_Letter (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Joined_Characters (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Letters_Are_Evenly_Spaced (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Joined_Scripts (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Shaped_Arabic_And_Korean (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Rare_Scripts_And_Marks (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Words_Beyond_India (T : in out AUnit.Test_Cases.Test_Case'Class);

   type Text_List is array (Positive range <>) of Ada.Strings.Unbounded.Unbounded_String;

   --  A monospace face each host has, as textrender's own tests look for.
   Font_Candidates : constant array (Positive range <>) of access constant String :=
     [new String'("/usr/share/fonts/truetype/dejavu/DejaVuSansMono.ttf"),
      new String'("/usr/share/fonts/TTF/DejaVuSansMono.ttf"),
      new String'("/usr/share/fonts/dejavu-sans-mono-fonts/DejaVuSansMono.ttf"),
      new String'("/usr/share/fonts/truetype/noto/NotoSansMono-Regular.ttf"),
      new String'("/System/Library/Fonts/Menlo.ttc"),
      new String'("/System/Library/Fonts/Monaco.ttf"),
      new String'("C:\Windows\Fonts\consola.ttf"),
      new String'("C:\Windows\Fonts\cour.ttf")];

   --  The two faces fonts-dejavu-core installs on Debian and Ubuntu, both in
   --  Guikit.Fonts' text fallback chain.
   Dejavu_Faces : constant array (Positive range <>) of access constant String :=
     [new String'("/usr/share/fonts/truetype/dejavu/DejaVuSansMono.ttf"),
      new String'("/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf")];

   function Font_Path return String is
   begin
      for Candidate of Font_Candidates loop
         if Ada.Directories.Exists (Candidate.all) then
            return Candidate.all;
         end if;
      end loop;
      return "";
   end Font_Path;

   --  Whether a test that needs Font_Path may run: True when a font is there.
   --  Without one it says so on the output, so a skip is never mistaken for a
   --  pass -- and where CI installs a font (GUIKIT_TEST_REQUIRE_FONT=1), a
   --  missing one fails instead of skipping.
   function Font_Available (Test : String) return Boolean is
   begin
      if Font_Path /= "" then
         return True;
      end if;
      Ada.Text_IO.Put_Line ("SKIPPED: " & Test & ": no font found at any known location");
      Assert
        (not Ada.Environment_Variables.Exists ("GUIKIT_TEST_REQUIRE_FONT")
           or else Ada.Environment_Variables.Value ("GUIKIT_TEST_REQUIRE_FONT") /= "1",
         Test & ": GUIKIT_TEST_REQUIRE_FONT=1, but no font was found");
      return False;
   end Font_Available;

   function Line (Text : String) return Text_Command_Vectors.Vector is
      Result : Text_Command_Vectors.Vector;
   begin
      Result.Append
        (Text_Command'
           (X      => 0,
            Y      => 0,
            Width  => 100_000,
            Height => 200,
            Text   => Ada.Strings.Unbounded.To_Unbounded_String (Text),
            others => <>));
      return Result;
   end Line;

   --  Glyphs this large fill a 128-column atlas, one per shelf, long before
   --  it reaches the height it may grow to, so a few dozen letters need it
   --  emptied.
   function Start (R : in out Guikit.Text.Renderer) return Boolean is
     (Guikit.Text.Initialize
        (R, Font_Path, Guikit.Text.Font_Path_Vectors.Empty_Vector,
         Pixel_Size => 160, Cell_Width => 100, Cell_Height => 200,
         Atlas_Width => 128, Atlas_Height => 64) = Text_Render_Success);

   --  A frame of two text sizes: each size's glyphs are those its renderer
   --  makes alone, their pictures found in the one joined atlas.
   procedure Test_Two_Sizes (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Empty        : Text_Command_Vectors.Vector;
      Small, Large : Guikit.Text.Renderer;
      Commands     : Text_Command_Vectors.Vector := Line ("abc");
      Zoomed       : Text_Command_Vectors.Vector := Line ("xy");
      Both, Again, Alone, Alone_Large : Text_Render_Result;

      function Load (R : in out Guikit.Text.Renderer; Size : Positive) return Boolean is
        (Guikit.Text.Initialize
           (R, Font_Path, Guikit.Text.Font_Path_Vectors.Empty_Vector,
            Pixel_Size => Size, Cell_Width => Size, Cell_Height => Size * 2,
            Atlas_Width => 128, Atlas_Height => 64) = Text_Render_Success);

      --  Whether One's picture in the joined atlas is Other's in its own.
      function Same_Picture (One, Other : Glyph_Command; Of_Other : Text_Render_Result) return Boolean is
         use type Interfaces.Unsigned_8;
         type Bytes is array (Natural range <>) of Interfaces.Unsigned_8;
         Joined : Bytes (0 .. Both.Atlas_Width * Both.Atlas_Height - 1) with Import, Address => Both.Atlas_Pixels;
         Own    : Bytes (0 .. Of_Other.Atlas_Width * Of_Other.Atlas_Height - 1)
           with Import, Address => Of_Other.Atlas_Pixels;
      begin
         return One.Width = Other.Width and then One.Height = Other.Height
           and then One.Atlas_W = Other.Atlas_W and then One.Atlas_H = Other.Atlas_H
           and then One.Atlas_W > 0
           and then (for all Row in 0 .. One.Atlas_H - 1 =>
                       (for all Column in 0 .. One.Atlas_W - 1 =>
                          Joined ((One.Atlas_Y + Row) * Both.Atlas_Width + One.Atlas_X + Column)
                          = Own ((Other.Atlas_Y + Row) * Of_Other.Atlas_Width + Other.Atlas_X + Column)));
      end Same_Picture;
   begin
      if not Font_Available ("two text sizes") then
         return;
      end if;
      Assert (Load (Small, 16) and then Load (Large, 40), "both sizes load");
      Zoomed (1).Zoomed := True;
      Commands.Append_Vector (Zoomed);
      Both := Guikit.Text.Build_Glyphs (Small, Large, Commands, Empty);
      Alone := Guikit.Text.Build_Glyphs (Small, Line ("abc"), Empty);
      Alone_Large := Guikit.Text.Build_Glyphs (Large, Line ("xy"), Empty);
      Assert (Both.Status = Text_Render_Success and then Natural (Both.Glyphs.Length) = 5, "every letter is drawn");
      for G of Both.Glyphs loop
         Assert (G.Width = Float (G.Atlas_W) and then G.Height = Float (G.Atlas_H),
                 "unscaled glyphs cover exactly their atlas texels");
      end loop;
      Assert (Both.Atlas_Width = Alone.Atlas_Width + Alone_Large.Atlas_Width
              and then Both.Atlas_Bytes = Both.Atlas_Width * Both.Atlas_Height,
              "in one atlas holding both");
      for Index in 1 .. 3 loop
         Assert (Same_Picture (Both.Glyphs (Index), Alone.Glyphs (Index), Alone), "the plain text at its size");
      end loop;
      for Index in 1 .. 2 loop
         Assert (Same_Picture (Both.Glyphs (3 + Index), Alone_Large.Glyphs (Index), Alone_Large),
                 "the zoomed text at its own");
      end loop;
      Assert (Both.Glyphs (4).U0 >= 0.5 and then Both.Glyphs (3).U1 <= 0.5, "each in its half of the atlas");

      Again := Guikit.Text.Build_Glyphs (Small, Large, Commands, Empty);
      Assert (Again.Atlas_Version = Both.Atlas_Version
              and then Guikit.Text.Joined_Version (Large) = Both.Atlas_Version,
              "the same glyphs again need no upload");
      Commands.Append_Vector (Line ("new"));
      Again := Guikit.Text.Build_Glyphs (Small, Large, Commands, Empty);
      Assert (Again.Atlas_Version /= Both.Atlas_Version, "a new glyph makes a new atlas");

      --  Stacking levels: given in commands, answered in glyphs, the zoomed
      --  text of a level staying in it.
      declare
         Overlay : Text_Command_Vectors.Vector := Line ("ab");
         Levels  : Overlay_Level_Vectors.Vector;
      begin
         Overlay.Append_Vector (Zoomed);
         Levels.Append (Overlay_Level'(Rectangles => 7, Icons => 1, Glyphs => 2));
         Overlay.Append_Vector (Line ("menu"));
         Again := Guikit.Text.Build_Glyphs (Small, Large, Empty, Overlay, Levels);
         Assert (Natural (Again.Overlay_Glyphs.Length) = 8 and then Natural (Again.Overlay_Levels.Length) = 1
                 and then Again.Overlay_Levels (1) = (Rectangles => 7, Icons => 1, Glyphs => 4),
                 "the level under the menu ends after both sizes' glyphs");
         Assert (Again.Overlay_Glyphs (4).U0 >= 0.5 and then Again.Overlay_Glyphs (5).U1 <= 0.5,
                 "and the menu's come after them");
         Levels (1).Glyphs := 1;
         Again := Guikit.Text.Build_Glyphs (Small, Empty, Line ("ab"), Levels);
         Assert (Again.Overlay_Levels (1).Glyphs = 2, "one size's level alike");
      end;

      Again := Guikit.Text.Build_Glyphs (Small, Large, Line ("abc"), Empty);
      Assert (Again.Atlas_Version = Guikit.Text.Atlas_Version (Small), "one size alone needs no joining");

      --  A third size, a heading's, beside the two, or with the plain one alone.
      declare
         Third   : Guikit.Text.Renderer;
         Heading : Text_Command_Vectors.Vector := Line ("Hd");
         Alone_Third : Text_Render_Result;
      begin
         Assert (Load (Third, 24), "the third size loads");
         Heading (1).Large := True;
         Commands := Line ("abc");
         Commands.Append_Vector (Zoomed);
         Commands.Append_Vector (Heading);
         Both := Guikit.Text.Build_Glyphs (Small, Large, Third, Commands, Empty);
         Alone_Third := Guikit.Text.Build_Glyphs (Third, Line ("Hd"), Empty);
         Assert (Natural (Both.Glyphs.Length) = 7
                 and then Both.Atlas_Width
                   = Alone.Atlas_Width + Alone_Large.Atlas_Width + Alone_Third.Atlas_Width,
                 "three sizes in one atlas");
         for Index in 1 .. 3 loop
            Assert (Same_Picture (Both.Glyphs (Index), Alone.Glyphs (Index), Alone), "the plain text of three");
         end loop;
         for Index in 1 .. 2 loop
            Assert (Same_Picture (Both.Glyphs (3 + Index), Alone_Large.Glyphs (Index), Alone_Large)
                    and then Same_Picture (Both.Glyphs (5 + Index), Alone_Third.Glyphs (Index), Alone_Third),
                    "the zoomed text and the heading of three");
         end loop;
         Again := Guikit.Text.Build_Glyphs (Small, Large, Third, Commands, Empty);
         Assert (Again.Atlas_Version = Both.Atlas_Version
                 and then Guikit.Text.Joined_Version (Third) = Both.Atlas_Version,
                 "the same three again need no upload");

         --  Bold is the same letter drawn heavier, not another one.
         Commands := Line ("a");
         Commands (1).Bold := True;
         Assert (Guikit.Text.Build_Glyphs (Small, Commands, Empty).Glyphs.Last_Index > 1,
                 "a bold letter is drawn twice, a little apart");
      end;
   end Test_Two_Sizes;

   procedure Test_Full_Atlas_Rebuilds_Frame (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Lower : constant String := "abcdefghijklmnopqrstuvwxyz";
      Upper : constant String := "ABCDEFGHIJKLMNOPQRSTUVWXYZ";
      Empty : Text_Command_Vectors.Vector;
      Used, Fresh : Guikit.Text.Renderer;
      First, Second, Alone : Text_Render_Result;
   begin
      if not Font_Available ("full atlas rebuilds frame") then
         return;
      end if;
      Assert (Start (Used) and then Start (Fresh), "the renderers load the font");

      --  The first frame fills most of the atlas. The second starts with
      --  letters the first packed, then needs more room than is left, so the
      --  atlas is emptied after those first letters were placed.
      First := Guikit.Text.Build_Glyphs (Used, Line (Lower (1 .. 8)), Empty);
      Second := Guikit.Text.Build_Glyphs (Used, Line (Lower (1 .. 3) & Upper (1 .. 14)), Empty);
      Alone := Guikit.Text.Build_Glyphs (Fresh, Line (Lower (1 .. 3) & Upper (1 .. 14)), Empty);
      Assert (First.Status = Text_Render_Success and then Second.Status = Text_Render_Success,
              "both frames build");
      Assert (Natural (Second.Glyphs.Length) = 17 and then Natural (Alone.Glyphs.Length) = 17,
              "every letter has a glyph");

      --  Built again after the emptying, the frame lies in the atlas exactly
      --  as it does when it is the first frame an atlas sees.
      --  Built again after the emptying, every glyph's rectangle holds that
      --  glyph's picture -- the same pixels a fresh atlas holds for it --
      --  and no two of them share room.
      declare
         use type Interfaces.Unsigned_8;
         type Bytes is array (Natural range <>) of Interfaces.Unsigned_8;
         Here : Bytes (0 .. Second.Atlas_Width * Second.Atlas_Height - 1)
           with Import, Address => Second.Atlas_Pixels;
         There : Bytes (0 .. Alone.Atlas_Width * Alone.Atlas_Height - 1)
           with Import, Address => Alone.Atlas_Pixels;
      begin
         for Index in Second.Glyphs.First_Index .. Second.Glyphs.Last_Index loop
            declare
               Got  : constant Glyph_Command := Second.Glyphs (Index);
               Want : constant Glyph_Command := Alone.Glyphs (Index);
               Same : Boolean := Got.Atlas_W = Want.Atlas_W and then Got.Atlas_H = Want.Atlas_H;
            begin
               Assert (Got.Atlas_X + Got.Atlas_W <= Second.Atlas_Width
                       and then Got.Atlas_Y + Got.Atlas_H <= Second.Atlas_Height,
                       "glyph" & Index'Image & " lies inside the atlas");
               for Row in 0 .. Got.Atlas_H - 1 loop
                  exit when not Same;
                  for Column in 0 .. Got.Atlas_W - 1 loop
                     if Here ((Got.Atlas_Y + Row) * Second.Atlas_Width + Got.Atlas_X + Column)
                       /= There ((Want.Atlas_Y + Row) * Alone.Atlas_Width + Want.Atlas_X + Column)
                     then
                        Same := False;
                        exit;
                     end if;
                  end loop;
               end loop;
               Assert (Same, "glyph" & Index'Image & " is drawn from its own picture");
               for Other in Index + 1 .. Second.Glyphs.Last_Index loop
                  declare
                     O : constant Glyph_Command := Second.Glyphs (Other);
                  begin
                     Assert (O.Atlas_X >= Got.Atlas_X + Got.Atlas_W
                             or else Got.Atlas_X >= O.Atlas_X + O.Atlas_W
                             or else O.Atlas_Y >= Got.Atlas_Y + Got.Atlas_H
                             or else Got.Atlas_Y >= O.Atlas_Y + O.Atlas_H,
                             "glyphs" & Index'Image & " and" & Other'Image & " do not share room");
                  end;
               end loop;
            end;
         end loop;
      end;
   end Test_Full_Atlas_Rebuilds_Frame;

   --  A frame with more distinct glyphs than the whole atlas holds empties it
   --  again while it is being built the second time. The glyphs placed before
   --  that last emptying index cells now holding other glyphs; they used to
   --  come back anyway, under a success status, and drew the wrong letters.
   --  They are left out: what is drawn is the tail of the frame, each glyph
   --  from its own picture and no two sharing room.
   procedure Test_Oversized_Frame_Drops_Stale_Glyphs (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Text  : constant String := "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ";
      Empty : Text_Command_Vectors.Vector;
      Big, Ref : Guikit.Text.Renderer;
      Frame : Text_Render_Result;
   begin
      if not Font_Available ("oversized frame drops stale glyphs") then
         return;
      end if;
      Assert (Start (Big) and then Start (Ref), "the renderers load the font");

      Frame := Guikit.Text.Build_Glyphs (Big, Line (Text), Empty);
      Assert (Frame.Status = Text_Render_Success, "the frame builds");
      Assert (not Frame.Glyphs.Is_Empty, "the glyphs placed after the last emptying are kept");
      Assert (Natural (Frame.Glyphs.Length) < Text'Length,
              "the frame needs more than the atlas holds, so some glyphs are left out (kept"
              & Natural'Image (Natural (Frame.Glyphs.Length)) & ")");

      declare
         use type Interfaces.Unsigned_8;
         type Bytes is array (Natural range <>) of Interfaces.Unsigned_8;
         Here : Bytes (0 .. Frame.Atlas_Width * Frame.Atlas_Height - 1)
           with Import, Address => Frame.Atlas_Pixels;
         Kept  : constant Natural := Natural (Frame.Glyphs.Length);
         Skip  : constant Natural := Text'Length - Kept;
      begin
         for Index in Frame.Glyphs.First_Index .. Frame.Glyphs.Last_Index loop
            declare
               Got      : constant Glyph_Command := Frame.Glyphs (Index);
               Position : constant Natural := Index - Frame.Glyphs.First_Index;
               Letter   : constant Character := Text (Text'First + Skip + Position);
            begin
               Assert (Got.Codepoint = Character'Pos (Letter),
                       "kept glyph" & Index'Image & " is " & Letter & ", the frame's tail in order");
               Assert (Got.Atlas_X + Got.Atlas_W <= Frame.Atlas_Width
                       and then Got.Atlas_Y + Got.Atlas_H <= Frame.Atlas_Height,
                       "glyph" & Index'Image & " lies inside the atlas");

               --  The same letter alone, on an atlas of its own.
               declare
                  Alone : constant Text_Render_Result :=
                    Guikit.Text.Build_Glyphs (Ref, Line ([1 => Letter]), Empty);
                  There : Bytes (0 .. Alone.Atlas_Width * Alone.Atlas_Height - 1)
                    with Import, Address => Alone.Atlas_Pixels;
                  Want  : constant Glyph_Command := Alone.Glyphs.First_Element;
                  Same  : Boolean := Got.Atlas_W = Want.Atlas_W and then Got.Atlas_H = Want.Atlas_H;
               begin
                  for Row in 0 .. Got.Atlas_H - 1 loop
                     exit when not Same;
                     for Column in 0 .. Got.Atlas_W - 1 loop
                        if Here ((Got.Atlas_Y + Row) * Frame.Atlas_Width + Got.Atlas_X + Column)
                          /= There ((Want.Atlas_Y + Row) * Alone.Atlas_Width + Want.Atlas_X + Column)
                        then
                           Same := False;
                           exit;
                        end if;
                     end loop;
                  end loop;
                  Assert (Same, "glyph" & Index'Image & " (" & Letter & ") is drawn from its own picture");
               end;

               for Other in Index + 1 .. Frame.Glyphs.Last_Index loop
                  declare
                     O : constant Glyph_Command := Frame.Glyphs (Other);
                  begin
                     Assert (O.Atlas_X >= Got.Atlas_X + Got.Atlas_W
                             or else Got.Atlas_X >= O.Atlas_X + O.Atlas_W
                             or else O.Atlas_Y >= Got.Atlas_Y + Got.Atlas_H
                             or else Got.Atlas_Y >= O.Atlas_Y + O.Atlas_H,
                             "glyphs" & Index'Image & " and" & Other'Image & " do not share room");
                  end;
               end loop;
            end;
         end loop;
      end;
   end Test_Oversized_Frame_Drops_Stale_Glyphs;

   --  Faces with Hebrew letters and the Arabic presentation forms.
   Right_To_Left_Faces : constant array (Positive range <>) of access constant String :=
     [new String'("/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf"),
      new String'("/usr/share/fonts/TTF/DejaVuSans.ttf"),
      new String'("/System/Library/Fonts/Supplemental/Arial.ttf"),
      new String'("C:\Windows\Fonts\arial.ttf")];

   --  Monospace faces without the Arabic presentation forms.
   Latin_Only_Faces : constant array (Positive range <>) of access constant String :=
     [new String'("/usr/share/fonts/truetype/noto/NotoSansMono-Regular.ttf"),
      new String'("/usr/share/fonts/truetype/liberation/LiberationMono-Regular.ttf"),
      new String'("/usr/share/fonts/truetype/liberation2/LiberationMono-Regular.ttf"),
      new String'("/System/Library/Fonts/Monaco.ttf"),
      new String'("C:\Windows\Fonts\consola.ttf")];

   procedure Test_Align_End (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      R     : Guikit.Text.Renderer;
      Empty : Text_Command_Vectors.Vector;

      --  Where the first glyph of "ab" in a box ten cells wide lands.
      function First_X (Align_End : Boolean) return Float is
         Commands : Text_Command_Vectors.Vector;
      begin
         Commands.Append
           (Text_Command'
              (X => 0, Y => 0, Width => 1_000, Height => 200,
               Text => Ada.Strings.Unbounded.To_Unbounded_String ("ab"), Align_End => Align_End, others => <>));
         declare
            Frame : constant Text_Render_Result := Guikit.Text.Build_Glyphs (R, Commands, Empty);
         begin
            Assert (Natural (Frame.Glyphs.Length) = 2, "both letters are drawn");
            return Frame.Glyphs.First_Element.X;
         end;
      end First_X;
   begin
      if not Font_Available ("align end") then
         return;
      end if;
      Assert (Start (R), "the renderer loads the font");
      Assert (First_X (Align_End => False) < 100.0, "by default the text starts at the box's left");
      Assert (First_X (Align_End => True) in 800.0 .. 900.0, "aligned to the end, it fills the last two cells");

      --  Four two-cell characters in five cells: two fit, and the box is as
      --  wide as they are, so they stand against the end with no gap.
      declare
         Commands : Text_Command_Vectors.Vector;
      begin
         Commands.Append
           (Text_Command'
              (X => 0, Y => 0, Width => 500, Height => 200,
               Text => Ada.Strings.Unbounded.To_Unbounded_String
                 (Guikit.Utf8.Encode (16#6F22#) & Guikit.Utf8.Encode (16#5B57#)
                  & Guikit.Utf8.Encode (16#6F22#) & Guikit.Utf8.Encode (16#5B57#)),
               Align_End => True, others => <>));
         declare
            Frame : constant Text_Render_Result := Guikit.Text.Build_Glyphs (R, Commands, Empty);
         begin
            Assert (Natural (Frame.Glyphs.Length) = 2, "the two characters that fit are drawn");
            Assert
              (Frame.Glyphs.First_Element.X >= 100.0,
               "they start one cell in, not at the box's start:" & Frame.Glyphs.First_Element.X'Image);
         end;
      end;
   end Test_Align_End;

   --  A box mirrored wholly past the frame keeps no width: neither its text
   --  nor a zero-width mark leading it may be drawn, fitted to the box or
   --  not -- fitted, it used to land at the frame's left edge.
   procedure Test_Empty_Box_Draws_Nothing (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      R        : Guikit.Text.Renderer;
      Empty    : Text_Command_Vectors.Vector;
      Commands : Text_Command_Vectors.Vector;
      Marked   : constant String := Guikit.Utf8.Encode (16#0301#) & "a";
   begin
      if not Font_Available ("empty box draws nothing") then
         return;
      end if;
      Assert (Start (R), "the renderer loads the font");
      for Fitted in Boolean loop
         Commands.Append
           (Text_Command'
              (X => 0, Y => 0, Width => 0, Height => 200, Scale_To_Box => Fitted,
               Text => Ada.Strings.Unbounded.To_Unbounded_String (Marked), others => <>));
      end loop;
      Assert
        (Natural (Guikit.Text.Build_Glyphs (R, Commands, Empty).Glyphs.Length) = 0,
         "no glyph is drawn for a box with no width");
   end Test_Empty_Box_Draws_Nothing;

   --  A name stored decomposed, as macOS writes it, is drawn with each accent
   --  on its own letter: over its middle, in every face there is, not over
   --  the letter before it.
   procedure Test_Marks_Sit_On_Their_Letter (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Ring  : constant String := Guikit.Utf8.Encode (16#030A#);
      Acute : constant String := Guikit.Utf8.Encode (16#0301#);
      Empty : Text_Command_Vectors.Vector;

      function Middle (Glyph : Glyph_Command) return Float is (Glyph.X + Glyph.Width / 2.0);

      procedure Check (Face : String) is
         R : Guikit.Text.Renderer;
      begin
         Assert
           (Guikit.Text.Initialize
              (R, Face, Guikit.Text.Font_Path_Vectors.Empty_Vector,
               Pixel_Size => 64, Cell_Width => 40, Cell_Height => 90) = Text_Render_Success,
            "the renderer loads " & Face);
         for Marked of Text_List'
           [Ada.Strings.Unbounded.To_Unbounded_String ("na" & Ring),
            Ada.Strings.Unbounded.To_Unbounded_String ("ne" & Acute),
            Ada.Strings.Unbounded.To_Unbounded_String ("nA" & Ring)]
         loop
            declare
               Glyphs : constant Glyph_Command_Vectors.Vector :=
                 Guikit.Text.Build_Glyphs (R, Line (Ada.Strings.Unbounded.To_String (Marked)), Empty).Glyphs;
            begin
               --  A face without the mark draws the letters alone.
               if Natural (Glyphs.Length) = 3 then
                  Assert
                    (abs (Middle (Glyphs (3)) - Middle (Glyphs (2))) < 12.0,
                     "the accent is over its letter in " & Face & ":" & Middle (Glyphs (3))'Image & " against"
                     & Middle (Glyphs (2))'Image);
               end if;
            end;
         end loop;
      end Check;
   begin
      if not Font_Available ("marks sit on their letter") then
         return;
      end if;
      for Candidate of Font_Candidates loop
         if Ada.Directories.Exists (Candidate.all) then
            Check (Candidate.all);
         end if;
      end loop;
   end Test_Marks_Sit_On_Their_Letter;

   --  What is one character is drawn as one: a soft hyphen as nothing, a
   --  Korean syllable stored as its letters as the composed one, an emoji
   --  sequence as its one picture or its first emoji.
   type Codepoint_List is array (Positive range <>) of Natural;

   procedure Test_Joined_Characters (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      R     : Guikit.Text.Renderer;
      Empty : Text_Command_Vectors.Vector;

      function Drawn (Codes : Codepoint_List) return Text_Render_Result is
         Text : Ada.Strings.Unbounded.Unbounded_String;
      begin
         for Code of Codes loop
            Ada.Strings.Unbounded.Append (Text, Guikit.Utf8.Encode (Code));
         end loop;
         return Guikit.Text.Build_Glyphs (R, Line (Ada.Strings.Unbounded.To_String (Text)), Empty);
      end Drawn;

      function Pictures (Codes : Codepoint_List) return Natural is
         Made : constant Text_Render_Result := Drawn (Codes);
      begin
         return Natural (Made.Glyphs.Length) + Natural (Made.Colour_Icons.Length);
      end Pictures;
   begin
      if not Font_Available ("joined characters") then
         return;
      end if;
      Assert
        (Guikit.Text.Initialize
           (R, Font_Path,
            Guikit.Fonts.Fallback_Font_Paths (Font_Path, Guikit.Fonts.Default_Font_Directories),
            Pixel_Size => 32, Cell_Width => 20, Cell_Height => 40) = Text_Render_Success,
         "the renderer loads");
      Assert (Pictures ([Character'Pos ('a'), 16#AD#, Character'Pos ('b')]) = 2, "a soft hyphen is not drawn");
      --  U+2600, a sun: a symbol of one cell unless asked to be a picture.
      for Icon of Drawn ([16#2600#, Character'Pos ('b')]).Colour_Icons loop
         Assert (Icon.Draw_Width <= 20, "a symbol of one cell stays in it:" & Icon.Draw_Width'Image);
      end loop;
      Assert (Pictures ([16#1112#, 16#1161#, 16#11AB#]) = Pictures ([16#D55C#]),
              "a Korean syllable stored as its letters is drawn as one");
      Assert (Pictures ([16#1112#, 16#1161#, 16#11AB#, 16#1100#, 16#116E#, 16#11A8#])
                = Pictures ([16#D55C#, 16#AD6D#]),
              "and so is the one right after it");
      Assert (Pictures ([Character'Pos ('1'), 16#FE0F#, 16#20E3#]) <= 2, "a digit on its key");
      Assert (Pictures ([16#1F44D#, 16#1F3FD#]) = Pictures ([16#1F44D#]), "a skin tone is no picture of its own");
      Assert (Pictures ([16#1F468#, 16#200D#, 16#1F469#, 16#200D#, 16#1F467#]) = Pictures ([16#1F468#]),
              "a family is one picture");
      Assert (Pictures ([16#1F468#, 16#200D#, 16#1F469#, 16#05D0#]) = Pictures ([16#1F468#, 16#05D0#]),
              "beside right-to-left text too");
      Assert (Pictures ([16#1F1E9#, 16#1F1F0#]) <= 2, "a flag is one picture, or its two letters");
   end Test_Joined_Characters;

   --  Hebrew and Thai letters of differing widths each stand in the middle of
   --  their cell: a narrow vav has as much room before it as after it. A
   --  joined lam-alef reaches the letter it is joined to.
   --  A word of a script whose letters join is drawn as its font shapes it:
   --  fewer glyphs than letters, in the cells it was measured to, the same
   --  within right-to-left text, and cut where its box ends.
   procedure Test_Joined_Scripts (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Cell  : constant := 24;
      R     : Guikit.Text.Renderer;
      Empty : Text_Command_Vectors.Vector;

      function Text_Of (Codes : Codepoint_List) return String is
         Result : Ada.Strings.Unbounded.Unbounded_String;
      begin
         for Code of Codes loop
            Ada.Strings.Unbounded.Append (Result, Guikit.Utf8.Encode (Code));
         end loop;
         return Ada.Strings.Unbounded.To_String (Result);
      end Text_Of;

      function Drawn (Text : String; Width : Positive := 100_000) return Glyph_Command_Vectors.Vector is
         Command : Text_Command := Line (Text) (1);
         Lines   : Text_Command_Vectors.Vector;
      begin
         Command.Width := Width;
         Lines.Append (Command);
         return Guikit.Text.Build_Glyphs (R, Lines, Empty).Glyphs;
      end Drawn;

      --  "Hindi": ha, sign i, na, virama, da, sign ii. The sign i is written
      --  before the ha, and the na joins the da without its virama.
      Hindi : constant String := Text_Of ([16#0939#, 16#093F#, 16#0928#, 16#094D#, 16#0926#, 16#0940#]);
      --  "Tamil": ta, ma, sign i, zha, pulli. Its letters are broad.
      Tamil : constant String := Text_Of ([16#0BA4#, 16#0BAE#, 16#0BBF#, 16#0BB4#, 16#0BCD#]);
      --  "Khmer": a coeng joins the mo below the kho.
      Khmer : constant String := Text_Of ([16#1781#, 16#17D2#, 16#1798#, 16#17C2#, 16#179A#]);
      Alef  : constant String := Guikit.Utf8.Encode (16#0627#);

      Noto_Fonts : constant Boolean :=
        Ada.Directories.Exists ("/usr/share/fonts/truetype/noto/NotoSansDevanagari-Regular.ttf");
   begin
      if not Font_Available ("words of joined scripts") then
         return;
      end if;
      Assert
        (Guikit.Text.Initialize
           (R, Font_Path,
            Guikit.Fonts.Fallback_Font_Paths (Font_Path, Guikit.Fonts.Default_Font_Directories),
            Pixel_Size => 40, Cell_Width => Cell, Cell_Height => 56) = Text_Render_Success,
         "the renderer loads");
      if Guikit.Text.Build_Glyphs (R, Line (Hindi & Tamil & Khmer), Empty).Missing_Glyph_Count > 0 then
         Ada.Text_IO.Put_Line ("SKIPPED: words of joined scripts: a font is missing");
         return;
      end if;

      --  Noto Sans has a half na; Windows' Nirmala UI has it and the da as one.
      Assert (Natural (Drawn (Hindi).Length) in 4 .. 5, "the na and its virama are one glyph, got"
              & Drawn (Hindi).Length'Image);
      for Word of Text_List'[Ada.Strings.Unbounded.To_Unbounded_String (Hindi),
                             Ada.Strings.Unbounded.To_Unbounded_String (Tamil),
                             Ada.Strings.Unbounded.To_Unbounded_String (Khmer)]
      loop
         declare
            Content : constant String := Ada.Strings.Unbounded.To_String (Word);
            Room    : constant Float := Float (Guikit.Utf8.Display_Units (Content) * Cell);
            Glyphs  : constant Glyph_Command_Vectors.Vector := Drawn (Content);
            Right   : Float := 0.0;
         begin
            for Glyph of Glyphs loop
               Right := Float'Max (Right, Glyph.X + Glyph.Width);
            end loop;
            Assert (Right <= Room + Float (Cell) / 4.0,
                    "a word of" & Room'Image & " pixels reaches to" & Right'Image);
            --  Cells are counted by the widths of Noto's letters.
            Assert (not Noto_Fonts or else Right > Room - 1.7 * Float (Cell),
                    "a word of" & Room'Image & " pixels ends at" & Right'Image & " already");
            Assert (Natural (Drawn (Content & " " & Alef).Length) = Natural (Glyphs.Length) + 1,
                    "the word is shaped within right-to-left text too");
            Assert (Natural (Drawn (Content, Cell).Length) < Natural (Glyphs.Length),
                    "no more of a word is drawn than its box has room for");
         end;
      end loop;
   end Test_Joined_Scripts;

   --  A word with a letter that has no presentation form -- of Sindhi, Syriac
   --  or N'Ko -- is shaped by a font, whole and in its cells; an Arabic word
   --  whose letters all have one is drawn by those. Urdu's letters are drawn,
   --  and an old Korean syllable is one shape.
   procedure Test_Shaped_Arabic_And_Korean (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Cell  : constant := 24;
      R     : Guikit.Text.Renderer;
      Empty : Text_Command_Vectors.Vector;

      --  Codes drawn; a word a font shaped has its first letter's code point
      --  on every glyph.
      function Drawn (Codes : Codepoint_List; Missing : out Natural) return Glyph_Command_Vectors.Vector is
         Text   : Ada.Strings.Unbounded.Unbounded_String;
         Result : Text_Render_Result;
      begin
         for Code of Codes loop
            Ada.Strings.Unbounded.Append (Text, Guikit.Utf8.Encode (Code));
         end loop;
         Result := Guikit.Text.Build_Glyphs (R, Line (Ada.Strings.Unbounded.To_String (Text)), Empty);
         Missing := Result.Missing_Glyph_Count;
         return Result.Glyphs;
      end Drawn;

      procedure Check (Name : String; Codes : Codepoint_List; Is_Shaped : Boolean; Cells : Positive) is
         Missing : Natural;
         Glyphs  : constant Glyph_Command_Vectors.Vector := Drawn (Codes, Missing);
      begin
         if Missing > 0 then
            Ada.Text_IO.Put_Line ("SKIPPED: " & Name & ": no font has its letters");
            return;
         end if;
         Assert (not Glyphs.Is_Empty, Name & " is drawn");
         Assert ((for all Glyph of Glyphs => Glyph.Codepoint = Codes (Codes'First)) = Is_Shaped,
                 Name & (if Is_Shaped then " is shaped whole" else " is drawn by its forms"));
         for Glyph of Glyphs loop
            Assert (Glyph.X >= -6.0 and then Glyph.X + Glyph.Width <= Float (Cells * Cell) + 6.0,
                    Name & " stays in its cells, not" & Glyph.X'Image & " .." & Float'Image (Glyph.X + Glyph.Width));
         end loop;
      end Check;
   begin
      if not Font_Available ("shaped Arabic and Korean") then
         return;
      end if;
      Assert
        (Guikit.Text.Initialize
           (R, Font_Path,
            Guikit.Fonts.Fallback_Font_Paths (Font_Path, Guikit.Fonts.Default_Font_Directories),
            Pixel_Size => 40, Cell_Width => Cell, Cell_Height => 56) = Text_Render_Success,
         "the renderer loads");
      Check ("the Arabic word", [16#0643#, 16#062A#, 16#0627#, 16#0628#], Is_Shaped => False, Cells => 4);
      Check ("the Sindhi word", [16#06AA#, 16#062A#, 16#0627#, 16#0628#], Is_Shaped => True, Cells => 4);
      Check ("the Syriac word", [16#072B#, 16#0720#, 16#0721#, 16#0710#], Is_Shaped => True, Cells => 4);
      Check ("the N'Ko word", [16#07D2#, 16#07DE#, 16#07CF#], Is_Shaped => True, Cells => 3);
      if Ada.Directories.Exists ("/usr/share/fonts/truetype/noto/NotoSansArabicUI-Regular.ttf") then
         declare
            Missing : Natural;
            Glyphs  : constant Glyph_Command_Vectors.Vector := Drawn ([16#06C1#, 16#06D2#], Missing);
         begin
            Assert (Missing = 0 and then not Glyphs.Is_Empty, "Urdu's heh and yeh are drawn");
         end;
      end if;
      if Ada.Directories.Exists ("/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc") then
         Check ("the old Korean syllable", [16#1112#, 16#119E#, 16#11AB#], Is_Shaped => True, Cells => 2);
      end if;
   end Test_Shaped_Arabic_And_Korean;

   --  A Lao, Thaana or N'Ko mark stands on its letter and takes no cell, and
   --  the letters of a script none of the fallback fonts has are drawn with
   --  the font installed for it, also once a text has been drawn without them.
   procedure Test_Rare_Scripts_And_Marks (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Cell  : constant := 24;
      R     : Guikit.Text.Renderer;
      Empty : Text_Command_Vectors.Vector;

      function Drawn (Codes : Codepoint_List) return Text_Render_Result is
         Text : Ada.Strings.Unbounded.Unbounded_String;
      begin
         for Code of Codes loop
            Ada.Strings.Unbounded.Append (Text, Guikit.Utf8.Encode (Code));
         end loop;
         return Guikit.Text.Build_Glyphs (R, Line (Ada.Strings.Unbounded.To_String (Text)), Empty);
      end Drawn;

      procedure Check_Font (Name, File : String; Code : Natural) is
      begin
         if not Ada.Directories.Exists ("/usr/share/fonts/truetype/noto/" & File & "-Regular.ttf") then
            Ada.Text_IO.Put_Line ("SKIPPED: " & Name & ": its font is not installed");
            return;
         end if;
         declare
            Result : constant Text_Render_Result := Drawn ([Code]);
         begin
            Assert (Result.Missing_Glyph_Count = 0 and then Natural (Result.Glyphs.Length) = 1
                    and then Result.Glyphs.First_Element.Codepoint = Code,
                    Name & " is drawn, not a question mark");
         end;
      end Check_Font;
   begin
      Assert (Guikit.Utf8.Display_Units (Guikit.Utf8.Encode (16#0E99#) & Guikit.Utf8.Encode (16#0EC9#)) = 1,
              "a Lao tone mark takes no cell");
      Assert (Guikit.Utf8.Display_Units (Guikit.Utf8.Encode (16#0E9B#) & Guikit.Utf8.Encode (16#0EB5#)
                                         & Guikit.Utf8.Encode (16#0EC9#)) = 1,
              "nor does one on a vowel sign");
      Assert (Guikit.Utf8.Display_Units (Guikit.Utf8.Encode (16#078B#) & Guikit.Utf8.Encode (16#07A8#)) = 1,
              "a Thaana vowel sign takes no cell");
      Assert (Guikit.Utf8.Display_Units (Guikit.Utf8.Encode (16#07D2#) & Guikit.Utf8.Encode (16#07EB#)) = 1,
              "an N'Ko tone mark takes no cell");
      Assert (Guikit.Utf8.Display_Units (Guikit.Utf8.Encode (16#0EB0#)) = 1, "a Lao vowel that is a letter does");
      if not Font_Available ("rare scripts and marks") then
         return;
      end if;
      Assert
        (Guikit.Text.Initialize
           (R, Font_Path,
            Guikit.Fonts.Fallback_Font_Paths (Font_Path, Guikit.Fonts.Default_Font_Directories),
            Pixel_Size => 40, Cell_Width => Cell, Cell_Height => 56) = Text_Render_Success,
         "the renderer loads");
      declare
         Result : constant Text_Render_Result := Drawn ([16#0E99#, 16#0EC9#]);
      begin
         if Result.Missing_Glyph_Count = 0 then
            Assert (Natural (Result.Glyphs.Length) = 2, "a Lao letter and its mark are drawn");
            declare
               Mark : constant Glyph_Command := Result.Glyphs.Last_Element;
            begin
               Assert (Mark.X >= -6.0 and then Mark.X + Mark.Width <= Float (Cell) + 6.0,
                       "the mark stands over its letter, not at" & Mark.X'Image);
               --  Known of DejaVu's and Noto's Lao; of another host's font the
               --  places are written down, to be judged.
               if Ada.Directories.Exists ("/usr/share/fonts/truetype/dejavu/DejaVuSansMono.ttf") then
                  Assert (Mark.Y < Result.Glyphs.First_Element.Y, "and above it");
               else
                  for Glyph of Result.Glyphs loop
                     Ada.Text_IO.Put_Line
                       ("NOTE: Lao glyph" & Glyph.Codepoint'Image & " at" & Glyph.X'Image & "," & Glyph.Y'Image
                        & " size" & Glyph.Width'Image & " by" & Glyph.Height'Image);
                  end loop;
               end if;
            end;
         end if;
      end;
      Check_Font ("Thaana", "NotoSansThaana", 16#078B#);
      Check_Font ("Meetei Mayek", "NotoSansMeeteiMayek", 16#ABC3#);
      Check_Font ("Ol Chiki", "NotoSansOlChiki", 16#1C65#);
      Check_Font ("a hieroglyph", "NotoSansEgyptianHieroglyphs", 16#13000#);
      Check_Font ("Gothic", "NotoSansGothic", 16#10330#);
   end Test_Rare_Scripts_And_Marks;

   --  A word of Mongolian, of a script of Indonesia, Manipur or northern
   --  Thailand, or of a rarer one that joins or stacks is shaped whole: its letters take the forms they have within a
   --  word and stand in its cells, and a consonant below another takes none.
   procedure Test_Words_Beyond_India (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Cell  : constant := 24;
      R     : Guikit.Text.Renderer;
      Empty : Text_Command_Vectors.Vector;

      procedure Check (Name, Font : String; Codes : Codepoint_List; Shapes : Positive) is
         Word : Ada.Strings.Unbounded.Unbounded_String;
      begin
         if not Ada.Directories.Exists ("/usr/share/fonts/truetype/noto/" & Font & "-Regular.ttf") then
            Ada.Text_IO.Put_Line ("SKIPPED: " & Name & ": its font is not installed");
            return;
         end if;
         for Code of Codes loop
            Ada.Strings.Unbounded.Append (Word, Guikit.Utf8.Encode (Code));
         end loop;
         declare
            Text   : constant String := Ada.Strings.Unbounded.To_String (Word);
            Room   : constant Float := Float (Guikit.Utf8.Display_Units (Text) * Cell);
            Result : constant Text_Render_Result := Guikit.Text.Build_Glyphs (R, Line (Text), Empty);
            Ends   : Float := 0.0;
         begin
            Assert (Result.Missing_Glyph_Count = 0 and then Natural (Result.Glyphs.Length) = Shapes,
                    Name & " is drawn in" & Result.Glyphs.Length'Image & " shapes, not" & Shapes'Image);
            for Glyph of Result.Glyphs loop
               Assert (Glyph.Codepoint = Codes (Codes'First), Name & " is shaped whole");
               Ends := Float'Max (Ends, Glyph.X + Glyph.Width);
            end loop;
            Assert (Ends <= Room + Float (Cell) / 4.0 and then Ends > Room - 1.7 * Float (Cell),
                    Name & " of" & Room'Image & " pixels reaches to" & Ends'Image);
         end;
      end Check;
   begin
      Assert (Guikit.Utf8.Display_Units (Guikit.Utf8.Encode (16#1820#) & Guikit.Utf8.Encode (16#180B#))
                = Guikit.Utf8.Display_Units (Guikit.Utf8.Encode (16#1820#)),
              "a Mongolian variation selector takes no room");
      if not Font_Available ("words beyond India") then
         return;
      end if;
      Assert
        (Guikit.Text.Initialize
           (R, Font_Path,
            Guikit.Fonts.Fallback_Font_Paths (Font_Path, Guikit.Fonts.Default_Font_Directories),
            Pixel_Size => 40, Cell_Width => Cell, Cell_Height => 56) = Text_Render_Success,
         "the renderer loads");
      Check ("Mongolian", "NotoSansMongolian", [16#182E#, 16#1823#, 16#1829#, 16#182D#, 16#1823#, 16#182F#], 6);
      --  "Aksara": the sa stands with the ka before it, whose virama is not seen.
      Check ("Javanese", "NotoSansJavanese", [16#A9B2#, 16#A98F#, 16#A9C0#, 16#A9B1#, 16#A9AB#], 4);
      Check ("Balinese", "NotoSansBalinese", [16#1B05#, 16#1B13#, 16#1B44#, 16#1B31#, 16#1B2D#], 4);
      Check ("Sundanese", "NotoSansSundanese", [16#1B98#, 16#1B9E#], 2);
      Check ("Tai Tham", "NotoSansTaiTham", [16#1A3D#, 16#1A63#, 16#1A48#, 16#1A63#], 4);
      Check ("Meetei Mayek", "NotoSansMeeteiMayek", [16#ABC3#, 16#ABE4#, 16#ABC7#, 16#ABE9#], 4);
      --  Adlam and Hanifi Rohingya join as Arabic does, from right to left.
      Check ("Adlam", "NotoSansAdlam", [16#1E906#, 16#1E935#, 16#1E924#, 16#1E922#, 16#1E92A#], 5);
      Check ("Hanifi Rohingya", "NotoSansHanifiRohingya", [16#10D0C#, 16#10D1F#, 16#10D07#, 16#10D25#], 4);
      Check ("Phags-pa", "NotoSansPhagsPa", [16#A84F#, 16#A861#, 16#A843#], 3);
      --  Vowel signs stored after the letter they are written before.
      Check ("Buginese", "NotoSansBuginese", [16#1A12#, 16#1A1A#, 16#1A08#, 16#1A11#], 4);
      Check ("Cham", "NotoSansCham", [16#AA06#, 16#AA2F#], 2);
      Check ("Lepcha", "NotoSansLepcha", [16#1C1B#, 16#1C29#], 2);
      --  A letter below another, whose virama is not seen.
      Check ("Chakma", "NotoSansChakma", [16#1111F#, 16#11133#, 16#11126#], 2);
      Assert (Guikit.Utf8.Display_Units
                (Guikit.Utf8.Encode (16#11A5C#) & Guikit.Utf8.Encode (16#11A99#) & Guikit.Utf8.Encode (16#11A72#))
                = Guikit.Utf8.Display_Units (Guikit.Utf8.Encode (16#11A5C#)),
              "a Soyombo letter below another takes no room");
      Assert (Guikit.Utf8.Display_Units (Guikit.Utf8.Encode (16#11A86#) & Guikit.Utf8.Encode (16#11A5C#))
                = Guikit.Utf8.Display_Units (Guikit.Utf8.Encode (16#11A5C#)),
              "nor one written on the next");
   end Test_Words_Beyond_India;

   procedure Test_Letters_Are_Evenly_Spaced (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Cell  : constant := 40;
      R     : Guikit.Text.Renderer;
      Empty : Text_Command_Vectors.Vector;
   begin
      if not Font_Available ("letters are evenly spaced") then
         return;
      end if;
      Assert
        (Guikit.Text.Initialize
           (R, Font_Path,
            Guikit.Fonts.Fallback_Font_Paths (Font_Path, Guikit.Fonts.Default_Font_Directories),
            Pixel_Size => 64, Cell_Width => Cell, Cell_Height => 90) = Text_Render_Success,
         "the renderer loads");
      for Letter of Codepoint_List'[16#05D5#, 16#05DD#, 16#05D9#, 16#0E40#, 16#0E01#] loop
         declare
            Glyphs : constant Glyph_Command_Vectors.Vector :=
              Guikit.Text.Build_Glyphs (R, Line (Guikit.Utf8.Encode (Letter)), Empty).Glyphs;
         begin
            --  A host without a Hebrew face draws a question mark.
            if Natural (Glyphs.Length) = 1 and then Glyphs (1).Codepoint = Letter then
               Assert
                 (abs (Glyphs (1).X + Glyphs (1).Width / 2.0 - Float (Cell) / 2.0) < 5.0,
                  "letter" & Letter'Image & " stands at" & Glyphs (1).X'Image & " of" & Cell'Image);
            end if;
         end;
      end loop;

      --  Seen, lam, alef: the ligature in the left cell, the join's stroke
      --  in the middle one, seen in the right one.
      if Guikit.Text.Can_Draw_Form (16#FEFC#) then
         declare
            Glyphs : constant Glyph_Command_Vectors.Vector :=
              Guikit.Text.Build_Glyphs
                (R, Line (Guikit.Utf8.Encode (16#0633#) & Guikit.Utf8.Encode (16#0644#)
                          & Guikit.Utf8.Encode (16#0627#)), Empty).Glyphs;
            Strokes : Natural := 0;
         begin
            for Glyph of Glyphs loop
               if Glyph.Codepoint = 16#0640# then
                  Strokes := Strokes + 1;
                  Assert (Glyph.X in Float (Cell) - 6.0 .. Float (Cell) + 6.0,
                          "the join is in the middle cell, at" & Glyph.X'Image);
               end if;
            end loop;
            Assert (Strokes = 1, "a joined lam-alef has its join drawn on:" & Strokes'Image);
         end;
      end if;
   end Test_Letters_Are_Evenly_Spaced;

   procedure Test_Right_To_Left_Glyphs (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Face  : access constant String := null;
      R     : Guikit.Text.Renderer;
      Empty : Text_Command_Vectors.Vector;

      type Codes is array (Positive range <>) of Natural;

      function Utf8 (Values : Codes) return String is
        (if Values'Length = 0 then ""
         else Guikit.Utf8.Encode (Values (Values'First)) & Utf8 (Values (Values'First + 1 .. Values'Last)));

      --  The glyphs Build_Glyphs places for Values in a box Columns cells wide,
      --  left to right.
      function Drawn (Values : Codes; Columns : Positive; Cut : Natural := Auto_Cut) return Codes is
         Commands : Text_Command_Vectors.Vector;
      begin
         Commands.Append
           (Text_Command'
              (X => 0, Y => 0, Width => Columns * 100, Height => 200,
               Text => Ada.Strings.Unbounded.To_Unbounded_String (Utf8 (Values)), Cut_Columns => Cut,
               others => <>));
         declare
            Frame  : constant Text_Render_Result := Guikit.Text.Build_Glyphs (R, Commands, Empty);
            Result : Codes (1 .. Natural (Frame.Glyphs.Length));
            Next   : Natural := 0;
         begin
            for Index in Frame.Glyphs.First_Index .. Frame.Glyphs.Last_Index loop
               Next := Next + 1;
               Result (Next) := Frame.Glyphs (Index).Codepoint;
               if Index > Frame.Glyphs.First_Index then
                  Assert (Frame.Glyphs (Index).X > Frame.Glyphs (Index - 1).X, "glyphs are placed left to right");
               end if;
            end loop;
            return Result;
         end;
      end Drawn;

      Alef : constant := 16#05D0#;
      Bet  : constant := 16#05D1#;
      Gimel : constant := 16#05D2#;
      Beh  : constant := 16#0628#;
   begin
      for Candidate of Right_To_Left_Faces loop
         if Ada.Directories.Exists (Candidate.all) then
            Face := Candidate;
            exit;
         end if;
      end loop;
      if Face = null then
         Ada.Text_IO.Put_Line ("SKIPPED: right-to-left glyphs: no face with Hebrew and Arabic forms found");
         return;
      end if;
      Assert
        (Guikit.Text.Initialize
           (R, Face.all, Guikit.Text.Font_Path_Vectors.Empty_Vector,
            Pixel_Size => 16, Cell_Width => 100, Cell_Height => 200) = Text_Render_Success,
         "the renderer loads " & Face.all);

      Assert (Drawn ([Alef, Bet, Gimel], 10) = Codes'[Gimel, Bet, Alef], "Hebrew is drawn right to left");
      Assert
        (Drawn ([Beh, Beh, Beh], 10) = Codes'[16#FE90#, 16#FE92#, 16#FE91#],
         "Arabic letters are drawn joined: final, medial, initial");
      Assert
        (Guikit.Text.Can_Draw_Form (16#FE90#) and then Guikit.Text.Can_Draw_Form (Character'Pos ('a')),
         "the loaded fonts' presentation forms are recorded for the carets");
      Assert
        (Drawn ([Alef, Bet, Gimel], 2) = Codes'[Bet, Alef],
         "a right-to-left text too long for its box keeps its start, on the right");
      Assert
        (Drawn ([Character'Pos ('a'), Character'Pos ('b'), Character'Pos ('c')], 2)
           = Codes'[Character'Pos ('a'), Character'Pos ('b')],
         "a left-to-right text keeps its start, on the left");
      --  A text field scrolled to its caret names the cut: "a" then
      --  alef, bet, gimel draws "a" gimel bet alef; one cell cut off the
      --  left leaves gimel and bet in two cells.
      Assert
        (Drawn ([Character'Pos ('a'), Alef, Bet, Gimel], 2, Cut => 1) = Codes'[Gimel, Bet],
         "a left-to-right paragraph drawn with a cut loses that many cells on the left");
      Assert
        (Drawn ([Alef, Bet, Gimel], 2, Cut => 0) = Codes'[Gimel, Bet],
         "a right-to-left one drawn with no cut shows its left end");

      --  The joined forms come from whichever font in the chain has them: a
      --  monospace primary without Arabic still draws Arabic joined. Which
      --  primary lacks the forms is checked, not assumed: alone, it does not
      --  draw them (it draws '?' for letters it has no glyph for).
      for Latin of Latin_Only_Faces loop
         if Ada.Directories.Exists (Latin.all) then
            Assert
              (Guikit.Text.Initialize
                 (R, Latin.all, Guikit.Text.Font_Path_Vectors.Empty_Vector,
                  Pixel_Size => 16, Cell_Width => 100, Cell_Height => 200) = Text_Render_Success,
               "the renderer loads " & Latin.all);
            if Drawn ([Beh, Beh, Beh], 10) /= Codes'[16#FE90#, 16#FE92#, 16#FE91#] then
               Assert
                 (not Guikit.Text.Can_Draw_Form (16#FE90#),
                  "the carets are told the forms " & Latin.all & " does not draw, as drawing is");
               declare
                  Chain : Guikit.Text.Font_Path_Vectors.Vector;
               begin
                  Chain.Append (Face.all);
                  Assert
                    (Guikit.Text.Initialize
                       (R, Latin.all, Chain, Pixel_Size => 16, Cell_Width => 100, Cell_Height => 200)
                     = Text_Render_Success,
                     "the renderer loads " & Latin.all & " with " & Face.all & " behind it");
                  Assert
                    (Drawn ([Beh, Beh, Beh], 10) = Codes'[16#FE90#, 16#FE92#, 16#FE91#],
                     "Arabic is drawn joined from a fallback face behind " & Latin.all);
                  Assert (Guikit.Text.Can_Draw_Form (16#FE90#), "and the carets are told so");
               end;
               exit;
            end if;
         end if;
      end loop;
   end Test_Right_To_Left_Glyphs;

   overriding function Name (T : Text_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("guikit text glyph atlas");
   end Name;

   overriding procedure Register_Tests (T : in out Text_Test_Case) is
   begin
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Two_Sizes'Access,
         "text of two sizes is drawn from one joined atlas");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Full_Atlas_Rebuilds_Frame'Access,
         "a frame that fills the atlas partway through is built again on the emptied atlas");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Oversized_Frame_Drops_Stale_Glyphs'Access,
         "a frame bigger than the whole atlas leaves out the glyphs whose cells were reused");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Font_Discovery'Access,
         "font discovery finds a loadable primary and a fallback chain without it or duplicates");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Monospace_Families'Access,
         "the monospace families are listed once each, by name, with a loadable regular face");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Text_Families'Access,
         "the text families are listed once each, by name, with a loadable regular face and their bold");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Right_To_Left_Glyphs'Access,
         "Hebrew is drawn right to left and Arabic joined, and a long one keeps its start");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Align_End'Access, "text aligned to its box's end stands against the right edge");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Empty_Box_Draws_Nothing'Access,
         "text in a box with no width draws nothing, not even a leading mark");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Marks_Sit_On_Their_Letter'Access, "an accent stored on its own is drawn on its letter");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Joined_Characters'Access, "code points that are one character are drawn as one");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Letters_Are_Evenly_Spaced'Access, "letters of differing widths are evenly spaced");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Joined_Scripts'Access, "a word of a joined script is drawn as one, in its cells");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Shaped_Arabic_And_Korean'Access,
         "Arabic letters without a presentation form and old Korean syllables are shaped by a font");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Rare_Scripts_And_Marks'Access,
         "marks take no cell, and a rare script's font is opened when its letters are drawn");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Words_Beyond_India'Access, "words of Mongolian and Indonesia's scripts are shaped whole");
   end Register_Tests;

   procedure Test_Monospace_Families (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      use Ada.Strings.Unbounded;
      Families : constant Guikit.Fonts.Font_Family_Vectors.Vector := Guikit.Fonts.Monospace_Families;
      Mono     : constant String := Dejavu_Faces (Dejavu_Faces'First).all;
      Sans     : constant String := Dejavu_Faces (Dejavu_Faces'Last).all;
   begin
      for Index in Families.First_Index .. Families.Last_Index loop
         Assert (Guikit.Fonts.Is_Loadable_Font (To_String (Families (Index).Path)),
                 To_String (Families (Index).Name) & " is listed with a face that loads");
         for Other in Index + 1 .. Families.Last_Index loop
            Assert (Families (Index).Name /= Families (Other).Name, "each family is listed once");
         end loop;
      end loop;
      --  Where CI installs DejaVu: Sans Mono is listed with its regular face,
      --  DejaVu Sans (proportional) is not.
      if Ada.Directories.Exists (Mono) then
         Assert ((for some Family of Families => To_String (Family.Name) = "DejaVu Sans Mono"
                    and then To_String (Family.Path) = Mono),
                 "DejaVu Sans Mono is listed with " & Mono);
      end if;
      if Ada.Directories.Exists (Sans) then
         Assert ((for all Family of Families => To_String (Family.Name) /= "DejaVu Sans"),
                 "a proportional family is not listed");
      end if;
   end Test_Monospace_Families;

   procedure Test_Text_Families (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      use Ada.Strings.Unbounded;
      Families : constant Guikit.Fonts.Text_Family_Vectors.Vector := Guikit.Fonts.Text_Families;
      Mono     : constant String := Dejavu_Faces (Dejavu_Faces'First).all;
      Sans     : constant String := Dejavu_Faces (Dejavu_Faces'Last).all;
      Bold     : constant String := "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf";
   begin
      for Index in Families.First_Index .. Families.Last_Index loop
         Assert (Guikit.Fonts.Is_Loadable_Font (To_String (Families (Index).Regular)),
                 To_String (Families (Index).Name) & " is listed with a face that loads");
         if Index > Families.First_Index then
            Assert (Ada.Characters.Handling.To_Lower (To_String (Families (Index - 1).Name))
                      <= Ada.Characters.Handling.To_Lower (To_String (Families (Index).Name)),
                    "families are listed by name");
         end if;
         for Other in Index + 1 .. Families.Last_Index loop
            Assert (Families (Index).Name /= Families (Other).Name, "each family is listed once");
         end loop;
      end loop;
      --  Where CI installs DejaVu: both its proportional and monospaced
      --  families are listed, Sans with its regular face (and its bold when
      --  that is installed too).
      if Ada.Directories.Exists (Sans) then
         Assert ((for some Family of Families => To_String (Family.Name) = "DejaVu Sans"
                    and then To_String (Family.Regular) = Sans
                    and then (not Ada.Directories.Exists (Bold) or else To_String (Family.Bold) = Bold)),
                 "DejaVu Sans is listed with " & Sans);
      end if;
      if Ada.Directories.Exists (Mono) then
         Assert ((for some Family of Families => To_String (Family.Name) = "DejaVu Sans Mono"),
                 "a monospaced family is listed too");
      end if;
   end Test_Text_Families;

   procedure Test_Font_Discovery (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      if not Font_Available ("font discovery") then
         return;
      end if;

      declare
         Folders   : constant Guikit.Fonts.Path_List := Guikit.Fonts.Default_Font_Directories;
         Primary   : constant String := Guikit.Fonts.Default_Font_Path (Folders);
         Fallbacks : constant Guikit.Fonts.Path_List := Guikit.Fonts.Fallback_Font_Paths (Primary, Folders);
         Overridden : constant String := Guikit.Fonts.Default_Font_Path (Folders, Override => Font_Path);
      begin
         Assert (Primary /= "", "a primary font is found where the tests find one");
         Assert (Guikit.Fonts.Is_Loadable_Font (Primary), "the primary font loads");
         Assert (Guikit.Fonts.Default_Font_Path (Folders) = Primary, "the answer is stable");
         Assert (Overridden = Font_Path or else not Guikit.Fonts.Is_Loadable_Font (Font_Path),
                 "a loadable override is the primary");
         Assert (not Guikit.Fonts.Is_Loadable_Font (Font_Path & ".missing"), "a missing file is not loadable");
         for Index in Fallbacks.First_Index .. Fallbacks.Last_Index loop
            Assert (Fallbacks (Index) /= Primary, "the chain leaves the primary out");
            for Other in Index + 1 .. Fallbacks.Last_Index loop
               Assert (Fallbacks (Index) /= Fallbacks (Other), "the chain lists each font once");
            end loop;
         end loop;

         --  Linux CI installs fonts-dejavu-core, which brings both DejaVu Sans
         --  Mono and DejaVu Sans; both are text fallbacks, and at most one of
         --  them can be the primary, so wherever they are the chain is never
         --  empty and holds each that is not the primary. (No second family is
         --  guaranteed elsewhere, so elsewhere only the properties above hold.)
         --  An installed Indic face joins the chain, for the scripts no face before it maps.
         if Ada.Directories.Exists ("/usr/share/fonts/truetype/noto/NotoSansDevanagari-Regular.ttf") then
            Assert (Fallbacks.Contains ("/usr/share/fonts/truetype/noto/NotoSansDevanagari-Regular.ttf"),
                    "the chain holds Noto Sans Devanagari");
         end if;
         if Ada.Directories.Exists ("/usr/share/fonts/truetype/noto/NotoSansKhmer-Regular.ttf") then
            Assert (Fallbacks.Contains ("/usr/share/fonts/truetype/noto/NotoSansKhmer-Regular.ttf"),
                    "the chain holds Noto Sans Khmer");
         end if;
         for Face of Dejavu_Faces loop
            if Ada.Directories.Exists (Face.all) and then Face.all /= Primary then
               Assert (Fallbacks.Contains (Face.all), "the chain holds " & Face.all);
            end if;
         end loop;
         if (for all Face of Dejavu_Faces => Ada.Directories.Exists (Face.all)) then
            Assert (not Fallbacks.Is_Empty, "with both DejaVu faces installed there is a fallback");
         end if;
      end;
   end Test_Font_Discovery;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := new AUnit.Test_Suites.Test_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Text_Test_Case));
      return Result;
   end Suite;

end Guikit_Suite.Text;
