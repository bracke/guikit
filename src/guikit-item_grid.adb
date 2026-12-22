with Guikit.Bidi;
with Guikit.Text_Fields;
with Guikit.Utf8;
with Guikit.Widgets;

package body Guikit.Item_Grid is

   use Ada.Strings.Unbounded;

   Details_Row_Gap : constant Natural := 0;

   --  Saturating pixel arithmetic: coordinates never wrap or go negative.
   function Add (L, R : Natural) return Natural renames Guikit.Layout.Saturating_Add;
   function Mul (V, F : Natural) return Natural renames Guikit.Layout.Saturating_Multiply;
   function Sub (Left, Right : Natural) return Natural is (if Left > Right then Left - Right else 0);

   function Cell_Metrics_For
     (View        : View_Kind;
      Main_Width  : Natural;
      Line_Height : Positive;
      Icon_Zoom   : Positive := 100)
      return Cell_Metrics
   is
      Zoom : constant Positive := Natural'Max (Min_Icon_Zoom, Natural'Min (Max_Icon_Zoom, Icon_Zoom));

      --  Size at the zoom: Size * Zoom / 100, at least a pixel.
      function Zoomed (Size : Natural) return Positive is
        (Natural'Max (1, Mul (Size, Zoom) / 100));
   begin
      case View is
         when Icons_Small =>
            declare
               Icon : constant Positive := Zoomed (Line_Height);
            begin
               --  The label keeps its room: the cell widens by what the icon
               --  grows, and is as tall as the taller of icon and text.
               return
                 (Width     => Natural'Max (Line_Height, Sub (Add (Small_Cell_Width (Line_Height), Icon), Line_Height)),
                  Height    => Add (Natural'Max (Line_Height, Icon), Mul (Content_Padding (Line_Height), 2)),
                  Icon_Size => Icon,
                  Large     => False);
            end;
         when Icons_Large =>
            declare
               --  4.5 lines high at 100: a 4:3 picture as high as it then
               --  fills the cell's width (less a line of padding), as a file
               --  manager's thumbnails do.
               Icon : constant Positive := Zoomed (Mul (Line_Height, 9) / 2);
            begin
               --  Room for the icon and two lines of name: 2.5 lines more
               --  across than the icon (at least 4.5 lines, for the name), 3
               --  lines more down.
               return
                 (Width     => Natural'Max (Mul (Line_Height, 9) / 2, Add (Icon, Mul (Line_Height, 5) / 2)),
                  Height    => Add (Icon, Mul (Line_Height, 3)),
                  Icon_Size => Icon,
                  Large     => True);
            end;
         when Details =>
            declare
               Icon : constant Positive := Zoomed (Line_Height);
            begin
               return
                 (Width     => Main_Width,
                  Height    =>
                    Add (Add (Natural'Max (Line_Height, Icon), Mul (Row_Padding (Line_Height), 2)), Details_Row_Gap),
                  Icon_Size => Icon,
                  Large     => False);
            end;
      end case;
   end Cell_Metrics_For;

   --  The area items are laid out in, and how far it is scrolled.
   type Viewport is record
      X, Y, Width, Height : Natural := 0;
      Scroll_Pixels       : Natural := 0;
      Line_Height         : Positive := 20;
      Icon_Zoom           : Positive := 100;
   end record;

   function Grid_Columns (Main_Width : Natural; Cell_Width : Positive; Line_Height : Positive) return Positive is
      Stride : constant Positive := Positive (Add (Cell_Width, Grid_Gap (Line_Height)));
   begin
      if Main_Width < Cell_Width then
         return 1;
      else
         return Positive'Max (1, Positive (Add (Main_Width, Grid_Gap (Line_Height)) / Stride));
      end if;
   end Grid_Columns;

   function Details_Header_Height (Content_Height : Natural; Line_Height : Positive) return Natural is
     (Natural'Min (Add (Line_Height, Mul (Row_Padding (Line_Height), 2)), Content_Height));

   --  The Details column header's height in Port.
   function Details_Header_Height (Port : Viewport) return Natural is
     (Details_Header_Height (Port.Height, Port.Line_Height));

   --  The cell at Index of an icon view: icon above (Large) or beside its
   --  name, in a cell of Metrics. Label is the item's name, measured only
   --  when the cell is on screen.
   function Grid_Cell
     (Index         : Positive;
      Visible_Index : Natural;
      Label         : not null access function (Position : Positive) return String;
      Metrics       : Cell_Metrics;
      Port          : Viewport)
      return Item_Layout
   is
      Line_Height : constant Positive := Port.Line_Height;
      Cell_W      : constant Positive := Positive (Metrics.Width);
      Cell_H      : constant Positive := Positive (Metrics.Height);
      Large       : constant Boolean := Metrics.Large;
      Grid_Cols   : constant Positive := Grid_Columns (Port.Width, Cell_W, Line_Height);
      Offset      : constant Natural := Natural (Index - 1);
      Column      : constant Natural := Offset mod Grid_Cols;
      Row         : constant Natural := Offset / Grid_Cols;
      Cell_Stride : constant Natural := Add (Cell_W, Grid_Gap (Line_Height));
      --  No space between rows in any view: a cell's own padding is the
      --  spacing, in the large-icon view as in a list's rows.
      Row_Stride  : constant Natural := Cell_H;
      Cell_Offset : constant Natural := Mul (Column, Cell_Stride);
      Row_Offset  : constant Natural := Mul (Row, Row_Stride);
      Hidden_Px   : constant Natural :=
        (if Row_Offset < Port.Scroll_Pixels then Natural'Min (Cell_H, Port.Scroll_Pixels - Row_Offset) else 0);
      Visible_Row : constant Natural := Sub (Row_Offset, Port.Scroll_Pixels);
      Cell_X      : constant Natural := Add (Port.X, Cell_Offset);
      Cell_Y      : constant Natural := Add (Port.Y, Visible_Row);
      Cell_Width  : constant Natural :=
        (if Port.Width > Cell_Offset then Natural'Min (Cell_W, Port.Width - Cell_Offset) else 0);
      Cell_Height : constant Natural :=
        (if Hidden_Px = 0 and then Port.Height >= Add (Visible_Row, Cell_H) then Cell_H else 0);
      Draw_Icon   : constant Natural := Natural'Min (Metrics.Icon_Size, Natural'Min (Cell_Width, Cell_Height));
      Content_Pad : constant Natural :=
        Natural'Min (Content_Padding (Line_Height), Natural'Min (Cell_Width, Cell_Height));
      Inner_X     : constant Natural := Add (Cell_X, Content_Pad);
      Inner_Y     : constant Natural := Add (Cell_Y, Content_Pad);
      Inner_W     : constant Natural :=
        (if Cell_Width > Mul (Content_Pad, 2) then Cell_Width - Mul (Content_Pad, 2) else Cell_Width);
      Inner_H     : constant Natural :=
        (if Cell_Height > Mul (Content_Pad, 2) then Cell_Height - Mul (Content_Pad, 2) else Cell_Height);
      Padded_Icon : constant Natural := Natural'Min (Draw_Icon, Natural'Min (Inner_W, Inner_H));
      Used_X      : constant Natural :=
        (if Large then 0 else Natural'Min (Inner_W, Add (Padded_Icon, Icon_Text_Gap (Line_Height))));
      Icon_X      : constant Natural :=
        (if Large then Add (Inner_X, (if Inner_W > Padded_Icon then (Inner_W - Padded_Icon) / 2 else 0))
         else Inner_X);
      --  Off screen there is no area to fit the name into; measuring every
      --  hidden label made each layout O(all items) in UTF-8 decoding.
      Name_Units   : constant Natural :=
        (if Cell_Height = 0 then 0
         else Guikit.Utf8.Display_Units (Label (Index)));
      Name_Pixels  : constant Natural := Mul (Name_Units, Guikit.Layout.Caret_Advance_Width (Line_Height));
      Large_Text_W : constant Natural := Natural'Min (Inner_W, Name_Pixels);
      Text_X       : constant Natural :=
        (if Large then Add (Inner_X, (if Inner_W > Large_Text_W then (Inner_W - Large_Text_W) / 2 else 0))
         else Add (Inner_X, Used_X));
      --  Beside the icon, the shorter of icon and name is centred on the other.
      Text_Y       : constant Natural :=
        (if Large then Add (Add (Inner_Y, Padded_Icon), Content_Padding (Line_Height))
         else Add (Inner_Y, Sub (Padded_Icon, Line_Height) / 2));
      Icon_Y       : constant Natural :=
        (if Large then Inner_Y
         else Add (Inner_Y, Natural'Min (Sub (Line_Height, Padded_Icon) / 2, Sub (Inner_H, Padded_Icon))));
      Text_W       : constant Natural := (if Large then Large_Text_W else Sub (Inner_W, Used_X));
   begin
      return
        (Visible_Index => Visible_Index,
         X             => Cell_X,
         Y             => Cell_Y,
         Width         => Cell_Width,
         Height        => Cell_Height,
         Icon_X        => Icon_X,
         Icon_Y        => Icon_Y,
         Icon_Size     => Padded_Icon,
         Text_X        => Text_X,
         Text_Y        => Text_Y,
         Text_Width    => Text_W,
         Name_X        => Text_X,
         Name_Width    => Text_W,
         others        => 0);
   end Grid_Cell;

   --  The Details row at Index: a group header's caption (Header), or an
   --  item's icon, name and the other columns.
   function Details_Row
     (Index         : Positive;
      Visible_Index : Natural;
      Header        : Boolean;
      Metrics       : Cell_Metrics;
      Columns       : Detail_Column_Bounds;
      Port          : Viewport)
      return Item_Layout
   is
      Line_Height : constant Positive := Port.Line_Height;
      Row_Step    : constant Natural := Metrics.Height;
      Header_H    : constant Natural := Details_Header_Height (Port);
      Rows_Y      : constant Natural := Add (Port.Y, Header_H);
      Rows_H      : constant Natural := Sub (Port.Height, Header_H);
      Row_Offset  : constant Natural := Mul (Natural (Index - 1), Row_Step);
      Hidden_Px   : constant Natural :=
        (if Row_Offset < Port.Scroll_Pixels then Natural'Min (Row_Step, Port.Scroll_Pixels - Row_Offset) else 0);
      Visible_Row : constant Natural := Sub (Row_Offset, Port.Scroll_Pixels);
      Row_Y       : constant Natural := Add (Rows_Y, Visible_Row);
      Row_H       : constant Natural :=
        (if Hidden_Px = 0 and then Rows_H >= Add (Visible_Row, Row_Step) then Row_Step else 0);
      Row_Draw_H  : constant Natural :=
        (if Row_H > Details_Row_Gap then Row_H - Details_Row_Gap else Row_H);
      Row_Pad     : constant Natural := Natural'Min (Row_Padding (Line_Height), Row_Draw_H);
      Inner_H     : constant Natural :=
        (if Row_Draw_H > Mul (Row_Pad, 2) then Row_Draw_H - Mul (Row_Pad, 2) else Row_Draw_H);
      Row_Inner_X : constant Natural := Add (Port.X, Row_Pad);
      Text_Pad    : constant Natural := Natural'Min (Column_Padding (Line_Height), Row_Draw_H);
      Name_X      : constant Natural := Columns (Name_Column).X;
      Name_W      : constant Natural := Columns (Name_Column).Width;
      Header_Name_W : constant Natural :=
        (if Add (Port.X, Port.Width) > Name_X then Add (Port.X, Port.Width) - Name_X else 0);
      Icon        : constant Natural := Natural'Min (Metrics.Icon_Size, Inner_H);
      --  The row is as tall as the taller of icon and text: the other is
      --  centred on it.
      Text_Y      : constant Natural := Add (Add (Row_Y, Row_Pad), Sub (Inner_H, Line_Height) / 2);
      Icon_Y      : constant Natural := Add (Add (Row_Y, Row_Pad), Sub (Inner_H, Icon) / 2);
   begin
      if Header then
         return
           (Visible_Index => 0,
            X             => Port.X,
            Y             => Row_Y,
            Width         => Port.Width,
            Height        => Row_Draw_H,
            Text_X        => Add (Name_X, Text_Pad),
            Text_Y        => Add (Row_Y, Row_Pad),
            Text_Width    => Sub (Header_Name_W, Text_Pad),
            Name_X        => Name_X,
            Name_Width    => Header_Name_W,
            others        => 0);
      end if;
      return
        (Visible_Index     => Visible_Index,
         X                 => Port.X,
         Y                 => Row_Y,
         Width             => Port.Width,
         Height            => Row_Draw_H,
         Icon_X            => Row_Inner_X,
         Icon_Y            => Icon_Y,
         Icon_Size         => Icon,
         Text_X            => Add (Name_X, Text_Pad),
         Text_Y            => Text_Y,
         Text_Width        => Sub (Name_W, Text_Pad),
         Name_X            => Add (Name_X, Text_Pad),
         Name_Width        => Sub (Name_W, Text_Pad),
         Modified_X        => Columns (Modified_Column).X,
         Modified_Width    => Columns (Modified_Column).Width,
         Size_X            => Columns (Size_Column).X,
         Size_Width        => Columns (Size_Column).Width,
         Filetype_X        => Columns (Filetype_Column).X,
         Filetype_Width    => Columns (Filetype_Column).Width,
         Created_X         => Columns (Created_Column).X,
         Created_Width     => Columns (Created_Column).Width,
         Permissions_X     => Columns (Permissions_Column).X,
         Permissions_Width => Columns (Permissions_Column).Width);
   end Details_Row;

   --  How many cells a row of View holds, and how far apart rows are.
   function Cells_Per_Row (View : View_Kind; Metrics : Cell_Metrics; Port : Viewport) return Positive is
     (case View is
         when Details => 1,
         when Icons_Small | Icons_Large => Grid_Columns (Port.Width, Positive (Metrics.Width), Port.Line_Height));

   function Row_Stride (View : View_Kind; Metrics : Cell_Metrics; Port : Viewport) return Positive is
     (Positive (Metrics.Height));

   --  Whether a position's cell lies wholly inside the viewport. Only those
   --  are laid out: the others (all but a screenful in a large folder) keep
   --  the default all-zero cell, as they always had no area.
   function On_Screen
     (Index   : Positive;
      View    : View_Kind;
      Metrics : Cell_Metrics;
      Port    : Viewport)
      return Boolean
   is
      Row_Offset : constant Natural :=
        Mul ((Index - 1) / Cells_Per_Row (View, Metrics, Port), Row_Stride (View, Metrics, Port));
      Rows_H     : constant Natural :=
        (case View is
            when Details => Sub (Port.Height, Details_Header_Height (Port)),
            when Icons_Small | Icons_Large => Port.Height);
   begin
      return Row_Offset >= Port.Scroll_Pixels
        and then Rows_H >= Add (Row_Offset - Port.Scroll_Pixels, Metrics.Height);
   end On_Screen;

   --  The first position not scrolled above the viewport. A cell's offset
   --  grows with its position, so the cells on screen are one run from it.
   function First_On_Screen
     (View    : View_Kind;
      Metrics : Cell_Metrics;
      Port    : Viewport)
      return Long_Long_Integer
   is
      Stride    : constant Positive := Row_Stride (View, Metrics, Port);
      First_Row : constant Natural :=
        Port.Scroll_Pixels / Stride + (if Port.Scroll_Pixels mod Stride = 0 then 0 else 1);
   begin
      return Long_Long_Integer (First_Row) * Long_Long_Integer (Cells_Per_Row (View, Metrics, Port)) + 1;
   end First_On_Screen;

   function Port_Of (Content_W, Content_H : Natural; Line_Height, Icon_Zoom : Positive) return Viewport is
     (X => 0, Y => 0, Width => Content_W, Height => Content_H, Scroll_Pixels => 0, Line_Height => Line_Height,
      Icon_Zoom => Icon_Zoom);

   function Row_Step
     (View        : View_Kind;
      Content_W   : Natural;
      Line_Height : Positive := 20;
      Icon_Zoom   : Positive := 100)
      return Positive is
     (Row_Stride
        (View, Cell_Metrics_For (View, Content_W, Line_Height, Icon_Zoom),
         Port_Of (Content_W, 0, Line_Height, Icon_Zoom)));

   function Rows_In_View
     (View        : View_Kind;
      Content_W   : Natural;
      Content_H   : Natural;
      Line_Height : Positive := 20;
      Icon_Zoom   : Positive := 100)
      return Natural
   is
      Metrics : constant Cell_Metrics := Cell_Metrics_For (View, Content_W, Line_Height, Icon_Zoom);
      Port    : constant Viewport := Port_Of (Content_W, Content_H, Line_Height, Icon_Zoom);
      --  As On_Screen counts: a row is in view when all of its cell is.
      Rows_H  : constant Natural :=
        (case View is
            when Details => Sub (Content_H, Details_Header_Height (Port)),
            when Icons_Small | Icons_Large => Content_H);
   begin
      return (if Rows_H < Metrics.Height then 0
              else (Rows_H - Metrics.Height) / Row_Stride (View, Metrics, Port) + 1);
   end Rows_In_View;

   function Max_Scroll
     (Count       : Natural;
      View        : View_Kind;
      Content_W   : Natural;
      Content_H   : Natural;
      Line_Height : Positive := 20;
      Icon_Zoom   : Positive := 100)
      return Natural
   is
      Metrics : constant Cell_Metrics := Cell_Metrics_For (View, Content_W, Line_Height, Icon_Zoom);
      Port    : constant Viewport := Port_Of (Content_W, Content_H, Line_Height, Icon_Zoom);
      Per_Row : constant Positive := Cells_Per_Row (View, Metrics, Port);
      Rows    : constant Natural := (Count + Per_Row - 1) / Per_Row;
      Shown   : constant Natural := Natural'Max (1, Rows_In_View (View, Content_W, Content_H, Line_Height, Icon_Zoom));
   begin
      return (if Rows > Shown then Mul (Rows - Shown, Row_Stride (View, Metrics, Port)) else 0);
   end Max_Scroll;

   function Scroll_Revealing
     (Position      : Positive;
      View          : View_Kind;
      Content_W     : Natural;
      Content_H     : Natural;
      Scroll_Pixels : Natural;
      Line_Height   : Positive := 20;
      Icon_Zoom     : Positive := 100)
      return Natural
   is
      Metrics : constant Cell_Metrics := Cell_Metrics_For (View, Content_W, Line_Height, Icon_Zoom);
      Port    : constant Viewport := Port_Of (Content_W, Content_H, Line_Height, Icon_Zoom);
      Stride  : constant Positive := Row_Stride (View, Metrics, Port);
      Shown   : constant Positive := Natural'Max (1, Rows_In_View (View, Content_W, Content_H, Line_Height, Icon_Zoom));
      Row     : constant Natural := (Position - 1) / Cells_Per_Row (View, Metrics, Port);
      --  The first row in view: the first not scrolled above the area.
      First   : constant Natural := Scroll_Pixels / Stride + (if Scroll_Pixels mod Stride = 0 then 0 else 1);
   begin
      return Mul
        ((if Row < First then Row
          elsif Row > First + Shown - 1 then Row - Shown + 1
          else First),
         Stride);
   end Scroll_Revealing;

   function Place_Layout
     (Count            : Natural;
      Visible_Index_At : not null access function (Position : Positive) return Natural;
      Is_Header_At     : not null access function (Position : Positive) return Boolean;
      Label_At         : not null access function (Position : Positive) return String;
      View             : View_Kind;
      Content_X        : Natural;
      Content_Y        : Natural;
      Content_W        : Natural;
      Content_H        : Natural;
      Columns          : Detail_Column_Bounds;
      Scroll_Pixels    : Natural;
      Line_Height      : Positive := 20;
      Icon_Zoom        : Positive := 100)
      return Placed_Layout
   is
      Result  : Placed_Layout;
      Metrics : constant Cell_Metrics := Cell_Metrics_For (View, Content_W, Line_Height, Icon_Zoom);
      Port    : constant Viewport :=
        (X             => Content_X,
         Y             => Content_Y,
         Width         => Content_W,
         Height        => Content_H,
         Scroll_Pixels => Scroll_Pixels,
         Line_Height   => Line_Height,
         Icon_Zoom     => Icon_Zoom);
      First   : constant Long_Long_Integer := First_On_Screen (View, Metrics, Port);
      Index   : Positive := 1;
   begin
      if First > Long_Long_Integer (Count) then
         return Result;
      end if;
      Index := Positive (First);
      Result.First := Index;
      while On_Screen (Index, View, Metrics, Port) loop
         Result.Cells.Append
           (case View is
               when Icons_Small | Icons_Large =>
                 Grid_Cell (Index, Visible_Index_At (Index), Label_At, Metrics, Port),
               when Details =>
                 (if Is_Header_At (Index)
                  then Details_Row (Index, 0, True, Metrics, Columns, Port)
                  else Details_Row (Index, Visible_Index_At (Index), False, Metrics, Columns, Port)));
         exit when Index = Count;
         Index := Index + 1;
      end loop;
      return Result;
   end Place_Layout;

   function Calculate_Layout
     (Count            : Natural;
      Visible_Index_At : not null access function (Position : Positive) return Natural;
      Is_Header_At     : not null access function (Position : Positive) return Boolean;
      Label_At         : not null access function (Position : Positive) return String;
      View             : View_Kind;
      Content_X        : Natural;
      Content_Y        : Natural;
      Content_W        : Natural;
      Content_H        : Natural;
      Columns          : Detail_Column_Bounds;
      Scroll_Pixels    : Natural;
      Line_Height      : Positive := 20;
      Icon_Zoom        : Positive := 100)
      return Item_Layout_Vectors.Vector
   is
      Placed : constant Placed_Layout :=
        Place_Layout
          (Count, Visible_Index_At, Is_Header_At, Label_At, View, Content_X, Content_Y, Content_W, Content_H,
           Columns, Scroll_Pixels, Line_Height, Icon_Zoom);
      Result : Item_Layout_Vectors.Vector;
   begin
      Result.Set_Length (Ada.Containers.Count_Type (Count));
      for Offset in 0 .. Natural (Placed.Cells.Length) - 1 loop
         Result.Replace_Element (Placed.First + Offset, Placed.Cells (Offset + 1));
      end loop;
      return Result;
   end Calculate_Layout;

   function Calculate_Layout
     (Items         : Layout_Item_Vectors.Vector;
      View          : View_Kind;
      Content_X     : Natural;
      Content_Y     : Natural;
      Content_W     : Natural;
      Content_H     : Natural;
      Columns       : Detail_Column_Bounds;
      Scroll_Pixels : Natural;
      Line_Height   : Positive := 20;
      Icon_Zoom     : Positive := 100)
      return Item_Layout_Vectors.Vector
   is
      function Visible_Index_At (Position : Positive) return Natural is
        (Items.Constant_Reference (Position).Visible_Index);
      function Is_Header_At (Position : Positive) return Boolean is
        (Items.Constant_Reference (Position).Group_Header);
      function Label_At (Position : Positive) return String is
        (To_String (Items.Constant_Reference (Position).Label));
   begin
      return Calculate_Layout
        (Natural (Items.Length), Visible_Index_At'Access, Is_Header_At'Access, Label_At'Access,
         View, Content_X, Content_Y, Content_W, Content_H, Columns, Scroll_Pixels, Line_Height, Icon_Zoom);
   end Calculate_Layout;

   --  Append one rectangle clamped to the drawable clip rectangle.
   procedure Emit_Rect
     (Rectangles  : in out Guikit.Draw.Rectangle_Command_Vectors.Vector;
      Clip_Width  : Natural;
      Clip_Height : Natural;
      X, Y, W, H  : Natural;
      Color       : Guikit.Draw.Render_Color)
   is
      RW : constant Natural := Guikit.Widgets.Clipped_Size (X, W, Clip_Width);
      RH : constant Natural := Guikit.Widgets.Clipped_Size (Y, H, Clip_Height);
   begin
      if RW > 0 and then RH > 0 then
         Rectangles.Append (Guikit.Draw.Rectangle_Command'(X => X, Y => Y, Width => RW, Height => RH,
                                                           Color => Color));
      end if;
   end Emit_Rect;

   procedure Rename_Field_Extent
     (Cell        : Item_Layout;
      View        : View_Kind;
      Renaming    : Boolean;
      Field_X     : out Natural;
      Field_W     : out Natural;
      Line_Height : Positive := Guikit.Layout.Reference_Line_Height)
   is
      Wide : constant Boolean := Renaming and then View = Icons_Large;
      Pad  : constant Natural := Natural'Min (Content_Padding (Line_Height), Cell.Width / 2);
   begin
      Field_X := (if Wide then Add (Cell.X, Pad) else Cell.Text_X);
      Field_W :=
        (if Wide
         then (if Cell.Width > Mul (Pad, 2) then Cell.Width - Mul (Pad, 2) else Cell.Width)
         else Cell.Text_Width);
   end Rename_Field_Extent;

   procedure Draw_Name_Field
     (Rectangles       : in out Guikit.Draw.Rectangle_Command_Vectors.Vector;
      Text_Commands    : in out Guikit.Draw.Text_Command_Vectors.Vector;
      Clip_Width       : Natural;
      Clip_Height      : Natural;
      Cell             : Item_Layout;
      View             : View_Kind;
      Renaming         : Boolean;
      Focused          : Boolean;
      Dim              : Boolean;
      Text             : Unbounded_String;
      Cursor           : Natural;
      Line_Height      : Positive;
      Text_Color       : Guikit.Draw.Render_Color;
      Dim_Color        : Guikit.Draw.Render_Color;
      Border_Color     : Guikit.Draw.Render_Color;
      Focus_Ring_Color : Guikit.Draw.Render_Color;
      Caret_Color      : Guikit.Draw.Render_Color;
      Has_Glyph        : access function (Codepoint : Natural) return Boolean := null;
      Anchor           : Natural := No_Text_Selection;
      Selected_Text_Color : Guikit.Draw.Render_Color := Guikit.Draw.Selection_Color)
   is
      Pad_F   : constant Natural := Guikit.Layout.Scaled (Guikit.Layout.Input_Field_Padding, Line_Height);
      Field_X : Natural;
      Field_W : Natural;
      Field_Y : constant Natural := Cell.Text_Y;
      Label_H : constant Natural :=
        (if Add (Cell.Y, Cell.Height) > Field_Y then Add (Cell.Y, Cell.Height) - Field_Y else 0);
      Wide    : constant Boolean := Renaming and then View = Icons_Large;
      Field_H : constant Natural :=
        (if Wide then Natural'Min (Add (Line_Height, Mul (Pad_F, 2)), Label_H) else Cell.Height);
      Editing : constant Boolean := Renaming and then Focused;
      Raw     : constant String := To_String (Text);
      --  How many leading bytes scroll off the left, and where the caret is
      --  drawn (Guikit.Text_Fields, the rule every field shares).
      Field   : Guikit.Text_Fields.View;
      Skip_Bytes : Natural := 0;
      Cell_Adv : constant Positive := Guikit.Layout.Caret_Advance_Width (Line_Height);
   begin
      Rename_Field_Extent (Cell, View, Renaming, Field_X, Field_W, Line_Height);
      if Editing then
         Field := Guikit.Text_Fields.View_Of
           (Raw, Cursor, Field_W, Line_Height, Caret_Width => 2, Has_Glyph => Has_Glyph);
         Skip_Bytes := Field.Skip_Bytes;
      end if;
      --  The selected text's highlight, behind the text: between where the
      --  caret would stand at each end, in the text left after the scroll.
      if Editing and then Anchor /= No_Text_Selection and then Natural'Min (Anchor, Raw'Length) /= Cursor then
         declare
            Shown : constant String := Raw (Raw'First + Skip_Bytes .. Raw'Last);
            Other : constant Natural := Natural'Min (Anchor, Raw'Length);
            From  : constant Natural := Natural'Min (Other, Natural'Min (Cursor, Raw'Length));
            To    : constant Natural := Natural'Max (Other, Natural'Min (Cursor, Raw'Length));
            X1    : constant Natural :=
              Guikit.Text_Fields.Caret_X
                (Shown, (if From > Skip_Bytes then From - Skip_Bytes else 0), Field_W, Line_Height,
                 Caret_Width => 0, Has_Glyph => Has_Glyph);
            X2    : constant Natural :=
              Guikit.Text_Fields.Caret_X
                (Shown, (if To > Skip_Bytes then To - Skip_Bytes else 0), Field_W, Line_Height,
                 Caret_Width => 0, Has_Glyph => Has_Glyph);
            Left  : constant Natural := Natural'Min (X1, X2);
            Wide_By : constant Natural := Natural'Max (X1, X2) - Left;
         begin
            if Wide_By > 0 then
               Guikit.Widgets.Draw_Caret
                 (Rectangles, Clip_Width, Clip_Height, Add (Field_X, Left), Field_Y, Wide_By,
                  Natural'Min (Natural'Min (Line_Height, Cell.Height), Field_H), Selected_Text_Color);
            end if;
         end;
      end if;
      --  A focused rename field scrolls its leading columns off the left edge
      --  so the caret stays visible, and shows the rest clipped to the field
      --  rather than fitted: an ellipsis would hide the very text being typed.
      --  Every other label keeps the fitted, ellipsised form.
      if Editing then
         Draw_Fitted_Text
           (Text_Commands, Clip_Width, Clip_Height, Field_X, Field_Y, Field_W,
            Natural'Min (Line_Height, Cell.Height),
            To_Unbounded_String (Raw (Raw'First + Skip_Bytes .. Raw'Last)),
            (if Dim then Dim_Color else Text_Color), Line_Height, Fit => False, Italic => Dim,
            Cut_Columns => Field.Cut_Columns);
      elsif View = Icons_Large
        and then not Renaming
        and then Label_H >= Mul (Line_Height, 2)
        and then Field_W >= Cell_Adv
        and then Guikit.Utf8.Display_Units (Raw) > Field_W / Cell_Adv
        and then not Guikit.Bidi.Needs_Layout (Raw)
      then
         --  A name too long for one line of a large cell takes two. It
         --  breaks at the last space or before the last full stop the first
         --  line holds (so "beach sunset.jpg" keeps ".jpg" whole), unless
         --  that would leave the first line under a third full; else where
         --  the line is full. What the second line cannot hold is cut with
         --  the ellipsis. Each line is centred under the icon.
         declare
            Columns : constant Positive := Field_W / Cell_Adv;
            Hard    : constant String := Guikit.Utf8.Prefix_By_Units (Raw, Columns);
            Break   : Natural := 0;

            procedure Line (Content : String; Y : Natural) is
               Units : constant Natural := Natural'Min (Columns, Guikit.Utf8.Display_Units (Content));
               Width : constant Natural := Mul (Units, Cell_Adv);
            begin
               Draw_Fitted_Text
                 (Text_Commands, Clip_Width, Clip_Height, Add (Field_X, (Field_W - Width) / 2), Y, Width,
                  Line_Height, To_Unbounded_String (Content), (if Dim then Dim_Color else Text_Color),
                  Line_Height, Fit => True, Italic => Dim);
            end Line;
         begin
            --  A break just past the full line needs no search.
            if Hard'Length > 0 and then Hard'Last < Raw'Last and then Raw (Hard'Last + 1) not in ' ' | '.' then
               for Index in reverse Hard'Range loop
                  if Hard (Index) in ' ' | '.' then
                     Break := Index;
                     exit;
                  end if;
               end loop;
            end if;
            if Hard'Length = 0 then
               Line (Raw, Field_Y);
            elsif Break > Hard'First + Hard'Length / 3 then
               Line (Hard (Hard'First .. Break - 1), Field_Y);
               Line (Raw ((if Hard (Break) = ' ' then Break + 1 else Break) .. Raw'Last),
                     Add (Field_Y, Line_Height));
            else
               Line (Hard, Field_Y);
               Line (Raw ((if Hard'Last < Raw'Last and then Raw (Hard'Last + 1) = ' '
                           then Hard'Last + 2 else Hard'Last + 1) .. Raw'Last),
                     Add (Field_Y, Line_Height));
            end if;
         end;
      else
         Draw_Fitted_Text
           (Text_Commands, Clip_Width, Clip_Height, Field_X, Field_Y, Field_W,
            Natural'Min (Line_Height, Cell.Height), Text, (if Dim then Dim_Color else Text_Color),
            Line_Height, Fit => True, Italic => Dim);
      end if;

      if Editing then
         Guikit.Widgets.Draw_Border
           (Rectangles, Clip_Width, Clip_Height, Cell.X, Cell.Y, Cell.Width, Cell.Height, Border_Color);
         Guikit.Widgets.Draw_Focus_Ring
           (Rectangles, Clip_Width, Clip_Height, Cell.X, Cell.Y, Cell.Width, Cell.Height, Focus_Ring_Color);
         declare
            Base    : constant Natural := (if Field_X > Pad_F then Field_X - Pad_F else 0);
            Inset   : constant Natural := Field_X - Base;
            Total_W : constant Natural := Add (Field_W, Inset);
            Raw_X   : constant Natural := Add (Field_X, Field.Caret_X);
            Max_X   : constant Natural := (if Total_W > 2 then Add (Base, Total_W - 2) else Base);
            --  The caret stands on the name's own line: where the text is
            --  drawn and as tall, as every field's caret is. Centred in the
            --  cell from the text's top, it hung below the name.
            Caret_H : constant Natural := Natural'Min (Natural'Min (Line_Height, Cell.Height), Field_H);
            Caret_Y : constant Natural := Field_Y;
            Caret_W : constant Natural := Natural'Min (2, Total_W);
         begin
            if Total_W > 0 and then Caret_H > 4 then
               Guikit.Widgets.Draw_Caret
                 (Rectangles, Clip_Width, Clip_Height, Natural'Min (Raw_X, Max_X), Caret_Y, Caret_W, Caret_H,
                  Caret_Color);
            end if;
         end;
      end if;
   end Draw_Name_Field;

   procedure Draw_Fitted_Text
     (Text_Commands : in out Guikit.Draw.Text_Command_Vectors.Vector;
      Clip_Width    : Natural;
      Clip_Height   : Natural;
      X             : Natural;
      Y             : Natural;
      Width         : Natural;
      Height        : Natural;
      Text          : Unbounded_String;
      Color         : Guikit.Draw.Render_Color;
      Line_Height   : Positive;
      Fit           : Boolean := True;
      Italic        : Boolean := False;
      Cut_Columns   : Natural := Guikit.Draw.Auto_Cut)
   is
      Draw_W   : constant Natural := Guikit.Widgets.Clipped_Size (X, Width, Clip_Width);
      Draw_H   : constant Natural := Guikit.Widgets.Clipped_Size (Y, Height, Clip_Height);
      Cell_W   : constant Positive := Guikit.Layout.Caret_Advance_Width (Line_Height);
      Capacity : constant Natural := Draw_W / Cell_W;
      Raw      : constant String := To_String (Text);
      Result   : constant Unbounded_String := (if Fit then Guikit.Widgets.Fitted_Text (Text, Capacity) else Text);
      Truncated : constant Boolean := Fit and then To_String (Result) /= Raw;
   begin
      if Draw_W > 0 and then Draw_H > 0 and then Length (Result) > 0 then
         Text_Commands.Append
           (Guikit.Draw.Text_Command'
              (X => X, Y => Y, Width => Draw_W, Height => Draw_H, Text => Result, Color => Color,
               Truncated => Truncated, Italic => Italic, Cut_Columns => Cut_Columns, others => <>));
      end if;
   end Draw_Fitted_Text;

   procedure Draw_Group_Header
     (Rectangles       : in out Guikit.Draw.Rectangle_Command_Vectors.Vector;
      Text_Commands    : in out Guikit.Draw.Text_Command_Vectors.Vector;
      Accessibility    : in out Guikit.Draw.Accessibility_Node_Vectors.Vector;
      Clip_Width       : Natural;
      Clip_Height      : Natural;
      Cell             : Item_Layout;
      Label            : Unbounded_String;
      Line_Height      : Positive;
      Background_Color  : Guikit.Draw.Render_Color;
      Label_Color      : Guikit.Draw.Render_Color;
      Border_Color     : Guikit.Draw.Render_Color) is
   begin
      Emit_Rect (Rectangles, Clip_Width, Clip_Height, Cell.X, Cell.Y, Cell.Width, Cell.Height, Background_Color);
      Draw_Fitted_Text
        (Text_Commands, Clip_Width, Clip_Height, Cell.Text_X, Cell.Text_Y, Cell.Text_Width,
         Natural'Min (Line_Height, Cell.Height), Label, Label_Color, Line_Height, Fit => True);
      if Cell.Height > 0 then
         Emit_Rect (Rectangles, Clip_Width, Clip_Height, Cell.X, Cell.Y + Cell.Height - 1, Cell.Width, 1,
                    Border_Color);
      end if;
      Accessibility.Append
        (Guikit.Draw.Accessibility_Node'
           (Role => Guikit.Draw.Role_Table_Row, X => Cell.X, Y => Cell.Y, Width => Cell.Width,
            Height => Cell.Height, Name => Label, Description => Label,
            Enabled => False, Selected => False, Focused => False));
   end Draw_Group_Header;

   procedure Draw_Details_Row
     (Rectangles       : in out Guikit.Draw.Rectangle_Command_Vectors.Vector;
      Text_Commands    : in out Guikit.Draw.Text_Command_Vectors.Vector;
      Tooltips         : in out Guikit.Draw.Tooltip_Command_Vectors.Vector;
      Clip_Width       : Natural;
      Clip_Height      : Natural;
      Cell             : Item_Layout;
      Line_Height      : Positive;
      Modified         : Unbounded_String;
      Size             : Unbounded_String;
      Filetype         : Unbounded_String;
      Created          : Unbounded_String;
      Permissions      : Unbounded_String;
      Modified_Tooltip : Unbounded_String;
      Created_Tooltip  : Unbounded_String;
      Dim              : Boolean;
      Value_Color      : Guikit.Draw.Render_Color;
      Dim_Color        : Guikit.Draw.Render_Color;
      Border_Color     : Guikit.Draw.Render_Color;
      Rule             : Boolean := True)
   is
      Row_H : constant Natural := Natural'Min (Line_Height, Cell.Height);

      procedure Column (Col_X, Col_W : Natural; Value, Tooltip : Unbounded_String) is
         Pad : constant Natural := Column_Padding (Line_Height);
         CX  : constant Natural := Col_X + Pad;
         CW  : constant Natural := (if Col_W > Pad then Col_W - Pad else 0);
      begin
         if Col_W = 0 then
            return;
         end if;
         Draw_Fitted_Text
           (Text_Commands, Clip_Width, Clip_Height, CX, Cell.Text_Y, CW, Row_H, Value,
            (if Dim then Dim_Color else Value_Color), Line_Height, Fit => True, Italic => Dim);
         if Length (Tooltip) > 0 and then CW > 0 then
            Tooltips.Append
              (Guikit.Draw.Tooltip_Command'
                 (X => CX, Y => Cell.Text_Y, Width => CW, Height => Row_H, Text => Tooltip));
         end if;
      end Column;
   begin
      if Rule and then Cell.Height > 0 then
         Emit_Rect (Rectangles, Clip_Width, Clip_Height, Cell.X, Cell.Y + Cell.Height - 1, Cell.Width, 1,
                    Border_Color);
      end if;
      Column (Cell.Modified_X, Cell.Modified_Width, Modified, Modified_Tooltip);
      Column (Cell.Size_X, Cell.Size_Width, Size, Null_Unbounded_String);
      Column (Cell.Filetype_X, Cell.Filetype_Width, Filetype, Null_Unbounded_String);
      Column (Cell.Created_X, Cell.Created_Width, Created, Created_Tooltip);
      Column (Cell.Permissions_X, Cell.Permissions_Width, Permissions, Null_Unbounded_String);
   end Draw_Details_Row;

   procedure Draw_Item_Background
     (Rectangles      : in out Guikit.Draw.Rectangle_Command_Vectors.Vector;
      Clip_Width      : Natural;
      Clip_Height     : Natural;
      Cell            : Item_Layout;
      Kind            : Background_Kind;
      Selection_Color : Guikit.Draw.Render_Color;
      Hover_Color     : Guikit.Draw.Render_Color;
      Selected_Color  : Guikit.Draw.Render_Color;
      Alternate_Color : Guikit.Draw.Render_Color;
      Line_Height     : Positive := Guikit.Layout.Reference_Line_Height;
      Selection_Stripe : Boolean := True)
   is
      procedure Add_Rect (X, Y, W, H : Natural; Color : Guikit.Draw.Render_Color) is
      begin
         Emit_Rect (Rectangles, Clip_Width, Clip_Height, X, Y, W, H, Color);
      end Add_Rect;

      CX : constant Natural := Cell.X;
      CY : constant Natural := Cell.Y;
      CW : constant Natural := Cell.Width;
      CH : constant Natural := Cell.Height;
   begin
      case Kind is
         when No_Background =>
            null;
         when Alternate =>
            Add_Rect (CX, CY, CW, CH, Alternate_Color);
         when Hovered =>
            Add_Rect (CX, CY, CW, CH, Hover_Color);
         when Selected =>
            Add_Rect (CX, CY, CW, CH, Selected_Color);
            if Selection_Stripe then
               Add_Rect (CX, CY, Natural'Min (Guikit.Layout.Scaled (3, Line_Height), CW), CH, Selection_Color);
            end if;
         when Drop_Target =>
            Add_Rect (CX, CY, CW, CH, Hover_Color);
            Guikit.Widgets.Draw_Border (Rectangles, Clip_Width, Clip_Height, CX, CY, CW, CH, Selection_Color);
            Add_Rect (CX, CY, Natural'Min (Guikit.Layout.Scaled (4, Line_Height), CW), CH, Selection_Color);
      end case;
   end Draw_Item_Background;

   procedure Draw_Item_Indicators
     (Rectangles    : in out Guikit.Draw.Rectangle_Command_Vectors.Vector;
      Text_Commands : in out Guikit.Draw.Text_Command_Vectors.Vector;
      Clip_Width    : Natural;
      Clip_Height   : Natural;
      Cell          : Item_Layout;
      Line_Height   : Positive;
      Favorite      : Boolean;
      Star_Glyph    : Unbounded_String;
      Star_Color    : Guikit.Draw.Render_Color;
      Has_Label     : Boolean;
      Label_Color   : Guikit.Draw.Render_Color)
   is
   begin
      if Favorite and then Cell.Icon_Size > 0 then
         declare
            Star_Box : constant Natural :=
              Natural'Max (Guikit.Layout.Caret_Advance_Width (Line_Height), Cell.Icon_Size / 2);
         begin
            Draw_Fitted_Text (Text_Commands, Clip_Width, Clip_Height, Cell.Icon_X, Cell.Icon_Y,
                              Star_Box, Star_Box, Star_Glyph, Star_Color, Line_Height, Fit => False);
         end;
      end if;

      if Has_Label and then Cell.Icon_Size > 0 then
         declare
            Dot   : constant Natural := Natural'Max (4, Cell.Icon_Size / 4);
            Right : constant Natural := Add (Cell.Icon_X, Cell.Icon_Size);
            Bot   : constant Natural := Add (Cell.Icon_Y, Cell.Icon_Size);
            Dot_X : constant Natural := (if Right > Dot then Right - Dot else Cell.Icon_X);
            Dot_Y : constant Natural := (if Bot > Dot then Bot - Dot else Cell.Icon_Y);
         begin
            Emit_Rect (Rectangles, Clip_Width, Clip_Height, Dot_X, Dot_Y, Dot, Dot, Label_Color);
         end;
      end if;
   end Draw_Item_Indicators;

   --  Whether point (Px, Py) lies inside the half-open rectangle
   --  [X, X + W) x [Y, Y + H).
   function Contains_Point (X, Y, W, H, Px, Py : Natural) return Boolean is
     (W > 0 and then H > 0
      and then Px >= X and then Px < X + W
      and then Py >= Y and then Py < Y + H);

   function Item_At
     (Items : Item_Layout_Vectors.Vector;
      X     : Natural;
      Y     : Natural)
      return Natural is
   begin
      for Item of Items loop
         if Contains_Point (Item.X, Item.Y, Item.Width, Item.Height, X, Y) then
            return Item.Visible_Index;
         end if;
      end loop;
      return 0;
   end Item_At;

   function Item_At
     (Layout : Placed_Layout;
      X      : Natural;
      Y      : Natural)
      return Natural is
     (Item_At (Layout.Cells, X, Y));

   procedure Marquee_Rect
     (Start_X   : Natural;
      Start_Y   : Natural;
      Current_X : Natural;
      Current_Y : Natural;
      X         : out Natural;
      Y         : out Natural;
      Width     : out Natural;
      Height    : out Natural) is
   begin
      X := Natural'Min (Start_X, Current_X);
      Y := Natural'Min (Start_Y, Current_Y);
      Width := Natural'Max (Start_X, Current_X) - X;
      Height := Natural'Max (Start_Y, Current_Y) - Y;
   end Marquee_Rect;

   function Items_In_Rect
     (Items  : Item_Layout_Vectors.Vector;
      X      : Natural;
      Y      : Natural;
      Width  : Natural;
      Height : Natural)
      return Visible_Index_Vectors.Vector
   is
      Hits : Visible_Index_Vectors.Vector;

      --  Half-open rectangle overlap on both axes. A zero-width or zero-height
      --  marquee touches nothing, so a plain click never selects here.
      function Overlaps (Item : Item_Layout) return Boolean is
      begin
         return Width > 0
           and then Height > 0
           and then Item.Width > 0
           and then Item.Height > 0
           and then Item.X < Guikit.Layout.Saturating_Add (X, Width)
           and then X < Guikit.Layout.Saturating_Add (Item.X, Item.Width)
           and then Item.Y < Guikit.Layout.Saturating_Add (Y, Height)
           and then Y < Guikit.Layout.Saturating_Add (Item.Y, Item.Height);
      end Overlaps;
   begin
      for Item of Items loop
         if Item.Visible_Index > 0 and then Overlaps (Item) then
            Hits.Append (Item.Visible_Index);
         end if;
      end loop;
      return Hits;
   end Items_In_Rect;

   function Items_In_Rect
     (Layout : Placed_Layout;
      X      : Natural;
      Y      : Natural;
      Width  : Natural;
      Height : Natural)
      return Visible_Index_Vectors.Vector is
     (Items_In_Rect (Layout.Cells, X, Y, Width, Height));

end Guikit.Item_Grid;
