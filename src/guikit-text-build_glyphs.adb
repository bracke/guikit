separate (Guikit.Text)
function Build_Glyphs
  (R        : in out Renderer;
   Commands : Guikit.Draw.Text_Command_Vectors.Vector;
   Overlay  : Guikit.Draw.Text_Command_Vectors.Vector;
   Levels   : Guikit.Draw.Overlay_Level_Vectors.Vector := Guikit.Draw.Overlay_Level_Vectors.Empty_Vector)
   return Guikit.Draw.Text_Render_Result
is
   use Ada.Strings.Unbounded;
   use Guikit.Draw;
   use type Joined_Scripts.Script;
   function Sat_Add (Left, Right : Natural) return Natural
     renames Guikit.Layout.Saturating_Add;
   function Sat_Mul (Value, Factor : Natural) return Natural
     renames Guikit.Layout.Saturating_Multiply;

   Result : Text_Render_Result;

   --  Spans both layers: an overlay emoji shares the main layer's tile.
   Carried : Text_Vectors.Vector;

   --  The atlas generation the glyphs appended so far were placed in, and
   --  how many of each layer's glyphs were appended before the atlas was
   --  last emptied: those index cells that may since have been reused.
   Placed_Generation : Natural := 0;
   Stale_Glyphs      : Ada.Containers.Count_Type := 0;
   Stale_Overlay     : Ada.Containers.Count_Type := 0;

   --  What a mark attaches to: the character drawn before it, the mark
   --  drawn on that before it, and where that mark went relative to the
   --  character. No_Glyph where there is none. Shift is how far into its cell
   --  the character was moved.
   No_Glyph : constant Integer := -1;
   type Attachment is record
      Base    : Integer := No_Glyph;
      Advance : Float := 0.0;
      Shift   : Float := 0.0;
      Mark    : Integer := No_Glyph;
      Mark_X  : Float := 0.0;
      Mark_Y  : Float := 0.0;
   end record;
   Attached : Attachment;

   --  Called once a glyph's metrics are in hand and before it is appended:
   --  if fetching them emptied the atlas, every glyph already appended, in
   --  either layer, is stale, and this one -- packed after the emptying --
   --  is not.
   procedure Note_Atlas_Generation is
      Now : constant Natural := Textrender.Atlas_Generation (R.Backend);
   begin
      if Now /= Placed_Generation then
         Placed_Generation := Now;
         Stale_Glyphs := Result.Glyphs.Length;
         Stale_Overlay := Result.Overlay_Glyphs.Length;
      end if;
   end Note_Atlas_Generation;

   function Pixel_Snapped (Value : Float) return Float is
   begin
      if Value <= 0.0 then
         return 0.0;
      elsif Value >= Float (Integer'Last - 1) then
         return Float (Integer'Last - 1);
      else
         --  Ada already rounds ties away from zero. Adding half a pixel
         --  here stretched even integral atlas rectangles by a pixel.
         return Float'Rounding (Value);
      end if;
   end Pixel_Snapped;

   --  Whether the picture of this identity has already been handed over.
   --
   --  Icons naming the same identity share one tile, and the backend
   --  rasterizes it from the first of them, so every copy after that was
   --  allocated, filled and never read. Twenty of one emoji on a line came
   --  to thirty thousand bytes of which fifteen hundred were used.
   function Already_Carried (Id : Unbounded_String) return Boolean is
   begin
      for Seen of Carried loop
         if Seen = Id then
            return True;
         end if;
      end loop;

      return False;
   end Already_Carried;

   --  A codepoint, or several joined, the font holds as a picture leaves as
   --  an icon rather than a glyph quad, reduced where it is wider than Units
   --  cells. The quads read the alpha atlas, and a coverage value has nowhere
   --  to keep a colour; the icon pass already draws arbitrary RGBA, so the
   --  picture goes there instead.
   --
   --  False when there is no decoder installed, no picture for this
   --  sequence, or it decodes to nothing -- in which case the caller
   --  carries on and looks for an outline as it always did.
   function Emit_Colour_Glyph
     (Codes    : Textrender.Codepoint_List;
      Origin_X : Float;
      Cell_Y   : Float;
      Overlay  : Boolean;
      Units    : Positive := 2)
      return Boolean is separate;

   --  Where Mark, of these metrics, goes relative to the origin of the
   --  character before it, Y downwards, noted in Attached for a mark on top
   --  of it: where the font attaches it to the mark or character before it,
   --  or, where the font says nothing, at the character's origin -- its end
   --  for a mark drawn back over what precedes it.
   procedure Attach_Mark (Mark : Textrender.Codepoint; Metrics : Textrender.Glyph_Metric) is separate;

   --  Open the font of a rare script (Guikit.Rare_Scripts) as the first of its
   --  letters is met, before any font is asked for it: what a font lacks is
   --  remembered. Nothing for a codepoint of any other script.
   procedure Seek_Rare_Font (Codepoint : Natural) is
      use type Guikit.Rare_Scripts.Block_Number;
      Block : constant Guikit.Rare_Scripts.Block_Number := Guikit.Rare_Scripts.Block_Of (Codepoint);
   begin
      if Block = Guikit.Rare_Scripts.No_Block or else R.Rare_Sought (Block) then
         return;
      end if;
      R.Rare_Sought (Block) := True;
      if not Textrender.Can_Draw (R.Backend, Textrender.Codepoint (Codepoint)) then
         declare
            Path  : constant String := Guikit.Rare_Scripts.Font_Path (Block);
            Added : constant Boolean :=
              Path /= ""
              and then Textrender.Add_Fallback_Font (R.Backend, Path, Mapped => True) = Textrender.Success;
            --  Without the font the letters are drawn as '?'.
            pragma Unreferenced (Added);
         begin
            null;
         end;
      end if;
   end Seek_Rare_Font;

   --  Draw one code point of Text: its colour picture or outline glyph,
   --  or the '?' standing in for a missing one. Origin_X is the left
   --  edge of its cell -- of the cell before it for a zero-width mark.
   procedure Emit_Codepoint
     (Glyphs            : in out Glyph_Command_Vectors.Vector;
      Overlay           : Boolean;
      Text              : Text_Command;
      Decoded_Codepoint : Natural;
      Unit_Width        : Natural;
      Origin_X          : Float;
      Cell_Y            : Float) is separate;

   --  Whether the font chain can draw a code point: the shaper keeps an
   --  Arabic letter plain rather than pick a form drawn as '?'.
   function Font_Has (Codepoint : Natural) return Boolean is
     (Codepoint <= Natural (Textrender.Codepoint'Last)
      and then Textrender.Can_Draw (R.Backend, Textrender.Codepoint (Codepoint)));

   --  Draw a word as one of the fonts that draw its letters shapes it
   --  (Guikit.Complex_Text), at the font's own spacing in the Units cells it
   --  was measured to, drawn together a little where it is wider than they are.
   --
   --  @param Word UTF-8 text of one script, joiners included.
   --  @param At_End Whether a narrower word stands at the right of its cells.
   --  @return False when no font shapes all of it, and nothing is drawn.
   function Emit_Shaped
     (Glyphs   : in out Glyph_Command_Vectors.Vector;
      Text     : Text_Command;
      Word     : String;
      Units    : Natural;
      Origin_X : Float;
      Cell_Y   : Float;
      At_End   : Boolean := False)
      return Boolean is separate;

   --  Draw a character of several code points that is one shape: an emoji
   --  sequence as its one picture, or by its first emoji where the font does
   --  not join it (a flag by its two letters), and a Korean syllable stored
   --  as its letters by the composed one.
   --
   --  @param Codes The character's code points.
   --  @return False when it is no such character, and nothing is drawn.
   function Emit_Joined
     (Glyphs   : in out Glyph_Command_Vectors.Vector;
      Overlay  : Boolean;
      Text     : Text_Command;
      Codes    : Textrender.Codepoint_List;
      Origin_X : Float;
      Cell_Y   : Float)
      return Boolean is separate;

   --  Draw a word of a joined script (Guikit.Joined_Scripts) in the Units
   --  cells it was measured to (Emit_Shaped), or letter by letter, each in its
   --  own cells, where no font shapes it.
   --
   --  @param Word UTF-8 text of one joined script, joiners included.
   procedure Emit_Word
     (Glyphs   : in out Glyph_Command_Vectors.Vector;
      Overlay  : Boolean;
      Text     : Text_Command;
      Word     : String;
      Units    : Natural;
      Origin_X : Float;
      Cell_Y   : Float) is separate;

   --  Step Index past the rest of the word of a joined script it is in: every
   --  letter and sign of Script, and the joiners between them.
   procedure Skip_Word (Content : String; Index : in out Integer; Script : Joined_Scripts.Script) is
      Next      : Integer := Index;
      Codepoint : Natural;
   begin
      while Next <= Content'Last loop
         Guikit.Utf8.Decode_Next_Codepoint (Content, Next, Codepoint);
         exit when Joined_Scripts.Script_Of (Codepoint) /= Script
           and then Codepoint not in 16#200C# | 16#200D#;
         Index := Next;
      end loop;
   end Skip_Word;

   --  Text that draws in another order or shape than stored: lay it
   --  out with Guikit.Bidi and draw its clusters left to right. A
   --  right-to-left paragraph too long for its box loses its end -- the
   --  left -- not its start, unless the command names its own cut
   --  (Cut_Columns).
   procedure Append_Laid_Out
     (Glyphs  : in out Glyph_Command_Vectors.Vector;
      Overlay : Boolean;
      Text    : Text_Command;
      Content : String) is separate;

   --  Text aligned to its box's right edge (Align_End) is drawn in a
   --  box just as wide as the whole characters of it that fit, standing
   --  against that edge: a wide character the box's start would cut goes
   --  whole, so no blank cell is left at the edge the text stands against.
   --  Laid-out text with a cut of its own (Cut_Columns) fills the cells
   --  from the cut on that fit (Guikit.Bidi.Drawn_Columns).
   function Aligned (Given : Text_Command) return Text_Command is
   begin
      if not Given.Align_End or else Given.Scale_To_Box then
         return Given;
      end if;
      declare
         Content : constant String := To_String (Given.Text);
         Columns : constant Natural := Given.Width / R.Cell_Width;
         Fit     : constant Natural :=
           (if Given.Cut_Columns /= Auto_Cut and then Guikit.Bidi.Needs_Layout (Content)
            then Guikit.Bidi.Drawn_Columns
                   (Guikit.Bidi.Lay_Out (Content, Font_Has'Access), Given.Cut_Columns, Columns)
            else Guikit.Utf8.Display_Units (Guikit.Utf8.Prefix_By_Units (Content, Columns)));
         Used    : constant Natural := Sat_Mul (Fit, R.Cell_Width);
         Result  : Text_Command := Given;
      begin
         Result.X := Sat_Add (Given.X, Given.Width - Used);
         Result.Width := Used;
         return Result;
      end;
   end Aligned;

   --  The code points of UTF-8 text.
   function Codes_Of (Content : String) return Textrender.Codepoint_List is
      Result : Textrender.Codepoint_List (1 .. Content'Length);
      Count  : Natural := 0;
      Index  : Integer := Content'First;
   begin
      while Index <= Content'Last loop
         Count := Count + 1;
         Guikit.Utf8.Decode_Next_Codepoint (Content, Index, Result (Count));
      end loop;
      return Result (1 .. Count);
   end Codes_Of;

   --  The stacking levels that end by the overlay's first Done commands, now
   --  that their glyphs are in Result.
   procedure End_Levels (Done : Natural) is
   begin
      while Result.Overlay_Levels.Last_Index < Levels.Last_Index
        and then Levels (Result.Overlay_Levels.Last_Index + 1).Glyphs <= Done
      loop
         Result.Overlay_Levels.Append
           (Overlay_Level'(Levels (Result.Overlay_Levels.Last_Index + 1) with delta
              Glyphs => Natural (Result.Overlay_Glyphs.Length)));
      end loop;
   end End_Levels;

   --  Each command of Cmds, aligned, as glyphs appended to Glyphs: laid out
   --  by Guikit.Bidi when it needs it, otherwise one cell per code point
   --  until the box is full. A command with no width draws nothing -- not
   --  even a leading zero-width mark, which would otherwise land beside
   --  its empty box (or, fitted to the box, at the frame's left edge).
   procedure Append_Glyphs
     (Cmds    : Text_Command_Vectors.Vector;
      Glyphs  : in out Glyph_Command_Vectors.Vector;
      Overlay : Boolean) is
   begin
      for Given of Cmds loop
         declare
            Text    : constant Text_Command := Aligned (Given);
            Content : constant String := To_String (Text.Text);
            Cell_X  : Float := Float (Text.X);
            Cell_Y  : constant Float := Float (Text.Y);
            Limit_X : constant Float := Float (Sat_Add (Text.X, Text.Width));
            Base_X  : Float := Float (Text.X);
            Index   : Integer := Content'First;
            --  What this command adds, to cut at its Clip_Bottom.
            First_Glyph  : constant Positive := Glyphs.Last_Index + 1;
            First_Colour : constant Positive := Result.Colour_Icons.Last_Index + 1;
         begin
            Attached := (others => <>);
            if Text.Width = 0 then
               null;
            elsif Guikit.Bidi.Needs_Layout (Content) then
               Append_Laid_Out (Glyphs, Overlay, Text, Content);
            else
               Characters :
               while Index <= Content'Last loop
                  --  First the characters that are one shape of several code
                  --  points, as many as follow each other; most text is
                  --  ASCII, which begins one only with something else after it.
                  while Index <= Content'Last
                    and then (Character'Pos (Content (Index)) >= 16#80#
                              or else (Index < Content'Last
                                       and then Character'Pos (Content (Index + 1)) >= 16#80#))
                  loop
                     declare
                        Next   : Integer := Index;
                        Units  : Natural;
                        Code   : Natural;
                        Script : Joined_Scripts.Script;
                     begin
                        Guikit.Utf8.Decode_Next_Codepoint (Content, Next, Code);
                        Script := Joined_Scripts.Script_Of (Code);
                        if Script /= Joined_Scripts.Not_Joined and then not Text.Scale_To_Box then
                           --  A word, or as much of it as there is room for.
                           Skip_Word (Content, Next, Script);
                           declare
                              Word : constant String := Content (Index .. Next - 1);
                              Kept : constant String :=
                                Guikit.Utf8.Prefix_By_Units
                                  (Word, Natural (Float'Max (0.0, Limit_X - Cell_X)) / R.Cell_Width);
                           begin
                              Units := Guikit.Utf8.Display_Units (Kept);
                              Emit_Word (Glyphs, Overlay, Text, Kept, Units, Cell_X, Cell_Y);
                              exit Characters when Kept'Length < Word'Length;
                           end;
                           Index := Next;
                           Base_X := Cell_X;
                           Cell_X := Cell_X + Float (Sat_Mul (Units, R.Cell_Width));
                           goto Next_Character;
                        end if;
                        Next := Index;
                        Guikit.Utf8.Next_Cluster (Content, Next, Units);
                        exit when Units /= 2 or else Next - Index <= 4;
                        exit Characters when Cell_X + Float (Sat_Mul (Units, R.Cell_Width)) > Limit_X;
                        exit when not Emit_Joined
                          (Glyphs, Overlay, Text, Codes_Of (Content (Index .. Next - 1)), Cell_X, Cell_Y);
                        Index := Next;
                        Base_X := Cell_X;
                        Cell_X := Cell_X + Float (Sat_Mul (Units, R.Cell_Width));
                     end;
                     <<Next_Character>>
                  end loop;
                  exit Characters when Index > Content'Last;

                  declare
                     Unit_Start        : constant Integer := Index;
                     Decoded_Codepoint : Natural;
                     Unit_Width        : Natural;
                  begin
                     Guikit.Utf8.Decode_Next_Codepoint (Content, Index, Decoded_Codepoint);
                     Unit_Width := Guikit.Utf8.Display_Units (Content (Unit_Start .. Index - 1));
                     if Unit_Width > 0
                       and then Cell_X + Float (Sat_Mul (Unit_Width, R.Cell_Width)) > Limit_X
                     then
                        exit Characters;
                     end if;

                     Emit_Codepoint
                       (Glyphs, Overlay, Text, Decoded_Codepoint, Unit_Width,
                        Origin_X  => (if Unit_Width = 0 then Base_X else Cell_X),
                        Cell_Y    => Cell_Y);

                     if Unit_Width > 0 then
                        Base_X := Cell_X;
                        Cell_X := Cell_X + Float (Sat_Mul (Unit_Width, R.Cell_Width));
                     end if;
                  end;
               end loop Characters;
            end if;

            if Text.Bold then
               for At_Glyph in First_Glyph .. Glyphs.Last_Index loop
                  declare
                     Beside : Glyph_Command := Glyphs (At_Glyph);
                  begin
                     Beside.X := Beside.X + Float (Positive'Max (1, (R.Pixel_Size + 8) / 20));
                     Glyphs.Append (Beside);
                  end;
               end loop;
            end if;

            if Text.Clip_Bottom > 0 then
               declare
                  Limit : constant Float := Float (Text.Clip_Bottom);
               begin
                  for At_Glyph in reverse First_Glyph .. Glyphs.Last_Index loop
                     declare
                        Glyph : Glyph_Command := Glyphs (At_Glyph);
                     begin
                        if Glyph.Y >= Limit then
                           Glyphs.Delete (At_Glyph);
                        elsif Glyph.Y + Glyph.Height > Limit and then Glyph.Height > 0.0 then
                           declare
                              Kept : constant Float := (Limit - Glyph.Y) / Glyph.Height;
                           begin
                              Glyph.Height  := Limit - Glyph.Y;
                              Glyph.V1      := Glyph.V0 + (Glyph.V1 - Glyph.V0) * Kept;
                              Glyph.Atlas_H := Natural (Float'Floor (Float (Glyph.Atlas_H) * Kept + 0.5));
                              Glyphs (At_Glyph) := Glyph;
                           end;
                        end if;
                     end;
                  end loop;
                  for At_Icon in First_Colour .. Result.Colour_Icons.Last_Index loop
                     Result.Colour_Icons (At_Icon).Clip_Bottom := Text.Clip_Bottom;
                  end loop;
               end;
            end if;
         end;
      end loop;
   end Append_Glyphs;

   --  Both layers' glyphs into Result, main layer first.
   procedure Append_Layers is
   begin
      Result.Status := Text_Render_Success;
      Append_Glyphs (Commands, Result.Glyphs, Overlay => False);
      if Levels.Is_Empty then
         Append_Glyphs (Overlay, Result.Overlay_Glyphs, Overlay => True);
      else
         for Index in 1 .. Overlay.Last_Index loop
            End_Levels (Index - 1);
            Append_Glyphs
              (Text_Command_Vectors.To_Vector (Overlay (Index), 1), Result.Overlay_Glyphs, Overlay => True);
         end loop;
         End_Levels (Natural'Last);
      end if;
   end Append_Layers;

   --  The atlas was emptied to make room partway through: the glyphs
   --  placed before that point sit at places now reused. Build the
   --  frame again; it fits the emptied atlas unless one frame needs
   --  more than the whole atlas holds.
   procedure Rebuild_After_Emptying is
   begin
      Result := (others => <>);
      Carried.Clear;
      Placed_Generation := Textrender.Atlas_Generation (R.Backend);
      Stale_Glyphs := 0;
      Stale_Overlay := 0;
      Append_Layers;
   end Rebuild_After_Emptying;

   --  It did not fit: the atlas was emptied again while the frame
   --  was being built a second time. The glyphs appended before the
   --  last emptying would draw whatever now occupies their cells, so
   --  they are left out; the rest of the frame is drawn correctly.
   --  No atlas size makes this frame whole, so building it a third
   --  time would only repeat the loss.
   procedure Drop_Stale_Glyphs is
   begin
      if Stale_Glyphs > 0 then
         Result.Glyphs.Delete_First (Stale_Glyphs);
      end if;
      if Stale_Overlay > 0 then
         Result.Overlay_Glyphs.Delete_First (Stale_Overlay);
         for Level of Result.Overlay_Levels loop
            Level.Glyphs := Natural'Max (0, Level.Glyphs - Natural (Stale_Overlay));
         end loop;
      end if;
   end Drop_Stale_Glyphs;

   --  The atlas as it is once this text's glyphs are in: packing them may
   --  have made it taller. New glyphs packed make a new atlas version,
   --  which every window uploads once (each remembers the version it has).
   procedure Describe_Atlas is
   begin
      R.Atlas_Width  := Textrender.Atlas_Width (R.Backend);
      R.Atlas_Height := Textrender.Atlas_Height (R.Backend);
      Result.Atlas_Width  := R.Atlas_Width;
      Result.Atlas_Height := R.Atlas_Height;
      Result.Atlas_Bytes  := Sat_Mul (R.Atlas_Width, R.Atlas_Height);

      Result.Atlas_Dirty := Textrender.Atlas_Dirty (R.Backend);
      if Result.Atlas_Dirty then
         R.Atlas_Version := New_Atlas_Version;
         Textrender.Clear_Atlas_Dirty (R.Backend);
      end if;
      Result.Atlas_Version := R.Atlas_Version;
      if Textrender.Atlas_Pixels (R.Backend) /= null then
         Result.Atlas_Pixels := Textrender.Atlas_Pixels (R.Backend).all'Address;
      end if;
   end Describe_Atlas;
begin
   if not R.Is_Loaded then
      return Result;
   end if;

   declare
      Generation : constant Natural := Textrender.Atlas_Generation (R.Backend);
   begin
      Append_Layers;
      if Textrender.Atlas_Generation (R.Backend) /= Generation then
         Rebuild_After_Emptying;
         Drop_Stale_Glyphs;
      end if;
   end;

   Describe_Atlas;
   return Result;
end Build_Glyphs;
