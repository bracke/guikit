separate (Guikit.Vulkan)
function Build_Submission
  (Rectangles         : Guikit.Draw.Rectangle_Command_Vectors.Vector;
   Triangles          : Guikit.Draw.Triangle_Command_Vectors.Vector;
   Icons              : Guikit.Draw.Icon_Command_Vectors.Vector;
   Overlay_Rectangles : Guikit.Draw.Rectangle_Command_Vectors.Vector;
   Layout             : Guikit.Draw.Layout_Metrics;
   Theme              : Guikit.Draw.Theme_Kind;
   Text               : Guikit.Draw.Text_Render_Result;
   Images             : Guikit.Draw.Image_Quad_Vectors.Vector := Guikit.Draw.Image_Quad_Vectors.Empty_Vector;
      Dynamic            : Guikit.Draw.Image_Quad := No_Dynamic_Image)
   return Submission_Batch
is
   --  A glyph's texture coordinates from its pixel rectangle and the atlas
   --  as this frame has it: the atlas grows taller, and a glyph command
   --  kept from an earlier frame still has the U and V of the old height.
   --  Glyphs without a rectangle (0 wide) keep the U and V they came with.
   function Glyph_U (Pixel, Known_Width : Natural; Given : Float) return Float is
     (if Known_Width = 0 or else Text.Atlas_Width = 0 then Given
      else Float (Pixel) / Float (Text.Atlas_Width));

   function Glyph_V (Pixel, Known_Width : Natural; Given : Float) return Float is
     (if Known_Width = 0 or else Text.Atlas_Height = 0 then Given
      else Float (Pixel) / Float (Text.Atlas_Height));

   Result : Submission_Batch;

   function Clip_X (Pixel_X : Float) return Float is
   begin
      if Layout.Width = 0 then
         return -1.0;
      else
         return (Pixel_X / Float (Layout.Width)) * 2.0 - 1.0;
      end if;
   end Clip_X;

   function Clip_Y (Pixel_Y : Float) return Float is
   begin
      if Layout.Height = 0 then
         return 1.0;
      else
         return 1.0 - (Pixel_Y / Float (Layout.Height)) * 2.0;
      end if;
   end Clip_Y;

   procedure Append_Quad
     (X        : Float;
      Y        : Float;
      Width    : Float;
      Height   : Float;
      U0       : Float;
      V0       : Float;
      U1       : Float;
      V1       : Float;
      Color    : Guikit.Draw.Render_Color;
      Textured : Boolean;
      Texture  : Texture_Source := Texture_None;
      Look     : Guikit.Draw.Command_Look := (others => <>))
   is
      --  The slant moves each edge by its height above the pivot.
      Top_Shift    : constant Float := Look.Skew * (Look.Pivot_Y - Y);
      Bottom_Shift : constant Float := Look.Skew * (Look.Pivot_Y - (Y + Height));
      Top    : constant Float := Clip_Y (Y);
      Bottom : constant Float := Clip_Y (Y + Height);

      procedure Append
        (VX : Float;
         VY : Float;
         VU : Float;
         VV : Float) is
      begin
         Result.Vertices.Append
           (Vertex'
              (X        => VX,
               Y        => VY,
               U        => VU,
               V        => VV,
               Color    => Color,
               Textured => Textured,
               Texture  => Texture,
               Alpha    => Look.Alpha));
      end Append;
      Top_Left     : constant Float := Clip_X (X + Top_Shift);
      Top_Right    : constant Float := Clip_X (X + Width + Top_Shift);
      Bottom_Left  : constant Float := Clip_X (X + Bottom_Shift);
      Bottom_Right : constant Float := Clip_X (X + Width + Bottom_Shift);
   begin
      if Width <= 0.0 or else Height <= 0.0 then
         return;
      elsif Natural (Result.Vertices.Length) > Max_Batch_Vertices - 6 then
         return;
      end if;

      if Look.Turned then
         --  A quarter turn clockwise: the picture's bottom left corner at the
         --  box's top left, its top left at the top right, and so on round.
         declare
            Left  : constant Float := Clip_X (X);
            Right : constant Float := Clip_X (X + Width);
         begin
            Append (Left, Top, U0, V1);
            Append (Right, Top, U0, V0);
            Append (Right, Bottom, U1, V0);
            Append (Left, Top, U0, V1);
            Append (Right, Bottom, U1, V0);
            Append (Left, Bottom, U1, V1);
         end;
         return;
      end if;
      Append (Top_Left, Top, U0, V0);
      Append (Top_Right, Top, U1, V0);
      Append (Bottom_Right, Bottom, U1, V1);
      Append (Top_Left, Top, U0, V0);
      Append (Bottom_Right, Bottom, U1, V1);
      Append (Bottom_Left, Bottom, U0, V1);
   end Append_Quad;

   procedure Append_Triangle
     (X1    : Float;
      Y1    : Float;
      X2    : Float;
      Y2    : Float;
      X3    : Float;
      Y3    : Float;
      Color : Guikit.Draw.Render_Color)
   is
   begin
      if Natural (Result.Vertices.Length) > Max_Batch_Vertices - 3 then
         return;
      end if;

      Result.Vertices.Append
        (Vertex'
           (X        => Clip_X (X1),
            Y        => Clip_Y (Y1),
            U        => 0.0,
            V        => 0.0,
            Color    => Color,
            Textured => False,
            Texture  => Texture_None,
            Alpha    => 1.0));
      Result.Vertices.Append
        (Vertex'
           (X        => Clip_X (X2),
            Y        => Clip_Y (Y2),
            U        => 0.0,
            V        => 0.0,
            Color    => Color,
            Textured => False,
            Texture  => Texture_None,
            Alpha    => 1.0));
      Result.Vertices.Append
        (Vertex'
           (X        => Clip_X (X3),
            Y        => Clip_Y (Y3),
            U        => 0.0,
            V        => 0.0,
            Color    => Color,
            Textured => False,
            Texture  => Texture_None,
            Alpha    => 1.0));
   end Append_Triangle;

   --  The visible image tiles precede ordinary icons. Texture placement
   --  depends on pixel identity and extent alone, independent of clipping.
   All_Icons : Guikit.Draw.Icon_Command_Vectors.Vector;
   subtype Wide is Long_Long_Integer;
   type Mapping is record
      Left, Top, Right, Bottom : Wide;
      Target : Guikit.Draw.Image_Rectangle;
   end record;
   package Mappings is new Ada.Containers.Vectors (Positive, Mapping);
   Visible : Mappings.Vector;

   procedure Prepare_Images is
      Bytes : Natural := 0;
   begin
      for Image of Images loop
         declare
            D : Guikit.Draw.Image_Rectangle renames Image.Destination;
            C : Guikit.Draw.Image_Rectangle renames Image.Clip;
            L : constant Wide := Wide'Max (0, Wide'Max (Wide (D.X), Wide (C.X)));
            T : constant Wide := Wide'Max (0, Wide'Max (Wide (D.Y), Wide (C.Y)));
            R : constant Wide := Wide'Min (Wide (Layout.Width), Wide'Min
              (Wide (D.X) + Wide (D.Width), Wide (C.X) + Wide (C.Width)));
            B : constant Wide := Wide'Min (Wide (Layout.Height), Wide'Min
              (Wide (D.Y) + Wide (D.Height), Wide (C.Y) + Wide (C.Height)));
         begin
            if Image.Width > Max_Overlay_Tile or else Image.Height > Max_Overlay_Tile
              or else Image.Pixels.Length /= Image.Width * Image.Height * 4
            then
               Result.Images := Invalid_Image;
               return;
            elsif L < R and then T < B then
               if Visible.Last_Index >= Max_Icon_Atlas_Tiles
                 or else Image.Pixels.Length > Max_Icon_Atlas_Bytes - Bytes
               then
                  Result.Images := Image_Budget_Exceeded;
                  return;
               end if;
               Bytes := Bytes + Image.Pixels.Length;
               Visible.Append (Mapping'(L, T, R, B, D));
               All_Icons.Append
                 (Guikit.Draw.Icon_Command'
                    (Size => Image.Width, Thumbnail_Width => Image.Width, Thumbnail_Height => Image.Height,
                     Thumbnail_Pixels => Image.Pixels, others => <>));
            end if;
         end;
      end loop;
      if not Visible.Is_Empty then
         Result.Images := Image_Ready;
      end if;
      All_Icons.Append (Icons);
      All_Icons.Append (Text.Colour_Icons);
   end Prepare_Images;

   --  Atlas tile placement, filled by Build_Icon_Atlas and read by the main
   --  and overlay icon vertex passes. Indexed by tile, not by icon: icons
   --  that would rasterize to the same pixels share one.
   Icon_Tile_Layout : Icon_Tile_Rect_Vectors.Vector;

   --  The tile each atlas icon draws from (index = 1-based atlas
   --  icon, value = 1-based index into Icon_Tile_Layout).
   Icon_Tile_Of : Natural_Vectors.Vector;

   --  Fill Result's icon atlas from All_Icons: the tile each atlas icon
   --  draws from (Icon_Tile_Of, Icon_Tile_Layout) and the pixels, reused
   --  from Icon_Atlas_Cache when an identical atlas was built before. Leaves
   --  the atlas clean when there are no atlas icons or too many tiles.
   procedure Build_Icon_Atlas is separate;

   --  The frame's size and theme, the text atlas as Text hands it over, the
   --  icon atlas, and which of the two textures this frame uploads.
   procedure Describe_Textures is
   begin
      Result.Width := Layout.Width;
      Result.Height := Layout.Height;
      Result.Palette_Theme := Theme;
      Result.Atlas_Width := Text.Atlas_Width;
      Result.Atlas_Height := Text.Atlas_Height;
      Result.Atlas_Pixels := Text.Atlas_Pixels;
      Result.Atlas_Bytes := Text.Atlas_Bytes;
      Result.Atlas_Dirty := Text.Atlas_Dirty;
      Result.Atlas_Version := Text.Atlas_Version;
      Result.Text_Atlas_Used :=
        Text.Status = Guikit.Draw.Text_Render_Success
        and then
          (not Text.Glyphs.Is_Empty
           or else not Text.Overlay_Glyphs.Is_Empty);
      Build_Icon_Atlas;
      Result.Icon_Texture_Format := Icon_Upload_Texture_Format (Result);
      Result.Texture_Count :=
        (if Result.Atlas_Dirty and then Result.Icon_Atlas_Dirty then 2
         elsif Result.Atlas_Dirty or else Result.Icon_Atlas_Dirty then 1
         else 0);
      Result.Uses_Separate_Text_And_Icon_Textures :=
        Result.Text_Atlas_Used and then Result.Icon_Atlas_Dirty;
   end Describe_Textures;

   --  Each rectangle of List as an untextured quad; Counter grows by the
   --  vertices they add.
   --  The look of command Index from Looks (in increasing Index), from
   --  place Next on, which it moves past what it has passed.
   function Look_At
     (Looks : Guikit.Draw.Command_Look_Vectors.Vector; Index : Positive; Next : in out Positive)
      return Guikit.Draw.Command_Look is
   begin
      while Next <= Looks.Last_Index and then Looks (Next).Index < Index loop
         Next := Next + 1;
      end loop;
      if Next <= Looks.Last_Index and then Looks (Next).Index = Index then
         return Looks (Next);
      end if;
      return (Index => Index, others => <>);
   end Look_At;

   procedure Emit_Rectangles
     (List    : Guikit.Draw.Rectangle_Command_Vectors.Vector;
      Counter : in out Natural;
      From    : Positive := 1;
      To      : Natural := Natural'Last;
      Looks   : Guikit.Draw.Command_Look_Vectors.Vector := Guikit.Draw.Command_Look_Vectors.Empty_Vector)
   is
      Next : Positive := 1;
   begin
      for Index in From .. Natural'Min (To, List.Last_Index) loop
         declare
            Rectangle : Guikit.Draw.Rectangle_Command renames List (Index);
            Before : constant Natural := Natural (Result.Vertices.Length);
         begin
            Append_Quad
              (X        => Float (Rectangle.X),
               Y        => Float (Rectangle.Y),
               Width    => Float (Rectangle.Width),
               Height   => Float (Rectangle.Height),
               U0       => 0.0,
               V0       => 0.0,
               U1       => 0.0,
               V1       => 0.0,
               Color    => Rectangle.Color,
               Textured => False,
               Texture  => Texture_None,
               Look     => Look_At (Looks, Index, Next));
            Counter := Counter + Natural (Result.Vertices.Length) - Before;
         end;
      end loop;
   end Emit_Rectangles;

   --  Each triangle as three untextured vertices.
   procedure Emit_Triangles is
   begin
      for Triangle of Triangles loop
         declare
            Before : constant Natural := Natural (Result.Vertices.Length);
         begin
            Append_Triangle
              (X1    => Triangle.X1,
               Y1    => Triangle.Y1,
               X2    => Triangle.X2,
               Y2    => Triangle.Y2,
               X3    => Triangle.X3,
               Y3    => Triangle.Y3,
               Color => Triangle.Color);
            Result.Triangle_Vertex_Count :=
              Result.Triangle_Vertex_Count + Natural (Result.Vertices.Length) - Before;
         end;
      end loop;
   end Emit_Triangles;

   procedure Emit_Dynamic is
      D : Guikit.Draw.Image_Rectangle renames Dynamic.Destination;
      C : Guikit.Draw.Image_Rectangle renames Dynamic.Clip;
      L : constant Wide := Wide'Max (0, Wide'Max (Wide (D.X), Wide (C.X)));
      T : constant Wide := Wide'Max (0, Wide'Max (Wide (D.Y), Wide (C.Y)));
      R : constant Wide := Wide'Min (Wide (Layout.Width), Wide'Min
        (Wide (D.X) + Wide (D.Width), Wide (C.X) + Wide (C.Width)));
      B : constant Wide := Wide'Min (Wide (Layout.Height), Wide'Min
        (Wide (D.Y) + Wide (D.Height), Wide (C.Y) + Wide (C.Height)));
      function U (X : Wide) return Float is (Float (X - Wide (D.X)) / Float (D.Width));
      function V (Y : Wide) return Float is (Float (Y - Wide (D.Y)) / Float (D.Height));
   begin
      if D.Width = 0 or else D.Height = 0 then
         return;
      elsif Dynamic.Width > 8_192 or else Dynamic.Height > 8_192
        or else Dynamic.Pixels.Length /= Dynamic.Width * Dynamic.Height * 4
      then
         Result.Images := Invalid_Image;
      elsif L < R and then T < B then
         if Dynamic.Pixels.Length > Max_Icon_Atlas_Bytes
           or else Result.Vertices.Last_Index > Max_Batch_Vertices - 6
         then
            Result.Images := Image_Budget_Exceeded;
            return;
         end if;
         Result.Images := Image_Ready;
         Result.Dynamic := Dynamic;
         Result.Dynamic_First := Result.Vertices.Last_Index + 1;
         Result.Texture_Count := Result.Texture_Count + 1;
         Append_Quad (Float (L), Float (T), Float (R - L), Float (B - T),
                      U (L), V (T), U (R), V (B), Guikit.Draw.Icon_Document_Color, True, Texture_Dynamic);
      end if;
   end Emit_Dynamic;

   procedure Emit_Image (Index : Positive; Tile : Icon_Tile_Rect) is
      M : constant Mapping := Visible.Element (Index);
      D : Guikit.Draw.Image_Rectangle renames M.Target;
      function U (X : Wide) return Float is
        (Float ((Long_Float (Tile.X) + Long_Float (X - Wide (D.X)) * Long_Float (Tile.W) / Long_Float (D.Width))
                / Long_Float (Result.Icon_Atlas_Width)));
      function V (Y : Wide) return Float is
        (Float ((Long_Float (Tile.Y) + Long_Float (Y - Wide (D.Y)) * Long_Float (Tile.H) / Long_Float (D.Height))
                / Long_Float (Result.Icon_Atlas_Height)));
   begin
      if Natural (Result.Vertices.Length) > Max_Batch_Vertices - 6 then
         Result.Images := Image_Budget_Exceeded;
         return;
      end if;
      Append_Quad
        (Float (M.Left), Float (M.Top), Float (M.Right - M.Left), Float (M.Bottom - M.Top),
         U (M.Left), V (M.Top), U (M.Right), V (M.Bottom), Guikit.Draw.Icon_Document_Color, True, Texture_Icon_Atlas);
   end Emit_Image;

   --  One atlas icon as a quad textured with its tile; Atlas_Icon is its
   --  1-based place among the atlas icons, which picks the tile.
   procedure Emit_Atlas_Icon
     (Icon       : Guikit.Draw.Icon_Command;
      Atlas_Icon : Positive)
   is
      Atlas_W : constant Natural := Result.Icon_Atlas_Width;
      Atlas_H : constant Natural := Result.Icon_Atlas_Height;
      Tile    : constant Icon_Tile_Rect :=
        Icon_Tile_Layout.Element (Icon_Tile_Of.Element (Atlas_Icon));
      Draw_W  : constant Natural :=
        (if Icon.Draw_Width > 0 then Icon.Draw_Width else Icon.Size);
      Full_H  : constant Natural :=
        (if Icon.Draw_Height > 0 then Icon.Draw_Height else Icon.Size);
      Skipped : constant Natural := Natural'Min (Icon.Skip_Top, Full_H);
      --  Cut at the row the icon stops at (Clip_Bottom) and without what
      --  lies above its box (Skip_Top): the part between of the quad, and
      --  the same share of the tile.
      Draw_H  : constant Natural :=
        (if Icon.Clip_Bottom = 0 or else Icon.Y + Full_H - Skipped <= Icon.Clip_Bottom then Full_H - Skipped
         elsif Icon.Y >= Icon.Clip_Bottom then 0
         else Icon.Clip_Bottom - Icon.Y);
      Above   : constant Float := (if Full_H = 0 then 0.0 else Float (Skipped) / Float (Full_H));
      Kept    : constant Float := (if Full_H = 0 then 0.0 else Float (Skipped + Draw_H) / Float (Full_H));
   begin
      if Atlas_Icon <= Visible.Last_Index then
         Emit_Image (Atlas_Icon, Tile);
         return;
      elsif Draw_H = 0 then
         return;
      end if;
      Append_Quad
        (X        => Float (Icon.X),
         Y        => Float (Icon.Y),
         Width    => Float (Draw_W),
         Height   => Float (Draw_H),
         U0       => (if Atlas_W = 0 then 0.0 else Float (Tile.X) / Float (Atlas_W)),
         V0       =>
           (if Atlas_H = 0 then 0.0 else (Float (Tile.Y) + Float (Tile.H) * Above) / Float (Atlas_H)),
         U1       => (if Atlas_W = 0 then 0.0 else Float (Tile.X + Tile.W) / Float (Atlas_W)),
         V1       =>
           (if Atlas_H = 0 then 0.0 else (Float (Tile.Y) + Float (Tile.H) * Kept) / Float (Atlas_H)),
         Color    => Guikit.Draw.Icon_Document_Color,
         Textured => True,
         Texture  => Texture_Icon_Atlas);
   end Emit_Atlas_Icon;

   --  Main-layer icons only. Overlay icons keep their atlas slot in the
   --  index sequence (so every icon's UV still matches its atlas tile)
   --  but are emitted later, in the overlay pass, so they sit on top of
   --  an opaque overlay panel.
   procedure Emit_Main_Icons is
      Source_Icon_Index : Natural := 0;
   begin
      for Icon of All_Icons loop
         if Is_Atlas_Icon (Icon) then
            if not Icon.Overlay then
               declare
                  Before : constant Natural := Natural (Result.Vertices.Length);
               begin
                  Emit_Atlas_Icon (Icon, Source_Icon_Index + 1);
                  Result.Icon_Vertex_Count :=
                    Result.Icon_Vertex_Count + Natural (Result.Vertices.Length) - Before;
                  if Natural (Result.Vertices.Length) > Before then
                     Result.Icon_Quad_Count := Result.Icon_Quad_Count + 1;
                  end if;
               end;
            end if;
            Source_Icon_Index := Source_Icon_Index + 1;
         end if;
      end loop;
   end Emit_Main_Icons;

   --  Overlay-layer icons (e.g. the Quick Look image preview): emitted
   --  after the overlay rectangles so they sit on top of the opaque panel,
   --  using the same atlas index sequence as the main icon pass.
   --  From and To count the overlay's icons, the first 1.
   procedure Emit_Overlay_Icons (From, To, Layer : Natural) is
      Source_Icon_Index : Natural := 0;
      Overlay_Index     : Natural := 0;
   begin
      for Icon of All_Icons loop
         --  Count caller icons even when an empty icon has no atlas tile.
         --  Generated colour glyphs follow the text command's own level.
         if Icon.Overlay and then Icon.Glyph_Level = 0 then
            Overlay_Index := Overlay_Index + 1;
         end if;
         if Is_Atlas_Icon (Icon) then
            if Icon.Overlay then
               if (if Icon.Glyph_Level = 0 then Overlay_Index in From .. To else Icon.Glyph_Level = Layer) then
                  declare
                     Before : constant Natural := Natural (Result.Vertices.Length);
                  begin
                     Emit_Atlas_Icon (Icon, Source_Icon_Index + 1);
                     Result.Overlay_Vertex_Count :=
                       Result.Overlay_Vertex_Count + Natural (Result.Vertices.Length) - Before;
                  end;
               end if;
            end if;
            Source_Icon_Index := Source_Icon_Index + 1;
         end if;
      end loop;
   end Emit_Overlay_Icons;

   --  Each glyph of List as a quad textured from the text atlas; Counter
   --  grows by the vertices they add.
   procedure Emit_Glyphs
     (List    : Guikit.Draw.Glyph_Command_Vectors.Vector;
      Counter : in out Natural;
      From    : Positive := 1;
      To      : Natural := Natural'Last;
      Looks   : Guikit.Draw.Command_Look_Vectors.Vector := Guikit.Draw.Command_Look_Vectors.Empty_Vector)
   is
      Next : Positive := 1;
   begin
      for Index in From .. Natural'Min (To, List.Last_Index) loop
         declare
            Glyph : Guikit.Draw.Glyph_Command renames List (Index);
            Before : constant Natural := Natural (Result.Vertices.Length);
         begin
            Append_Quad
              (X        => Glyph.X,
               Y        => Glyph.Y,
               Width    => Glyph.Width,
               Height   => Glyph.Height,
               U0       => Glyph_U (Glyph.Atlas_X, Glyph.Atlas_W, Glyph.U0),
               V0       => Glyph_V (Glyph.Atlas_Y, Glyph.Atlas_W, Glyph.V0),
               U1       => Glyph_U (Glyph.Atlas_X + Glyph.Atlas_W, Glyph.Atlas_W, Glyph.U1),
               V1       => Glyph_V (Glyph.Atlas_Y + Glyph.Atlas_H, Glyph.Atlas_W, Glyph.V1),
               Color    => Glyph.Color,
               Textured => True,
               Texture  => Texture_Text_Atlas,
               Look     => Look_At (Looks, Index, Next));
            Counter := Counter + Natural (Result.Vertices.Length) - Before;
         end;
      end loop;
   end Emit_Glyphs;
begin
   Prepare_Images;
   if Result.Images in Invalid_Image | Image_Budget_Exceeded then
      return (Images => Result.Images, others => <>);
   end if;
   Describe_Textures;
   if not Visible.Is_Empty and then not Result.Icon_Atlas_Dirty then
      return (Images => Image_Budget_Exceeded, others => <>);
   end if;

   --  The main layer, back to front: rectangles, triangles, icons, glyphs.
   Emit_Rectangles (Rectangles, Result.Rectangle_Vertex_Count, Looks => Text.Rectangle_Looks);
   Emit_Triangles;
   Emit_Dynamic;
   if Result.Images in Invalid_Image | Image_Budget_Exceeded then
      return (Images => Result.Images, others => <>);
   end if;
   if Result.Icon_Atlas_Dirty then
      Emit_Main_Icons;
      if Result.Images = Image_Budget_Exceeded then
         return (Images => Image_Budget_Exceeded, others => <>);
      end if;
   end if;

   --  Glyphs only when the text was built: a failed build's glyphs index
   --  no atlas. The rest of each layer is drawn either way.
   if Text.Status = Guikit.Draw.Text_Render_Success then
      Emit_Glyphs (Text.Glyphs, Result.Glyph_Vertex_Count, Looks => Text.Glyph_Looks);
   end if;

   --  The overlay layer on top of it, in the same order, a stacking level
   --  at a time: each level's ends, then the rest.
   declare
      Done : Guikit.Draw.Overlay_Level;
      Layer : Natural := 0;

      procedure Level (Ends : Guikit.Draw.Overlay_Level) is
      begin
         Layer := Layer + 1;
         Emit_Rectangles (Overlay_Rectangles, Result.Overlay_Vertex_Count, Done.Rectangles + 1, Ends.Rectangles,
                          Text.Overlay_Rectangle_Looks);
         if Result.Icon_Atlas_Dirty then
            Emit_Overlay_Icons (Done.Icons + 1, Ends.Icons, Layer);
         end if;
         if Text.Status = Guikit.Draw.Text_Render_Success then
            Emit_Glyphs (Text.Overlay_Glyphs, Result.Overlay_Vertex_Count, Done.Glyphs + 1, Ends.Glyphs,
                         Text.Overlay_Glyph_Looks);
         end if;
         Done := (Natural'Max (Done.Rectangles, Ends.Rectangles), Natural'Max (Done.Icons, Ends.Icons),
                  Natural'Max (Done.Glyphs, Ends.Glyphs));
      end Level;
   begin
      for Ends of Text.Overlay_Levels loop
         Level (Ends);
      end loop;
      Level ((Natural'Last, Natural'Last, Natural'Last));
   end;

   return Result;
end Build_Submission;
