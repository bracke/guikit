separate (Guikit.Text)
function Build_Two_Sizes
  (R        : in out Renderer;
   Zoomed   : in out Renderer;
   Commands : Guikit.Draw.Text_Command_Vectors.Vector;
   Overlay  : Guikit.Draw.Text_Command_Vectors.Vector;
   Levels   : Guikit.Draw.Overlay_Level_Vectors.Vector := Guikit.Draw.Overlay_Level_Vectors.Empty_Vector)
   return Guikit.Draw.Text_Render_Result
is
   use Ada.Strings.Unbounded;
   use Guikit.Draw;

   --  The commands of one size.
   function Of_Size (Given : Text_Command_Vectors.Vector; Large : Boolean) return Text_Command_Vectors.Vector is
   begin
      return Result : Text_Command_Vectors.Vector do
         for Command of Given loop
            if Command.Zoomed = Large then
               Result.Append (Command);
            end if;
         end loop;
      end return;
   end Of_Size;

   --  Levels counted in the overlay's commands of one size.
   function Levels_Of (Large : Boolean) return Overlay_Level_Vectors.Vector is
   begin
      return Result : Overlay_Level_Vectors.Vector := Levels do
         for Level of Result loop
            declare
               Count : Natural := 0;
            begin
               for Index in 1 .. Natural'Min (Level.Glyphs, Overlay.Last_Index) loop
                  if Overlay (Index).Zoomed = Large then
                     Count := Count + 1;
                  end if;
               end loop;
               Level.Glyphs := Count;
            end;
         end loop;
      end return;
   end Levels_Of;

   --  Large's overlay glyphs added to Result's, each level's to its own.
   procedure Merge_Overlay (Result : in out Text_Render_Result; Large : Text_Render_Result) is
      Merged : Glyph_Command_Vectors.Vector;
      Plain_Done, Large_Done : Natural := 0;

      procedure Take (From : Glyph_Command_Vectors.Vector; Done : in out Natural; Upto : Natural) is
      begin
         for Index in Done + 1 .. Upto loop
            Merged.Append (From (Index));
         end loop;
         Done := Natural'Max (Done, Upto);
      end Take;
   begin
      for Index in 1 .. Result.Overlay_Levels.Last_Index loop
         Take (Result.Overlay_Glyphs, Plain_Done, Result.Overlay_Levels (Index).Glyphs);
         Take (Large.Overlay_Glyphs, Large_Done, Large.Overlay_Levels (Index).Glyphs);
         Result.Overlay_Levels (Index).Glyphs := Natural (Merged.Length);
      end loop;
      Take (Result.Overlay_Glyphs, Plain_Done, Result.Overlay_Glyphs.Last_Index);
      Take (Large.Overlay_Glyphs, Large_Done, Large.Overlay_Glyphs.Last_Index);
      Result.Overlay_Glyphs := Merged;
   end Merge_Overlay;

   --  The two atlases as Zoomed keeps them, copied again when either holds
   --  other glyphs than it did.
   procedure Join (Plain, Large : Text_Render_Result) is
      Atlas : Joined_Atlas renames Zoomed.Joined;

      procedure Copy (From : Renderer; Width, Height, At_X : Natural) is
         Source : constant access constant Textrender.Alpha_Buffer := Textrender.Atlas_Pixels (From.Backend);
      begin
         if Source = null then
            return;
         end if;
         for Row in 0 .. Height - 1 loop
            Atlas.Pixels (Row * Atlas.Width + At_X .. Row * Atlas.Width + At_X + Width - 1) :=
              Source (Source'First + Row * Width .. Source'First + (Row + 1) * Width - 1);
         end loop;
      end Copy;
   begin
      if Atlas.Pixels /= null and then Atlas.Of_Plain = Plain.Atlas_Version
        and then Atlas.Of_Zoomed = Large.Atlas_Version
      then
         return;
      end if;
      Forget (Atlas);
      Atlas.Width := Plain.Atlas_Width + Large.Atlas_Width;
      Atlas.Height := Natural'Max (Plain.Atlas_Height, Large.Atlas_Height);
      Atlas.Pixels := new Textrender.Alpha_Buffer (0 .. Atlas.Width * Atlas.Height - 1);
      for Pixel of Atlas.Pixels.all loop
         Pixel := 0;
      end loop;
      Copy (R, Plain.Atlas_Width, Plain.Atlas_Height, At_X => 0);
      Copy (Zoomed, Large.Atlas_Width, Large.Atlas_Height, At_X => Plain.Atlas_Width);
      Atlas.Of_Plain := Plain.Atlas_Version;
      Atlas.Of_Zoomed := Large.Atlas_Version;
      Atlas.Version := New_Atlas_Version;
   end Join;

   --  Glyphs placed in an atlas of Part, now At_X into the joined one.
   procedure Place (Glyphs : in out Glyph_Command_Vectors.Vector; Part : Text_Render_Result; At_X : Natural) is
      Across : constant Float := Float (Part.Atlas_Width) / Float (Zoomed.Joined.Width);
      Down   : constant Float := Float (Part.Atlas_Height) / Float (Zoomed.Joined.Height);
      Start  : constant Float := Float (At_X) / Float (Zoomed.Joined.Width);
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
begin
   if not R.Is_Loaded or else not Zoomed.Is_Loaded
     or else not ((for some Command of Commands => Command.Zoomed)
                  or else (for some Command of Overlay => Command.Zoomed))
   then
      return Build_Glyphs (R, Commands, Overlay, Levels);
   end if;

   declare
      Result : Text_Render_Result :=
        Build_Glyphs (R, Of_Size (Commands, Large => False), Of_Size (Overlay, Large => False),
           Levels_Of (Large => False));
      Large  : Text_Render_Result :=
        Build_Glyphs (Zoomed, Of_Size (Commands, Large => True), Of_Size (Overlay, Large => True),
           Levels_Of (Large => True));
      Plain_Width : constant Natural := Result.Atlas_Width;
   begin
      Join (Result, Large);
      Place (Result.Glyphs, Result, At_X => 0);
      Place (Result.Overlay_Glyphs, Result, At_X => 0);
      Place (Large.Glyphs, Large, At_X => Plain_Width);
      Place (Large.Overlay_Glyphs, Large, At_X => Plain_Width);
      Result.Glyphs.Append_Vector (Large.Glyphs);
      Merge_Overlay (Result, Large);
      --  An emoji is another picture at another size, so another tile.
      for Icon of Large.Colour_Icons loop
         Append (Icon.Shared_Tile_Id, ":zoomed");
      end loop;
      Result.Colour_Icons.Append_Vector (Large.Colour_Icons);
      Result.Missing_Glyph_Count := Result.Missing_Glyph_Count + Large.Missing_Glyph_Count;
      Result.Atlas_Dirty := Result.Atlas_Dirty or else Large.Atlas_Dirty;
      Result.Atlas_Width := Zoomed.Joined.Width;
      Result.Atlas_Height := Zoomed.Joined.Height;
      Result.Atlas_Bytes := Zoomed.Joined.Width * Zoomed.Joined.Height;
      Result.Atlas_Pixels := Zoomed.Joined.Pixels.all'Address;
      Result.Atlas_Version := Zoomed.Joined.Version;
      return Result;
   end;
end Build_Two_Sizes;
