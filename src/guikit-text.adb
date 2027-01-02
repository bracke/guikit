with Ada.Containers;
with Ada.Containers.Vectors;
with Ada.Strings.Unbounded;
with Ada.Unchecked_Deallocation;

with Interfaces;
with System;

with Guikit.Bidi;
with Guikit.Joined_Scripts;
with Guikit.Layout;
with Guikit.Shared_Bytes;
with Guikit.Utf8;

package body Guikit.Text is

   use type Ada.Containers.Count_Type;
   use type Textrender.Status_Code;

   --  The last atlas version handed out, across every renderer, so a version
   --  names one atlas content however renderers are reloaded. Renderers may
   --  be loaded and drawn with from several tasks, so it is protected.
   protected Atlas_Versions is
      procedure Next (Version : out Natural);
   private
      Last : Natural := 0;
   end Atlas_Versions;

   protected body Atlas_Versions is
      procedure Next (Version : out Natural) is
      begin
         Last := (if Last = Natural'Last then 1 else Last + 1);
         Version := Last;
      end Next;
   end Atlas_Versions;

   function New_Atlas_Version return Natural is
      Version : Natural;
   begin
      Atlas_Versions.Next (Version);
      return Version;
   end New_Atlas_Version;

   --  Let the joined atlas go; the next two-size frame joins it again.
   procedure Forget (Atlas : in out Joined_Atlas) is
      procedure Free is new Ada.Unchecked_Deallocation (Textrender.Alpha_Buffer, Pixels_Access);
   begin
      Free (Atlas.Pixels);
      Atlas.Version := 0;
   end Forget;

   function Loaded (R : Renderer) return Boolean is (R.Is_Loaded);

   function Can_Draw_Form (Codepoint : Natural) return Boolean renames Guikit.Bidi.Can_Draw_Form;

   --  Record which presentation forms R's fonts draw, for
   --  Guikit.Bidi.Can_Draw_Form.
   procedure Record_Forms (R : Renderer) is
      Coverage : Guikit.Bidi.Form_Coverage := [others => True];
   begin
      for Codepoint in Guikit.Bidi.Form_Codepoint loop
         if Guikit.Bidi.Is_Presentation_Form (Codepoint) then
            Coverage (Codepoint) := Textrender.Can_Draw (R.Backend, Codepoint);
         end if;
      end loop;
      Guikit.Bidi.Set_Drawable_Forms (Coverage);
   end Record_Forms;

   procedure Record_Drawable_Forms (R : Renderer) is
   begin
      if R.Is_Loaded then
         Record_Forms (R);
      end if;
   end Record_Drawable_Forms;

   function Atlas_Version (R : Renderer) return Natural is (R.Atlas_Version);

   --  How tall the glyph atlas may grow: four times its usual height, which
   --  at its usual 1024 columns is the 4 MiB the Vulkan backend uploads
   --  (Guikit.Draw.Max_Atlas_Bytes). Past that the atlas is emptied
   --  and refilled instead.
   Atlas_Max_Height : constant := 4_096;

   function Initialize
     (R               : in out Renderer;
      Font_Path       : String;
      Fallback_Paths  : Font_Path_Vectors.Vector;
      Pixel_Size      : Positive := 16;
      Cell_Width      : Positive := 10;
      Cell_Height     : Positive := 20;
      Atlas_Width     : Positive := 1024;
      Atlas_Height    : Positive := 1024;
      Record_Coverage : Boolean := True;
      Options         : Textrender.Rendering_Options := (others => <>))
      return Guikit.Draw.Text_Render_Status
   is
      Status : Textrender.Status_Code;
   begin
      R.Is_Loaded := False;
      Forget (R.Joined);
      Guikit.Complex_Text.Reset (R.Words);
      R.Rare_Sought := [others => False];

      if Font_Path = "" then
         Textrender.Reset (R.Backend);
         return Guikit.Draw.Text_Render_Font_Load_Failed;
      end if;

      --  The faces are the host's installed fonts, tens of megabytes together:
      --  mapped, only the parts drawn from take memory.
      Status :=
        Textrender.Load_Font
          (R            => R.Backend,
           Path         => Font_Path,
           Pixel_Size   => Pixel_Size,
           Cell_Width   => Cell_Width,
           Cell_Height  => Cell_Height,
           Atlas_Width  => Atlas_Width,
           Atlas_Height => Atlas_Height,
           Mapped       => True);
      if Status /= Textrender.Success then
         return Guikit.Draw.Text_Render_Font_Load_Failed;
      end if;

      R.Backend.Set_Rendering_Options ((Options with delta Stripes => Textrender.Grayscale));

      --  Best-effort: a missing or unloadable fallback is non-fatal, so the
      --  per-font status is intentionally discarded.
      for Path of Fallback_Paths loop
         declare
            Added : constant Textrender.Status_Code :=
              Textrender.Add_Fallback_Font (R.Backend, Path, Mapped => True);
            pragma Unreferenced (Added);
         begin
            null;
         end;
      end loop;

      --  A screen of text in many scripts outgrows any fixed atlas; let it
      --  grow taller rather than drop glyphs, and once it is as tall as it
      --  may be, empty it for the glyphs asked for now. Build_Glyphs starts a
      --  frame over when that happens partway through it.
      Textrender.Set_Atlas_Growth (R.Backend, Max_Height => Atlas_Max_Height);
      Textrender.Set_Atlas_Eviction (R.Backend, Enabled => True);
      --  Colour pictures are copied out of their sheet as each is drawn, so a
      --  full sheet can simply be emptied rather than leave emoji out.
      Textrender.Set_Colour_Sheet_Eviction (R.Backend, Enabled => True);

      if Record_Coverage then
         Record_Forms (R);
      end if;
      R.Is_Loaded    := True;
      R.Atlas_Version := New_Atlas_Version;
      R.Pixel_Size   := Pixel_Size;
      R.Cell_Width   := Cell_Width;
      R.Cell_Height  := Cell_Height;
      R.Atlas_Width  := Atlas_Width;
      R.Atlas_Height := Atlas_Height;
      return Guikit.Draw.Text_Render_Success;
   end Initialize;

   procedure Set_Image_Decoder
     (R      : in out Renderer;
      Extent : Textrender.Image_Extent_Reader;
      Decode : Textrender.Image_Decoder) is
   begin
      Textrender.Set_Image_Decoder (R.Backend, Extent, Decode);
   end Set_Image_Decoder;

   package Text_Vectors is new Ada.Containers.Vectors
     (Positive, Ada.Strings.Unbounded.Unbounded_String, Ada.Strings.Unbounded."=");

   function Build_Glyphs
     (R        : in out Renderer;
      Commands : Guikit.Draw.Text_Command_Vectors.Vector;
      Overlay  : Guikit.Draw.Text_Command_Vectors.Vector;
      Levels   : Guikit.Draw.Overlay_Level_Vectors.Vector := Guikit.Draw.Overlay_Level_Vectors.Empty_Vector)
      return Guikit.Draw.Text_Render_Result is separate;

   overriding procedure Finalize (Atlas : in out Joined_Atlas) is
   begin
      Forget (Atlas);
   end Finalize;

   function Joined_Version (Zoomed : Renderer) return Natural is (Zoomed.Joined.Version);

   --  What marks the commands of a size of their own.
   type Size_Mark is (By_Zoom, By_Large);

   function Is_Marked (Command : Guikit.Draw.Text_Command; Mark : Size_Mark) return Boolean is
     (case Mark is when By_Zoom => Command.Zoomed, when By_Large => Command.Large);

   function Any_Marked (Given : Guikit.Draw.Text_Command_Vectors.Vector; Mark : Size_Mark) return Boolean is
     (for some Command of Given => Is_Marked (Command, Mark));

   --  The commands of one size.
   function Of_Size
     (Given  : Guikit.Draw.Text_Command_Vectors.Vector;
      Mark   : Size_Mark;
      Marked : Boolean) return Guikit.Draw.Text_Command_Vectors.Vector is
   begin
      return Result : Guikit.Draw.Text_Command_Vectors.Vector do
         for Command of Given loop
            if Is_Marked (Command, Mark) = Marked then
               Result.Append (Command);
            end if;
         end loop;
      end return;
   end Of_Size;

   --  Levels counted in the overlay's commands of one size.
   function Levels_Of
     (Levels  : Guikit.Draw.Overlay_Level_Vectors.Vector;
      Overlay : Guikit.Draw.Text_Command_Vectors.Vector;
      Mark    : Size_Mark;
      Marked  : Boolean) return Guikit.Draw.Overlay_Level_Vectors.Vector is
   begin
      return Result : Guikit.Draw.Overlay_Level_Vectors.Vector := Levels do
         for Level of Result loop
            declare
               Count : Natural := 0;
            begin
               for Index in 1 .. Natural'Min (Level.Glyphs, Overlay.Last_Index) loop
                  if Is_Marked (Overlay (Index), Mark) = Marked then
                     Count := Count + 1;
                  end if;
               end loop;
               Level.Glyphs := Count;
            end;
         end loop;
      end return;
   end Levels_Of;

   --  Add the commands of the size Mark says, drawn by Part, to Result, the
   --  frame's others: their glyphs, and their atlas beside Result's.
   procedure Add_Size
     (Result   : in out Guikit.Draw.Text_Render_Result;
      Part     : in out Renderer;
      Mark     : Size_Mark;
      Commands : Guikit.Draw.Text_Command_Vectors.Vector;
      Overlay  : Guikit.Draw.Text_Command_Vectors.Vector;
      Levels   : Guikit.Draw.Overlay_Level_Vectors.Vector) is separate;

   function Build_Glyphs
     (R        : in out Renderer;
      Zoomed   : in out Renderer;
      Commands : Guikit.Draw.Text_Command_Vectors.Vector;
      Overlay  : Guikit.Draw.Text_Command_Vectors.Vector;
      Levels   : Guikit.Draw.Overlay_Level_Vectors.Vector := Guikit.Draw.Overlay_Level_Vectors.Empty_Vector)
      return Guikit.Draw.Text_Render_Result
   is
      use type System.Address;
   begin
      if not R.Is_Loaded or else not Zoomed.Is_Loaded or else R'Address = Zoomed'Address
        or else not (Any_Marked (Commands, By_Zoom) or else Any_Marked (Overlay, By_Zoom))
      then
         return Build_Glyphs (R, Commands, Overlay, Levels);
      end if;
      return Result : Guikit.Draw.Text_Render_Result :=
        Build_Glyphs
          (R, Of_Size (Commands, By_Zoom, False), Of_Size (Overlay, By_Zoom, False),
           Levels_Of (Levels, Overlay, By_Zoom, False))
      do
         Add_Size (Result, Zoomed, By_Zoom, Commands, Overlay, Levels);
      end return;
   end Build_Glyphs;

   function Build_Glyphs
     (R        : in out Renderer;
      Zoomed   : in out Renderer;
      Large    : in out Renderer;
      Commands : Guikit.Draw.Text_Command_Vectors.Vector;
      Overlay  : Guikit.Draw.Text_Command_Vectors.Vector;
      Levels   : Guikit.Draw.Overlay_Level_Vectors.Vector := Guikit.Draw.Overlay_Level_Vectors.Empty_Vector)
      return Guikit.Draw.Text_Render_Result is
   begin
      if not R.Is_Loaded or else not Large.Is_Loaded
        or else not (Any_Marked (Commands, By_Large) or else Any_Marked (Overlay, By_Large))
      then
         return Build_Glyphs (R, Zoomed, Commands, Overlay, Levels);
      end if;
      return Result : Guikit.Draw.Text_Render_Result :=
        Build_Glyphs
          (R, Zoomed, Of_Size (Commands, By_Large, False), Of_Size (Overlay, By_Large, False),
           Levels_Of (Levels, Overlay, By_Large, False))
      do
         Add_Size (Result, Large, By_Large, Commands, Overlay, Levels);
      end return;
   end Build_Glyphs;

end Guikit.Text;
