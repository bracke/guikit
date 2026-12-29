with Guikit.Layout;
with Guikit.Widgets;

package body Guikit.Segmented is

   use Ada.Strings.Unbounded;

   --  Horizontal breathing room added to each side of a cell's measured label
   --  when computing its desired (pre-scaling) width.
   Segment_Padding : constant Natural := 8;

   --  A cell's desired width before scaling to the region: its measured label
   --  width (a pictured cell's picture, one line high and as wide) plus
   --  padding, never narrower than one line height.
   function Desired_Width (S : Segment; Line_Height : Positive) return Positive is
      Cell_W : constant Natural := Guikit.Layout.Caret_Advance_Width (Line_Height);
      Base   : constant Natural :=
        (if S.Pictured then Line_Height else Guikit.Layout.Label_Pixel_Width (To_String (S.Label), Cell_W));
      --  A pictured cell is as wide as a bottom bar's pictured view button
      --  (Guikit.Layout.Calculate_Bottom_Bar_Layout), so the switcher is the
      --  same size in every app, whichever lays it out.
      Padding : constant Natural :=
        (if S.Pictured then 3 * Guikit.Layout.Scaled (Guikit.Layout.Bottom_Bar_Padding, Line_Height)
         else 2 * Guikit.Layout.Scaled (Segment_Padding, Line_Height));
   begin
      return Positive'Max (Line_Height, Guikit.Layout.Saturating_Add (Base, Padding));
   end Desired_Width;

   --  Sum of the desired widths of the first Upto cells (0 .. length), saturating
   --  so an extreme line height cannot overflow the running total.
   function Prefix_Width
     (Segments : Segment_Vectors.Vector; Line_Height : Positive; Upto : Natural) return Natural
   is
      Sum : Natural := 0;
   begin
      for Cell in 1 .. Upto loop
         Sum := Guikit.Layout.Saturating_Add (Sum, Desired_Width (Segments.Element (Cell), Line_Height));
      end loop;
      return Sum;
   end Prefix_Width;

   function Natural_Width
     (Segments    : Segment_Vectors.Vector;
      Line_Height : Positive)
      return Natural
   is
   begin
      return Prefix_Width (Segments, Line_Height, Natural (Segments.Length));
   end Natural_Width;

   --  Convert one cumulative width to its pixel boundary. Adjacent cells
   --  share the same rounded boundary, including in very narrow regions.
   function Boundary (Offset, Total, Region_Width : Natural) return Natural is
     (if Total = 0 then 0
      else Natural (Long_Long_Integer (Offset) * Long_Long_Integer (Region_Width) / Long_Long_Integer (Total)));

   procedure Cell_Bounds
     (Segments     : Segment_Vectors.Vector;
      Region_X     : Natural;
      Region_Width : Natural;
      Line_Height  : Positive;
      Cell         : Positive;
      X            : out Natural;
      Width        : out Natural)
   is
      Count : constant Natural := Natural (Segments.Length);
      Total : constant Natural := Prefix_Width (Segments, Line_Height, Count);

   begin
      if Cell > Count then
         X := Region_X;
         Width := 0;
         return;
      end if;
      declare
         Left  : constant Natural := Boundary (Prefix_Width (Segments, Line_Height, Cell - 1), Total, Region_Width);
         Right : constant Natural := Boundary (Prefix_Width (Segments, Line_Height, Cell), Total, Region_Width);
      begin
         X := Guikit.Layout.Saturating_Add (Region_X, Left);
         Width := Right - Left;
      end;
   end Cell_Bounds;

   function Cell_At
     (Segments     : Segment_Vectors.Vector;
      Region_X     : Natural;
      Region_Width : Natural;
      Line_Height  : Positive;
      X            : Integer)
      return Natural
   is
      Total : constant Natural := Natural_Width (Segments, Line_Height);
      Sum : Natural := 0;
   begin
      if X < Region_X or else X - Region_X >= Region_Width then
         return 0;
      end if;
      for Cell in 1 .. Natural (Segments.Length) loop
         Sum := Guikit.Layout.Saturating_Add (Sum, Desired_Width (Segments (Cell), Line_Height));
         if X - Region_X < Boundary (Sum, Total, Region_Width) then
            return Cell;
         end if;
      end loop;
      return 0;
   end Cell_At;

   Label_Padding : constant Natural := 4;

   procedure Build_Frame
     (Segments      : Segment_Vectors.Vector;
      Active        : Natural;
      Region_X      : Natural;
      Region_Y      : Natural;
      Region_Width  : Natural;
      Region_Height : Natural;
      Clip_Width    : Natural;
      Clip_Height   : Natural;
      Line_Height   : Positive;
      Hover_X       : Integer;
      Hover_Y       : Integer;
      Label_Inset   : Integer := -1;
      Rectangles    : in out Guikit.Draw.Rectangle_Command_Vectors.Vector;
      Text          : in out Guikit.Draw.Text_Command_Vectors.Vector;
      Tooltips      : in out Guikit.Draw.Tooltip_Command_Vectors.Vector;
      Accessibility : in out Guikit.Draw.Accessibility_Node_Vectors.Vector)
   is
      Count : constant Natural := Natural (Segments.Length);

      Total : constant Natural := Natural_Width (Segments, Line_Height);
      Base : constant Natural := Accessibility.Last_Index;
      Sum, Right : Natural := 0;

      --  Append one rectangle clamped to the drawable clip rectangle.
      procedure Add_Rect (X, Y, W, H : Natural; Color : Guikit.Draw.Render_Color) is
         RW : constant Natural := Guikit.Widgets.Clipped_Size (X, W, Clip_Width);
         RH : constant Natural := Guikit.Widgets.Clipped_Size (Y, H, Clip_Height);
      begin
         if RW > 0 and then RH > 0 then
            Rectangles.Append (Guikit.Draw.Rectangle_Command'(X => X, Y => Y, Width => RW, Height => RH,
                                                              Color => Color));
         end if;
      end Add_Rect;

      Label_H : constant Natural := Natural'Min (Line_Height, Region_Height);
      --  Centre the labels in the region by default, or honour a caller-supplied
      --  inset (e.g. to sit them on an external baseline while cells fill the bar).
      --  The text renderer centres the capitals in the label's cell.
      Inset   : constant Natural :=
        (if Label_Inset >= 0 then Natural (Label_Inset)
         elsif Region_Height > Label_H
         then (Region_Height - Label_H) / 2
         else 0);
   begin
      --  Cell fills and labels.
      for Cell in 1 .. Count loop
         declare
            S      : constant Segment := Segments.Element (Cell);
            Left : constant Natural := Right;
            CX : constant Natural := Guikit.Layout.Saturating_Add (Region_X, Left);
         begin
            Sum := Guikit.Layout.Saturating_Add (Sum, Desired_Width (S, Line_Height));
            Right := Boundary (Sum, Total, Region_Width);
            declare
               CW : constant Natural := Right - Left;
               Hovered : constant Boolean :=
                 Hover_X >= CX and then Hover_X - CX < CW
                 and then Hover_Y >= Region_Y and then Hover_Y - Region_Y < Region_Height;
               Fill : constant Guikit.Draw.Render_Color :=
                 (if Cell = Active then Guikit.Draw.Selection_Color
                  elsif Hovered then Guikit.Draw.Hover_Color
                  else Guikit.Draw.Input_Color);
               --  Centre the label within its cell (cells are stretched to fill
               --  the region, so they are wider than the text). When the label is
               --  too wide to fit centred it falls back to the left inset and
               --  clips, exactly as before.
               Cell_Adv : constant Natural := Guikit.Layout.Caret_Advance_Width (Line_Height);
               Text_W   : constant Natural := Guikit.Layout.Label_Pixel_Width (To_String (S.Label), Cell_Adv);
               Inner    : constant Natural := Guikit.Layout.Scaled (Label_Padding, Line_Height);
               Centred  : constant Boolean :=
                 Guikit.Layout.Saturating_Add (Text_W, Guikit.Layout.Saturating_Multiply (Inner, 2)) <= CW;
               Label_X : constant Natural :=
                 (if Centred then Guikit.Layout.Saturating_Add (CX, (CW - Text_W) / 2)
                  else Guikit.Layout.Saturating_Add (CX, Inner));
               Label_Y : constant Natural := Guikit.Layout.Saturating_Add (Region_Y, Inset);
               Label_W : constant Natural :=
                 (if Centred then Text_W
                  elsif CW > 2 * Inner then CW - 2 * Inner else 0);
               Draw_W  : constant Natural := Guikit.Widgets.Clipped_Size (Label_X, Label_W, Clip_Width);
               Draw_H  : constant Natural := Guikit.Widgets.Clipped_Size (Label_Y, Label_H, Clip_Height);
            begin
               Add_Rect (CX, Region_Y, CW, Region_Height, Fill);

               if Draw_W > 0 and then Draw_H > 0 and then Length (S.Label) > 0 and then not S.Pictured then
                  Text.Append
                    (Guikit.Draw.Text_Command'
                       (X => Label_X, Y => Label_Y, Width => Draw_W, Height => Draw_H, Text => S.Label,
                        Color => (if S.Enabled then Guikit.Draw.Text_Color else Guikit.Draw.Muted_Text_Color),
                        others => <>));
               end if;

               if Length (S.Tooltip) > 0 then
                  Tooltips.Append
                    (Guikit.Draw.Tooltip_Command'
                       (X => CX, Y => Region_Y, Width => CW, Height => Region_Height, Text => S.Tooltip));
               end if;

               Accessibility.Append
                 (Guikit.Draw.Accessibility_Node'
                    (Role => Guikit.Draw.Role_Button, X => CX, Y => Region_Y,
                     Width => CW, Height => Region_Height, Name => S.Label,
                     Enabled => S.Enabled, Selected => Cell = Active, others => <>));
            end;
         end;
      end loop;

      --  A single one-pixel divider on each interior cell boundary, drawn over
      --  the fills so adjacent cells share one line rather than abutting borders.
      for Cell in 2 .. Count loop
         Add_Rect (Accessibility (Base + Cell).X, Region_Y, 1, Region_Height,
                   Guikit.Draw.Border_Color);
      end loop;

      --  One outer border framing the whole control.
      if Count > 0 and then Region_Width > 0 and then Region_Height > 0 then
         Add_Rect (Region_X, Region_Y, Region_Width, 1,
                   Guikit.Draw.Border_Color);
         Add_Rect (Region_X, Guikit.Layout.Saturating_Add (Region_Y, Region_Height - 1), Region_Width, 1,
                   Guikit.Draw.Border_Color);
         Add_Rect (Region_X, Region_Y, 1, Region_Height,
                   Guikit.Draw.Border_Color);
         Add_Rect (Guikit.Layout.Saturating_Add (Region_X, Region_Width - 1), Region_Y, 1, Region_Height,
                   Guikit.Draw.Border_Color);
      end if;
   end Build_Frame;

end Guikit.Segmented;
