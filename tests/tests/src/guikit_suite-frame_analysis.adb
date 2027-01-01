with Ada.Containers;
with Interfaces;

with AUnit;
with AUnit.Assertions;
with AUnit.Test_Cases;

with Ada.Strings.Unbounded;

with Guikit.Draw;
with Guikit.Shared_Bytes;
with Guikit.Frame_Analysis;
with Guikit.Startup_Report;
with Guikit.Vulkan;

--  Structural framebuffer-analysis tests. These exercise the pure, GPU-free
--  analysis on synthetic in-memory RGBA buffers: a blank frame must fail, a
--  frame with distinct top/middle/bottom bands and scattered ink must pass,
--  and a frame with one empty band must fail. No display or Vulkan is needed.
package body Guikit_Suite.Frame_Analysis is

   use AUnit.Assertions;
   use Guikit.Frame_Analysis;
   use type Interfaces.Unsigned_8;

   Frame_Width  : constant := 64;
   Frame_Height : constant := 96;
   --  96 rows split cleanly into three 32-row bands.

   subtype Sample_Buffer is Byte_Array (1 .. Frame_Width * Frame_Height * 4);

   type Frame_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding function Name (T : Frame_Test_Case) return AUnit.Message_String;
   overriding procedure Register_Tests (T : in out Frame_Test_Case);

   procedure Test_Uniform_Frame_Fails (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Identical_Icons_Share_A_Tile (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Page_Sized_Images_Keep_Their_Size (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Shared_Tile_Id_Shares_Pictures (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Banded_Frame_Passes (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Empty_Band_Fails (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Device_Preference (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Startup_Description (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Region_Ink_Detection (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Region_Clamping (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Icon_Definitions_Come_From_The_Host (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Overlay_Drawn_Without_Text (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Overlay_Levels (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Command_Looks (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  Write one RGBA pixel into Buffer at column X, row Y.
   procedure Set_Pixel
     (Buffer : in out Sample_Buffer;
      X, Y   : Natural;
      Red, Green, Blue : Interfaces.Unsigned_8)
   is
      Base : constant Positive := ((Y * Frame_Width) + X) * 4 + 1;
   begin
      Buffer (Base) := Red;
      Buffer (Base + 1) := Green;
      Buffer (Base + 2) := Blue;
      Buffer (Base + 3) := 255;
   end Set_Pixel;

   --  Fill the whole buffer with a single background color.
   procedure Fill_Background
     (Buffer : in out Sample_Buffer;
      Red, Green, Blue : Interfaces.Unsigned_8) is
   begin
      for Y in 0 .. Frame_Height - 1 loop
         for X in 0 .. Frame_Width - 1 loop
            Set_Pixel (Buffer, X, Y, Red, Green, Blue);
         end loop;
      end loop;
   end Fill_Background;

   --  Paint a run of bright ink pixels across one row of a band.
   procedure Paint_Ink_Row
     (Buffer : in out Sample_Buffer;
      Y      : Natural;
      Red, Green, Blue : Interfaces.Unsigned_8) is
   begin
      for X in 0 .. Frame_Width - 1 loop
         Set_Pixel (Buffer, X, Y, Red, Green, Blue);
      end loop;
   end Paint_Ink_Row;

   --  Fill a solid rectangle of pixels with one color.
   procedure Fill_Rect
     (Buffer : in out Sample_Buffer;
      X, Y, W, H : Natural;
      Red, Green, Blue : Interfaces.Unsigned_8) is
   begin
      for Row in Y .. Y + H - 1 loop
         for Column in X .. X + W - 1 loop
            Set_Pixel (Buffer, Column, Row, Red, Green, Blue);
         end loop;
      end loop;
   end Fill_Rect;

   procedure Test_Device_Preference (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      use Guikit.Vulkan;
      Discrete   : constant Positive := Device_Preference (2, "NVIDIA GeForce RTX 4060");
      Integrated : constant Positive := Device_Preference (1, "Intel(R) UHD Graphics");
      Virtual    : constant Positive := Device_Preference (3, "Virtual GPU");
      Translated : constant Positive :=
        Device_Preference (1, "Microsoft Direct3D12 (Intel(R) UHD Graphics)");
      Software   : constant Positive := Device_Preference (4, "llvmpipe (LLVM 19.1.0, 256 bits)");
      Warp       : constant Positive :=
        Device_Preference (4, "Microsoft Direct3D12 (Microsoft Basic Render Driver)");
   begin
      Assert (Discrete > Integrated, "a separate card before built-in graphics");
      Assert (Integrated > Virtual, "built-in graphics before a virtual GPU");
      Assert (Virtual > Translated, "a native driver before a Direct3D 12 translation of one");
      Assert (Translated > Software, "a translated GPU before a software renderer");
      Assert (Software = Warp, "every software renderer is last");
      Assert (Device_Preference (2, "") = Discrete, "a short or empty name is judged by its kind");
   end Test_Device_Preference;

   procedure Test_Startup_Description (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Renderer : Guikit.Vulkan.Vulkan_Renderer;
      Text     : constant String := Guikit.Startup_Report.Describe (Renderer);

      function Has (Part : String) return Boolean is
        (for some Index in Text'First .. Text'Last - Part'Length + 1 =>
            Text (Index .. Index + Part'Length - 1) = Part);
   begin
      Assert (Has ("last VULKAN_NOT_INITIALIZED"), "the last outcome is named: " & Text);
      Assert (Has ("frame 0x0"), "the frame size is given: " & Text);
      Assert (Has ("presented 0, skipped 0, failed 0"), "the frames are counted: " & Text);
      Assert (Has ("swapchain no"), "what is not ready is said: " & Text);
   end Test_Startup_Description;

   overriding function Name (T : Frame_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("guikit framebuffer structural analysis");
   end Name;

   overriding procedure Register_Tests (T : in out Frame_Test_Case) is
   begin
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Uniform_Frame_Fails'Access, "a uniform blank frame fails the structural check");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Banded_Frame_Passes'Access, "a banded frame with scattered ink passes");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Empty_Band_Fails'Access, "a frame with one empty band fails");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Device_Preference'Access,
         "a real GPU is preferred to a Direct3D 12 translation and a software renderer");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Startup_Description'Access, "a renderer's state is described for the start-up report");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Region_Ink_Detection'Access,
         "an inked rectangle reports high region ink; a background region reports none");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Region_Clamping'Access,
         "region checks clamp safely for out-of-range and empty rectangles");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Identical_Icons_Share_A_Tile'Access,
         "icons that would rasterize alike share one atlas tile, unlike ones do not");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Page_Sized_Images_Keep_Their_Size'Access,
         "a page-sized image keeps its size in the icon atlas, and images shrink to fit its budget");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Shared_Tile_Id_Shares_Pictures'Access,
         "icons carrying pixels share a tile when they name the same identity");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Icon_Definitions_Come_From_The_Host'Access,
         "guikit has no icons of its own: definitions come from the host's source");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Command_Looks'Access,
         "a look slants a glyph about its pivot, turns one and fades a rectangle, by index");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Overlay_Drawn_Without_Text'Access,
         "an overlay panel is drawn even when the frame's text could not be built");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Overlay_Levels'Access, "each overlay level is drawn whole before the next");
   end Register_Tests;

   --  A host's icon source holding two icons in a producer-tagged header:
   --  "probe", a filled square, and "wedge", the square's upper left half.
   function Probe_Source
     (Icon_Id    : String;
      Theme_Name : String)
      return String
   is
      pragma Unreferenced (Theme_Name);
   begin
      if Icon_Id = "probe" then
         return "host-icon-v1" & ASCII.LF & "name=probe" & ASCII.LF & "grid=4" & ASCII.LF
           & "rect=0,0,4,4,base" & ASCII.LF;
      elsif Icon_Id = "wedge" then
         return "host-icon-v1" & ASCII.LF & "name=wedge" & ASCII.LF & "grid=4" & ASCII.LF
           & "rect=0,0,1,1,accent" & ASCII.LF & "tri=0,0,4,0,0,4,accent" & ASCII.LF;
      end if;
      return "";
   end Probe_Source;

   --  Guikit draws only what its host defines: with no source registered
   --  there is no icon at all (no application's icons are built in), and a
   --  registered source answers for exactly its own. The format header is
   --  the neutral format name, alone or after a producer's prefix.
   --  A look slants a glyph: its top edge right and its bottom left of
   --  the pivot, by the skew times their heights above it; and fades a
   --  rectangle. Commands not listed are drawn plainly.
   procedure Test_Command_Looks (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Boxes   : Guikit.Draw.Rectangle_Command_Vectors.Vector;
      None    : Guikit.Draw.Rectangle_Command_Vectors.Vector;
      No_Tri  : Guikit.Draw.Triangle_Command_Vectors.Vector;
      No_Icon : Guikit.Draw.Icon_Command_Vectors.Vector;
      Text    : Guikit.Draw.Text_Render_Result :=
        (Status => Guikit.Draw.Text_Render_Success, Atlas_Width => 64, Atlas_Height => 64, others => <>);
      Layout  : Guikit.Draw.Layout_Metrics;
      --  A clip-space X back in pixels.
      function Pixel (Clip : Float) return Float is ((Clip + 1.0) / 2.0 * 100.0);
   begin
      Layout.Width := 100;
      Layout.Height := 100;
      Boxes.Append (Guikit.Draw.Rectangle_Command'(X => 0, Y => 0, Width => 10, Height => 10, others => <>));
      Boxes.Append (Guikit.Draw.Rectangle_Command'(X => 20, Y => 0, Width => 10, Height => 10, others => <>));
      Text.Glyphs.Append (Guikit.Draw.Glyph_Command'(X => 40.0, Y => 40.0, Width => 10.0, Height => 20.0,
                                                     others => <>));
      Text.Glyphs.Append (Guikit.Draw.Glyph_Command'(X => 60.0, Y => 40.0, Width => 10.0, Height => 20.0,
                                                     U0 => 0.1, V0 => 0.2, U1 => 0.3, V1 => 0.4,
                                                     others => <>));
      Text.Rectangle_Looks.Append (Guikit.Draw.Command_Look'(Index => 2, Alpha => 0.5, others => <>));
      Text.Glyph_Looks.Append (Guikit.Draw.Command_Look'(Index => 1, Skew => 0.25, Pivot_Y => 50.0, Alpha => 1.0,
                                                                  Turned => False));
      Text.Glyph_Looks.Append (Guikit.Draw.Command_Look'(Index => 2, Turned => True, others => <>));
      declare
         Batch : constant Guikit.Vulkan.Submission_Batch :=
           Guikit.Vulkan.Build_Submission
             (Rectangles => Boxes, Triangles => No_Tri, Icons => No_Icon, Overlay_Rectangles => None,
              Layout => Layout, Theme => Guikit.Draw.Theme_Dark, Text => Text);
         function At_Vertex (I : Positive) return Guikit.Vulkan.Vertex is (Batch.Vertices (I));
      begin
         Assert (Natural (Batch.Vertices.Length) = 24, "four quads:" & Batch.Vertices.Length'Image);
         Assert (At_Vertex (1).Alpha = 1.0 and then At_Vertex (7).Alpha = 0.5, "the second box faded");
         --  The first glyph: top (10 above the pivot) 2.5 right, bottom
         --  (10 below) 2.5 left.
         Assert (abs (Pixel (At_Vertex (13).X) - 42.5) < 0.01 and then abs (Pixel (At_Vertex (18).X) - 37.5) < 0.01,
                 "the glyph slanted:" & Pixel (At_Vertex (13).X)'Image & Pixel (At_Vertex (18).X)'Image);
         Assert (abs (Pixel (At_Vertex (19).X) - 60.0) < 0.01 and then abs (Pixel (At_Vertex (24).X) - 60.0) < 0.01,
                 "the other upright");
         --  The second turned a quarter turn clockwise: its box unchanged,
         --  the picture's bottom left at the box's top left, its top left
         --  at the top right, its top right at the bottom right.
         Assert (abs (Pixel (At_Vertex (20).X) - 70.0) < 0.01 and then abs (Pixel (At_Vertex (24).X) - 60.0) < 0.01,
                 "the turned glyph's box");
         Assert (At_Vertex (19).U = 0.1 and then At_Vertex (19).V = 0.4, "turned: top left shows the bottom left");
         Assert (At_Vertex (20).U = 0.1 and then At_Vertex (20).V = 0.2, "turned: top right shows the top left");
         Assert (At_Vertex (21).U = 0.3 and then At_Vertex (21).V = 0.2, "turned: bottom right shows the top right");
         Assert (At_Vertex (24).U = 0.3 and then At_Vertex (24).V = 0.4, "turned: bottom left shows the bottom right");
      end;
   end Test_Command_Looks;

   procedure Test_Overlay_Drawn_Without_Text (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      None    : Guikit.Draw.Rectangle_Command_Vectors.Vector;
      Panel   : Guikit.Draw.Rectangle_Command_Vectors.Vector;
      No_Tri  : Guikit.Draw.Triangle_Command_Vectors.Vector;
      No_Icon : Guikit.Draw.Icon_Command_Vectors.Vector;
      --  The fonts did not load: the text result is not a success.
      Text    : constant Guikit.Draw.Text_Render_Result :=
        (Status => Guikit.Draw.Text_Render_Font_Not_Loaded, others => <>);
      Layout  : Guikit.Draw.Layout_Metrics;
   begin
      Layout.Width := 100;
      Layout.Height := 100;
      Panel.Append (Guikit.Draw.Rectangle_Command'(X => 10, Y => 10, Width => 50, Height => 50, others => <>));
      declare
         Batch : constant Guikit.Vulkan.Submission_Batch :=
           Guikit.Vulkan.Build_Submission
             (Rectangles         => None,
              Triangles          => No_Tri,
              Icons              => No_Icon,
              Overlay_Rectangles => Panel,
              Layout             => Layout,
              Theme              => Guikit.Draw.Theme_Dark,
              Text               => Text);
      begin
         Assert
           (Batch.Overlay_Vertex_Count = 6 and then Natural (Batch.Vertices.Length) = 6,
            "the overlay panel's quad is emitted:" & Batch.Overlay_Vertex_Count'Image);
      end;
   end Test_Overlay_Drawn_Without_Text;

   --  Two stacking levels in the overlay: the higher level's rectangle comes
   --  after the lower level's glyph, so it covers it; without levels, all
   --  rectangles come first.
   procedure Test_Overlay_Levels (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      None    : Guikit.Draw.Rectangle_Command_Vectors.Vector;
      Panels  : Guikit.Draw.Rectangle_Command_Vectors.Vector;
      No_Tri  : Guikit.Draw.Triangle_Command_Vectors.Vector;
      No_Icon : Guikit.Draw.Icon_Command_Vectors.Vector;
      Text    : Guikit.Draw.Text_Render_Result := (Status => Guikit.Draw.Text_Render_Success, others => <>);
      Layout  : Guikit.Draw.Layout_Metrics;
      Low     : constant Guikit.Draw.Render_Color := Guikit.Draw.Accent_Gold_Color;
      High    : constant Guikit.Draw.Render_Color := Guikit.Draw.Accent_Blue_Color;
      Ink     : constant Guikit.Draw.Render_Color := Guikit.Draw.Text_Color;
      use type Guikit.Draw.Render_Color;

      function Order return String is
         Batch : constant Guikit.Vulkan.Submission_Batch :=
           Guikit.Vulkan.Build_Submission
             (Rectangles => None, Triangles => No_Tri, Icons => No_Icon, Overlay_Rectangles => Panels,
              Layout => Layout, Theme => Guikit.Draw.Theme_Dark, Text => Text);
         Result : String (1 .. Natural (Batch.Vertices.Length) / 6);
      begin
         for Q in Result'Range loop
            declare
               V : constant Guikit.Vulkan.Vertex := Batch.Vertices ((Q - 1) * 6 + 1);
            begin
               Result (Q) := (if V.Textured then 'g' elsif V.Color = High then 'H' elsif V.Color = Low then 'L'
                              else '?');
            end;
         end loop;
         return Result;
      end Order;
   begin
      Layout.Width := 100;
      Layout.Height := 100;
      Panels.Append (Guikit.Draw.Rectangle_Command'(X => 10, Y => 10, Width => 50, Height => 50, Color => Low));
      Panels.Append (Guikit.Draw.Rectangle_Command'(X => 20, Y => 20, Width => 50, Height => 50, Color => High));
      Text.Overlay_Glyphs.Append
        (Guikit.Draw.Glyph_Command'(X => 15.0, Y => 15.0, Width => 5.0, Height => 5.0, Color => Ink, others => <>));
      Text.Overlay_Glyphs.Append
        (Guikit.Draw.Glyph_Command'(X => 25.0, Y => 25.0, Width => 5.0, Height => 5.0, Color => Ink, others => <>));
      Assert (Order = "LHgg", "one level: rectangles first, got " & Order);
      Text.Overlay_Levels.Append (Guikit.Draw.Overlay_Level'(Rectangles => 1, Icons => 0, Glyphs => 1));
      Assert (Order = "LgHg", "two levels, the rest the second, got " & Order);
      Text.Overlay_Levels.Append (Guikit.Draw.Overlay_Level'(Rectangles => 2, Icons => 0, Glyphs => 1));
      Assert (Order = "LgHg", "two levels, both given, got " & Order);
      Text.Overlay_Levels.Clear;
      Text.Overlay_Levels.Append (Guikit.Draw.Overlay_Level'(Rectangles => 0, Icons => 0, Glyphs => 2));
      Assert (Order = "ggLH", "the glyphs below, got " & Order);
   end Test_Overlay_Levels;

   procedure Test_Icon_Definitions_Come_From_The_Host (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Body_Text : constant String :=
        "name=square" & ASCII.LF & "grid=2" & ASCII.LF & "rect=0,0,2,2,accent" & ASCII.LF;
   begin
      Guikit.Draw.Set_Icon_Asset_Source (null);
      Assert (Guikit.Draw.Icon_Asset_Text ("folder", "") = "",
              "without a source guikit has no folder icon");
      Assert (Guikit.Draw.Icon_Asset_Text ("toolbar-home", "files-high-contrast") = "",
              "without a source guikit has no toolbar icon");

      Guikit.Draw.Set_Icon_Asset_Source (Probe_Source'Access);
      Assert (Guikit.Draw.Parse_Icon_Asset (Guikit.Draw.Icon_Asset_Text ("probe", "any")).Valid,
              "a registered source's icon is served and parses");
      Assert (Guikit.Draw.Icon_Asset_Text ("folder", "") = "",
              "a registered source answers only for its own icons");

      --  The probe is all base-role colour: its tile is drawn in the colour the
      --  command names, or the neutral grey when it names none.
      declare
         function Atlas_Of (Icon : Guikit.Draw.Icon_Command) return Guikit.Draw.Byte_Vectors.Vector is
            No_Rectangles : Guikit.Draw.Rectangle_Command_Vectors.Vector;
            No_Triangles  : Guikit.Draw.Triangle_Command_Vectors.Vector;
            No_Text       : Guikit.Draw.Text_Render_Result;
            Layout        : Guikit.Draw.Layout_Metrics;
            Icons         : Guikit.Draw.Icon_Command_Vectors.Vector;
         begin
            Icons.Append (Icon);
            return Guikit.Vulkan.Build_Submission
              (Rectangles         => No_Rectangles,
               Triangles          => No_Triangles,
               Icons              => Icons,
               Overlay_Rectangles => No_Rectangles,
               Layout             => Layout,
               Theme              => Guikit.Draw.Theme_Dark,
               Text               => No_Text).Icon_Atlas_Pixels.To_Vector;
         end Atlas_Of;

         function First_Pixel (Icon : Guikit.Draw.Icon_Command) return Guikit.Draw.Icon_Rgb is
            Pixels : constant Guikit.Draw.Byte_Vectors.Vector := Atlas_Of (Icon);
         begin
            Assert (Natural (Pixels.Length) >= 3, "the icon is rasterized into an atlas");
            return (R => Pixels (Pixels.First_Index),
                    G => Pixels (Pixels.First_Index + 1),
                    B => Pixels (Pixels.First_Index + 2));
         end First_Pixel;

         function Named (Id : String) return Guikit.Draw.Icon_Command is
           (X => 0, Y => 0, Size => 64, Icon_Id => Ada.Strings.Unbounded.To_Unbounded_String (Id), others => <>);

         Tint : constant Guikit.Draw.Icon_Rgb := (R => 10, G => 20, B => 30);
         use type Guikit.Draw.Icon_Rgb;
      begin
         Assert (First_Pixel ((Named ("probe") with delta Base_Color => Tint)) = Tint,
                 "an asset's base shapes take the command's base colour");
         Assert (First_Pixel (Named ("probe")) = (R => 184, G => 190, B => 198),
                 "and the neutral grey by default");
         Assert (First_Pixel ((Named ("wedge") with delta Accent_Color => Tint)) = Tint,
                 "an asset's triangles are drawn too, an accent in the command's accent colour");
         declare
            Pixels : constant Guikit.Draw.Byte_Vectors.Vector := Atlas_Of (Named ("wedge"));
            Side   : constant Positive := 64;

            --  How opaque the tile is at a pixel; the atlas is as wide as its one tile.
            function Alpha (X, Y : Natural) return Natural is
              (Natural (Pixels.Element (Pixels.First_Index + (Y * Side + X) * 4 + 3)));
         begin
            Assert (Alpha (10, 10) = 255 and then Alpha (Side - 5, 1) = 255 and then Alpha (1, Side - 5) = 255,
                    "the triangle is filled to its corners");
            Assert (Alpha (Side - 5, Side - 5) = 0 and then Alpha (40, 40) = 0, "and nothing beside it");
         end;
      end;
      Guikit.Draw.Set_Icon_Asset_Source (null);

      Assert (Guikit.Draw.Parse_Icon_Asset (Guikit.Draw.Icon_Format_Name & ASCII.LF & Body_Text).Valid,
              "the bare format name is a valid header");
      Assert (Guikit.Draw.Parse_Icon_Asset ("files-icon-v1" & ASCII.LF & Body_Text).Valid,
              "a producer-prefixed format name is a valid header");
      Assert (not Guikit.Draw.Parse_Icon_Asset ("-icon-v1" & ASCII.LF & Body_Text).Valid,
              "an empty producer prefix is not a header");
      Assert (not Guikit.Draw.Parse_Icon_Asset ("icon-v2" & ASCII.LF & Body_Text).Valid,
              "another format version is not a header");
   end Test_Icon_Definitions_Come_From_The_Host;

   --  The icon atlas allocates by tile, and a tile is shared by every icon that
   --  would rasterize to the same pixels. This matters beyond memory: the tile
   --  budget is fixed, and the caller abandons the whole atlas above it, so
   --  without sharing a long enough listing would take every icon off the screen
   --  rather than just the last ones.
   --
   --  Measured through the atlas width, because at icon size the tiles form a
   --  single row: the width in tiles is the number of tiles.
   --  Icons carrying their own pixels get their own tile, because a thumbnail
   --  belongs to one file. A colour glyph is the exception: the same emoji twice
   --  is the same picture, so it names an identity and the tiles collapse.
   --
   --  Without this the emoji in a listing would each take one of the 256 tiles,
   --  and a directory full of them would take every icon off the screen.
   procedure Test_Shared_Tile_Id_Shares_Pictures (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      use Ada.Strings.Unbounded;

      Tile_Size : constant := 64;
      Picture   : constant := 16;

      function With_Pixels (Identity : String) return Guikit.Draw.Icon_Command is
         Icon : Guikit.Draw.Icon_Command;
      begin
         Icon.Size := Picture;
         Icon.Thumbnail_Width := Picture;
         Icon.Thumbnail_Height := Picture;
         Icon.Shared_Tile_Id := To_Unbounded_String (Identity);

         Icon.Thumbnail_Pixels :=
           Guikit.Shared_Bytes.To_Shared
             (Guikit.Draw.Byte_Vectors.To_Vector (200, Ada.Containers.Count_Type (Picture * Picture * 4)));

         return Icon;
      end With_Pixels;

      --  How many distinct rectangles of the atlas the icons read between them.
      --
      --  Counted from the quads rather than from the atlas width: a picture now
      --  gets a tile its own size, so the sheet's width says nothing about how
      --  many tiles are on it. Two icons sharing a tile read the same rectangle,
      --  which is the property under test either way.
      function Distinct_Tiles
        (Icons : Guikit.Draw.Icon_Command_Vectors.Vector) return Natural
      is
         use type Guikit.Vulkan.Texture_Source;

         None   : Guikit.Draw.Rectangle_Command_Vectors.Vector;
         No_Tri : Guikit.Draw.Triangle_Command_Vectors.Vector;
         Text   : Guikit.Draw.Text_Render_Result;
         Layout : Guikit.Draw.Layout_Metrics;

         Batch : constant Guikit.Vulkan.Submission_Batch :=
           Guikit.Vulkan.Build_Submission
             (Rectangles         => None,
              Triangles          => No_Tri,
              Icons              => Icons,
              Overlay_Rectangles => None,
              Layout             => Layout,
              Theme              => Guikit.Draw.Theme_Dark,
              Text               => Text);

         Seen  : array (1 .. 64) of Float := [others => -1.0];
         Count : Natural := 0;
         Index : Natural := 0;
         Left  : Float := -1.0;
      begin
         --  A quad's left edge identifies its tile. Counted per quad, not per
         --  vertex value: two tiles packed side by side share the edge between
         --  them, so counting distinct edges finds one fewer than there are.
         for Vertex of Batch.Vertices loop
            if Vertex.Texture = Guikit.Vulkan.Texture_Icon_Atlas then
               if Index mod 6 = 0 then
                  Left := Vertex.U;
               elsif Vertex.U < Left then
                  Left := Vertex.U;
               end if;

               if Index mod 6 = 5 then
                  declare
                     Known : Boolean := False;
                  begin
                     for Slot in 1 .. Count loop
                        if abs (Seen (Slot) - Left) < 0.000_1 then
                           Known := True;
                        end if;
                     end loop;

                     if not Known and then Count < Seen'Length then
                        Count := Count + 1;
                        Seen (Count) := Left;
                     end if;
                  end;
               end if;

               Index := Index + 1;
            end if;
         end loop;

         return Count;
      end Distinct_Tiles;

      Same      : Guikit.Draw.Icon_Command_Vectors.Vector;
      Anonymous : Guikit.Draw.Icon_Command_Vectors.Vector;
   begin
      for Repeat in 1 .. 12 loop
         Same.Append (With_Pixels ("colour-glyph: 127881"));
      end loop;

      Assert (Distinct_Tiles (Same) = 1,
              "twelve copies of one emoji read one tile between them, got"
              & Natural'Image (Distinct_Tiles (Same)));

      --  Pixel-carrying icons that name no identity keep the old behaviour: one
      --  tile each, because two thumbnails are two different pictures.
      for Repeat in 1 .. 12 loop
         declare
            Icon : Guikit.Draw.Icon_Command := With_Pixels ("");
         begin
            Icon.Shared_Tile_Id := Null_Unbounded_String;
            Anonymous.Append (Icon);
         end;
      end loop;

      Assert (Distinct_Tiles (Anonymous) = 12,
              "twelve unnamed pictures still read twelve, got"
              & Natural'Image (Distinct_Tiles (Anonymous)));
   end Test_Shared_Tile_Id_Shares_Pictures;

   procedure Test_Page_Sized_Images_Keep_Their_Size (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);

      --  A W x H image, opaque.
      function Image (W, H : Positive) return Guikit.Draw.Icon_Command is
         Pixels : Guikit.Shared_Bytes.Byte_Vectors.Vector;
      begin
         Pixels.Append (255, Ada.Containers.Count_Type (W * H * 4));
         return (X => 0, Y => 0, Size => W, Thumbnail_Width => W, Thumbnail_Height => H,
                 Thumbnail_Pixels => Guikit.Shared_Bytes.To_Shared (Pixels), Draw_Width => W, Draw_Height => H,
                 others => <>);
      end Image;

      function Atlas_For (Icons : Guikit.Draw.Icon_Command_Vectors.Vector) return Guikit.Vulkan.Submission_Batch is
         No_Rectangles : Guikit.Draw.Rectangle_Command_Vectors.Vector;
         No_Triangles  : Guikit.Draw.Triangle_Command_Vectors.Vector;
         No_Text       : Guikit.Draw.Text_Render_Result;
         Layout        : Guikit.Draw.Layout_Metrics;
      begin
         return Guikit.Vulkan.Build_Submission
           (Rectangles => No_Rectangles, Triangles => No_Triangles, Icons => Icons,
            Overlay_Rectangles => No_Rectangles, Layout => Layout, Theme => Guikit.Draw.Theme_Dark,
            Text => No_Text);
      end Atlas_For;

      One, Two : Guikit.Draw.Icon_Command_Vectors.Vector;
   begin
      --  A page-sized image keeps its size, past the old 512-pixel tile.
      One.Append (Image (1_600, 1_200));
      declare
         Batch : constant Guikit.Vulkan.Submission_Batch := Atlas_For (One);
      begin
         Assert (Batch.Icon_Atlas_Width >= 1_600 and then Batch.Icon_Atlas_Height >= 1_200
                 and then Batch.Icon_Atlas_Bytes <= 33_554_432,
                 "a 1600 x 1200 image gets a tile of its size, got" & Batch.Icon_Atlas_Width'Image
                 & Batch.Icon_Atlas_Height'Image);
      end;
      --  Images that do not fit together at their size shrink to fit the
      --  icon atlas's budget.
      for I in 1 .. 4 loop
         Two.Append (Image (2_048, 2_048));
      end loop;
      declare
         Batch : constant Guikit.Vulkan.Submission_Batch := Atlas_For (Two);
      begin
         Assert (Batch.Icon_Atlas_Bytes in 1 .. 33_554_432,
                 "four 2048-pixel images fit the budget, got" & Batch.Icon_Atlas_Bytes'Image);
      end;
   end Test_Page_Sized_Images_Keep_Their_Size;

   procedure Test_Identical_Icons_Share_A_Tile (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      use Ada.Strings.Unbounded;

      Tile_Size : constant := 64;

      function Icon (Id : String) return Guikit.Draw.Icon_Command is
        (X => 0, Y => 0, Size => Tile_Size,
         Icon_Id => To_Unbounded_String (Id),
         others => <>);

      function Atlas_Width_For
        (Icons : Guikit.Draw.Icon_Command_Vectors.Vector) return Natural
      is
         No_Rectangles : Guikit.Draw.Rectangle_Command_Vectors.Vector;
         No_Triangles  : Guikit.Draw.Triangle_Command_Vectors.Vector;
         No_Text       : Guikit.Draw.Text_Render_Result;
         Layout        : Guikit.Draw.Layout_Metrics;
      begin
         return Guikit.Vulkan.Build_Submission
           (Rectangles         => No_Rectangles,
            Triangles          => No_Triangles,
            Icons              => Icons,
            Overlay_Rectangles => No_Rectangles,
            Layout             => Layout,
            Theme              => Guikit.Draw.Theme_Dark,
            Text               => No_Text).Icon_Atlas_Width;
      end Atlas_Width_For;

      Same      : Guikit.Draw.Icon_Command_Vectors.Vector;
      Different : Guikit.Draw.Icon_Command_Vectors.Vector;
   begin
      for Row in 1 .. 40 loop
         Same.Append (Icon ("folder"));
      end loop;

      Assert (Atlas_Width_For (Same) = Tile_Size,
              "forty rows of the same folder icon need one tile, got"
              & Natural'Image (Atlas_Width_For (Same) / Tile_Size));

      --  The sharing must be by identity, not a blanket collapse: three ids are
      --  three tiles however often each is drawn.
      Different.Append (Icon ("folder"));
      Different.Append (Icon ("folder"));
      Different.Append (Icon ("text-x-generic"));
      Different.Append (Icon ("folder"));
      Different.Append (Icon ("image-x-generic"));
      Different.Append (Icon ("text-x-generic"));

      Assert (Atlas_Width_For (Different) = 3 * Tile_Size,
              "three distinct icons need three tiles, got"
              & Natural'Image (Atlas_Width_For (Different) / Tile_Size));

      --  The backend knows no icon names: whether it draws an icon, and in
      --  which base colour, is what the command says.
      declare
         Placed : Guikit.Draw.Icon_Command := Icon ("toolbar-home");
         Blue   : Guikit.Draw.Icon_Command := Icon ("folder");
         Mixed  : Guikit.Draw.Icon_Command_Vectors.Vector;
         Named  : Guikit.Draw.Icon_Command_Vectors.Vector;
         Tinted : Guikit.Draw.Icon_Command_Vectors.Vector;
      begin
         Placed.Class := Guikit.Draw.Placed_Icon;
         Mixed.Append (Icon ("folder"));
         Mixed.Append (Placed);
         Assert (Atlas_Width_For (Mixed) = Tile_Size, "an icon the host placed itself takes no atlas tile");

         Named.Append (Icon ("folder"));
         Named.Append (Icon ("toolbar-home"));
         Assert (Atlas_Width_For (Named) = 2 * Tile_Size,
                 "an id says nothing about how an icon is drawn: any id gets its tile");

         Blue.Base_Color := (R => 82, G => 128, B => 209);
         Tinted.Append (Icon ("folder"));
         Tinted.Append (Blue);
         Assert (Atlas_Width_For (Tinted) = 2 * Tile_Size, "one asset in two base colours is two tiles");
      end;
   end Test_Identical_Icons_Share_A_Tile;

   procedure Test_Uniform_Frame_Fails (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Buffer  : Sample_Buffer;
      Metrics : Frame_Metrics;
   begin
      Fill_Background (Buffer, 60, 60, 60);
      Metrics := Analyze (Buffer, Frame_Width, Frame_Height);
      Assert (Metrics.Analyzed, "uniform frame is analyzed");
      Assert (Metrics.Distinct_Colors = 1, "uniform frame has one distinct color");
      Assert (Metrics.Background_Fraction >= 0.999, "uniform frame background covers the whole frame");
      Assert (Metrics.Ink_Pixels = 0, "uniform frame has no ink");
      Assert (not Passed (Metrics), "a uniform blank frame must not pass");
   end Test_Uniform_Frame_Fails;

   procedure Test_Banded_Frame_Passes (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Buffer  : Sample_Buffer;
      Metrics : Frame_Metrics;
   begin
      Fill_Background (Buffer, 30, 30, 40);
      --  Top band (rows 0..31): white ink rows.
      Paint_Ink_Row (Buffer, 4, 255, 255, 255);
      Paint_Ink_Row (Buffer, 12, 255, 255, 255);
      Paint_Ink_Row (Buffer, 20, 255, 255, 255);
      --  Middle band (rows 32..63): red ink rows.
      Paint_Ink_Row (Buffer, 36, 220, 40, 40);
      Paint_Ink_Row (Buffer, 44, 220, 40, 40);
      Paint_Ink_Row (Buffer, 52, 220, 40, 40);
      --  Bottom band (rows 64..95): green ink rows.
      Paint_Ink_Row (Buffer, 68, 40, 200, 60);
      Paint_Ink_Row (Buffer, 76, 40, 200, 60);
      Paint_Ink_Row (Buffer, 84, 40, 200, 60);

      Metrics := Analyze (Buffer, Frame_Width, Frame_Height);
      Assert (Metrics.Analyzed, "banded frame is analyzed");
      Assert (Metrics.Distinct_Colors >= 4, "banded frame exposes several distinct colors");
      Assert (Metrics.Background_Fraction < 1.0, "background does not cover the whole banded frame");
      Assert (Metrics.Ink_Pixels > 0, "banded frame contains ink");
      Assert (All_Bands_Have_Content (Metrics), "every band of the frame holds content");
      Assert (Bands_With_Content (Metrics) = 3, "all three bands report content");
      Assert (Passed (Metrics), "a banded frame with scattered ink must pass");
   end Test_Banded_Frame_Passes;

   procedure Test_Empty_Band_Fails (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Buffer  : Sample_Buffer;
      Metrics : Frame_Metrics;
   begin
      Fill_Background (Buffer, 30, 30, 40);
      --  Top band: white ink.
      Paint_Ink_Row (Buffer, 4, 255, 255, 255);
      Paint_Ink_Row (Buffer, 12, 255, 255, 255);
      Paint_Ink_Row (Buffer, 20, 255, 255, 255);
      --  Middle band (rows 32..63): left entirely as background (missing region).
      --  Bottom band: green ink.
      Paint_Ink_Row (Buffer, 68, 40, 200, 60);
      Paint_Ink_Row (Buffer, 76, 40, 200, 60);
      Paint_Ink_Row (Buffer, 84, 40, 200, 60);

      Metrics := Analyze (Buffer, Frame_Width, Frame_Height);
      Assert (Metrics.Analyzed, "frame with an empty band is analyzed");
      Assert (not All_Bands_Have_Content (Metrics), "the empty middle band reports no content");
      Assert (Bands_With_Content (Metrics) = 2, "only two bands hold content");
      Assert (not Passed (Metrics), "a frame with a missing region must not pass");
   end Test_Empty_Band_Fails;

   procedure Test_Region_Ink_Detection (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Buffer : Sample_Buffer;
      Inked_Rect_X : constant := 8;
      Inked_Rect_Y : constant := 40;
      Inked_Rect_W : constant := 24;
      Inked_Rect_H : constant := 16;
      Ink_Fraction    : Float;
      Background_Fraction : Float;
   begin
      --  A frame whose background dominates, with one bright solid rectangle
      --  painted in the middle band. The rectangle's own rectangle must read as
      --  almost fully inked, while a same-size rectangle over plain background
      --  reads as empty.
      Fill_Background (Buffer, 30, 30, 40);
      Fill_Rect
        (Buffer, Inked_Rect_X, Inked_Rect_Y, Inked_Rect_W, Inked_Rect_H,
         240, 240, 250);

      Ink_Fraction :=
        Region_Ink_Fraction
          (Buffer, Frame_Width, Frame_Height,
           X => Inked_Rect_X, Y => Inked_Rect_Y,
           W => Inked_Rect_W, H => Inked_Rect_H);
      Assert (Ink_Fraction > 0.9,
              "a rectangle painted with ink reports a near-full ink fraction");
      Assert
        (Region_Has_Ink
           (Buffer, Frame_Width, Frame_Height,
            X => Inked_Rect_X, Y => Inked_Rect_Y,
            W => Inked_Rect_W, H => Inked_Rect_H),
         "an inked rectangle is reported as holding ink");

      --  A background-only rectangle in the top band, well clear of the ink.
      Background_Fraction :=
        Region_Ink_Fraction
          (Buffer, Frame_Width, Frame_Height,
           X => 0, Y => 0, W => 16, H => 16);
      Assert (Background_Fraction < 0.01,
              "a background-only region reports essentially no ink");
      Assert
        (not Region_Has_Ink
           (Buffer, Frame_Width, Frame_Height,
            X => 0, Y => 0, W => 16, H => 16),
         "a background-only region is not reported as holding ink");
   end Test_Region_Ink_Detection;

   procedure Test_Region_Clamping (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Buffer : Sample_Buffer;
   begin
      Fill_Background (Buffer, 30, 30, 40);
      --  Ink pixels touching the far bottom-right corner, so a rectangle that
      --  overhangs the frame edge still clamps onto real inked pixels.
      Fill_Rect
        (Buffer, Frame_Width - 8, Frame_Height - 8, 8, 8, 250, 250, 250);

      --  A rectangle whose origin is outside the frame yields no ink.
      Assert
        (Region_Ink_Fraction
           (Buffer, Frame_Width, Frame_Height,
            X => Frame_Width, Y => 0, W => 10, H => 10) = 0.0,
         "a region starting outside the frame yields zero ink");

      --  A zero-area rectangle yields no ink.
      Assert
        (Region_Ink_Fraction
           (Buffer, Frame_Width, Frame_Height,
            X => 4, Y => 4, W => 0, H => 0) = 0.0,
         "an empty region yields zero ink");

      --  A rectangle overhanging the bottom-right edge clamps to the frame and
      --  still detects the inked corner rather than reading out of bounds.
      Assert
        (Region_Has_Ink
           (Buffer, Frame_Width, Frame_Height,
            X => Frame_Width - 8, Y => Frame_Height - 8, W => 64, H => 64),
         "a rectangle overhanging the frame edge clamps and finds corner ink");

      --  A malformed (too small) buffer for the stated dimensions yields no ink.
      declare
         Tiny : constant Byte_Array (1 .. 16) := [others => 0];
      begin
         Assert
           (Region_Ink_Fraction
              (Tiny, Frame_Width, Frame_Height,
               X => 0, Y => 0, W => 4, H => 4) = 0.0,
            "a buffer too small for the stated dimensions yields zero ink");
      end;
   end Test_Region_Clamping;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := new AUnit.Test_Suites.Test_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Frame_Test_Case));
      return Result;
   end Suite;

end Guikit_Suite.Frame_Analysis;
