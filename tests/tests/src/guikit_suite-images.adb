with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Test_Cases;
with Ada.Containers;
with Ada.Strings.Unbounded;
with Guikit.Draw; use Guikit.Draw;
with Guikit.Picture_Scaling;
with Guikit.Shared_Bytes;
with Guikit.Vulkan; use Guikit.Vulkan;
with Guikit.Vulkan.Software;
with Interfaces;

package body Guikit_Suite.Images is
   use type Ada.Strings.Unbounded.Unbounded_String;
   use type Interfaces.Unsigned_8;

   type Image_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding function Name (T : Image_Case) return AUnit.Message_String;
   overriding procedure Register_Tests (T : in out Image_Case);

   overriding function Name (T : Image_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("guikit image quads");
   end Name;

   function Build (Images : Image_Quad_Vectors.Vector) return Submission_Batch is
     (Build_Submission
        (Rectangle_Command_Vectors.Empty_Vector, Triangle_Command_Vectors.Empty_Vector,
         Icon_Command_Vectors.Empty_Vector, Rectangle_Command_Vectors.Empty_Vector,
         (Width => 128, Height => 128, others => <>), Theme_Dark, (others => <>), Images));

   function Sample return Image_Quad is
      Pixels : Byte_Vectors.Vector;
   begin
      for I in 1 .. 8 * 4 loop
         Pixels.Append (Interfaces.Unsigned_8 (I));
         Pixels.Append (128);
         Pixels.Append (255);
         Pixels.Append (127);
      end loop;
      return (Guikit.Shared_Bytes.To_Shared (Pixels), 8, 4, (-16, -8, 128, 64), (16, 8, 64, 32));
   end Sample;

   procedure Test_Clipping (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Item : Image_Quad := Sample;
      Batch : constant Submission_Batch := Build ([Item]);
      A : constant Vertex := Batch.Vertices (1);
      B : constant Vertex := Batch.Vertices (3);
      W : constant Float := Float (Batch.Icon_Atlas_Width);
      H : constant Float := Float (Batch.Icon_Atlas_Height);
   begin
      Assert (Batch.Images = Image_Ready and then Batch.Icon_Quad_Count = 1, "one clipped tile");
      Assert (A.X = -0.75 and then A.Y = 0.875 and then B.X = 0.25 and then B.Y = 0.375, "four edges");
      Assert (A.U * W = 2.0 and then A.V * H = 1.0 and then B.U * W = 6.0 and then B.V * H = 3.0, "UV");
      Assert (Batch.Icon_Atlas_Pixels.Element (1) = 1 and then Batch.Icon_Atlas_Pixels.Element (2) = 128
              and then Batch.Icon_Atlas_Pixels.Element (3) = 255 and then Batch.Icon_Atlas_Pixels.Element (4) = 127
              and then Batch.Icon_Atlas_Pixels.Element (Batch.Icon_Atlas_Width * 4 + 1) = 9, "straight RGBA rows");
      Item.Destination.X := Integer'Last;
      Assert (Build ([Item]).Images = No_Images, "wide arithmetic off screen");
      Item.Destination := (0, 0, 128, 128);
      Item.Clip.Width := 0;
      Assert (Build ([Item]).Icon_Quad_Count = 0, "empty clip");
   end Test_Clipping;

   procedure Test_Reuse (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Left : Image_Quad := Sample;
      Right : Image_Quad := Sample;
   begin
      Left.Destination := (0, 0, 16, 8);
      Right.Destination := (16, 0, 16, 8);
      Left.Clip := (0, 0, 128, 128);
      Right.Clip := Left.Clip;
      declare
         A : constant Submission_Batch := Build ([Left, Right]);
      begin
         Assert (A.Icon_Quad_Count = 2 and then A.Vertices (2).X = A.Vertices (7).X
                 and then A.Vertices (2).U = A.Vertices (7).U, "adjacent 2x tiles");
         Left.Destination.Y := 5;
         Right.Destination.Y := 5;
         declare
            B : constant Submission_Batch := Build ([Left, Right]);
            C : constant Submission_Batch := Build ([Right]);
         begin
            Assert (A.Icon_Atlas_Signature = B.Icon_Atlas_Signature
                    and then A.Icon_Atlas_Pixels.Serial = B.Icon_Atlas_Pixels.Serial, "reuse across pan");
            Assert (B.Icon_Atlas_Signature /= C.Icon_Atlas_Signature and then C.Icon_Quad_Count = 1, "remove");
            Assert (A.Icon_Atlas_Pixels.Element (1) = 1, "previous batch retained");
         end;
      end;
   end Test_Reuse;

   procedure Test_Limits (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Item : Image_Quad := Sample;
      Items : Image_Quad_Vectors.Vector;
   begin
      Items.Append (Item, 257);
      Assert (Build (Items).Images = Image_Budget_Exceeded and then Build (Items).Vertices.Is_Empty,
              "reject over-budget frame without publishing partial pixels");
      Item.Width := 9;
      Assert (Build ([Item]).Images = Invalid_Image, "short input");
      Item.Width := Positive'Last;
      Assert (Build ([Item]).Images = Invalid_Image, "bounded product");
   end Test_Limits;

   --  Large previews still shrink beside an exact image: the image keeps
   --  its own tile and only the previews give up resolution.
   procedure Test_Previews_Shrink (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Side : constant := 2_048;
      Pixels : constant Byte_Vectors.Vector :=
        Byte_Vectors.To_Vector (255, Ada.Containers.Count_Type (Side * Side * 4));
      Preview : constant Byte_Vectors.Vector :=
        Byte_Vectors.To_Vector (7, Ada.Containers.Count_Type (Side * 1_536 * 4));
      Image : constant Image_Quad :=
        (Guikit.Shared_Bytes.To_Shared (Pixels), Side, Side, (0, 0, 128, 128), (0, 0, 128, 128));
      Icons : Icon_Command_Vectors.Vector;
   begin
      for Ignored in 1 .. 2 loop
         Icons.Append
           (Icon_Command'
              (Size => 64, Thumbnail_Width => Side, Thumbnail_Height => 1_536,
               Thumbnail_Pixels => Guikit.Shared_Bytes.To_Shared (Preview), Overlay => True, others => <>));
      end loop;
      declare
         Batch : constant Submission_Batch :=
           Build_Submission
             (Rectangle_Command_Vectors.Empty_Vector, Triangle_Command_Vectors.Empty_Vector, Icons,
              Rectangle_Command_Vectors.Empty_Vector, (Width => 128, Height => 128, others => <>), Theme_Dark,
              (others => <>), [Image]);
         Last : constant Positive := Side * 4 * (Side - 1) + Side * 4;
      begin
         Assert (Batch.Images = Image_Ready and then Batch.Icon_Atlas_Dirty, "frame admitted");
         Assert (Batch.Icon_Atlas_Width = Side and then Batch.Icon_Atlas_Height < Side + 2 * 1_536,
                 "previews shrunk");
         Assert (Batch.Icon_Atlas_Pixels.Element (1) = 255
                 and then Batch.Icon_Atlas_Pixels.Element (Last) = 255, "image tile at its own size");
      end;
   end Test_Previews_Shrink;

   procedure Test_Dynamic (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Item : Image_Quad := Sample;
      function Frame return Submission_Batch is
        (Build_Submission
           (Rectangle_Command_Vectors.Empty_Vector, Triangle_Command_Vectors.Empty_Vector,
            Icon_Command_Vectors.Empty_Vector, Rectangle_Command_Vectors.Empty_Vector,
            (Width => 128, Height => 128, others => <>), Theme_Dark, (others => <>),
            Images => [Sample], Dynamic => Item));
      Batch : constant Submission_Batch := Frame;
   begin
      Assert (Batch.Images = Image_Ready and then Batch.Dynamic_First = 1 and then Batch.Icon_Quad_Count = 1,
              "separate dynamic texture alongside an icon atlas tile");
      Assert (Batch.Dynamic.Pixels.Serial = Item.Pixels.Serial and then Batch.Vertices (1).U = 0.25
              and then Batch.Vertices (3).V = 0.75, "retained identity and clipped UV");
      Item.Destination.X := Integer'Last;
      Assert (Frame.Dynamic_First = 0, "offscreen texture omitted");
      Item.Width := Positive'Last;
      Assert (Frame.Images = Invalid_Image, "width rejected before multiplication");
      Item := Sample;
      Item.Pixels := Guikit.Shared_Bytes.Empty;
      Assert (Frame.Images = Invalid_Image, "empty payload on a visible quad");
   end Test_Dynamic;

   --  Stretched, the dynamic image is smooth: between a black and a white
   --  pixel there are greys, which rise from the one to the other.
   procedure Test_Dynamic_Is_Smooth (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Black_White : constant Guikit.Shared_Bytes.Bytes :=
        Guikit.Shared_Bytes.To_Shared ([0, 0, 0, 255, 255, 255, 255, 255]);
      Place  : constant Image_Rectangle := (X => 0, Y => 0, Width => 64, Height => 8);
      Batch  : constant Submission_Batch :=
        Build_Submission
          (Rectangle_Command_Vectors.Empty_Vector, Triangle_Command_Vectors.Empty_Vector,
           Icon_Command_Vectors.Empty_Vector, Rectangle_Command_Vectors.Empty_Vector,
           (Width => 64, Height => 8, others => <>), Theme_Light, (others => <>),
           Dynamic => (Black_White, 2, 1, Place, Place));
      Pixels : Guikit.Vulkan.Software.Pixel_Buffer (1 .. 64 * 8 * 4);
      Greys  : Natural := 0;
   begin
      Guikit.Vulkan.Software.Paint (Batch, 64, 8, Pixels);
      Assert (Pixels (1) < 10 and then Pixels (63 * 4 + 1) > 245, "its ends are its pixels");
      for X in 1 .. 63 loop
         Assert (Pixels (X * 4 + 1) >= Pixels ((X - 1) * 4 + 1), "it rises" & X'Image);
         Greys := Greys + (if Pixels (X * 4 + 1) in 20 .. 235 then 1 else 0);
      end loop;
      Assert (Greys > 20, "with greys between" & Greys'Image);
   end Test_Dynamic_Is_Smooth;

   procedure Test_Overlay_Order (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Text : Text_Render_Result;
      Picture : Icon_Command :=
        (Size => 8, Thumbnail_Width => 8, Thumbnail_Height => 4, Thumbnail_Pixels => Sample.Pixels,
         Overlay => True, Glyph_Level => 1, others => <>);
      Batch : Submission_Batch;
   begin
      Text.Overlay_Levels.Append (Overlay_Level'(Rectangles => 0, Icons => 0, Glyphs => 0));
      Text.Colour_Icons.Append (Picture);
      Picture.Glyph_Level := 2;
      Text.Colour_Icons.Append (Picture);
      Picture.Glyph_Level := 0;
      Batch := Build_Submission
        ([], [], [Picture], [Rectangle_Command'(0, 0, 64, 64, Main_Color)],
         (Width => 128, Height => 128, others => <>), Theme_Dark, Text);
      Assert (Batch.Vertices.Last_Index = 24 and then Batch.Vertices (1).Texture = Texture_Icon_Atlas
              and then Batch.Vertices (7).Texture = Texture_None
              and then Batch.Vertices (13).Texture = Texture_Icon_Atlas
              and then Batch.Vertices (19).Texture = Texture_Icon_Atlas, "lower glyph, cover, icon, upper glyph");
   end Test_Overlay_Order;

   --  Averaged where it shrinks, blended where it grows, nothing hidden
   --  under transparent pixels let out.
   procedure Test_Scaling (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Black : constant Byte_Vectors.Vector := [0, 0, 0, 255];
      White : constant Byte_Vectors.Vector := [255, 255, 255, 255];
      Clear : constant Byte_Vectors.Vector := [255, 0, 0, 0];

      function Shown (Pixels : Byte_Vectors.Vector; W, H, To_W, To_H : Positive) return Byte_Vectors.Vector is
        (Guikit.Picture_Scaling.Scaled (Guikit.Shared_Bytes.To_Shared (Pixels), W, H, To_W, To_H).To_Vector);
      use type Byte_Vectors.Vector;

      Halved : constant Byte_Vectors.Vector := Shown (Black & White & White & Black, 2, 2, 1, 1);
      Third  : constant Byte_Vectors.Vector := Shown (Black & White & White, 3, 1, 2, 1);
      Grown  : constant Byte_Vectors.Vector := Shown (Black & White, 2, 1, 4, 1);
      Edge   : constant Byte_Vectors.Vector := Shown (Clear & Black, 2, 1, 1, 1);
   begin
      Assert (Halved = [128, 128, 128, 255], "four pixels are averaged into one");
      Assert (Third (1) = 85 and then Third (5) = 255, "a pixel counts by the part of it that is covered");
      Assert (Grown (1) = 0 and then Grown (5) = 64 and then Grown (9) = 191 and then Grown (13) = 255,
              "a larger picture blends between its pixels");
      Assert (Edge (1) = 0 and then Edge (4) >= 127 and then Edge (4) <= 128,
              "a transparent pixel's colour does not show");
      Assert (Shown (Black & White, 2, 1, 2, 1) = Black & White, "its own size leaves a picture as it is");
   end Test_Scaling;

   --  A thumbnail's tile has the size it is drawn at, its lines averaged; a
   --  preview drawn larger than it is keeps its own pixels.
   procedure Test_Thumbnail_Resized (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Pixels : Byte_Vectors.Vector;
      Thumb  : Icon_Command;

      function Frame return Submission_Batch is
        (Build_Submission
           ([], [], [Thumb], Rectangle_Command_Vectors.Empty_Vector,
            (Width => 512, Height => 512, others => <>), Theme_Dark, (others => <>)));
      function Tile_Width (Batch : Submission_Batch) return Float is
        ((Batch.Vertices (3).U - Batch.Vertices (1).U) * Float (Batch.Icon_Atlas_Width));
   begin
      --  Black and white lines, one pixel each.
      for Y in 0 .. 199 loop
         for Ignored in 0 .. 199 loop
            for Ignored_Channel in 1 .. 3 loop
               Pixels.Append (Interfaces.Unsigned_8'(if Y mod 2 = 0 then 0 else 255));
            end loop;
            Pixels.Append (255);
         end loop;
      end loop;
      Thumb := (Size => 100, Thumbnail_Width => 200, Thumbnail_Height => 200,
                Thumbnail_Pixels => Guikit.Shared_Bytes.To_Shared (Pixels), others => <>);
      declare
         Batch : constant Submission_Batch := Frame;
      begin
         Assert (abs (Tile_Width (Batch) - 100.0) < 0.01, "the tile is as wide as the thumbnail is drawn");
         Assert (Batch.Icon_Atlas_Pixels.Element (1) = 128
                 and then Batch.Icon_Atlas_Pixels.Element (Batch.Icon_Atlas_Width * 4 + 1) = 128,
                 "no line is dropped: they are averaged");
      end;
      Thumb.Size := 300;
      Assert (abs (Tile_Width (Frame) - 300.0) < 0.01, "a thumbnail drawn larger is blended");
      Thumb.Overlay := True;
      Assert (abs (Tile_Width (Frame) - 200.0) < 0.01, "a preview drawn larger keeps its pixels");
      Thumb.Smooth := True;
      Thumb.Size := 900;
      Assert (abs (Tile_Width (Frame) - 900.0) < 0.01, "one standing in for a larger picture is blended");
   end Test_Thumbnail_Resized;

   overriding procedure Register_Tests (T : in out Image_Case) is
      use AUnit.Test_Cases.Registration;
   begin
      Register_Routine (T, Test_Scaling'Access, "pictures are resized smoothly");
      Register_Routine (T, Test_Thumbnail_Resized'Access, "a thumbnail is resized to the size it is drawn at");
      Register_Routine (T, Test_Dynamic'Access, "A01-04 dynamic image independence and bounds");
      Register_Routine (T, Test_Dynamic_Is_Smooth'Access, "a stretched dynamic image is smooth");
      Register_Routine (T, Test_Clipping'Access, "A01-01 four-edge clip and RGBA");
      Register_Routine (T, Test_Reuse'Access, "A01-02 adjacent scaled tiles and reuse");
      Register_Routine (T, Test_Limits'Access, "A01-03 invalid and exhausted images");
      Register_Routine (T, Test_Previews_Shrink'Access, "A01-03 previews shrink beside an exact image");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Overlay_Order'Access, "colour glyphs retain their original overlay level");
   end Register_Tests;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := new AUnit.Test_Suites.Test_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Image_Case));
      return Result;
   end Suite;
end Guikit_Suite.Images;
