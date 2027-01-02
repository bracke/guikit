with Ada.Wide_Wide_Characters.Handling;

with Guikit.Bidi;
with Guikit.Text_Fields;
with Guikit.Utf8;
with Guikit.Widgets;

package body Guikit.Text_Preview is

   use Ada.Strings.Unbounded;
   use type Guikit.Draw.Render_Color;

   function Text_Width
     (Width       : Natural;
      Line_Height : Positive := Guikit.Layout.Reference_Line_Height)
      return Natural
   is
      Kept : constant Natural := 2 * Guikit.Layout.Scaled (4, Line_Height);
   begin
      return (if Width > Kept then Width - Kept else Width);
   end Text_Width;

   --  A line's number as it is drawn.
   function Number_Image (Number : Natural) return String is
      Image : constant String := Natural'Image (Number);
   begin
      return Image (Image'First + 1 .. Image'Last);
   end Number_Image;

   function Numbers_Width
     (Line_Count  : Natural;
      Width       : Natural;
      Line_Height : Positive := Guikit.Layout.Reference_Line_Height)
      return Natural
   is
      Wanted : constant Natural :=
        (Number_Image (Line_Count)'Length + 1) * Guikit.Layout.Caret_Advance_Width (Line_Height);
   begin
      return (if Line_Count = 0 or else Wanted > Width / 3 then 0 else Wanted);
   end Numbers_Width;

   procedure Set_Style (Kept : in out Wrapping; Line : Positive; Style : Line_Style) is
   begin
      while Kept.Styles.Last_Index < Line loop
         Kept.Styles.Append (Line_Style'(others => <>));
      end loop;
      Kept.Styles.Replace_Element (Line, Style);
      Kept.Columns := 0;
   end Set_Style;

   procedure Copy_Styles (From : Wrapping; To : in out Wrapping) is
   begin
      To.Styles := From.Styles;
   end Copy_Styles;

   function Same_Styles (Left, Right : Wrapping) return Boolean is
      use type Line_Style_Vectors.Vector;
   begin
      return Left.Styles = Right.Styles;
   end Same_Styles;

   function Source_Of (Kept : Wrapping; Line : Positive) return Positive is
     (if Line <= Kept.Styles.Last_Index then Kept.Styles (Line).Source else Line);

   function Line_At_Row (Kept : Wrapping_Access; Row : Positive) return Natural is
     (if Kept = null or else Row > Kept.Rows.Last_Index then 0 else Kept.Rows (Row).Line);

   function Is_Styled (Kept : Wrapping) return Boolean is (not Kept.Styles.Is_Empty);

   --  How a line is drawn; plainly where it has no style.
   function Style_Of (Kept : Wrapping; Line : Positive) return Line_Style is
     (if Line <= Kept.Styles.Last_Index then Kept.Styles (Line) else (others => <>));

   --  Where a row of a line stands in the box, and how its text is laid out.
   type Row_Geometry is record
      --  From the box's left edge to its text.
      Left   : Natural := 0;
      --  The height and the cell of its text.
      Line_H : Positive := 1;
      Cell_W : Positive := 1;
      --  The rows of the box it takes, in pixels, and its text in them.
      Height : Positive := 1;
      Down   : Natural := 0;
   end record;

   --  A style's row, First or a later one, in a box whose text is Text_W wide.
   function Geometry_Of
     (Style       : Line_Style;
      First       : Boolean;
      Text_W      : Natural;
      Line_Height : Positive) return Row_Geometry
   is
      Cell_W : constant Positive := Guikit.Layout.Caret_Advance_Width (Line_Height);
      Large  : constant Positive := Large_Line_Height (Line_Height);
      --  A narrow box keeps half of it for the text.
      Left   : constant Natural :=
        Natural'Min
          (Guikit.Layout.Saturating_Multiply
             (Guikit.Layout.Saturating_Add (Style.Indent, (if First then 0 else Style.Hang)), Cell_W),
           Text_W / 2);
   begin
      return
        (if Style.Large
         then (Left   => Left,
               Line_H => Large,
               Cell_W => Guikit.Layout.Caret_Advance_Width (Large),
               Height => 2 * Line_Height,
               Down   => (2 * Line_Height - Large) / 2)
         else (Left => Left, Line_H => Line_Height, Cell_W => Cell_W, Height => Line_Height, Down => 0));
   end Geometry_Of;

   --  Whether a line is drawn as its picture.
   function Is_Pictured (Style : Line_Style) return Boolean is
     (Length (Style.Picture) > 0 and then Style.Picture_Width > 0 and then Style.Picture_Height > 0);

   --  How a picture is drawn.
   type Picture_Extent is record
      Left   : Natural := 0;
      Width  : Positive := 1;
      Height : Positive := 1;
   end record;

   --  A picture is as wide as it is or the text asks, larger with larger
   --  text, and no wider than there is room for.
   function Extent_Of (Style : Line_Style; Text_W : Natural; Line_Height : Positive) return Picture_Extent
     with Pre => Is_Pictured (Style)
   is
      Left   : constant Natural := Geometry_Of (Style, True, Text_W, Line_Height).Left;
      Width  : constant Positive :=
        Natural'Max
          (1, Natural'Min
                (Text_W - Left,
                 Guikit.Layout.Scaled
                   ((if Style.Picture_Asked > 0 then Style.Picture_Asked else Style.Picture_Width), Line_Height)));
      Height : constant Long_Long_Integer :=
        Long_Long_Integer (Width) * Long_Long_Integer (Style.Picture_Height)
          / Long_Long_Integer (Style.Picture_Width);
   begin
      --  One thin as a thread is not as long as the text can be.
      return (Left, Width, Positive (Long_Long_Integer'Max (1, Long_Long_Integer'Min (Height, 65_536))));
   end Extent_Of;

   --  The lines' rows in a box Width wide, worked out unless Kept has them.
   procedure Wrap_Into
     (Kept        : in out Wrapping;
      Line_Count  : Natural;
      Line        : not null access function (Index : Positive) return String;
      Width       : Natural;
      Line_Height : Positive)
   is
      Text_W  : constant Natural := Text_Width (Width, Line_Height);
      Columns : constant Positive :=
        Natural'Max (1, Text_W / Guikit.Layout.Caret_Advance_Width (Line_Height));
      Styled  : constant Boolean := Is_Styled (Kept);
      Exact   : constant Natural := (if Styled then Text_W else 0);
   begin
      if Kept.Columns = Columns and then Kept.Width = Exact and then Kept.Line_Count = Line_Count
        and then (not Styled or else Kept.Line_Height = Line_Height)
      then
         return;
      end if;
      Kept.Columns := Columns;
      Kept.Width := Exact;
      Kept.Line_Height := Line_Height;
      Kept.Line_Count := Line_Count;
      Kept.Rows.Clear;
      for Number in 1 .. Line_Count loop
         declare
            Content : constant String := Line (Number);
            Before  : constant Integer := Content'First - 1;
            From    : Positive := Content'First;
            Style   : constant Line_Style := (if Styled then Style_Of (Kept, Number) else (others => <>));

            --  The columns the row from From on has.
            function Room return Positive is
               Row : constant Row_Geometry := Geometry_Of (Style, From = Content'First, Text_W, Line_Height);
            begin
               return Natural'Max (1, (Text_W - Row.Left) / Row.Cell_W);
            end Room;

            procedure Add_Row (First : Positive; Last : Natural) is
            begin
               if Style.Large then
                  Kept.Rows.Append (Row_Place'(Number, First, Last, Upper, Above => 0));
                  Kept.Rows.Append (Row_Place'(Number, First, Last, Lower, Above => 0));
               else
                  Kept.Rows.Append (Row_Place'(Number, First, Last, Whole, Above => 0));
               end if;
            end Add_Row;
         begin
            if Is_Pictured (Style) then
               --  Its text is not drawn, and the whole of it is in every row.
               for Above in 0 .. (Extent_Of (Style, Text_W, Line_Height).Height - 1) / Line_Height loop
                  Kept.Rows.Append (Row_Place'(Number, 1, Content'Length, Pictured, Above));
               end loop;
               From := Content'Last + 1;
            elsif Content'Length = 0 then
               Add_Row (First => 1, Last => 0);
            end if;
            while From <= Content'Last loop
               declare
                  Fits : constant Natural :=
                    Guikit.Utf8.Prefix_By_Units
                      (Content (From .. Content'Last), (if Styled then Room else Columns))'Length;
                  --  A character wider than the box is a row of its own.
                  Take : Natural :=
                    (if Fits > 0 then Fits
                     else Natural'Max
                            (1, Guikit.Utf8.Prefix_By_Units (Content (From .. Content'Last), 2)'Length));
               begin
                  --  Short of the line's end, break after the row's last space.
                  if From + Take - 1 < Content'Last then
                     for Index in reverse From + 1 .. From + Take - 1 loop
                        if Content (Index) = ' ' then
                           Take := Index - From + 1;
                           exit;
                        end if;
                     end loop;
                  end if;
                  Add_Row (First => From - Before, Last => From + Take - 1 - Before);
                  From := From + Take;
               end;
            end loop;
         end;
      end loop;
   end Wrap_Into;

   --  The Index-th row with its text.
   function Row_At
     (Kept  : Wrapping;
      Line  : not null access function (Index : Positive) return String;
      Index : Positive) return Row
   is
      Place   : constant Row_Place := Kept.Rows (Index);
      Content : constant String := Line (Place.Line);
   begin
      return
        (Text  => To_Unbounded_String (Content (Content'First + Place.First - 1 .. Content'First + Place.Last - 1)),
         Line  => Place.Line,
         First => Place.First);
   end Row_At;

   function Wrap
     (Line_Count  : Natural;
      Line        : not null access function (Index : Positive) return String;
      Width       : Natural;
      Line_Height : Positive := Guikit.Layout.Reference_Line_Height)
      return Row_Vectors.Vector
   is
      Places : Wrapping;
   begin
      Wrap_Into (Places, Line_Count, Line, Width, Line_Height);
      return Rows : Row_Vectors.Vector do
         for Index in 1 .. Natural (Places.Rows.Length) loop
            Rows.Append (Row_At (Places, Line, Index));
         end loop;
      end return;
   end Wrap;

   function Row_Count
     (Line_Count  : Natural;
      Line        : not null access function (Index : Positive) return String;
      Width       : Natural;
      Line_Height : Positive := Guikit.Layout.Reference_Line_Height;
      Kept        : Wrapping_Access := null)
      return Natural
   is
      Own  : aliased Wrapping;
      Used : constant not null Wrapping_Access := (if Kept = null then Own'Unchecked_Access else Kept);
   begin
      Wrap_Into (Used.all, Line_Count, Line, Width, Line_Height);
      return Natural (Used.Rows.Length);
   end Row_Count;

   function Row_Of
     (Line_Count  : Natural;
      Line        : not null access function (Index : Positive) return String;
      Width       : Natural;
      Found       : Match;
      Line_Height : Positive := Guikit.Layout.Reference_Line_Height;
      Kept        : Wrapping_Access := null)
      return Natural
   is
      Own    : aliased Wrapping;
      Used   : constant not null Wrapping_Access := (if Kept = null then Own'Unchecked_Access else Kept);
      Result : Natural := 0;
   begin
      Wrap_Into (Used.all, Line_Count, Line, Width, Line_Height);
      for Index in 1 .. Natural (Used.Rows.Length) loop
         exit when Used.Rows (Index).Line > Found.Line;
         if Used.Rows (Index).Line = Found.Line and then Used.Rows (Index).First <= Found.First
           and then Used.Rows (Index).Part /= Lower and then Used.Rows (Index).Above = 0
         then
            Result := Index;
         end if;
      end loop;
      return Result;
   end Row_Of;

   function Find
     (Line_Count : Natural;
      Line       : not null access function (Index : Positive) return String;
      Query      : String)
      return Match_Vectors.Vector
   is
      --  KMP prefix lengths and a ring of byte offsets keep working storage
      --  proportional to the query even for a file with no line breaks.
      package Numbers is new Ada.Containers.Vectors (Positive, Natural);
      Pattern, Prefix, Starts : Numbers.Vector;
      Result : Match_Vectors.Vector;

      function Lower (Code : Natural) return Natural is
        (if Code < 128
         then (if Code in Character'Pos ('A') .. Character'Pos ('Z') then Code + 32 else Code)
         else Wide_Wide_Character'Pos
           (Ada.Wide_Wide_Characters.Handling.To_Lower (Wide_Wide_Character'Val (Code))));

      --  Extend a matched prefix, falling back to its longest matching suffix.
      function Advance (Matched, Code : Natural) return Natural is
         N : Natural := Matched;
      begin
         while N > 0 and then Pattern (N + 1) /= Code loop
            N := Prefix (N);
         end loop;
         return (if Pattern (N + 1) = Code then N + 1 else N);
      end Advance;

      procedure Search_Line (Number : Positive; Content : String) is
         Index : Integer := Content'First;
         Code, Matched : Natural := 0;
         Slot : Positive := 1;
      begin
         while Index <= Content'Last loop
            Starts.Replace_Element (Slot, Index - Content'First + 1);
            Slot := (if Slot = Pattern.Last_Index then 1 else Slot + 1);
            Guikit.Utf8.Decode_Next_Codepoint (Content, Index, Code);
            Matched := Advance (Matched, Lower (Code));
            if Matched = Pattern.Last_Index then
               Result.Append (Match'(Number, Starts (Slot), Index - Content'First));
               Matched := 0;  --  matches do not overlap
            end if;
         end loop;
      end Search_Line;

      Index : Integer := Query'First;
      Code : Natural;
   begin
      while Index <= Query'Last loop
         Guikit.Utf8.Decode_Next_Codepoint (Query, Index, Code);
         Code := Lower (Code);
         Pattern.Append (Code);
         Prefix.Append (Natural'(if Prefix.Is_Empty then 0 else Advance (Prefix.Last_Element, Code)));
         Starts.Append (0);
      end loop;
      if not Pattern.Is_Empty then
         for Number in 1 .. Line_Count loop
            Search_Line (Number, Line (Number));
         end loop;
      end if;
      return Result;
   end Find;

   function Find
     (Line_Count : Natural;
      Line       : not null access function (Index : Positive) return String;
      Next       : not null access procedure
                     (Content : String; From : Positive; First : out Positive; Last : out Natural))
      return Match_Vectors.Vector
   is
      Result : Match_Vectors.Vector;

      procedure Search_Line (Number : Positive; Content : String) is
         From  : Positive := 1;
         First : Positive;
         Last  : Natural;
      begin
         while From <= Content'Length loop
            Next (Content, From, First, Last);
            exit when Last < First or else First < From or else Last > Content'Length;
            Result.Append (Match'(Number, First, Last));
            From := Last + 1;
         end loop;
      end Search_Line;
   begin
      for Number in 1 .. Line_Count loop
         Search_Line (Number, Line (Number));
      end loop;
      return Result;
   end Find;

   function Row_Of (Rows : Row_Vectors.Vector; Found : Match) return Natural is
      Result : Natural := 0;
   begin
      for Index in 1 .. Natural (Rows.Length) loop
         exit when Rows (Index).Line > Found.Line;
         if Rows (Index).Line = Found.Line and then Rows (Index).First <= Found.First then
            Result := Index;
         end if;
      end loop;
      return Result;
   end Row_Of;

   function Max_Scroll
     (Row_Count   : Natural;
      Has_Note    : Boolean;
      Height      : Natural;
      Line_Height : Positive := Guikit.Layout.Reference_Line_Height)
      return Natural
   is
      Shown : constant Natural := Rows_Shown (Height, Line_Height);
      Total : constant Natural := Row_Count + (if Has_Note then 1 else 0);
   begin
      return (if Total > Shown then Total - Shown else 0);
   end Max_Scroll;

   --  Pixels from a row's left edge to the caret after Bytes of it: as a
   --  plain row is laid out, right-to-left text included; a source row's
   --  pieces stand at their cells.
   function Edge
     (Content     : String;
      Bytes       : Natural;
      Plain       : Boolean;
      Text_W      : Natural;
      Line_Height : Positive) return Natural is
     (if Plain
      then Guikit.Text_Fields.Caret_X (Content, Bytes, Text_W, Line_Height, Caret_Width => 0)
      else Guikit.Utf8.Display_Units (Content (Content'First .. Content'First + Bytes - 1))
           * Guikit.Layout.Caret_Advance_Width (Line_Height));

   function Language_Of
     (File_Name  : String;
      Line_Count : Natural;
      Line       : not null access function (Index : Positive) return String)
      return Guikit.Code_Highlight.Language is
     (Guikit.Code_Highlight.Language_Of (File_Name, (if Line_Count = 0 then "" else Line (1))));

   function Place_At
     (Line_Count  : Natural;
      Line        : not null access function (Index : Positive) return String;
      File_Name   : String;
      X           : Integer;
      Y           : Integer;
      Width       : Natural;
      Height      : Natural;
      Scroll      : Natural;
      Has_Note    : Boolean;
      Line_Height : Positive := Guikit.Layout.Reference_Line_Height;
      Kept        : Wrapping_Access := null)
      return Place
   is
      use type Guikit.Code_Highlight.Language;
      Own    : aliased Wrapping;
      Used   : constant not null Wrapping_Access := (if Kept = null then Own'Unchecked_Access else Kept);
      Count  : constant Natural := Row_Count (Line_Count, Line, Width, Line_Height, Used);
      Shown  : constant Natural := Rows_Shown (Height, Line_Height);
      First  : constant Natural := Natural'Min (Scroll, Max_Scroll (Count, Has_Note, Height, Line_Height));
      Below  : constant Natural :=
        Natural'Min (Natural'Max (0, Y) / Line_Height, Natural'Max (1, Shown) - 1);
      Cell_W : constant Positive := Guikit.Layout.Caret_Advance_Width (Line_Height);
   begin
      if Count = 0 then
         return (others => <>);
      elsif First + Below >= Count then
         return (Line => Used.Rows.Last_Element.Line, Byte => Used.Rows.Last_Element.Last + 1);
      end if;
      declare
         Item    : constant Row := Row_At (Used.all, Line, First + Below + 1);
         Content : constant String := To_String (Item.Text);
         Right   : constant Natural := Natural'Min (Natural'Max (0, X), Width);
         Text_W  : constant Natural := Text_Width (Width, Line_Height);
      begin
         if Used.Rows (First + Below + 1).Part = Pictured then
            declare
               Shown : constant Picture_Extent := Extent_Of (Style_Of (Used.all, Item.Line), Text_W, Line_Height);
            begin
               return (Line => Item.Line,
                       Byte => (if Right < Shown.Left + Shown.Width / 2 then 1 else Content'Length + 1));
            end;
         elsif Is_Styled (Used.all) then
            declare
               Spot   : constant Row_Geometry :=
                 Geometry_Of (Style_Of (Used.all, Item.Line), Item.First = 1, Text_W, Line_Height);
               Across : constant Natural := Natural'Max (0, Right - Spot.Left);
            begin
               return
                 (Line => Item.Line,
                  Byte => Item.First
                    + (if Guikit.Bidi.Needs_Layout (Content)
                       then Guikit.Text_Fields.Cursor_At (Content, 0, Across, Text_W - Spot.Left, Spot.Line_H)
                       else Guikit.Utf8.Prefix_By_Units
                              (Content, (Across + Spot.Cell_W / 2) / Spot.Cell_W)'Length));
            end;
         end if;
         return
           (Line => Item.Line,
            Byte => Item.First
              + (if Language_Of (File_Name, Line_Count, Line) = Guikit.Code_Highlight.Plain_Text
                 then Guikit.Text_Fields.Cursor_At
                        (Content, 0, Right, Text_W, Line_Height)
                 else Guikit.Utf8.Prefix_By_Units (Content, (Right + Cell_W / 2) / Cell_W)'Length));
      end;
   end Place_At;

   function Link_At
     (Line_Count  : Natural;
      Line        : not null access function (Index : Positive) return String;
      X           : Integer;
      Y           : Integer;
      Width       : Natural;
      Height      : Natural;
      Scroll      : Natural;
      Has_Note    : Boolean;
      Line_Height : Positive := Guikit.Layout.Reference_Line_Height;
      Kept        : Wrapping_Access := null)
      return String
   is
      Shown : constant Natural := Rows_Shown (Height, Line_Height);
      Count : Natural;
      Index : Positive;
   begin
      --  Only a formatted text has links.
      if Kept = null or else not Is_Styled (Kept.all) or else X < 0 or else Y < 0 or else X >= Width
        or else Y / Line_Height >= Shown
      then
         return "";
      end if;
      Count := Row_Count (Line_Count, Line, Width, Line_Height, Kept);
      Index := Natural'Min (Scroll, Max_Scroll (Count, Has_Note, Height, Line_Height)) + Y / Line_Height + 1;
      if Index > Count then
         return "";
      end if;
      declare
         Place   : constant Row_Place := Kept.Rows (Index);
         Style   : constant Line_Style := Style_Of (Kept.all, Place.Line);
         Text_W  : constant Natural := Text_Width (Width, Line_Height);
         Spot    : constant Row_Geometry := Geometry_Of (Style, Place.First = 1, Text_W, Line_Height);
         Byte    : Positive;
      begin
         if (for all Run of Style.Runs => Length (Run.Target) = 0) then
            return "";
         elsif Place.Part = Pictured then
            declare
               Extent : constant Picture_Extent := Extent_Of (Style, Text_W, Line_Height);
            begin
               if X not in Extent.Left .. Extent.Left + Extent.Width - 1
                 or else Place.Above * Line_Height + Y mod Line_Height >= Extent.Height
               then
                  return "";
               end if;
               for Run of Style.Runs loop
                  if Length (Run.Target) > 0 then
                     return To_String (Run.Target);
                  end if;
               end loop;
               return "";
            end;
         elsif X < Spot.Left then
            return "";
         end if;
         declare
            Content : constant String := To_String (Row_At (Kept.all, Line, Index).Text);
            Cells   : constant Natural := (X - Spot.Left) / Spot.Cell_W;
         begin
            if Guikit.Bidi.Needs_Layout (Content) then
               declare
                  One   : constant Natural := Edge (Content, 0, True, Text_W - Spot.Left, Spot.Line_H);
                  Other : constant Natural := Edge (Content, Content'Length, True, Text_W - Spot.Left, Spot.Line_H);
               begin
                  if X - Spot.Left not in Natural'Min (One, Other) .. Natural'Max (One, Other) then
                     return "";
                  end if;
                  Byte := Place.First
                    + Guikit.Text_Fields.Cursor_At (Content, 0, X - Spot.Left, Text_W - Spot.Left, Spot.Line_H);
               end;
            elsif Cells >= Guikit.Utf8.Display_Units (Content) then
               return "";
            else
               Byte := Place.First + Guikit.Utf8.Prefix_By_Units (Content, Cells)'Length;
            end if;
         end;
         for Run of Style.Runs loop
            if Byte in Run.First .. Run.Last then
               return To_String (Run.Target);
            end if;
         end loop;
         return "";
      end;
   end Link_At;

   function Pictures_Shown
     (Line_Count  : Natural;
      Line        : not null access function (Index : Positive) return String;
      Width       : Natural;
      Height      : Natural;
      Scroll      : Natural;
      Has_Note    : Boolean;
      Line_Height : Positive := Guikit.Layout.Reference_Line_Height;
      Kept        : Wrapping_Access := null)
      return Picture_Place_Vectors.Vector
   is
      Shown  : constant Natural := Rows_Shown (Height, Line_Height);
      Text_W : constant Natural := Text_Width (Width, Line_Height);
      Result : Picture_Place_Vectors.Vector;
   begin
      if Kept = null or else not Is_Styled (Kept.all) then
         return Result;
      end if;
      declare
         Count : constant Natural := Row_Count (Line_Count, Line, Width, Line_Height, Kept);
         First : constant Natural := Natural'Min (Scroll, Max_Scroll (Count, Has_Note, Height, Line_Height));
      begin
         for Index in 1 .. Natural'Min (Shown, Count - First) loop
            declare
               Place : constant Row_Place := Kept.Rows (First + Index);
            begin
               if Place.Part = Pictured and then (Index = 1 or else Place.Above = 0) then
                  declare
                     Extent : constant Picture_Extent :=
                       Extent_Of (Style_Of (Kept.all, Place.Line), Text_W, Line_Height);
                  begin
                     Result.Append
                       (Picture_Place'
                          (Line     => Place.Line,
                           X        => Extent.Left,
                           Y        => (Index - 1) * Line_Height,
                           Width    => Extent.Width,
                           Height   => Extent.Height,
                           Skip_Top => Place.Above * Line_Height,
                           Bottom   => Shown * Line_Height));
                  end;
               end if;
            end;
         end loop;
      end;
      return Result;
   end Pictures_Shown;

   function Word_At (Content : String; Byte : Positive) return Selection is
      type Character_Class is (Letter, Space, Other);

      function Class_Of (Item : Character) return Character_Class is
        (case Item is
            when 'a' .. 'z' | 'A' .. 'Z' | '0' .. '9' | '_' | Character'Val (128) .. Character'Val (255) => Letter,
            when ' ' | ASCII.HT => Space,
            when others => Other);

      function Element (Index : Positive) return Character is (Content (Content'First + Index - 1));

      At_Byte : Positive := Positive'Min (Byte, Natural'Max (1, Content'Length));
      From    : Positive;
      To      : Positive;
   begin
      if Content'Length = 0 then
         return No_Selection;
      end if;
      if Class_Of (Element (At_Byte)) /= Letter and then Byte > 1 and then Byte <= Content'Length
        and then Class_Of (Element (Byte - 1)) = Letter
      then
         At_Byte := Byte - 1;
      end if;
      From := At_Byte;
      To := At_Byte + 1;
      if Class_Of (Element (At_Byte)) /= Other then
         while From > 1 and then Class_Of (Element (From - 1)) = Class_Of (Element (At_Byte)) loop
            From := From - 1;
         end loop;
         while To <= Content'Length and then Class_Of (Element (To)) = Class_Of (Element (At_Byte)) loop
            To := To + 1;
         end loop;
      end if;
      return (From => (1, From), To => (1, To));
   end Word_At;

   function Selected_Text
     (Line_Count : Natural;
      Line       : not null access function (Index : Positive) return String;
      Selected   : Selection;
      Line_Break : String := [1 => ASCII.LF])
      return String
   is
      Result : Unbounded_String;
   begin
      for Number in Selected.From.Line .. Natural'Min (Selected.To.Line, Line_Count) loop
         declare
            Content : constant String := Line (Number);
            From    : constant Positive := (if Number = Selected.From.Line then Selected.From.Byte else 1);
            To      : constant Natural :=
              (if Number = Selected.To.Line then Natural'Min (Selected.To.Byte - 1, Content'Length)
               else Content'Length);
         begin
            if Number > Selected.From.Line then
               Append (Result, Line_Break);
            end if;
            if From <= To then
               Append (Result, Content (Content'First + From - 1 .. Content'First + To - 1));
            end if;
         end;
      end loop;
      return To_String (Result);
   end Selected_Text;

   procedure Draw
     (Rectangles  : in out Guikit.Draw.Rectangle_Command_Vectors.Vector;
      Text        : in out Guikit.Draw.Text_Command_Vectors.Vector;
      Clip_Width  : Natural;
      Clip_Height : Natural;
      X           : Natural;
      Y           : Natural;
      Width       : Natural;
      Height      : Natural;
      Line_Count  : Natural;
      Line        : not null access function (Index : Positive) return String;
      File_Name   : String;
      Scroll      : Natural := 0;
      Note        : String := "";
      Line_Height : Positive := Guikit.Layout.Reference_Line_Height;
      Show_Mark   : Boolean := True;
      Matches     : Match_Vectors.Vector := Match_Vectors.Empty_Vector;
      Current     : Natural := 0;
      Selected    : Selection := No_Selection;
      Numbers     : Natural := 0;
      First_Number : Positive := 1;
      Kept        : Wrapping_Access := null)
   is
      package CH renames Guikit.Code_Highlight;
      use type CH.Language;
      use type CH.Token_Kind;

      Shown    : constant Natural := Rows_Shown (Height, Line_Height);
      Own      : aliased Wrapping;
      Used     : constant not null Wrapping_Access := (if Kept = null then Own'Unchecked_Access else Kept);
      Count    : constant Natural := Row_Count (Line_Count, Line, Width, Line_Height, Used);
      Total    : constant Natural := Count + (if Note'Length > 0 then 1 else 0);
      Furthest : constant Natural := Max_Scroll (Count, Note'Length > 0, Height, Line_Height);
      First    : constant Natural := Natural'Min (Scroll, Furthest);
      Bar_W    : constant Natural := Guikit.Layout.Scaled (4, Line_Height);
      Text_W   : constant Natural := Text_Width (Width, Line_Height);
      Cell_W   : constant Positive := Guikit.Layout.Caret_Advance_Width (Line_Height);
      Lang     : constant CH.Language := Language_Of (File_Name, Line_Count, Line);

      --  A piece of a row, clipped to what can be drawn.
      procedure Emit
        (At_X, At_Y, Piece_W : Natural;
         Piece               : String;
         Color               : Guikit.Draw.Render_Color;
         Italic              : Boolean := False;
         Bold                : Boolean := False;
         Large               : Boolean := False)
      is
         Row_H  : constant Positive := (if Large then Large_Line_Height (Line_Height) else Line_Height);
         Piece_Cell : constant Positive := Guikit.Layout.Caret_Advance_Width (Row_H);
         Draw_W : constant Natural :=
           (if At_X >= Clip_Width then 0 else Natural'Min (Piece_W, Clip_Width - At_X));
         Draw_H : constant Natural :=
           (if At_Y >= Clip_Height then 0 else Natural'Min (Row_H, Clip_Height - At_Y));
         Fitted : constant String :=
           (if Guikit.Utf8.Display_Units (Piece) * Piece_Cell <= Draw_W then Piece
            else Guikit.Utf8.Fit_With_Ellipsis (Piece, Draw_W / Piece_Cell));
      begin
         if Draw_W > 0 and then Draw_H > 0 and then Fitted'Length > 0 then
            Text.Append
              (Guikit.Draw.Text_Command'
                 (X         => At_X,
                  Y         => At_Y,
                  Width     => Draw_W,
                  Height    => Draw_H,
                  Text      => To_Unbounded_String (Fitted),
                  Color     => Color,
                  Truncated => Fitted'Length /= Piece'Length,
                  Italic    => Italic,
                  Bold      => Bold,
                  Large     => Large,
                  --  A large line's row may go on below the box.
                  Clip_Bottom => (if Large then Y + Shown * Line_Height else 0),
                  others    => <>));
         end if;
      end Emit;

      --  One row: the parts of its line's runs that fall in it.
      procedure Draw_Row (Item : Row; Row_Y : Natural) is
         Content  : constant String := Line (Item.Line);
         Origin   : constant Integer := Content'First - 1;
         Row_From : constant Natural := Origin + Item.First;
         Row_Last : constant Natural := Row_From + Length (Item.Text) - 1;
         Before   : CH.Line_State;

         procedure Visit (Run_First, Run_Last : Positive; Kind : CH.Token_Kind) is
            From : constant Natural := Natural'Max (Run_First, Row_From);
            To   : constant Natural := Natural'Min (Run_Last, Row_Last);
         begin
            if From <= To and then (for some C of Content (From .. To) => C /= ' ') then
               Emit
                 (X + Guikit.Utf8.Display_Units (Content (Row_From .. From - 1)) * Cell_W, Row_Y,
                  Guikit.Utf8.Display_Units (Content (From .. To)) * Cell_W,
                  Content (From .. To), Color_Of (Kind), Italic => Kind = CH.Comment);
            end if;
         end Visit;

         procedure Skip (Run_First, Run_Last : Positive; Kind : CH.Token_Kind) is null;
      begin
         --  The lines above, once each, for what they leave open.
         while Natural (Used.States.Length) < Item.Line - 1 loop
            Before := (if Used.States.Is_Empty then CH.Normal else Used.States.Last_Element);
            CH.Classify_Line (Lang, Line (Natural (Used.States.Length) + 1), Before, Skip'Access);
            Used.States.Append (Before);
         end loop;
         --  A line's later rows start from what was open at its start.
         Before := (if Item.Line = 1 then CH.Normal else Used.States (Item.Line - 1));
         CH.Classify_Line (Lang, Content, Before, Visit'Access);
      end Draw_Row;

      --  A line's number beside its first row, ending a cell short of it.
      procedure Draw_Number (Item : Row; Row_Y : Natural) is
         Image    : constant String := Number_Image (First_Number - 1 + Item.Line);
         Number_W : constant Natural := Image'Length * Cell_W;
      begin
         if Item.First = 1 and then Number_W + Cell_W <= Natural'Min (Numbers, X) then
            Emit (X - Cell_W - Number_W, Row_Y, Number_W, Image, Guikit.Draw.Syntax_Comment_Color);
         end if;
      end Draw_Number;

      --  The first match not above the row being drawn.
      Next_Match : Positive := 1;

      procedure Fill (At_X, At_Y, W, H : Natural; Color : Guikit.Draw.Render_Color) is
         Bottom : constant Natural := Natural'Min (Clip_Height, Y + Shown * Line_Height);
      begin
         if At_X < Clip_Width and then At_Y < Bottom and then W > 0 and then H > 0 then
            Rectangles.Append
              (Guikit.Draw.Rectangle_Command'
                 (X      => At_X,
                  Y      => At_Y,
                  Width  => Natural'Min (W, Clip_Width - At_X),
                  Height => Natural'Min (H, Bottom - At_Y),
                  Color  => Color));
         end if;
      end Fill;

      --  The matches' parts in a row, behind its text.
      procedure Mark_Row (Item : Row; Row_Y : Natural; Spot : Row_Geometry; Plain : Boolean) is
         Content  : constant String := To_String (Item.Text);
         Row_Last : constant Natural := Item.First + Content'Length - 1;

         function Edge (Bytes : Natural) return Natural is
           (Edge (Content, Bytes, Plain, Text_W - Spot.Left, Spot.Line_H));
      begin
         while Next_Match <= Natural (Matches.Length)
           and then (Matches (Next_Match).Line < Item.Line
                     or else (Matches (Next_Match).Line = Item.Line and then Matches (Next_Match).Last < Item.First))
         loop
            Next_Match := Next_Match + 1;
         end loop;
         for Index in Next_Match .. Natural (Matches.Length) loop
            exit when Matches (Index).Line > Item.Line or else Matches (Index).First > Row_Last;
            declare
               From : constant Natural := Edge (Natural'Max (Matches (Index).First, Item.First) - Item.First);
               To   : constant Natural := Edge (Natural'Min (Matches (Index).Last, Row_Last) - Item.First + 1);
               Left : constant Natural := X + Spot.Left + Natural'Min (From, To);
               Wide : constant Natural := Natural'Max (From, To) - Natural'Min (From, To);
            begin
               Guikit.Widgets.Draw_Match
                 (Rectangles, Clip_Width, Clip_Height, Left, Row_Y + Spot.Down, Wide,
                  Current     => Index = Current,
                  Line_Height => Spot.Line_H);
            end;
         end loop;
      end Mark_Row;

      --  The selection's part in a row; past the end of a line it goes on
      --  from, half a cell for the line's end, so an empty line shows it.
      procedure Mark_Selected
        (Item : Row; Row_Y : Natural; Ends_Line : Boolean; Spot : Row_Geometry; Plain : Boolean)
      is
         Content : constant String := To_String (Item.Text);
         Past    : constant Boolean := Ends_Line and then Selected.To.Line > Item.Line;
         From    : constant Natural :=
           (if Selected.From.Line < Item.Line then 0
            else Natural'Min (Content'Length, Natural'Max (0, Selected.From.Byte - Item.First)));
         To      : constant Natural :=
           (if Selected.To.Line > Item.Line then Content'Length
            else Natural'Min (Content'Length, Natural'Max (0, Selected.To.Byte - Item.First)));
      begin
         if Item.Line not in Selected.From.Line .. Selected.To.Line
           or else not (Selected.From < Selected.To)
         then
            return;
         end if;
         if From < To then
            declare
               One   : constant Natural := Edge (Content, From, Plain, Text_W - Spot.Left, Spot.Line_H);
               Other : constant Natural := Edge (Content, To, Plain, Text_W - Spot.Left, Spot.Line_H);
            begin
               Fill (X + Spot.Left + Natural'Min (One, Other), Row_Y,
                     Natural'Max (One, Other) - Natural'Min (One, Other),
                     Spot.Height, Guikit.Draw.Syntax_Selection_Color);
            end;
         end if;
         if Past then
            Fill (X + Spot.Left + Edge (Content, Content'Length, Plain, Text_W - Spot.Left, Spot.Line_H), Row_Y,
                  Natural'Max (1, Cell_W / 2), Spot.Height, Guikit.Draw.Syntax_Selection_Color);
         end if;
      end Mark_Selected;

      --  The parts of a formatted line in a row, each run and what lies
      --  between two, which is plain.
      procedure For_Each_Run
        (Item  : Row;
         Style : Line_Style;
         Visit : not null access procedure (Run : Styled_Run))
      is
         Row_Last : constant Natural := Item.First + Length (Item.Text) - 1;
         From     : Positive := Item.First;

         --  Run's part in the row, its bytes counted from the row's first.
         procedure Give (Run : Styled_Run; Last : Natural) is
         begin
            if From <= Last then
               Visit (Styled_Run'(Run with delta First => From - Item.First + 1, Last => Last - Item.First + 1));
               From := Last + 1;
            end if;
         end Give;
      begin
         for Run of Style.Runs loop
            exit when Run.First > Row_Last;
            if Run.Last >= From then
               Give ((others => <>), Natural'Min (Row_Last, Run.First - 1));
               Give (Run, Natural'Min (Row_Last, Run.Last));
            end if;
         end loop;
         Give ((others => <>), Row_Last);
      end For_Each_Run;

      --  What is under a formatted row's text and marks: the ground of code,
      --  a quotation's bars, a rule.
      procedure Draw_Ground (Item : Row; Row_Y : Natural; Ends_Line : Boolean; Style : Line_Style; Spot : Row_Geometry)
      is
         Content : constant String := To_String (Item.Text);
         Thin    : constant Positive := Guikit.Layout.Scaled (1, Line_Height);

         procedure Shade (Run : Styled_Run) is
         begin
            if Run.Shaded then
               Fill
                 (X + Spot.Left + Guikit.Utf8.Display_Units (Content (1 .. Run.First - 1)) * Spot.Cell_W,
                  Row_Y + Spot.Down,
                  Guikit.Utf8.Display_Units (Content (Run.First .. Run.Last)) * Spot.Cell_W, Spot.Line_H,
                  Guikit.Draw.Syntax_Shade_Color);
            end if;
         end Shade;
      begin
         if Style.Shaded then
            declare
               --  A cell before the text.
               From : constant Natural := Natural'Max (0, Geometry_Of (Style, True, Text_W, Line_Height).Left - Cell_W);
            begin
               Fill (X + From, Row_Y, Text_W - From, Spot.Height, Guikit.Draw.Syntax_Shade_Color);
            end;
         elsif not Guikit.Bidi.Needs_Layout (Content) then
            For_Each_Run (Item, Style, Shade'Access);
         end if;
         for Bar in 1 .. Style.Bars loop
            declare
               At_X : constant Natural := (Style.Bars_From + 2 * (Bar - 1)) * Cell_W;
            begin
               exit when At_X >= Spot.Left;
               Fill (X + At_X, Row_Y, 2 * Thin, Spot.Height, Guikit.Draw.Syntax_Comment_Color);
            end;
         end loop;
         case Style.Rule is
            when No_Rule      => null;
            when Rule_Through =>
               Fill (X + Spot.Left, Row_Y + Spot.Height / 2, Text_W - Spot.Left, Thin,
                     Guikit.Draw.Syntax_Comment_Color);
            when Rule_Below   =>
               if Ends_Line then
                  Fill (X + Spot.Left, Row_Y + Spot.Height - Thin, Text_W - Spot.Left, Thin,
                        Guikit.Draw.Syntax_Comment_Color);
               end if;
         end case;
      end Draw_Ground;

      --  A formatted row's text. One with a right-to-left part is laid out as
      --  a whole, in the style its first run has.
      procedure Draw_Styled (Item : Row; Row_Y : Natural; Style : Line_Style; Spot : Row_Geometry) is
         Content : constant String := To_String (Item.Text);
         Thin    : constant Positive := Guikit.Layout.Scaled (1, Line_Height);
         Top     : constant Natural := Row_Y + Spot.Down;

         procedure Draw_Run (Run : Styled_Run) is
            At_X : constant Natural :=
              X + Spot.Left + Guikit.Utf8.Display_Units (Content (1 .. Run.First - 1)) * Spot.Cell_W;
            Wide : constant Natural :=
              Guikit.Utf8.Display_Units (Content (Run.First .. Run.Last)) * Spot.Cell_W;
         begin
            if (for some C of Content (Run.First .. Run.Last) => C /= ' ') then
               Emit (At_X, Top, Wide, Content (Run.First .. Run.Last), Run.Color, Run.Italic, Run.Bold, Style.Large);
            end if;
            if Run.Struck then
               Fill (At_X, Top + Spot.Line_H / 2, Wide, Thin, Run.Color);
            end if;
            if Run.Underlined then
               Fill (At_X, Top + Spot.Line_H - Thin, Wide, Thin, Run.Color);
            end if;
         end Draw_Run;
      begin
         if Guikit.Bidi.Needs_Layout (Content) then
            declare
               First_Run : constant Styled_Run :=
                 (if Style.Runs.Is_Empty then (others => <>) else Style.Runs.First_Element);
               Whole_Row : constant Boolean := First_Run.First = 1 and then First_Run.Last >= Content'Length;
            begin
               Emit
                 (X + Spot.Left, Top, Text_W - Spot.Left, Content,
                  (if Whole_Row then First_Run.Color else Guikit.Draw.Syntax_Text_Color),
                  Bold  => Style.Large or else (Whole_Row and then First_Run.Bold),
                  Large => Style.Large);
            end;
         else
            For_Each_Run (Item, Style, Draw_Run'Access);
         end if;
      end Draw_Styled;

      --  A picture's row: what it is of is found and selected beside it, as
      --  the picture itself lies over what is drawn here.
      procedure Draw_Beside_Picture (Place : Row_Place; Row_Y : Natural; Style : Line_Style; Spot : Row_Geometry) is
         Extent : constant Picture_Extent := Extent_Of (Style, Text_W, Line_Height);
         Before : constant Natural := Natural'Min (Spot.Left, Cell_W / 2);
         Wide   : constant Natural := Before + Extent.Width + Cell_W / 2;
      begin
         Draw_Ground
           ((Line => Place.Line, others => <>), Row_Y, Ends_Line => False,
            Style => (Style with delta Runs => Styled_Run_Vectors.Empty_Vector), Spot => Spot);
         if Selected.From < Selected.To
           and then Selected.From < (Line => Place.Line, Byte => Place.Last + 1)
           and then Guikit.Text_Preview.Place'(Line => Place.Line, Byte => 1) < Selected.To
         then
            Fill (X + Spot.Left - Before, Row_Y, Wide, Line_Height, Guikit.Draw.Syntax_Selection_Color);
         end if;
         for Index in 1 .. Matches.Last_Index loop
            if Matches (Index).Line = Place.Line then
               Guikit.Widgets.Draw_Match
                 (Rectangles, Clip_Width, Clip_Height, X + Spot.Left - Before, Row_Y, Wide,
                  Current => Index = Current, Line_Height => Line_Height);
               exit when Index >= Current;
            end if;
         end loop;
      end Draw_Beside_Picture;

      --  A row of a formatted text: both halves of a large line's are drawn
      --  with the upper one.
      procedure Draw_Formatted (Index : Positive; Row_Y : Natural) is
         Place : constant Row_Place := Used.Rows (Index);
      begin
         if Place.Part = Lower then
            return;
         elsif Place.Part = Pictured then
            declare
               Style : constant Line_Style := Style_Of (Used.all, Place.Line);
            begin
               Draw_Beside_Picture (Place, Row_Y, Style, Geometry_Of (Style, True, Text_W, Line_Height));
            end;
            return;
         end if;
         declare
            Item  : constant Row := Row_At (Used.all, Line, Index);
            Style : constant Line_Style := Style_Of (Used.all, Place.Line);
            Spot  : constant Row_Geometry := Geometry_Of (Style, Place.First = 1, Text_W, Line_Height);
            Next  : constant Positive := Index + (if Place.Part = Upper then 2 else 1);
            Ends  : constant Boolean := Next > Count or else Used.Rows (Next).Line /= Place.Line;
            Plain : constant Boolean := Guikit.Bidi.Needs_Layout (To_String (Item.Text));
         begin
            Draw_Ground (Item, Row_Y, Ends, Style, Spot);
            Mark_Selected (Item, Row_Y, Ends, Spot, Plain);
            Mark_Row (Item, Row_Y, Spot, Plain);
            Draw_Styled (Item, Row_Y, Style, Spot);
         end;
      end Draw_Formatted;

      --  A source row's place: the box's own.
      As_Is : constant Row_Geometry :=
        (Left => 0, Line_H => Line_Height, Cell_W => Cell_W, Height => Line_Height, Down => 0);
   begin
      for Index in 1 .. Natural'Min (Shown, Total - First) loop
         declare
            Row_Y : constant Natural := Y + (Index - 1) * Line_Height;
         begin
            if First + Index > Count then
               Emit (X, Row_Y, Text_W, Note, Guikit.Draw.Syntax_Comment_Color, Italic => True);
            elsif Is_Styled (Used.all) then
               Draw_Formatted (First + Index, Row_Y);
            else
               declare
                  Item : constant Row := Row_At (Used.all, Line, First + Index);
               begin
                  Mark_Selected
                    (Item, Row_Y,
                     Ends_Line => First + Index = Count or else Used.Rows (First + Index + 1).Line /= Item.Line,
                     Spot      => As_Is,
                     Plain     => Lang = CH.Plain_Text);
                  Mark_Row (Item, Row_Y, As_Is, Lang = CH.Plain_Text);
                  Draw_Number (Item, Row_Y);
                  if Lang = CH.Plain_Text then
                     Emit (X, Row_Y, Text_W, To_String (Item.Text), Guikit.Draw.Syntax_Text_Color);
                  else
                     Draw_Row (Item, Row_Y);
                  end if;
               end;
            end if;
         end;
      end loop;

      if Show_Mark and then Furthest > 0 and then Shown > 0 then
         declare
            Track_H : constant Natural := Shown * Line_Height;
            Thumb_H : constant Natural :=
              Natural'Min (Track_H, Natural'Max (Line_Height, Track_H * Shown / Total));
            Thumb_Y : constant Natural := Y + (Track_H - Thumb_H) * First / Furthest;
            Thumb_X : constant Natural := X + Width - Natural'Min (Width, Bar_W);
         begin
            if Thumb_X < Clip_Width and then Thumb_Y < Clip_Height then
               Rectangles.Append
                 (Guikit.Draw.Rectangle_Command'
                    (X      => Thumb_X,
                     Y      => Thumb_Y,
                     Width  => Natural'Min (Bar_W, Clip_Width - Thumb_X),
                     Height => Natural'Min (Thumb_H, Clip_Height - Thumb_Y),
                     Color  => Guikit.Draw.Accent_Gray_Color));
            end if;
         end;
      end if;
   end Draw;

end Guikit.Text_Preview;
