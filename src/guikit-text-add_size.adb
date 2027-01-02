separate (Guikit.Text)
procedure Add_Size
  (Result   : in out Guikit.Draw.Text_Render_Result;
   Part     : in out Renderer;
   Mark     : Size_Mark;
   Commands : Guikit.Draw.Text_Command_Vectors.Vector;
   Overlay  : Guikit.Draw.Text_Command_Vectors.Vector;
   Levels   : Guikit.Draw.Overlay_Level_Vectors.Vector)
is
   use Ada.Strings.Unbounded;
   use Guikit.Draw;

   --  Added's overlay glyphs put among Result's, each level's to its own.
   procedure Merge_Overlay (Added : Text_Render_Result) is
      Merged : Glyph_Command_Vectors.Vector;
      Result_Done, Added_Done : Natural := 0;

      procedure Take (From : Glyph_Command_Vectors.Vector; Done : in out Natural; Upto : Natural) is
      begin
         for Index in Done + 1 .. Upto loop
            Merged.Append (From (Index));
         end loop;
         Done := Natural'Max (Done, Upto);
      end Take;
   begin
      for Index in 1 .. Result.Overlay_Levels.Last_Index loop
         Take (Result.Overlay_Glyphs, Result_Done, Result.Overlay_Levels (Index).Glyphs);
         Take (Added.Overlay_Glyphs, Added_Done, Added.Overlay_Levels (Index).Glyphs);
         Result.Overlay_Levels (Index).Glyphs := Natural (Merged.Length);
      end loop;
      Take (Result.Overlay_Glyphs, Result_Done, Result.Overlay_Glyphs.Last_Index);
      Take (Added.Overlay_Glyphs, Added_Done, Added.Overlay_Glyphs.Last_Index);
      Result.Overlay_Glyphs := Merged;
   end Merge_Overlay;

   --  The two atlases as Part keeps them, copied again when either holds
   --  other glyphs than it did.
   procedure Join (Added : Text_Render_Result) is
      Atlas : Joined_Atlas renames Part.Joined;

      procedure Copy (From : Text_Render_Result; At_X : Natural) is
         use type System.Address;
         Width  : constant Natural := From.Atlas_Width;
         Source : Textrender.Alpha_Buffer (0 .. Width * From.Atlas_Height - 1)
           with Import, Address => From.Atlas_Pixels;
      begin
         if From.Atlas_Pixels = System.Null_Address then
            return;
         end if;
         for Row in 0 .. From.Atlas_Height - 1 loop
            Atlas.Pixels (Row * Atlas.Width + At_X .. Row * Atlas.Width + At_X + Width - 1) :=
              Source (Row * Width .. (Row + 1) * Width - 1);
         end loop;
      end Copy;
   begin
      if Atlas.Pixels /= null and then Atlas.Of_Plain = Result.Atlas_Version
        and then Atlas.Of_Zoomed = Added.Atlas_Version
      then
         return;
      end if;
      Forget (Atlas);
      Atlas.Width := Result.Atlas_Width + Added.Atlas_Width;
      Atlas.Height := Natural'Max (Result.Atlas_Height, Added.Atlas_Height);
      Atlas.Pixels := new Textrender.Alpha_Buffer (0 .. Atlas.Width * Atlas.Height - 1);
      for Pixel of Atlas.Pixels.all loop
         Pixel := 0;
      end loop;
      Copy (Result, At_X => 0);
      Copy (Added, At_X => Result.Atlas_Width);
      Atlas.Of_Plain := Result.Atlas_Version;
      Atlas.Of_Zoomed := Added.Atlas_Version;
      Atlas.Version := New_Atlas_Version;
   end Join;

   --  Glyphs placed in an atlas Width x Height, now At_X into the joined one.
   procedure Place (Glyphs : in out Glyph_Command_Vectors.Vector; Width, Height, At_X : Natural) is
      Across : constant Float := Float (Width) / Float (Part.Joined.Width);
      Down   : constant Float := Float (Height) / Float (Part.Joined.Height);
      Start  : constant Float := Float (At_X) / Float (Part.Joined.Width);
   begin
      for Glyph of Glyphs loop
         Glyph.U0 := Start + Glyph.U0 * Across;
         Glyph.U1 := Start + Glyph.U1 * Across;
         Glyph.V0 := Glyph.V0 * Down;
         Glyph.V1 := Glyph.V1 * Down;
         if Glyph.Atlas_W > 0 then
            Glyph.Atlas_X := Glyph.Atlas_X + At_X;
         end if;
      end loop;
   end Place;

   Added : Text_Render_Result :=
     Build_Glyphs
       (Part, Of_Size (Commands, Mark, True), Of_Size (Overlay, Mark, True),
        Levels_Of (Levels, Overlay, Mark, True));
begin
   Join (Added);
   Place (Result.Glyphs, Result.Atlas_Width, Result.Atlas_Height, At_X => 0);
   Place (Result.Overlay_Glyphs, Result.Atlas_Width, Result.Atlas_Height, At_X => 0);
   Place (Added.Glyphs, Added.Atlas_Width, Added.Atlas_Height, At_X => Result.Atlas_Width);
   Place (Added.Overlay_Glyphs, Added.Atlas_Width, Added.Atlas_Height, At_X => Result.Atlas_Width);
   Result.Glyphs.Append_Vector (Added.Glyphs);
   Merge_Overlay (Added);
   --  An emoji is another picture at another size, so another tile.
   for Icon of Added.Colour_Icons loop
      Append (Icon.Shared_Tile_Id, (if Mark = By_Zoom then ":zoomed" else ":large"));
   end loop;
   Result.Colour_Icons.Append_Vector (Added.Colour_Icons);
   Result.Missing_Glyph_Count := Result.Missing_Glyph_Count + Added.Missing_Glyph_Count;
   Result.Atlas_Dirty := Result.Atlas_Dirty or else Added.Atlas_Dirty;
   Result.Atlas_Width := Part.Joined.Width;
   Result.Atlas_Height := Part.Joined.Height;
   Result.Atlas_Bytes := Part.Joined.Width * Part.Joined.Height;
   Result.Atlas_Pixels := Part.Joined.Pixels.all'Address;
   Result.Atlas_Version := Part.Joined.Version;
end Add_Size;
