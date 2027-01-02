with Ada.Characters.Handling;
with Ada.Containers.Indefinite_Ordered_Maps;
with Ada.Containers.Vectors;
with Ada.Strings.Fixed;
with Ada.Strings.Maps;
with Ada.Strings.Unbounded;
with Ada.Wide_Wide_Characters.Handling;

with Guikit.Code_Highlight;
with Guikit.Draw;
with Guikit.Text_Preview;
with Guikit.Utf8;

with Markdownlib.Documents;
with Markdownlib.Entities;
with Markdownlib.Errors;
with Markdownlib.Parsers;

package body Guikit.Markdown is

   use Ada.Strings.Unbounded;
   use type Guikit.Code_Highlight.Language;
   use type Guikit.Draw.Render_Color;
   use type Markdownlib.Documents.Node_Kind;

   package CH renames Guikit.Code_Highlight;
   package Doc renames Markdownlib.Documents;
   package TL renames Guikit.Text_Lines;
   package TP renames Guikit.Text_Preview;

   Line_Feed : constant Character := Character'Val (10);

   --  A line's text with how its parts are drawn.
   type Piece is record
      Text : Unbounded_String;
      Runs : TP.Styled_Run_Vectors.Vector;
      --  The picture it stands for, and how wide that is asked to be.
      Picture : Unbounded_String;
      Asked   : Natural := 0;
   end record;

   package Piece_Vectors is new Ada.Containers.Vectors (Positive, Piece);

   --  The widest a table's columns are together, in cells: about what a
   --  preview shows across.
   Table_Width : constant := 96;

   --  What stands between two columns, above and below the heading's rule.
   Column_Gap   : constant String := " " & Guikit.Utf8.Encode (16#2502#) & " ";
   Rule_Dash    : constant String := Guikit.Utf8.Encode (16#2500#);
   Rule_Crossed : constant String := Rule_Dash & Guikit.Utf8.Encode (16#253C#) & Rule_Dash;

   function Width (Item : String) return Natural is (Guikit.Utf8.Display_Units (Item));

   --  Add text in a style; nothing is noted for the plain one.
   procedure Add (To : in out Piece; Text : String; Style : TP.Styled_Run := (others => <>));

   --  The bytes First .. Last of a piece.
   function Part (Of_Piece : Piece; First : Positive; Last : Natural) return Piece;

   --  Add one piece behind another.
   procedure Join (To : in out Piece; Item : Piece);

   --  A piece's text wrapped at its spaces to lines of Columns cells.
   function Wrapped (Item : Piece; Columns : Positive) return Piece_Vectors.Vector;

   --  The last byte of the line that begins at From.
   function Line_End (Item : String; From : Positive) return Natural;

   --  A text with its tabs as spaces, as far as the next fourth column.
   function Untabbed (Item : String) return String;

   --  A file name of the language a code block says it is in.
   function Code_Name (Info : String) return String;

   --  What a raw HTML tag is called, in lower case, a closing one with a
   --  slash before it: "b", "/b".
   function Tag_Name (Tag : String) return String;

   --  An attribute's value in a raw HTML tag; "" when it has none.
   function Attribute (Tag : String; Name : String) return String;

   --  The lines raw HTML would show, its tags and comments left out.
   function Shown_Html (Source : String) return Piece_Vectors.Vector;

   --  Add a picture: a line of its own for a file's, its words otherwise.
   procedure Add_Picture
     (Lines              : in out Piece_Vectors.Vector;
      Destination, Words : String;
      Style              : TP.Styled_Run;
      Asked              : Natural := 0);

   --  How wide an <img> is asked to be in pixels; 0 when it is not said so.
   function Asked_Width (Tag : String) return Natural;

   --  A line without the spaces around it.
   function Trimmed (Item : Piece) return Piece;

   --  Where a HTML tag's link or picture leads.
   function Address (Tag : String; Name : String) return String;

   --  Decoded as an address on the web is written: %20 for a space.
   function Decoded (Item : String) return String;

   --  A heading as links call it: in lower case, a hyphen for each space,
   --  and nothing but letters, digits, hyphens and underscores.
   function Anchor_Of (Heading : String) return String;

   -----------------
   -- Is_Markdown --
   -----------------

   function Is_Markdown (File_Name : String) return Boolean is
     (CH.Language_Of (File_Name) = CH.Markdown_Text);

   ---------
   -- Add --
   ---------

   procedure Add (To : in out Piece; Text : String; Style : TP.Styled_Run := (others => <>)) is
      First : constant Positive := Length (To.Text) + 1;
      Run   : TP.Styled_Run := Style;
   begin
      if Text = "" then
         return;
      end if;
      Append (To.Text, Text);
      if Style.Bold or else Style.Italic or else Style.Struck or else Style.Underlined or else Style.Shaded
        or else Style.Color /= Guikit.Draw.Syntax_Text_Color or else Length (Style.Target) > 0
      then
         Run.First := First;
         Run.Last := Length (To.Text);
         To.Runs.Append (Run);
      end if;
   end Add;

   ----------
   -- Part --
   ----------

   function Part (Of_Piece : Piece; First : Positive; Last : Natural) return Piece is
   begin
      return Result : Piece do
         Result.Text := To_Unbounded_String (Slice (Of_Piece.Text, First, Last));
         for Run of Of_Piece.Runs loop
            if Run.First <= Last and then Run.Last >= First then
               Result.Runs.Append
                 (TP.Styled_Run'
                    (Run with delta
                       First => Natural'Max (Run.First, First) - First + 1,
                       Last  => Natural'Min (Run.Last, Last) - First + 1));
            end if;
         end loop;
      end return;
   end Part;

   ----------
   -- Join --
   ----------

   procedure Join (To : in out Piece; Item : Piece) is
      Before : constant Natural := Length (To.Text);
   begin
      Append (To.Text, Item.Text);
      for Run of Item.Runs loop
         To.Runs.Append (TP.Styled_Run'(Run with delta First => Run.First + Before, Last => Run.Last + Before));
      end loop;
   end Join;

   -------------
   -- Wrapped --
   -------------

   function Wrapped (Item : Piece; Columns : Positive) return Piece_Vectors.Vector is
      Content : constant String := To_String (Item.Text);
      From    : Positive := 1;
      Last    : Natural;
      Next    : Positive;
   begin
      return Result : Piece_Vectors.Vector do
         while From <= Content'Last loop
            Last := From + Guikit.Utf8.Prefix_By_Units (Content (From .. Content'Last), Columns)'Length - 1;
            if Last < From then
               --  A character wider than the column has it to itself.
               Last := From;
               while Last < Content'Last and then Content (Last + 1) in Character'Val (16#80#) .. Character'Val (16#BF#)
               loop
                  Last := Last + 1;
               end loop;
            end if;
            Next := Last + 1;
            if Next <= Content'Last and then Content (Next) /= ' ' then
               for Index in reverse From + 1 .. Last loop
                  if Content (Index) = ' ' then
                     Last := Index;
                     Next := Index + 1;
                     exit;
                  end if;
               end loop;
            end if;
            while Next <= Content'Last and then Content (Next) = ' ' loop
               Next := Next + 1;
            end loop;
            while Last > From and then Content (Last) = ' ' loop
               Last := Last - 1;
            end loop;
            Result.Append (Part (Item, From, Last));
            From := Next;
         end loop;
         if Result.Is_Empty then
            Result.Append (Piece'(others => <>));
         end if;
      end return;
   end Wrapped;

   --------------
   -- Line_End --
   --------------

   function Line_End (Item : String; From : Positive) return Natural is
      Found : constant Natural := Ada.Strings.Fixed.Index (Item, [Line_Feed], From);
   begin
      return (if Found = 0 then Item'Last else Found - 1);
   end Line_End;

   --------------
   -- Untabbed --
   --------------

   function Untabbed (Item : String) return String is
      Tab    : constant Character := Character'Val (9);
      Result : Unbounded_String;
      Column : Natural := 0;
      From   : Positive := Item'First;
   begin
      if (for all C of Item => C /= Tab) then
         return Item;
      end if;
      for Index in Item'Range loop
         if Item (Index) = Tab then
            Append (Result, Item (From .. Index - 1));
            Column := Column + Width (Item (From .. Index - 1));
            Append (Result, [1 .. 4 - Column mod 4 => ' ']);
            Column := Column + 4 - Column mod 4;
            From := Index + 1;
         end if;
      end loop;
      Append (Result, Item (From .. Item'Last));
      return To_String (Result);
   end Untabbed;

   ---------------
   -- Code_Name --
   ---------------

   function Code_Name (Info : String) return String is
      --  The names in use that are no file's extension.
      function Extension_Of (Name : String) return String is
        (if Name = "python" then "py"
         elsif Name in "bash" | "shell" | "console" | "zsh" | "dockerfile" then "sh"
         elsif Name = "javascript" then "js"
         elsif Name = "typescript" then "ts"
         elsif Name = "rust" then "rs"
         elsif Name = "ruby" then "rb"
         elsif Name = "perl" then "pl"
         elsif Name = "haskell" then "hs"
         elsif Name = "csharp" then "cs"
         elsif Name = "c++" then "cpp"
         elsif Name = "kotlin" then "kt"
         elsif Name = "golang" then "go"
         elsif Name = "gpr" then "adb"
         elsif Name = "pascal" then "pas"
         elsif Name = "powershell" then "ps1"
         elsif Name = "batch" then "bat"
         elsif Name = "markdown" then "md"
         elsif Name = "latex" then "tex"
         else Name);

      Last : Natural := Info'First - 1;
   begin
      --  The first word alone, without what some add to it: "ada,line=3",
      --  "{.python}".
      while Last < Info'Last and then Info (Last + 1) not in ' ' | ',' | '{' | '}' | ':' loop
         Last := Last + 1;
      end loop;
      declare
         Name : String := Info (Info'First .. Last);
      begin
         for C of Name loop
            if C in 'A' .. 'Z' then
               C := Character'Val (Character'Pos (C) + 32);
            end if;
         end loop;
         return "x." & Extension_Of (Name);
      end;
   end Code_Name;

   --------------
   -- Tag_Name --
   --------------

   function Tag_Name (Tag : String) return String is
      Result : String := Tag;
      Last   : Natural := Tag'First;
   begin
      if Last < Tag'Last and then Tag (Last + 1) = '/' then
         Last := Last + 1;
      end if;
      while Last < Tag'Last and then Tag (Last + 1) in 'A' .. 'Z' | 'a' .. 'z' | '0' .. '9' loop
         Last := Last + 1;
         if Result (Last) in 'A' .. 'Z' then
            Result (Last) := Character'Val (Character'Pos (Result (Last)) + 32);
         end if;
      end loop;
      return Result (Tag'First + 1 .. Last);
   end Tag_Name;

   ---------------
   -- Attribute --
   ---------------

   function Attribute (Tag : String; Name : String) return String is
      --  An attribute may stand on a line of its own.
      Flat  : constant Ada.Strings.Maps.Character_Mapping :=
        Ada.Strings.Maps.To_Mapping ([ASCII.HT, ASCII.LF, ASCII.CR], "   ");
      Found : constant Natural := Ada.Strings.Fixed.Index (Tag, " " & Name & "=", Tag'First, Mapping => Flat);
      From  : constant Natural := Found + Name'Length + 2;
      Ends  : Natural;
   begin
      if Found = 0 or else From >= Tag'Last or else Tag (From) not in '"' | ''' then
         return "";
      end if;
      Ends := Ada.Strings.Fixed.Index (Tag, [Tag (From)], From + 1);
      return (if Ends = 0 then "" else Tag (From + 1 .. Ends - 1));
   end Attribute;

   -----------------
   -- Asked_Width --
   -----------------

   function Asked_Width (Tag : String) return Natural is
      Value  : constant String := Attribute (Tag, "width");
      Digit  : constant Natural :=
        (if Value'Length > 2 and then Value (Value'Last - 1 .. Value'Last) = "px" then Value'Last - 2 else Value'Last);
      Number : String renames Value (Value'First .. Digit);
   begin
      return
        (if Number'Length in 1 .. 5 and then (for all C of Number => C in '0' .. '9')
         then Natural'Value (Number) else 0);
   end Asked_Width;

   -------------
   -- Address --
   -------------

   function Address (Tag : String; Name : String) return String is
      Value : Unbounded_String := To_Unbounded_String (Attribute (Tag, Name));
      Found : Natural;
   begin
      --  Of what HTML escapes, an address has this alone.
      loop
         Found := Index (Value, "&amp;");
         exit when Found = 0;
         Replace_Slice (Value, Found, Found + 4, "&");
      end loop;
      return To_String (Value);
   end Address;

   -------------
   -- Decoded --
   -------------

   function Decoded (Item : String) return String is
      Result : String (1 .. Item'Length);
      Last   : Natural := 0;
      Index  : Positive := Item'First;
   begin
      while Index <= Item'Last loop
         Last := Last + 1;
         if Item (Index) = '%' and then Index + 2 <= Item'Last
           and then Ada.Characters.Handling.Is_Hexadecimal_Digit (Item (Index + 1))
           and then Ada.Characters.Handling.Is_Hexadecimal_Digit (Item (Index + 2))
           and then Item (Index + 1 .. Index + 2) /= "00"
         then
            Result (Last) := Character'Val (Natural'Value ("16#" & Item (Index + 1 .. Index + 2) & "#"));
            Index := Index + 3;
         else
            Result (Last) := Item (Index);
            Index := Index + 1;
         end if;
      end loop;
      return Result (1 .. Last);
   end Decoded;

   -------------
   -- File_Of --
   -------------

   function File_Of (Destination : String) return String is
      Ends : Natural := Destination'Last;
   begin
      for Index in Destination'Range loop
         --  A scheme, or a drive, ends before anything else does.
         if Destination (Index) = ':' then
            return "";
         end if;
         exit when Destination (Index) in '/' | '?' | '#';
      end loop;
      for Index in Destination'Range loop
         if Destination (Index) in '?' | '#' then
            Ends := Index - 1;
            exit;
         end if;
      end loop;
      declare
         Path : constant String := Decoded (Destination (Destination'First .. Ends));
      begin
         --  Two slashes, of either kind, begin another host's name.
         return
           (if Path'Length >= 2 and then Path (1) in '/' | '\' and then Path (2) in '/' | '\' then "" else Path);
      end;
   end File_Of;

   --------------
   -- Place_Of --
   --------------

   function Place_Of (Destination : String) return String is
      Mark : constant Natural := Ada.Strings.Fixed.Index (Destination, "#");
   begin
      return (if Mark = 0 then "" else Decoded (Destination (Mark + 1 .. Destination'Last)));
   end Place_Of;

   ---------------
   -- Anchor_Of --
   ---------------

   function Anchor_Of (Heading : String) return String is
      use Ada.Wide_Wide_Characters.Handling;
      Result : Unbounded_String;
      Index  : Integer := Heading'First;
      Code   : Natural;
   begin
      while Index <= Heading'Last loop
         Guikit.Utf8.Decode_Next_Codepoint (Heading, Index, Code);
         declare
            Item : constant Wide_Wide_Character := Wide_Wide_Character'Val (Code);
         begin
            if Item = ' ' then
               Append (Result, '-');
            elsif Item in '-' | '_' or else Is_Alphanumeric (Item) or else Is_Mark (Item) then
               Append (Result, Guikit.Utf8.Encode (Wide_Wide_Character'Pos (To_Lower (Item))));
            end if;
         end;
      end loop;
      return To_String (Result);
   end Anchor_Of;

   -----------------
   -- Add_Picture --
   -----------------

   procedure Add_Picture
     (Lines              : in out Piece_Vectors.Vector;
      Destination, Words : String;
      Style              : TP.Styled_Run;
      Asked              : Natural := 0)
   is
      In_Words : constant TP.Styled_Run :=
        (Style with delta Italic => True, Color => Guikit.Draw.Syntax_Literal_Color);
      Shown    : constant String := (if Words = "" then Destination else Words);
      Alone    : Piece;
   begin
      if File_Of (Destination) = "" then
         Add (Lines (Lines.Last_Index), Shown, In_Words);
      else
         Alone.Picture := To_Unbounded_String (Destination);
         Alone.Asked := Asked;
         Add (Alone, Shown, In_Words);
         Lines.Append (Alone);
         Lines.Append (Piece'(others => <>));
      end if;
   end Add_Picture;

   ----------------
   -- Shown_Html --
   ----------------

   function Shown_Html (Source : String) return Piece_Vectors.Vector is
      Lines  : Piece_Vectors.Vector := [Piece'(others => <>)];
      --  The text since the last tag.
      Text   : Unbounded_String;
      Target : Unbounded_String;
      Index  : Positive := Source'First;
      Ends   : Natural;

      function Style return TP.Styled_Run is
        (if Length (Target) = 0 then (others => <>)
         else (Color => Guikit.Draw.Syntax_Tag_Color, Underlined => True, Target => Target, others => <>));

      procedure Flush is
      begin
         Add (Lines (Lines.Last_Index), Untabbed (To_String (Text)), Style);
         Text := Null_Unbounded_String;
      end Flush;

      procedure Break_Line is
      begin
         Flush;
         Lines.Append (Piece'(others => <>));
      end Break_Line;

      --  Go on behind the next Mark, or at the end.
      procedure Skip_Past (Mark : String) is
         Found : constant Natural := Ada.Strings.Fixed.Index (Source, Mark, Index);
      begin
         Index := (if Found = 0 then Source'Last + 1 else Found + Mark'Length);
      end Skip_Past;
   begin
      while Index <= Source'Last loop
         if Source (Index) = '<' and then Index + 3 <= Source'Last and then Source (Index .. Index + 3) = "<!--" then
            Skip_Past ("-->");
         elsif Source (Index) = '<' and then Index < Source'Last
           and then Source (Index + 1) in 'A' .. 'Z' | 'a' .. 'z' | '/' | '!' | '?'
         then
            Ends := Ada.Strings.Fixed.Index (Source, ">", Index);
            Ends := (if Ends = 0 then Source'Last else Ends);
            declare
               Tag  : constant String := Source (Index .. Ends);
               Name : constant String := Tag_Name (Tag);
            begin
               if Name in "script" | "style" then
                  Skip_Past ("</" & Name);
                  Skip_Past (">");
               else
                  if Name in "a" | "/a" then
                     Flush;
                     Target := To_Unbounded_String (if Name = "a" then Address (Tag, "href") else "");
                  elsif Name = "img" then
                     Flush;
                     if File_Of (Address (Tag, "src")) = "" then
                        Add (Lines (Lines.Last_Index), Attribute (Tag, "alt"), Style);
                     else
                        Add_Picture
                          (Lines, Address (Tag, "src"), Attribute (Tag, "alt"), Style, Asked_Width (Tag));
                     end if;
                  elsif Name = "li" then
                     Append (Text, Guikit.Utf8.Encode (16#2022#) & " ");
                  elsif Name = "br" then
                     Break_Line;
                  end if;
                  Index := Ends + 1;
               end if;
            end;
         elsif Source (Index) = '&' then
            Ends := Ada.Strings.Fixed.Index
              (Source (Index .. Natural'Min (Source'Last, Index + Markdownlib.Entities.Longest_Name + 1)), ";");
            declare
               Value : constant String :=
                 (if Ends = 0 then "" else Markdownlib.Entities.Named (Source (Index + 1 .. Ends - 1)));
            begin
               Append (Text, (if Value = "" then "&" else Value));
               Index := (if Value = "" then Index else Ends) + 1;
            end;
         elsif Source (Index) = Line_Feed then
            Break_Line;
            Index := Index + 1;
         else
            Append (Text, Source (Index));
            Index := Index + 1;
         end if;
      end loop;
      Flush;
      return Lines;
   end Shown_Html;

   -------------
   -- Trimmed --
   -------------

   function Trimmed (Item : Piece) return Piece is
      Content : constant String := To_String (Item.Text);
      First   : constant Natural := Ada.Strings.Fixed.Index_Non_Blank (Content);
   begin
      return
        (if First = 0 then (others => <>)
         else Part (Item, First, Ada.Strings.Fixed.Index_Non_Blank (Content, Ada.Strings.Backward)));
   end Trimmed;

   ---------------
   -- Formatted --
   ---------------

   function Formatted (Source : Guikit.Text_Lines.List) return Guikit.Text_Lines.List is

      Result   : TL.List;
      Document : Doc.Document;

      package Anchor_Counts is new Ada.Containers.Indefinite_Ordered_Maps (String, Positive);

      --  How many headings there are of each anchor so far.
      Anchors  : Anchor_Counts.Map;

      --  How many of the source's lines are before what Document was read
      --  from.
      Passed : Natural := 0;

      --  Where a block stands.
      --
      --  Indent is the cells left free before it, Bars and Bars_From the
      --  quotations it is in, Lists how many bulleted lists it is in, which
      --  says how the next one's bullets look, and Mark what stands before
      --  the next line put out: an item's bullet or number, which takes up
      --  the last cells of Indent.
      type Place is record
         Indent    : Natural := 0;
         Bars      : Natural := 0;
         Bars_From : Natural := 0;
         Lists     : Natural := 0;
         Mark      : Unbounded_String;
      end record;

      --  Put out a line; an item's mark goes before the first.
      procedure Put
        (Item   : Piece;
         Where  : in out Place;
         Line   : Positive;
         Hang   : Natural := 0;
         Large  : Boolean := False;
         Shaded : Boolean := False;
         Rule   : TP.Line_Rule := TP.No_Rule;
         Anchor : String := "");

      --  Put out an item's mark alone, before a block that has no place for
      --  it in its first line.
      procedure Put_Mark (Where : in out Place; Line : Positive);

      procedure Put_Gap (Where : Place; Line : Positive);

      procedure Put_Code (Content, Info : String; Where : in out Place; Line : Positive);
      procedure Put_Table (Table : Doc.Node; Where : in out Place);
      procedure Put_List (List : Doc.Node; Where : Place);

      --  What a block holds, one below the other.
      procedure Put_Blocks (Under : Doc.Node; Where : in out Place; Tight : Boolean);

      --  A block's text, as a line for each break asked for. Base is the
      --  style it is in by itself; Pictures says whether one may have a line
      --  of its own.
      function Pieces_Of
        (Item     : Doc.Node;
         Base     : TP.Styled_Run := (others => <>);
         Pictures : Boolean := True) return Piece_Vectors.Vector;

      --  A heading's anchor, which differs from those of the headings before.
      function New_Anchor (Heading : String) return String;

      --  The source's line of one of Document's.
      function Line_Of (Item : Doc.Node) return Positive is (Document.First_Line (Item) + Passed);

      ---------
      -- Put --
      ---------

      procedure Put
        (Item   : Piece;
         Where  : in out Place;
         Line   : Positive;
         Hang   : Natural := 0;
         Large  : Boolean := False;
         Shaded : Boolean := False;
         Rule   : TP.Line_Rule := TP.No_Rule;
         Anchor : String := "")
      is
         Mark_Width : Natural;
         Whole      : Piece;
      begin
         if Length (Item.Picture) > 0 then
            --  A picture has no room for an item's mark.
            Put_Mark (Where, Line);
            TL.Append
              (Result, Item.Text,
               (Runs          => Item.Runs,
                Indent        => Where.Indent,
                Bars          => Where.Bars,
                Bars_From     => Where.Bars_From,
                Source        => Line,
                Anchor        => To_Unbounded_String (Anchor),
                Picture       => Item.Picture,
                Picture_Asked => Item.Asked,
                others        => <>));
            return;
         end if;
         Mark_Width := Width (To_String (Where.Mark));
         Add (Whole, To_String (Where.Mark), (Bold => Large, others => <>));
         Join (Whole, Item);
         TL.Append
           (Result, Whole.Text,
            (Runs      => Whole.Runs,
             Large     => Large,
             Indent    => Natural'Max (Where.Indent, Mark_Width) - Mark_Width,
             Hang      => Mark_Width + Hang,
             Bars      => Where.Bars,
             Bars_From => Where.Bars_From,
             Shaded    => Shaded,
             Rule      => Rule,
             Source    => Line,
             Anchor    => To_Unbounded_String (Anchor),
             others    => <>));
         Where.Mark := Null_Unbounded_String;
      end Put;

      --------------
      -- Put_Mark --
      --------------

      procedure Put_Mark (Where : in out Place; Line : Positive) is
      begin
         if Where.Mark /= Null_Unbounded_String then
            Put ((others => <>), Where, Line);
         end if;
      end Put_Mark;

      -------------
      -- Put_Gap --
      -------------

      procedure Put_Gap (Where : Place; Line : Positive) is
         Empty : Place := (Where with delta Mark => Null_Unbounded_String);
      begin
         Put ((others => <>), Empty, Line);
      end Put_Gap;

      ---------------
      -- Pieces_Of --
      ---------------

      function Pieces_Of
        (Item     : Doc.Node;
         Base     : TP.Styled_Run := (others => <>);
         Pictures : Boolean := True) return Piece_Vectors.Vector
      is
         --  How many of each the text is in just now.
         Bold, Italic, Struck, Code, Under : Natural := 0;

         Lines : Piece_Vectors.Vector := [Piece'(others => <>)];

         --  Where the link it is in leads, and that of an <a> around it.
         Target, Html_Target : Unbounded_String;

         Here : Doc.Step := Document.Next_Step ((Item, True), Within => Item);

         function Is_Linked return Boolean is (Length (Target) > 0 or else Length (Html_Target) > 0);

         function Style return TP.Styled_Run is
           (First      => 1,
            Last       => 0,
            Color      => (if Is_Linked then Guikit.Draw.Syntax_Tag_Color else Base.Color),
            Bold       => Base.Bold or else Bold > 0,
            Italic     => Base.Italic or else Italic > 0,
            Struck     => Struck > 0,
            Underlined => Is_Linked or else Under > 0,
            Shaded     => Code > 0,
            Target     => (if Length (Target) > 0 then Target else Html_Target));

         procedure Count (Of_Kind : in out Natural; Up : Boolean) is
         begin
            Of_Kind := (if Up then Of_Kind + 1 else Natural'Max (Of_Kind, 1) - 1);
         end Count;

         procedure Put_Picture (Destination, Words : String; Asked : Natural) is
         begin
            if Pictures then
               Add_Picture (Lines, Destination, Words, Style, Asked);
            else
               Add (Lines (Lines.Last_Index), (if Words = "" then Destination else Words),
                    (Style with delta Italic => True, Color => Guikit.Draw.Syntax_Literal_Color));
            end if;
         end Put_Picture;

         --  Lines beside a picture have no spaces that led up to it, and none
         --  is empty.
         function Set_Apart (Lines : Piece_Vectors.Vector) return Piece_Vectors.Vector is
         begin
            if (for all Line of Lines => Length (Line.Picture) = 0) then
               return Lines;
            end if;
            return Result : Piece_Vectors.Vector do
               for Line of Lines loop
                  if Length (Line.Picture) > 0 then
                     Result.Append (Line);
                  elsif Length (Trimmed (Line).Text) > 0 then
                     Result.Append (Trimmed (Line));
                  end if;
               end loop;
            end return;
         end Set_Apart;

      begin
         while Doc.Is_Present (Here.Item) and then Doc."/=" (Here.Item, Item) loop
            case Document.Kind (Here.Item) is
               when Doc.Text =>
                  Add (Lines (Lines.Last_Index), Untabbed (Document.Literal (Here.Item)), Style);
               when Doc.Code_Span =>
                  Add (Lines (Lines.Last_Index), Untabbed (Document.Literal (Here.Item)),
                       (Style with delta Shaded => True));
               when Doc.Soft_Break =>
                  Add (Lines (Lines.Last_Index), " ", Style);
               when Doc.Emphasis =>
                  Count (Italic, Here.Entering);
               when Doc.Strong =>
                  Count (Bold, Here.Entering);
               when Doc.Strikethrough =>
                  Count (Struck, Here.Entering);
               when Doc.Link =>
                  Target := To_Unbounded_String
                    (if Here.Entering then Document.Destination (Here.Item) else "");
               when Doc.Image =>
                  if Here.Entering then
                     Put_Picture
                       (Document.Destination (Here.Item), Document.Plain_Text (Here.Item), Asked => 0);
                     Here.Entering := False;
                  end if;
               when Doc.Html_Inline =>
                  declare
                     Tag   : constant String := Document.Literal (Here.Item);
                     Name  : constant String := Tag_Name (Tag);
                     Opens : constant Boolean := Name = "" or else Name (Name'First) /= '/';
                     Plain : constant String :=
                       (if Opens then Name else Name (Name'First + 1 .. Name'Last));
                  begin
                     if Plain in "b" | "strong" then
                        Count (Bold, Opens);
                     elsif Plain in "i" | "em" then
                        Count (Italic, Opens);
                     elsif Plain in "s" | "del" | "strike" then
                        Count (Struck, Opens);
                     elsif Plain in "u" | "ins" then
                        Count (Under, Opens);
                     elsif Plain in "code" | "kbd" | "samp" | "tt" then
                        Count (Code, Opens);
                     elsif Plain = "a" then
                        Html_Target := To_Unbounded_String
                          (if Opens then Address (Tag, "href") else "");
                     elsif Plain = "img" then
                        Put_Picture (Address (Tag, "src"), Attribute (Tag, "alt"), Asked_Width (Tag));
                     end if;
                  end;
               when others =>
                  null;
            end case;
            if Document.Kind (Here.Item) = Doc.Hard_Break
              or else (Document.Kind (Here.Item) = Doc.Html_Inline
                       and then Tag_Name (Document.Literal (Here.Item)) = "br")
            then
               Lines.Append (Piece'(others => <>));
            end if;
            Here := Document.Next_Step (Here, Within => Item);
         end loop;
         return Set_Apart (Lines);
      end Pieces_Of;

      ----------------
      -- New_Anchor --
      ----------------

      function New_Anchor (Heading : String) return String is
         Base  : constant String := Anchor_Of (Heading);
         Found : constant Anchor_Counts.Cursor := Anchors.Find (Base);
      begin
         if not Anchor_Counts.Has_Element (Found) then
            Anchors.Insert (Base, 1);
            return Base;
         end if;
         declare
            Count : constant Positive := Anchor_Counts.Element (Found);
            Image : constant String := Count'Image;
         begin
            Anchors.Replace_Element (Found, Count + 1);
            return Base & "-" & Image (2 .. Image'Last);
         end;
      end New_Anchor;

      --------------
      -- Put_Code --
      --------------

      procedure Put_Code (Content, Info : String; Where : in out Place; Line : Positive) is
         Lang   : constant CH.Language := (if Info = "" then CH.Plain_Text else CH.Language_Of (Code_Name (Info)));
         State  : CH.Line_State := CH.Normal;
         Inner  : Place;
         From   : Positive := Content'First;
         Last   : Natural;
         Number : Positive := Line;
      begin
         Put_Mark (Where, Line);
         --  A cell of its ground stands before the code.
         Inner := (Where with delta Indent => Where.Indent + 1);
         while From <= Content'Last loop
            Last := Line_End (Content, From);
            declare
               Code  : constant String := Untabbed (Content (From .. Last));
               Shown : Piece;

               procedure Visit (First, Last : Positive; Kind : CH.Token_Kind) is
               begin
                  Add (Shown, Code (First .. Last),
                       (Color => TP.Color_Of (Kind), Italic => CH."=" (Kind, CH.Comment), others => <>));
               end Visit;
            begin
               CH.Classify_Line (Lang, Code, State, Visit'Access);
               Put (Shown, Inner, Number, Shaded => True);
            end;
            Number := Number + 1;
            From := Last + 2;
         end loop;
      end Put_Code;

      ---------------
      -- Put_Table --
      ---------------

      procedure Put_Table (Table : Doc.Node; Where : in out Place) is
         package Width_Vectors is new Ada.Containers.Vectors (Positive, Positive);
         Widths : Width_Vectors.Vector;
         Row    : Doc.Node := Document.First_Child (Table);

         --  A cell's text in one line, a heading's bold.
         function Cell_Text (Cell : Doc.Node; Is_Head : Boolean) return Piece is
         begin
            return Joined : Piece do
               for Line of Pieces_Of (Cell, (Bold => Is_Head, others => <>), Pictures => False) loop
                  if Length (Joined.Text) > 0 then
                     Add (Joined, " ");
                  end if;
                  Join (Joined, Line);
               end loop;
            end return;
         end Cell_Text;

         --  How wide the columns are together, with what is between them.
         function Total return Natural is
            Sum : Natural := 3 * (Widths.Last_Index - 1);
         begin
            for Width of Widths loop
               Sum := Sum + Width;
            end loop;
            return Sum;
         end Total;
      begin
         Put_Mark (Where, Line_Of (Table));

         while Doc.Is_Present (Row) loop
            declare
               Cell  : Doc.Node := Document.First_Child (Row);
               Index : Positive := 1;
            begin
               while Doc.Is_Present (Cell) loop
                  declare
                     Wide : constant Positive :=
                       Natural'Max (3, Width (To_String (Cell_Text (Cell, False).Text)));
                  begin
                     if Index > Widths.Last_Index then
                        Widths.Append (Wide);
                     else
                        Widths (Index) := Positive'Max (Widths (Index), Wide);
                     end if;
                  end;
                  Index := Index + 1;
                  Cell := Document.Next (Cell);
               end loop;
            end;
            Row := Document.Next (Row);
         end loop;

         --  Too wide a table takes its room from the widest columns, down to
         --  the next widest, until it fits.
         declare
            Over : Integer := Total - Integer'Max (20, Table_Width - Where.Indent);
         begin
            while Over > 0 loop
               declare
                  Widest, Next, Count : Natural := 0;
                  Cut : Positive;
               begin
                  for Width of Widths loop
                     if Width > Widest then
                        Next := Widest;
                        Widest := Width;
                        Count := 1;
                     elsif Width = Widest then
                        Count := Count + 1;
                     else
                        Next := Natural'Max (Next, Width);
                     end if;
                  end loop;
                  exit when Widest <= 6;
                  Cut := Natural'Max
                    (1, Natural'Min (Widest - Natural'Max (Next, 6), (Over + Count - 1) / Count));
                  for Width of Widths loop
                     if Width = Widest then
                        Width := Width - Cut;
                        Over := Over - Cut;
                     end if;
                  end loop;
               end;
            end loop;
         end;

         Row := Document.First_Child (Table);
         while Doc.Is_Present (Row) loop
            declare
               package Cell_Vectors is new Ada.Containers.Vectors
                 (Positive, Piece_Vectors.Vector, Piece_Vectors."=");
               Cells   : Cell_Vectors.Vector;
               Sides   : array (1 .. Widths.Last_Index) of Doc.Column_Alignment;
               Is_Head : constant Boolean := Document.Is_Header (Row);
               Cell    : Doc.Node := Document.First_Child (Row);
               Lines   : Positive := 1;
            begin
               for Index in Sides'Range loop
                  Sides (Index) := Document.Alignment (Cell);
                  Cells.Append (Wrapped (Cell_Text (Cell, Is_Head), Widths (Index)));
                  Lines := Positive'Max (Lines, Cells (Index).Last_Index);
                  Cell := Document.Next (Cell);
               end loop;

               for Line in 1 .. Lines loop
                  declare
                     Shown : Piece;
                  begin
                     for Index in Sides'Range loop
                        declare
                           Here  : constant Piece :=
                             (if Line <= Cells (Index).Last_Index then Cells (Index) (Line) else (others => <>));
                           Free  : constant Natural :=
                             Natural'Max (Widths (Index), Width (To_String (Here.Text)))
                               - Width (To_String (Here.Text));
                           Ahead : constant Natural :=
                             (case Sides (Index) is
                                 when Doc.Right  => Free,
                                 when Doc.Center => Free / 2,
                                 when others     => 0);
                        begin
                           if Index > 1 then
                              Add (Shown, Column_Gap, (Color => Guikit.Draw.Syntax_Comment_Color, others => <>));
                           end if;
                           Add (Shown, [1 .. Ahead => ' ']);
                           Join (Shown, Here);
                           if Index < Sides'Last then
                              Add (Shown, [1 .. Free - Ahead => ' ']);
                           end if;
                        end;
                     end loop;
                     Put (Shown, Where, Line_Of (Row));
                  end;
               end loop;

               if Is_Head then
                  declare
                     Rule  : Unbounded_String;
                     Shown : Piece;
                  begin
                     for Index in Sides'Range loop
                        Append (Rule, (if Index > 1 then Rule_Crossed else ""));
                        for Count in 1 .. Widths (Index) loop
                           Append (Rule, Rule_Dash);
                        end loop;
                     end loop;
                     Add (Shown, To_String (Rule), (Color => Guikit.Draw.Syntax_Comment_Color, others => <>));
                     Put (Shown, Where, Line_Of (Row) + 1);
                  end;
               end if;
            end;
            Row := Document.Next (Row);
         end loop;
      end Put_Table;

      --------------
      -- Put_List --
      --------------

      procedure Put_List (List : Doc.Node; Where : Place) is
         use type Doc.List_Style;
         use type Doc.Task_State;
         Is_Bulleted : constant Boolean := Document.Style (List) = Doc.Bulleted;
         Tight       : constant Boolean := Document.Is_Tight (List);
         Item        : Doc.Node := Document.First_Child (List);
         Number      : Natural := (if Is_Bulleted then 0 else Document.Start (List));
         Last_Number : Natural := Number;

         function Image (Value : Natural) return String is
           (Ada.Strings.Fixed.Trim (Value'Image, Ada.Strings.Left));

         --  A bullet by how deep it is, a task's box, or a number, the
         --  shorter ones set in so that their ends stand below each other.
         function Mark_Of (Item : Doc.Node) return String is
           (if Document.Task_Of (Item) /= Doc.No_Task
            then Guikit.Utf8.Encode (if Document.Task_Of (Item) = Doc.Done_Task then 16#2611# else 16#2610#) & " "
            elsif Is_Bulleted
            then Guikit.Utf8.Encode
                   (case Where.Lists mod 3 is
                       when 0      => 16#2022#,
                       when 1      => 16#25E6#,
                       when others => 16#25AA#) & " "
            else [1 .. Image (Last_Number)'Length - Image (Number)'Length => ' '] & Image (Number)
                 & (if Document.Style (List) = Doc.Numbered_Dot then "." else ")") & " ");
      begin
         while Doc.Is_Present (Item) loop
            Last_Number := Last_Number + 1;
            Item := Document.Next (Item);
         end loop;
         Last_Number := Natural'Max (Last_Number, 1) - 1;

         Item := Document.First_Child (List);
         while Doc.Is_Present (Item) loop
            declare
               Mark  : constant String := Mark_Of (Item);
               Inner : Place :=
                 (Where with delta
                    Indent => Where.Indent + Width (Mark),
                    Lists  => Where.Lists + (if Is_Bulleted then 1 else 0),
                    Mark   => To_Unbounded_String (Mark));
            begin
               if not Tight and then Doc."/=" (Item, Document.First_Child (List)) then
                  Put_Gap (Where, Line_Of (Item));
               end if;
               Put_Blocks (Item, Inner, Tight);
               --  One with nothing in it is its mark.
               Put_Mark (Inner, Line_Of (Item));
            end;
            Number := Number + 1;
            Item := Document.Next (Item);
         end loop;
      end Put_List;

      ----------------
      -- Put_Blocks --
      ----------------

      procedure Put_Blocks (Under : Doc.Node; Where : in out Place; Tight : Boolean) is
         Item    : Doc.Node := Document.First_Child (Under);
         Is_Next : Boolean := False;

         --  A blank line before a block that is not the first.
         procedure Put_Gap_Before is
         begin
            if Is_Next and then not Tight then
               Put_Gap (Where, Line_Of (Item));
            end if;
            Is_Next := True;
         end Put_Gap_Before;
      begin
         while Doc.Is_Present (Item) loop
            case Doc.Block_Kind (Document.Kind (Item)) is
               when Doc.Paragraph =>
                  Put_Gap_Before;
                  for Line of Pieces_Of (Item) loop
                     Put (Line, Where, Line_Of (Item));
                  end loop;

               when Doc.Heading =>
                  Put_Gap_Before;
                  declare
                     Is_Large : constant Boolean := Document.Level (Item) <= 2;
                     --  For its first line alone.
                     Anchor   : Unbounded_String := To_Unbounded_String (New_Anchor (Document.Plain_Text (Item)));
                  begin
                     for Line of Pieces_Of (Item, (Bold => True, others => <>)) loop
                        Put (Line, Where, Line_Of (Item),
                             Large => Is_Large,
                             Rule  => (if Is_Large then TP.Rule_Below else TP.No_Rule),
                             Anchor => To_String (Anchor));
                        Anchor := Null_Unbounded_String;
                     end loop;
                  end;

               when Doc.Block_Quote =>
                  Put_Gap_Before;
                  Put_Mark (Where, Line_Of (Item));
                  declare
                     --  Bars stand side by side; where a list set the inner
                     --  quotation in, its own alone is drawn.
                     Beside : constant Boolean :=
                       Where.Bars > 0 and then Where.Indent = Where.Bars_From + 2 * Where.Bars;
                     Inner  : Place :=
                       (Where with delta
                          Indent    => Where.Indent + 2,
                          Bars      => (if Beside then Where.Bars + 1 else 1),
                          Bars_From => (if Beside then Where.Bars_From else Where.Indent));
                  begin
                     Put_Blocks (Item, Inner, Tight => False);
                  end;

               when Doc.List =>
                  Put_Gap_Before;
                  Put_Mark (Where, Line_Of (Item));
                  Put_List (Item, Where);

               when Doc.Code_Block =>
                  Put_Gap_Before;
                  --  Fenced code begins on the line below its fence.
                  Put_Code
                    (Document.Literal (Item), Document.Info (Item), Where,
                     Line_Of (Item) + (if Document.Is_Fenced (Item) then 1 else 0));

               when Doc.Table =>
                  Put_Gap_Before;
                  Put_Table (Item, Where);

               when Doc.Thematic_Break =>
                  Put_Gap_Before;
                  Put_Mark (Where, Line_Of (Item));
                  Put ((others => <>), Where, Line_Of (Item), Rule => TP.Rule_Through);

               when Doc.Html_Block =>
                  declare
                     First : Boolean := True;
                  begin
                     for Found of Shown_Html (Document.Literal (Item)) loop
                        declare
                           Shown : constant Piece := (if Length (Found.Picture) > 0 then Found else Trimmed (Found));
                        begin
                           if Length (Shown.Text) > 0 then
                              if First then
                                 Put_Gap_Before;
                                 First := False;
                              end if;
                              Put (Shown, Where, Line_Of (Item));
                           end if;
                        end;
                     end loop;
                  end;

               when Doc.Root_Block | Doc.List_Item | Doc.Table_Row | Doc.Table_Cell =>
                  null;
            end case;
            Item := Document.Next (Item);
         end loop;
      end Put_Blocks;

      --  The last line of the properties at the text's start, or zero.
      function Properties_Last return Natural is
         --  More than anybody writes there.
         Most : constant := 500;
      begin
         if TL.Is_Empty (Source) or else TL.First_Element (Source) /= "---" then
            return 0;
         end if;
         for Index in 2 .. Natural'Min (Most, TL.Length (Source)) loop
            declare
               Line : constant String := To_String (TL.Element (Source, Index));
            begin
               --  A rule that only looks like it has a blank line below.
               if Index = 2 and then Ada.Strings.Fixed.Index_Non_Blank (Line) = 0 then
                  return 0;
               elsif Line in "---" | "..." then
                  return Index;
               end if;
            end;
         end loop;
         return 0;
      end Properties_Last;

      Text  : Unbounded_String;
      Error : Markdownlib.Errors.Error_Info;
      Top   : Place;
   begin
      Passed := Properties_Last;
      for Index in Passed + 1 .. TL.Length (Source) loop
         Append (Text, TL.Element (Source, Index));
         Append (Text, Line_Feed);
      end loop;
      Markdownlib.Parsers.Parse (To_String (Text), Document, Error, Markdownlib.Parsers.GitHub_Options);
      if Markdownlib.Errors.Failed (Error) then
         return Result;
      end if;

      if Passed > 2 then
         Text := Null_Unbounded_String;
         for Index in 2 .. Passed - 1 loop
            Append (Text, TL.Element (Source, Index));
            Append (Text, Line_Feed);
         end loop;
         Put_Code (To_String (Text), "yaml", Top, 2);
         if Doc.Is_Present (Document.First_Child (Document.Root)) then
            Put_Gap (Top, Passed);
         end if;
      end if;
      Put_Blocks (Document.Root, Top, Tight => False);
      return Result;
   end Formatted;

end Guikit.Markdown;
