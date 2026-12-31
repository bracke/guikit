with Ada.Strings.Unbounded;

with Guikit.Utf8;
with Guikit.Widgets;

package body Guikit.Diff_View is

   use Ada.Strings.Unbounded;

   Tab_Stop : constant := 4;

   function Rows_Of
     (Left_Count  : Natural;
      Right_Count : Natural;
      Changes     : Change_Vectors.Vector)
      return Row_Vectors.Vector
   is
      Rows  : Row_Vectors.Vector;
      --  Lines of each side already in a row (0-based: the next one).
      Left  : Natural := 0;
      Right : Natural := 0;

      procedure Same_Until (Left_Stop : Natural) is
      begin
         while Left < Left_Stop and then Left < Left_Count and then Right < Right_Count loop
            Left := Left + 1;
            Right := Right + 1;
            Rows.Append (Row'(Kind => Same, Left => Left, Right => Right, others => <>));
         end loop;
      end Same_Until;
   begin
      for Index in Changes.First_Index .. Changes.Last_Index loop
         declare
            Item  : constant Change := Changes.Element (Index);
            Leads : Boolean := True;
         begin
            Same_Until (Item.Left_First);
            while Left < Natural'Min (Item.Left_After, Left_Count)
              or else Right < Natural'Min (Item.Right_After, Right_Count)
            loop
               declare
                  Has_Left  : constant Boolean := Left < Natural'Min (Item.Left_After, Left_Count);
                  Has_Right : constant Boolean := Right < Natural'Min (Item.Right_After, Right_Count);
               begin
                  if Has_Left then
                     Left := Left + 1;
                  end if;
                  if Has_Right then
                     Right := Right + 1;
                  end if;
                  Rows.Append
                    (Row'(Kind   => (if Has_Left and then Has_Right then Changed
                                     elsif Has_Left then Left_Only
                                     else Right_Only),
                          Left   => (if Has_Left then Left else 0),
                          Right  => (if Has_Right then Right else 0),
                          Change => Index,
                          Leads  => Leads));
                  Leads := False;
               end;
            end loop;
         end;
      end loop;
      Same_Until (Left_Count);
      return Rows;
   end Rows_Of;

   function First_Row_Of
     (Rows   : Row_Vectors.Vector;
      Change : Positive)
      return Natural is
   begin
      for Index in Rows.First_Index .. Rows.Last_Index loop
         if Rows.Element (Index).Change = Change then
            return Index;
         end if;
      end loop;
      return 0;
   end First_Row_Of;

   function Digits_Of (Count : Natural) return Positive is
      Result : Positive := 1;
      Rest   : Natural := Count / 10;
   begin
      while Rest > 0 loop
         Result := Result + 1;
         Rest := Rest / 10;
      end loop;
      return Result;
   end Digits_Of;

   function Layout_Of
     (X           : Natural;
      Y           : Natural;
      Width       : Natural;
      Height      : Natural;
      Left_Count  : Natural;
      Right_Count : Natural;
      Line_Height : Positive := Guikit.Layout.Reference_Line_Height)
      return View_Layout
   is
      Cell_W   : constant Positive := Guikit.Layout.Caret_Advance_Width (Line_Height);
      Bar_W    : constant Natural := Natural'Min (Width, Guikit.Layout.Scrollbar_Width (Line_Height));
      Middle_W : constant Natural := Natural'Min (Width - Bar_W, 2 * Line_Height + Cell_W);
      Side_W   : constant Natural := (Width - Bar_W - Middle_W) / 2;
      Gutter_W : constant Natural :=
        Natural'Min (Side_W, (Natural'Max (3, Digits_Of (Natural'Max (Left_Count, Right_Count))) + 1) * Cell_W);
   begin
      return
        (X            => X,
         Y            => Y,
         Width        => Width,
         Height       => Height,
         Gutter_Width => Gutter_W,
         Left_X       => X,
         Right_X      => X + Side_W + Middle_W,
         Side_Width   => Side_W,
         Middle_X     => X + Side_W,
         Middle_Width => Middle_W,
         Bar_X        => X + Width - Bar_W,
         Bar_Width    => Bar_W,
         Rows_Shown   => Height / Line_Height,
         Columns      => (if Side_W > Gutter_W + Cell_W then (Side_W - Gutter_W - Cell_W) / Cell_W else 0));
   end Layout_Of;

   function Max_Scroll
     (Row_Count : Natural;
      Layout    : View_Layout)
      return Natural is
     (if Row_Count > Layout.Rows_Shown then Row_Count - Layout.Rows_Shown else 0);

   function Scroll_To_Show
     (Row       : Positive;
      Row_Count : Natural;
      Layout    : View_Layout)
      return Natural
   is
      Above : constant Natural := Natural'Min (3, Layout.Rows_Shown / 4);
   begin
      return Natural'Min (Max_Scroll (Row_Count, Layout), (if Row > Above then Row - 1 - Above else 0));
   end Scroll_To_Show;

   function Thumb_Of
     (Row_Count   : Natural;
      Layout      : View_Layout;
      Scroll      : Natural;
      Line_Height : Positive := Guikit.Layout.Reference_Line_Height)
      return Guikit.Layout.Scrollbar_Thumb
   is
      Furthest : constant Natural := Max_Scroll (Row_Count, Layout);
   begin
      return
        Guikit.Layout.Calculate_Scrollbar_Thumb
          (Track_Length    => Layout.Rows_Shown * Line_Height,
           Visible_Amount  => Layout.Rows_Shown,
           Total_Amount    => Row_Count,
           Scroll_Position => Natural'Min (Scroll, Furthest),
           Max_Scroll      => Furthest,
           Min_Length      => Guikit.Layout.Scrollbar_Min_Thumb (Line_Height));
   end Thumb_Of;

   function Scroll_At
     (Row_Count   : Natural;
      Layout      : View_Layout;
      Thumb_Top   : Integer;
      Line_Height : Positive := Guikit.Layout.Reference_Line_Height)
      return Natural
   is
      Furthest : constant Natural := Max_Scroll (Row_Count, Layout);
      Travel   : constant Integer :=
        Layout.Rows_Shown * Line_Height - Thumb_Of (Row_Count, Layout, 0, Line_Height).Length;
   begin
      if Travel <= 0 then
         return 0;
      end if;
      --  To the nearest row: Thumb_Of rounds the other way down.
      return
        Natural
          ((Long_Long_Integer (Integer'Max (0, Integer'Min (Travel, Thumb_Top))) * Long_Long_Integer (Furthest)
            + Long_Long_Integer (Travel / 2)) / Long_Long_Integer (Travel));
   end Scroll_At;

   function Hit_Test
     (Layout      : View_Layout;
      Rows        : Row_Vectors.Vector;
      Scroll      : Natural;
      Pointer_X   : Integer;
      Pointer_Y   : Integer;
      Line_Height : Positive := Guikit.Layout.Reference_Line_Height)
      return Hit
   is
      Count : constant Natural := Natural (Rows.Length);
      First : constant Natural := Natural'Min (Scroll, Max_Scroll (Count, Layout));
   begin
      if Pointer_X < Layout.X
        or else Pointer_X >= Layout.Bar_X
        or else Pointer_Y < Layout.Y
        or else Pointer_Y >= Layout.Y + Layout.Rows_Shown * Line_Height
      then
         return (others => <>);
      end if;
      declare
         Index : constant Positive := First + (Pointer_Y - Layout.Y) / Line_Height + 1;
      begin
         if Index > Count then
            return (others => <>);
         end if;
         declare
            Item      : constant Row := Rows.Element (Index);
            In_Middle : constant Boolean :=
              Pointer_X >= Layout.Middle_X and then Pointer_X < Layout.Middle_X + Layout.Middle_Width;
         begin
            return
              (Kind   => (if not (In_Middle and then Item.Leads) then Row_Hit
                          elsif Pointer_X < Layout.Middle_X + Layout.Middle_Width / 2 then Copy_To_Right_Hit
                          else Copy_To_Left_Hit),
               Row    => Index,
               Change => Item.Change);
         end;
      end;
   end Hit_Test;

   function Line_Content (Line : String) return String is
      Last : Natural := Line'Last;
   begin
      while Last >= Line'First and then Line (Last) in ASCII.LF | ASCII.CR loop
         Last := Last - 1;
      end loop;
      return Line (Line'First .. Last);
   end Line_Content;

   function Shown_Text (Line : String) return String is
      Result : Unbounded_String;
      Column : Natural := 0;
      Last   : constant Natural := Line'First + Line_Content (Line)'Length - 1;
   begin
      for Index in Line'First .. Last loop
         if Line (Index) = ASCII.HT then
            loop
               Append (Result, ' ');
               Column := Column + 1;
               exit when Column mod Tab_Stop = 0;
            end loop;
         else
            Append (Result, Line (Index));
            --  A continuation byte of a UTF-8 sequence takes no cell.
            if Character'Pos (Line (Index)) not in 16#80# .. 16#BF# then
               Column := Column + 1;
            end if;
         end if;
      end loop;
      return To_String (Result);
   end Shown_Text;

   --  The bytes Left and Right start with in common, and end with in
   --  common past that, each cut back to whole UTF-8 characters.
   procedure Common_Ends
     (Left, Right : String;
      Prefix      : out Natural;
      Suffix      : out Natural)
   is
      function Continues (C : Character) return Boolean is (Character'Pos (C) in 16#80# .. 16#BF#);
      Shorter : constant Natural := Natural'Min (Left'Length, Right'Length);
   begin
      Prefix := 0;
      while Prefix < Shorter and then Left (Left'First + Prefix) = Right (Right'First + Prefix) loop
         Prefix := Prefix + 1;
      end loop;
      --  Not into the middle of a character the two do not share.
      while Prefix > 0
        and then Prefix < Left'Length
        and then Continues (Left (Left'First + Prefix))
      loop
         Prefix := Prefix - 1;
      end loop;
      while Prefix > 0
        and then Prefix < Right'Length
        and then Continues (Right (Right'First + Prefix))
      loop
         Prefix := Prefix - 1;
      end loop;
      Suffix := 0;
      while Suffix < Shorter - Prefix and then Left (Left'Last - Suffix) = Right (Right'Last - Suffix) loop
         Suffix := Suffix + 1;
      end loop;
      while Suffix > 0
        and then (Continues (Left (Left'Last - Suffix + 1)) or else Continues (Right (Right'Last - Suffix + 1)))
      loop
         Suffix := Suffix - 1;
      end loop;
   end Common_Ends;

   --  What Search finds in each side's shown text, in the order of the rows.
   function Found_In
     (Rows       : Row_Vectors.Vector;
      Left_Line  : not null access function (Index : Positive) return String;
      Right_Line : not null access function (Index : Positive) return String;
      Search     : not null access function
                     (Line_Count : Natural;
                      Line       : not null access function (Index : Positive) return String)
                      return Guikit.Text_Preview.Match_Vectors.Vector)
      return Match_Vectors.Vector
   is
      Count : constant Natural := Natural (Rows.Length);

      function Left_Row (Index : Positive) return String is
        (if Rows (Index).Left > 0 then Shown_Text (Left_Line (Rows (Index).Left)) else "");
      function Right_Row (Index : Positive) return String is
        (if Rows (Index).Right > 0 then Shown_Text (Right_Line (Rows (Index).Right)) else "");

      Left     : constant Guikit.Text_Preview.Match_Vectors.Vector :=
        Search (Count, Left_Row'Access);
      Right    : constant Guikit.Text_Preview.Match_Vectors.Vector :=
        Search (Count, Right_Row'Access);
      Next     : Positive := 1;
      Result   : Match_Vectors.Vector;

      procedure Add (Found : Guikit.Text_Preview.Match; Content : String; On_Right : Boolean) is
         First : constant Natural :=
           Guikit.Utf8.Display_Units (Content (Content'First .. Content'First + Found.First - 2));
      begin
         Result.Append
           (Match'(Row      => Found.Line,
                   On_Right => On_Right,
                   First    => First,
                   After    =>
                     First
                     + Guikit.Utf8.Display_Units
                         (Content (Content'First + Found.First - 1 .. Content'First + Found.Last - 1))));
      end Add;
   begin
      for Found of Left loop
         while Next <= Natural (Right.Length) and then Right (Next).Line < Found.Line loop
            Add (Right (Next), Right_Row (Right (Next).Line), On_Right => True);
            Next := Next + 1;
         end loop;
         Add (Found, Left_Row (Found.Line), On_Right => False);
      end loop;
      for Index in Next .. Natural (Right.Length) loop
         Add (Right (Index), Right_Row (Right (Index).Line), On_Right => True);
      end loop;
      return Result;
   end Found_In;

   function Find
     (Rows       : Row_Vectors.Vector;
      Left_Line  : not null access function (Index : Positive) return String;
      Right_Line : not null access function (Index : Positive) return String;
      Query      : String)
      return Match_Vectors.Vector
   is
      function Search
        (Line_Count : Natural;
         Line       : not null access function (Index : Positive) return String)
         return Guikit.Text_Preview.Match_Vectors.Vector is
        (Guikit.Text_Preview.Find (Line_Count, Line, Query));
   begin
      return Found_In (Rows, Left_Line, Right_Line, Search'Access);
   end Find;

   function Find
     (Rows       : Row_Vectors.Vector;
      Left_Line  : not null access function (Index : Positive) return String;
      Right_Line : not null access function (Index : Positive) return String;
      Next       : not null access procedure
                     (Content : String; From : Positive; First : out Positive; Last : out Natural))
      return Match_Vectors.Vector
   is
      function Search
        (Line_Count : Natural;
         Line       : not null access function (Index : Positive) return String)
         return Guikit.Text_Preview.Match_Vectors.Vector is
        (Guikit.Text_Preview.Find (Line_Count, Line, Next));
   begin
      return Found_In (Rows, Left_Line, Right_Line, Search'Access);
   end Find;

   function Column_Scroll_To_Show
     (Found         : Match;
      Layout        : View_Layout;
      Column_Scroll : Natural)
      return Natural is
     (if Found.First >= Column_Scroll and then Found.After <= Column_Scroll + Layout.Columns then Column_Scroll
      elsif Found.After <= Layout.Columns then 0
      else Found.First - Natural'Min (Found.First, Layout.Columns / 4));

   --  The byte of a line the cell boundary Cell is nearest to: its tabs are as
   --  wide as Shown_Text makes them.
   function Byte_At (Content : String; Cell : Natural) return Positive is
      Index  : Integer := Content'First;
      Column : Natural := 0;  --  characters, by which tab stops are counted
      Cells  : Natural := 0;
      Fresh  : Guikit.Utf8.Measure_State;  --  as a text begins
      State  : Guikit.Utf8.Measure_State;
      Starts : Boolean;
   begin
      while Index <= Content'Last loop
         declare
            Next  : Integer := Index;
            Code  : Natural;
            Wide  : Natural;
            Steps : Positive := 1;
         begin
            Guikit.Utf8.Decode_Next_Codepoint (Content, Next, Code);
            if Code = Character'Pos (ASCII.HT) then
               Steps := Tab_Stop - Column mod Tab_Stop;
               Wide := Steps;
               State := Fresh;
            else
               Guikit.Utf8.Measure (State, Code, Wide, Starts);
            end if;
            exit when Cells + Wide > Cell and then Cells + Wide - Cell > Cell - Cells;
            Cells := Cells + Wide;
            Column := Column + Steps;
            Index := Next;
            exit when Cells > Cell;
         end;
      end loop;
      return Index - Content'First + 1;
   end Byte_At;

   function Place_At
     (Layout        : View_Layout;
      Rows          : Row_Vectors.Vector;
      Line          : not null access function (Index : Positive) return String;
      On_Right      : Boolean;
      Scroll        : Natural;
      Column_Scroll : Natural;
      Pointer_X     : Integer;
      Pointer_Y     : Integer;
      Line_Height   : Positive := Guikit.Layout.Reference_Line_Height)
      return Guikit.Text_Preview.Place
   is
      function Number (Row : Positive) return Natural is
        (if On_Right then Rows (Row).Right else Rows (Row).Left);

      Count  : constant Natural := Natural (Rows.Length);
      Cell_W : constant Positive := Guikit.Layout.Caret_Advance_Width (Line_Height);
      Below  : constant Natural :=
        Natural'Min (Integer'Max (0, Pointer_Y - Layout.Y) / Line_Height, Natural'Max (1, Layout.Rows_Shown) - 1);
      At_Row : constant Positive := Natural'Min (Scroll, Max_Scroll (Count, Layout)) + Below + 1;
      Text_X : constant Natural :=
        (if On_Right then Layout.Right_X else Layout.Left_X) + Layout.Gutter_Width + Cell_W / 2;
   begin
      if At_Row <= Count and then Number (At_Row) > 0 then
         return
           (Line => Number (At_Row),
            Byte =>
              Byte_At
                (Line_Content (Line (Number (At_Row))),
                 Column_Scroll + (Integer'Max (0, Pointer_X - Text_X) + Cell_W / 2) / Cell_W));
      end if;
      for Row in reverse 1 .. Natural'Min (At_Row, Count) loop
         if Number (Row) > 0 then
            return (Line => Number (Row), Byte => Line_Content (Line (Number (Row)))'Length + 1);
         end if;
      end loop;
      return (others => <>);
   end Place_At;

   procedure Draw
     (Rectangles     : in out Guikit.Draw.Rectangle_Command_Vectors.Vector;
      Triangles      : in out Guikit.Draw.Triangle_Command_Vectors.Vector;
      Text           : in out Guikit.Draw.Text_Command_Vectors.Vector;
      Clip_Width     : Natural;
      Clip_Height    : Natural;
      Layout         : View_Layout;
      Rows           : Row_Vectors.Vector;
      Left_Line      : not null access function (Index : Positive) return String;
      Right_Line     : not null access function (Index : Positive) return String;
      Scroll         : Natural := 0;
      Column_Scroll  : Natural := 0;
      Current_Change : Natural := 0;
      Line_Height    : Positive := Guikit.Layout.Reference_Line_Height;
      Matches        : Match_Vectors.Vector := No_Matches;
      Current_Match  : Natural := 0;
      Selected       : Guikit.Text_Preview.Selection := Guikit.Text_Preview.No_Selection;
      Selected_On_Right : Boolean := False)
   is
      use Guikit.Draw;
      use type Guikit.Text_Preview.Place;

      Count    : constant Natural := Natural (Rows.Length);
      Furthest : constant Natural := Max_Scroll (Count, Layout);
      First    : constant Natural := Natural'Min (Scroll, Furthest);
      Cell_W   : constant Positive := Guikit.Layout.Caret_Advance_Width (Line_Height);

      procedure Fill (X, Y, W, H : Natural; Color : Render_Color) is
      begin
         if W > 0 and then H > 0 and then X < Clip_Width and then Y < Clip_Height then
            Rectangles.Append
              (Rectangle_Command'
                 (X      => X,
                  Y      => Y,
                  Width  => Natural'Min (W, Clip_Width - X),
                  Height => Natural'Min (H, Clip_Height - Y),
                  Color  => Color));
         end if;
      end Fill;

      procedure Write
        (X, Y, W   : Natural;
         Content   : String;
         Color     : Render_Color;
         Align_End : Boolean := False) is
      begin
         if W > 0 and then Content'Length > 0 and then X < Clip_Width and then Y < Clip_Height then
            Text.Append
              (Text_Command'
                 (X         => X,
                  Y         => Y,
                  Width     => Natural'Min (W, Clip_Width - X),
                  Height    => Natural'Min (Line_Height, Clip_Height - Y),
                  Text      => To_Unbounded_String (Content),
                  Color     => Color,
                  Align_End => Align_End,
                  others    => <>));
         end if;
      end Write;

      --  The cells From .. To - 1 of a side's text tinted, less what is
      --  scrolled off its left or past its right.
      procedure Tint_Cells (Text_X, Y, From, To : Natural; Color : Render_Color) is
         Shown_From : constant Natural := Natural'Max (From, Column_Scroll);
         Shown_To   : constant Natural := Natural'Min (To, Column_Scroll + Layout.Columns);
      begin
         if Shown_From < Shown_To then
            Fill (Text_X + (Shown_From - Column_Scroll) * Cell_W, Y, (Shown_To - Shown_From) * Cell_W,
                  Line_Height, Color);
         end if;
      end Tint_Cells;

      --  The selection's part in a line of its side, over the row's tints;
      --  where it goes on past the line, half a cell for the line's end.
      procedure Mark_Selected (Number, Y : Natural; Content : String) is
         Text_X : constant Natural :=
           (if Selected_On_Right then Layout.Right_X else Layout.Left_X) + Layout.Gutter_Width + Cell_W / 2;

         --  The cell a byte of the line begins at.
         function Cell_Of (Byte : Positive) return Natural is
           (Guikit.Utf8.Display_Units
              (Shown_Text (Content (Content'First .. Content'First + Natural'Min (Byte - 1, Content'Length) - 1))));

         From, To : Natural;
      begin
         if Number not in Selected.From.Line .. Selected.To.Line or else Selected.From = Selected.To then
            return;
         end if;
         From := (if Selected.From.Line < Number then 0 else Cell_Of (Selected.From.Byte));
         To := Cell_Of ((if Selected.To.Line > Number then Content'Length + 1 else Selected.To.Byte));
         Tint_Cells (Text_X, Y, From, To, Syntax_Selection_Color);
         if Selected.To.Line > Number and then To in Column_Scroll .. Column_Scroll + Layout.Columns then
            Fill (Text_X + (To - Column_Scroll) * Cell_W, Y, Natural'Max (1, Cell_W / 2), Line_Height,
                  Syntax_Selection_Color);
         end if;
      end Mark_Selected;

      --  The first match not above the row being drawn.
      Next_Match : Positive := 1;

      --  A row's matches, over its tints.
      procedure Mark_Matches (Row_Index : Positive; Y : Natural) is
      begin
         while Next_Match <= Natural (Matches.Length) and then Matches (Next_Match).Row < Row_Index loop
            Next_Match := Next_Match + 1;
         end loop;
         while Next_Match <= Natural (Matches.Length) and then Matches (Next_Match).Row = Row_Index loop
            declare
               Found  : constant Match := Matches (Next_Match);
               Side_X : constant Natural := (if Found.On_Right then Layout.Right_X else Layout.Left_X);
               From   : constant Natural := Natural'Max (Found.First, Column_Scroll);
               To     : constant Natural := Natural'Min (Found.After, Column_Scroll + Layout.Columns);
            begin
               if From < To then
                  Guikit.Widgets.Draw_Match
                    (Rectangles, Clip_Width, Clip_Height,
                     X           => Side_X + Layout.Gutter_Width + Cell_W / 2 + (From - Column_Scroll) * Cell_W,
                     Y           => Y,
                     Width       => (To - From) * Cell_W,
                     Current     => Next_Match = Current_Match,
                     Line_Height => Line_Height);
               end if;
            end;
            Next_Match := Next_Match + 1;
         end loop;
      end Mark_Matches;

      --  One side of a row: its tint, its line number and its text.
      procedure Draw_Side
        (Side_X  : Natural;
         Y       : Natural;
         Number  : Natural;
         Content : String;
         Tint    : Render_Color;
         Tinted  : Boolean)
      is
         Text_X : constant Natural := Side_X + Layout.Gutter_Width + Cell_W / 2;
      begin
         if Tinted then
            Fill (Side_X, Y, Layout.Side_Width, Line_Height, Tint);
         end if;
         if Number > 0 then
            declare
               Image : constant String := Natural'Image (Number);
               Off   : constant String := Guikit.Utf8.Prefix_By_Units (Content, Column_Scroll);
               Rest  : constant String := Content (Content'First + Off'Length .. Content'Last);
            begin
               Write
                 (Side_X, Y, (if Layout.Gutter_Width > Cell_W / 2 then Layout.Gutter_Width - Cell_W / 2 else 0),
                  Image (Image'First + 1 .. Image'Last), Muted_Text_Color, Align_End => True);
               Write
                 (Text_X, Y, Layout.Columns * Cell_W, Guikit.Utf8.Prefix_By_Units (Rest, Layout.Columns),
                  Text_Color);
            end;
         end if;
      end Draw_Side;

      --  A filled arrow head in a Line_Height square from (X, Y).
      procedure Arrow (X, Y : Natural; Points_Right : Boolean; Color : Render_Color) is
         Inset : constant Float := Float (Line_Height) * 0.28;
         Near  : constant Float := Float (X) + Inset;
         Far   : constant Float := Float (X + Line_Height) - Inset;
         Top   : constant Float := Float (Y) + Inset;
         Low   : constant Float := Float (Y + Line_Height) - Inset;
         Mid   : constant Float := Float (Y) + Float (Line_Height) / 2.0;
      begin
         if X + Line_Height <= Clip_Width and then Y + Line_Height <= Clip_Height then
            Triangles.Append
              (if Points_Right
               then Triangle_Command'(X1 => Near, Y1 => Top, X2 => Near, Y2 => Low, X3 => Far, Y3 => Mid,
                                      Color => Color)
               else Triangle_Command'(X1 => Far, Y1 => Top, X2 => Far, Y2 => Low, X3 => Near, Y3 => Mid,
                                      Color => Color));
         end if;
      end Arrow;
   begin
      for Offset in 1 .. Natural'Min (Layout.Rows_Shown, Count - First) loop
         declare
            Item    : constant Row := Rows.Element (First + Offset);
            Y       : constant Natural := Layout.Y + (Offset - 1) * Line_Height;
            Left    : constant String := (if Item.Left > 0 then Shown_Text (Left_Line (Item.Left)) else "");
            Right   : constant String := (if Item.Right > 0 then Shown_Text (Right_Line (Item.Right)) else "");
            Current : constant Boolean := Item.Change > 0 and then Item.Change = Current_Change;
         begin
            Draw_Side
              (Layout.Left_X, Y, Item.Left, Left,
               (if Item.Kind = Right_Only then Alternate_Row_Color else Diff_Removed_Color),
               Tinted => Item.Kind /= Same);
            Draw_Side
              (Layout.Right_X, Y, Item.Right, Right,
               (if Item.Kind = Left_Only then Alternate_Row_Color else Diff_Added_Color),
               Tinted => Item.Kind /= Same);
            if Item.Kind = Changed then
               declare
                  Prefix, Suffix : Natural;
               begin
                  Common_Ends (Left, Right, Prefix, Suffix);
                  Tint_Cells
                    (Layout.Left_X + Layout.Gutter_Width + Cell_W / 2, Y,
                     Guikit.Utf8.Display_Units (Left (Left'First .. Left'First + Prefix - 1)),
                     Guikit.Utf8.Display_Units (Left (Left'First .. Left'Last - Suffix)),
                     Diff_Removed_Strong_Color);
                  Tint_Cells
                    (Layout.Right_X + Layout.Gutter_Width + Cell_W / 2, Y,
                     Guikit.Utf8.Display_Units (Right (Right'First .. Right'First + Prefix - 1)),
                     Guikit.Utf8.Display_Units (Right (Right'First .. Right'Last - Suffix)),
                     Diff_Added_Strong_Color);
               end;
            end if;
            if Selected_On_Right and then Item.Right > 0 then
               Mark_Selected (Item.Right, Y, Line_Content (Right_Line (Item.Right)));
            elsif not Selected_On_Right and then Item.Left > 0 then
               Mark_Selected (Item.Left, Y, Line_Content (Left_Line (Item.Left)));
            end if;
            Mark_Matches (First + Offset, Y);
            if Current then
               Fill (Layout.Middle_X, Y, Layout.Middle_Width, Line_Height, Selected_Item_Color);
            end if;
            if Item.Leads and then Layout.Middle_Width >= 2 * Line_Height then
               Arrow
                 (Layout.Middle_X + (Layout.Middle_Width / 2 - Line_Height) / 2, Y, Points_Right => True,
                  Color => (if Current then Accent_Blue_Color else Muted_Text_Color));
               Arrow
                 (Layout.Middle_X + Layout.Middle_Width / 2 + (Layout.Middle_Width / 2 - Line_Height) / 2, Y,
                  Points_Right => False,
                  Color        => (if Current then Accent_Blue_Color else Muted_Text_Color));
            end if;
         end;
      end loop;

      --  The tints go under the text: a tint is a rectangle, and rectangles
      --  are drawn before text whatever the order here.
      Fill (Layout.Middle_X, Layout.Y, 1, Layout.Height, Border_Color);
      Fill (Layout.Middle_X + Layout.Middle_Width, Layout.Y, 1, Layout.Height, Border_Color);

      if Furthest > 0 and then Layout.Rows_Shown > 0 then
         Guikit.Widgets.Draw_Scrollbar
           (Rectangles, Clip_Width, Clip_Height,
            Track_X      => Layout.Bar_X,
            Track_Y      => Layout.Y,
            Track_Length => Layout.Rows_Shown * Line_Height,
            Thumb        => Thumb_Of (Count, Layout, First, Line_Height),
            Line_Height  => Line_Height,
            Room         => Layout.Bar_Width);
      end if;
   end Draw;

end Guikit.Diff_View;
