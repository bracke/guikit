with Ada.Strings.Unbounded;

with AUnit;
with AUnit.Assertions;
with AUnit.Test_Cases;

with Guikit.Segmented;
with Guikit.Draw;

--  Exercises the stateless segmented control: cell hit-testing across a region
--  and a headless Build_Frame that emits draw commands, tooltips and one
--  accessibility node per cell with the active cell marked selected.
package body Guikit_Suite.Segmented is

   use AUnit.Assertions;
   use Ada.Strings.Unbounded;
   package SG renames Guikit.Segmented;

   type Seg_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding function Name (T : Seg_Test_Case) return AUnit.Message_String;
   overriding procedure Register_Tests (T : in out Seg_Test_Case);

   procedure Test_Cell_At (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Build_Frame (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Line_Height_Scaling (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Pictured (T : in out AUnit.Test_Cases.Test_Case'Class);

   function Sample return SG.Segment_Vectors.Vector is
      V : SG.Segment_Vectors.Vector;
   begin
      V.Append (SG.Segment'(Label => To_Unbounded_String ("Small"),
                            Tooltip => To_Unbounded_String ("Small icons"), others => <>));
      V.Append (SG.Segment'(Label => To_Unbounded_String ("Large"), others => <>));
      V.Append (SG.Segment'(Label => To_Unbounded_String ("Details"), others => <>));
      return V;
   end Sample;

   overriding function Name (T : Seg_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("guikit segmented control");
   end Name;

   procedure Test_Boundaries (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Segs : constant SG.Segment_Vectors.Vector := Sample;
      R : Guikit.Draw.Rectangle_Command_Vectors.Vector;
      Text : Guikit.Draw.Text_Command_Vectors.Vector;
      Tips : Guikit.Draw.Tooltip_Command_Vectors.Vector;
      Nodes : Guikit.Draw.Accessibility_Node_Vectors.Vector;
      X, W : Natural;
   begin
      for Width in 0 .. 64 loop
         Nodes.Clear;
         SG.Build_Frame (Segs, 1, 5, 0, Width, 20, 100, 20, 20, -1, -1, -1, R, Text, Tips, Nodes);
         for I in 1 .. Segs.Last_Index loop
            SG.Cell_Bounds (Segs, 5, Width, 20, I, X, W);
            Assert (Nodes (I).X = X and then Nodes (I).Width = W, "one geometry");
            for Pixel in X .. X + W - 1 loop
               Assert (SG.Cell_At (Segs, 5, Width, 20, Pixel) = I, "cell hit");
            end loop;
         end loop;
      end loop;
   end Test_Boundaries;

   overriding procedure Register_Tests (T : in out Seg_Test_Case) is
   begin
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Cell_At'Access, "Cell_At maps a coordinate to a cell and 0 outside the region");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Build_Frame'Access, "Build_Frame emits cells, tooltips, and a selected accessibility node");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Line_Height_Scaling'Access, "a cell's padding and its label's inset scale with the line height");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Pictured'Access, "a pictured cell is a picture wide, sets no label and keeps its name");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Boundaries'Access, "measured, drawn and clickable boundaries always agree");
   end Register_Tests;

   procedure Test_Cell_At (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Segs : constant SG.Segment_Vectors.Vector := Sample;
      SX1, SW1, SX3, SW3, CX, CW : Natural;
      Covered : Natural := 0;
   begin
      --  Hit-testing walks the same variable layout the renderer draws.
      Assert (SG.Cell_At (Segs, 0, 300, 20, 0) = 1, "the left edge is cell 1");
      Assert (SG.Cell_At (Segs, 0, 300, 20, 299) = 3, "the last pixel is cell 3");
      Assert (SG.Cell_At (Segs, 0, 300, 20, 300) = 0, "the right edge is exclusive");
      Assert (SG.Cell_At (Segs, 0, 300, 20, -1) = 0, "a coordinate left of the region is no cell");

      --  A round trip: the midpoint of each cell hit-tests back to that cell.
      for Cell in 1 .. 3 loop
         SG.Cell_Bounds (Segs, 0, 300, 20, Cell, CX, CW);
         Assert (SG.Cell_At (Segs, 0, 300, 20, CX + CW / 2) = Cell, "a cell midpoint hit-tests to itself");
         Covered := Covered + CW;
      end loop;
      Assert (Covered = 300, "the cells tile the region exactly");

      --  Variable width: the longer label ("Details") gets a wider cell than
      --  the shorter one ("Small").
      SG.Cell_Bounds (Segs, 0, 300, 20, 1, SX1, SW1);
      SG.Cell_Bounds (Segs, 0, 300, 20, 3, SX3, SW3);
      Assert (SW3 > SW1, "the longer label gets the wider cell");
   end Test_Cell_At;

   procedure Test_Build_Frame (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Rects : Guikit.Draw.Rectangle_Command_Vectors.Vector;
      Text  : Guikit.Draw.Text_Command_Vectors.Vector;
      Tips  : Guikit.Draw.Tooltip_Command_Vectors.Vector;
      Nodes : Guikit.Draw.Accessibility_Node_Vectors.Vector;
      Selected_Count : Natural := 0;
   begin
      SG.Build_Frame (Sample, Active => 3, Region_X => 0, Region_Y => 0, Region_Width => 300,
                      Region_Height => 24, Clip_Width => 300, Clip_Height => 24, Line_Height => 20,
                      Hover_X => -1, Hover_Y => -1,
                      Rectangles => Rects, Text => Text, Tooltips => Tips, Accessibility => Nodes);
      --  Connected control: three cell fills + two interior dividers + a single
      --  four-edge outer border = 9 rectangles (per-cell borders would give 15).
      Assert (Natural (Rects.Length) = 9,
              "three cells emit three fills, two shared dividers, and one outer border");
      Assert (not Text.Is_Empty, "Build_Frame emits the cell labels");
      Assert (Natural (Tips.Length) = 1, "only the tooltip-bearing cell emits a tooltip");
      Assert (Natural (Nodes.Length) = 3, "each cell emits one accessibility node");
      for N of Nodes loop
         if N.Selected then
            Selected_Count := Selected_Count + 1;
         end if;
      end loop;
      Assert (Selected_Count = 1, "exactly the active cell is marked selected");

      --  The label is centred within its (stretched) cell: equal gaps on each
      --  side, and inset further than the old fixed left padding.
      declare
         CX, CW : Natural;
         L      : constant Guikit.Draw.Text_Command := Text.Element (1);
      begin
         SG.Cell_Bounds (Sample, 0, 300, 20, 1, CX, CW);
         declare
            LG : constant Integer := Integer (L.X) - Integer (CX);
            RG : constant Integer := Integer (CX + CW) - Integer (L.X + L.Width);
         begin
            Assert (LG > 4, "the label is inset past the old left padding (it is centred)");
            Assert (abs (LG - RG) <= 1, "the label sits horizontally centred in its cell");
         end;
      end;

      --  Label_Inset overrides the vertical centring: labels sit at Region_Y plus
      --  the inset while the cells still fill the region height.
      declare
         R2 : Guikit.Draw.Rectangle_Command_Vectors.Vector;
         T2 : Guikit.Draw.Text_Command_Vectors.Vector;
         P2 : Guikit.Draw.Tooltip_Command_Vectors.Vector;
         N2 : Guikit.Draw.Accessibility_Node_Vectors.Vector;
      begin
         SG.Build_Frame (Sample, Active => 3, Region_X => 0, Region_Y => 100, Region_Width => 300,
                         Region_Height => 40, Clip_Width => 300, Clip_Height => 400, Line_Height => 20,
                         Hover_X => -1, Hover_Y => -1, Label_Inset => 3,
                         Rectangles => R2, Text => T2, Tooltips => P2, Accessibility => N2);
         Assert (T2.Element (1).Y = 103, "Label_Inset places the label at Region_Y plus the inset");
      end;
   end Test_Build_Frame;

   procedure Test_Pictured (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Segs  : SG.Segment_Vectors.Vector;
      Rects : Guikit.Draw.Rectangle_Command_Vectors.Vector;
      Text  : Guikit.Draw.Text_Command_Vectors.Vector;
      Tips  : Guikit.Draw.Tooltip_Command_Vectors.Vector;
      Nodes : Guikit.Draw.Accessibility_Node_Vectors.Vector;
      Named : Natural := 0;
   begin
      Segs.Append (SG.Segment'(Label => To_Unbounded_String ("Small"), Pictured => True, others => <>));
      Segs.Append (SG.Segment'(Label => To_Unbounded_String ("A much longer name"), Pictured => True, others => <>));
      --  A picture one line high and a bottom bar button's padding (12 px at 20).
      Assert (SG.Natural_Width (Segs, 20) = 2 * (20 + 3 * 4),
              "a pictured cell is as wide as its picture needs, whatever its name:"
              & SG.Natural_Width (Segs, 20)'Image);
      SG.Build_Frame
        (Segments => Segs, Active => 1, Region_X => 0, Region_Y => 0, Region_Width => SG.Natural_Width (Segs, 20),
         Region_Height => 24, Clip_Width => 400, Clip_Height => 100, Line_Height => 20,
         Hover_X => -1, Hover_Y => -1, Rectangles => Rects, Text => Text, Tooltips => Tips,
         Accessibility => Nodes);
      Assert (Text.Is_Empty, "a pictured cell's label is not drawn");
      for Node of Nodes loop
         if To_String (Node.Name) = "Small" or else To_String (Node.Name) = "A much longer name" then
            Named := Named + 1;
         end if;
      end loop;
      Assert (Named = 2, "each pictured cell keeps its name for a screen reader");
   end Test_Pictured;

   procedure Test_Line_Height_Scaling (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);

      --  Check one line height. Cell_Adv is the text cell advance there
      --  (10 px at 20), Segment_Pad the padding on each side of a cell's label
      --  (8 at 20) and Label_Pad the inset of a label too wide to centre (4 at
      --  20). Width is the region a ten-character label overflows.
      procedure Check (LH : Positive; Cell_Adv, Segment_Pad, Label_Pad, Width : Natural) is
         Where : constant String := " at line height" & LH'Image;
         Short : SG.Segment_Vectors.Vector;
         Pair  : SG.Segment_Vectors.Vector;
         Long  : SG.Segment_Vectors.Vector;
         Rects : Guikit.Draw.Rectangle_Command_Vectors.Vector;
         Text  : Guikit.Draw.Text_Command_Vectors.Vector;
         Tips  : Guikit.Draw.Tooltip_Command_Vectors.Vector;
         Nodes : Guikit.Draw.Accessibility_Node_Vectors.Vector;
         CX, CW : Natural;
      begin
         Short.Append (SG.Segment'(Label => To_Unbounded_String ("ab"), others => <>));
         Pair.Append (SG.Segment'(Label => To_Unbounded_String ("ab"), others => <>));
         Pair.Append (SG.Segment'(Label => To_Unbounded_String ("abcd"), others => <>));
         Long.Append (SG.Segment'(Label => To_Unbounded_String ("abcdefghij"), others => <>));

         Assert (SG.Natural_Width (Short, LH) = 2 * Cell_Adv + 2 * Segment_Pad,
                 "a cell wants its label plus the scaled padding on each side" & Where);
         Assert (SG.Natural_Width (Pair, LH) = 6 * Cell_Adv + 4 * Segment_Pad,
                 "the natural width sums every cell's padded label" & Where);
         SG.Cell_Bounds (Pair, 0, SG.Natural_Width (Pair, LH), LH, 2, CX, CW);
         Assert (CX = 2 * Cell_Adv + 2 * Segment_Pad and then CW = 4 * Cell_Adv + 2 * Segment_Pad,
                 "laid out at its natural width each cell gets its padded label" & Where);

         --  A label wider than its cell is inset by the scaled label padding.
         SG.Build_Frame (Long, Active => 0, Region_X => 10, Region_Y => 0, Region_Width => Width,
                         Region_Height => LH, Clip_Width => 1000, Clip_Height => 1000, Line_Height => LH,
                         Hover_X => -1, Hover_Y => -1,
                         Rectangles => Rects, Text => Text, Tooltips => Tips, Accessibility => Nodes);
         Assert (Natural (Text.Length) = 1, "the one cell draws its label" & Where);
         Assert (Text.Element (1).X = 10 + Label_Pad,
                 "an over-wide label is inset by the scaled label padding" & Where);
         Assert (Text.Element (1).Width = Width - 2 * Label_Pad,
                 "an over-wide label is clipped one scaled padding short of each edge" & Where);
      end Check;
   begin
      Check (20, Cell_Adv => 10, Segment_Pad => 8, Label_Pad => 4, Width => 100);
      Check (30, Cell_Adv => 15, Segment_Pad => 12, Label_Pad => 6, Width => 150);
      Check (40, Cell_Adv => 20, Segment_Pad => 16, Label_Pad => 8, Width => 200);
      Assert (SG.Natural_Width (Sample, 40) = 2 * SG.Natural_Width (Sample, 20),
              "at twice the line height the whole control is exactly twice as wide");
   end Test_Line_Height_Scaling;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := new AUnit.Test_Suites.Test_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Seg_Test_Case));
      return Result;
   end Suite;

end Guikit_Suite.Segmented;
