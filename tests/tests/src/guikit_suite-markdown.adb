with Ada.Strings.Unbounded;
with Ada.Strings.UTF_Encoding.Wide_Wide_Strings;

with AUnit;
with AUnit.Assertions;
with AUnit.Test_Cases;

with Guikit.Draw;
with Guikit.Layout;
with Guikit.Markdown;
with Guikit.Text_Lines;
with Guikit.Text_Preview;

--  A Markdown text comes out as lines without its marks, each in the style
--  that says what they said, and is wrapped, drawn and pointed at in it.
package body Guikit_Suite.Markdown is

   use Ada.Strings.Unbounded;
   use AUnit.Assertions;
   use type Guikit.Draw.Render_Color;

   package TL renames Guikit.Text_Lines;
   package TP renames Guikit.Text_Preview;

   use type TP.Line_Rule;

   type Markdown_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding function Name (T : Markdown_Test_Case) return AUnit.Message_String;
   overriding procedure Register_Tests (T : in out Markdown_Test_Case);

   procedure Test_Names (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Blocks (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Lists (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Tables (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Inline_Styles (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Html (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Links (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Pictures (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Source_Lines (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Drawing (T : in out AUnit.Test_Cases.Test_Case'Class);

   LF : constant Character := Character'Val (10);

   --  What no file is: a page, a drive, other hosts.
   Away_Addresses : constant array (Positive range <>) of Unbounded_String :=
     [To_Unbounded_String ("https://x.org/a.md"), To_Unbounded_String ("mailto:a@b.c"),
      To_Unbounded_String ("C:\x.png"), To_Unbounded_String ("data:image/png;base64,AA"),
      To_Unbounded_String ("//host/x.png"), To_Unbounded_String ("\\host\x.png"),
      To_Unbounded_String ("%2F/host/x")];

   --  A text with other than Latin letters in it, as the lines hold it.
   function U (Item : Wide_Wide_String) return String is
     (Ada.Strings.UTF_Encoding.Wide_Wide_Strings.Encode (Item));

   --  A text's lines; the last one need not end.
   function Lines_Of (Text : String) return TL.List;

   --  What a Markdown text is shown as, in one string: a line's indent as
   --  spaces, a quotation's bars as |, a rule through as ---, one below as _
   --  at the line's end, a large line behind a #, and one on code's ground
   --  behind a $.
   function Shown (Text : String) return String;

   --  Fail unless a text is shown as Expected.
   procedure Check (Text, Expected : String);

   --  The styles of the first line that has Part in it, at Part.
   function Style_At (Text, Part : String) return TP.Styled_Run;

   function Lines_Of (Text : String) return TL.List is
      From : Positive := Text'First;
   begin
      return Result : TL.List do
         for Index in Text'Range loop
            if Text (Index) = LF then
               Result.Append (To_Unbounded_String (Text (From .. Index - 1)));
               From := Index + 1;
            end if;
         end loop;
         if From <= Text'Last then
            Result.Append (To_Unbounded_String (Text (From .. Text'Last)));
         end if;
      end return;
   end Lines_Of;

   function Shown (Text : String) return String is
      Lines  : constant TL.List := Guikit.Markdown.Formatted (Lines_Of (Text));
      Result : Unbounded_String;
   begin
      for Index in 1 .. Lines.Length loop
         declare
            Style : constant TP.Line_Style := Lines.Style_Of (Index);
            Left  : String (1 .. Style.Indent) := [others => ' '];
         begin
            for Bar in 0 .. Style.Bars - 1 loop
               Left (Style.Bars_From + 2 * Bar + 1) := '|';
            end loop;
            Append (Result,
                    (if Style.Large then "#" else "") & (if Style.Shaded then "$" else "") & Left
                    & (if Style.Rule = TP.Rule_Through then "---" else "")
                    & To_String (Lines.Element (Index)) & (if Style.Rule = TP.Rule_Below then "_" else "") & LF);
         end;
      end loop;
      return To_String (Result);
   end Shown;

   procedure Check (Text, Expected : String) is
   begin
      Assert (Shown (Text) = Expected,
              "the text" & LF & Text & LF & "is shown as" & LF & Shown (Text) & "rather than" & LF & Expected);
   end Check;

   function Style_At (Text, Part : String) return TP.Styled_Run is
      Lines : constant TL.List := Guikit.Markdown.Formatted (Lines_Of (Text));
   begin
      for Index in 1 .. Lines.Length loop
         declare
            At_Byte : constant Natural := Ada.Strings.Unbounded.Index (Lines.Element (Index), Part);
         begin
            if At_Byte > 0 then
               for Run of Lines.Style_Of (Index).Runs loop
                  if Run.First <= At_Byte and then Run.Last >= At_Byte + Part'Length - 1 then
                     return Run;
                  end if;
               end loop;
               return (others => <>);
            end if;
         end;
      end loop;
      Assert (False, Part & " is not shown");
      return (others => <>);
   end Style_At;

   overriding function Name (T : Markdown_Test_Case) return AUnit.Message_String is
     (AUnit.Format ("guikit formatted Markdown"));

   overriding procedure Register_Tests (T : in out Markdown_Test_Case) is
      use AUnit.Test_Cases.Registration;
   begin
      Register_Routine (T, Test_Names'Access, "a file is Markdown by its name");
      Register_Routine (T, Test_Blocks'Access, "headings, quotations, code and rules are laid out");
      Register_Routine (T, Test_Lists'Access, "lists are set in behind their bullets and numbers");
      Register_Routine (T, Test_Tables'Access, "a table stands in columns, as wide as they have room for");
      Register_Routine (T, Test_Inline_Styles'Access, "what is marked within a line is in its style");
      Register_Routine (T, Test_Html'Access, "HTML in a text shows its text alone");
      Register_Routine (T, Test_Links'Access, "a link says where it leads, and a heading what it is called");
      Register_Routine (T, Test_Pictures'Access, "a picture has the rows it is high, and is scrolled past");
      Register_Routine (T, Test_Source_Lines'Access, "every line knows the source's line it is from");
      Register_Routine (T, Test_Drawing'Access, "styled lines are wrapped, drawn and pointed at");
   end Register_Tests;

   procedure Test_Names (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Assert (Guikit.Markdown.Is_Markdown ("/a/README.md") and then Guikit.Markdown.Is_Markdown ("notes.MARKDOWN"),
              "Markdown by its extension");
      Assert (not Guikit.Markdown.Is_Markdown ("a.txt") and then not Guikit.Markdown.Is_Markdown ("md"),
              "and nothing else");
   end Test_Names;

   procedure Test_Blocks (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Check ("# One" & LF & "two" & LF & "three" & LF & "### Four" & LF & "***" & LF & "five  " & LF & "six",
             "#One_" & LF & LF & "two three" & LF & LF & "Four" & LF & LF & "---" & LF & LF & "five" & LF & "six" & LF);
      Check ("> a" & LF & "> > b" & LF & ">" & LF & "> c",
             "| a" & LF & "| " & LF & "| | b" & LF & "| " & LF & "| c" & LF);
      Check ("a" & LF & LF & "```ada" & LF & "x" & LF & LF & Character'Val (9) & "y" & LF & "```" & LF & "b",
             "a" & LF & LF & "$ x" & LF & "$ " & LF & "$     y" & LF & LF & "b" & LF);
      Check ("", "");
      Check ("[a]: b", "");
      --  Properties first, which are no heading; a rule that is one.
      Check ("---" & LF & "title: x" & LF & "---" & LF & "# a",
             "$ title: x" & LF & LF & "#a_" & LF);
      Check ("---" & LF & LF & "a" & LF & LF & "---", "---" & LF & LF & "a" & LF & LF & "---" & LF);
      --  What cannot be read has nothing to show.
      Check ([Character'Val (16#E9#)], "");
   end Test_Blocks;

   procedure Test_Lists (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      --  The mark is part of the line, so it begins where the list does.
      Check ("- a" & LF & "  - b" & LF & "    - c" & LF & "- d",
             U ("• a") & LF & U ("  ◦ b") & LF & U ("    ▪ c") & LF & U ("• d") & LF);
      Check ("- a" & LF & LF & "  more" & LF & "- b",
             U ("• a") & LF & "  " & LF & "  more" & LF & LF & U ("• b") & LF);
      Check ("9. a" & LF & "10. b" & LF & "    > q",
             " 9. a" & LF & "10. b" & LF & "    | q" & LF);
      Check ("- [ ] a" & LF & "- [x] b", U ("☐ a") & LF & U ("☑ b") & LF);
      Check ("- ```" & LF & "  x" & LF & "  ```" & LF & "-" & LF & "- # h",
             U ("• ") & LF & "$   x" & LF & U ("• ") & LF & U ("#• h_") & LF);
   end Test_Lists;

   procedure Test_Tables (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Long : constant String := [1 .. 30 => 'w'] & " ";
   begin
      Check ("a|b|c" & LF & "-|:-:|-:" & LF & "long|**m**|1",
             U ("a    │  b  │   c") & LF
             & U ("─────┼─────┼────") & LF
             & U ("long │  m  │   1") & LF);
      --  The widest column gives way, its cells going on in rows below.
      declare
         Lines : constant TL.List := Guikit.Markdown.Formatted
           (Lines_Of ("a|b" & LF & "-|-" & LF & "short|" & Long & Long & Long & Long));
      begin
         Assert (Lines.Length = 4, "a row as tall as its longest cell, not" & Lines.Length'Image);
         Assert (To_String (Lines.Element (3)) = U ("short │ ") & Long & Long (1 .. 30) & " " & Long (1 .. 30)
                   or else Ada.Strings.Unbounded.Index (Lines.Element (4), U ("      │ www")) = 1,
                 "its rest stands in its own column: " & To_String (Lines.Element (4)));
      end;
      Assert (Style_At ("a|b" & LF & "-|-" & LF & "c|d", "a").Bold
              and then not Style_At ("a|b" & LF & "-|-" & LF & "c|d", "c").Bold, "the heading alone is bold");
   end Test_Tables;

   procedure Test_Inline_Styles (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Text : constant String :=
        "pl *it **both*** ~~out~~ `co` [li](u) ![im](p) ![](name.png) <b>ht</b> www.a.com";
   begin
      Check (Text, "pl it both out co li" & LF & "im" & LF & "name.png" & LF & "ht www.a.com" & LF);
      Assert (Style_At (Text, "it").Italic and then not Style_At (Text, "it").Bold, "emphasis is slanted");
      Assert (Style_At (Text, "both").Italic and then Style_At (Text, "both").Bold, "one in the other is both");
      Assert (Style_At (Text, "out").Struck and then Style_At (Text, "co").Shaded, "struck out, and code");
      Assert (Style_At (Text, "li").Underlined and then Style_At (Text, "li").Color = Guikit.Draw.Syntax_Tag_Color
              and then Style_At (Text, "www.a.com").Underlined, "a link is underlined");
      Assert (Style_At (Text, "im").Italic, "a picture is named");
      Assert (Style_At (Text, "ht").Bold, "a tag for bold is bold");
      Assert (not Style_At (Text, "pl").Bold and then Style_At ("# a", "a").Bold, "a heading is bold");
      Assert (Style_At ("```ada" & LF & "begin" & LF & "```", "begin").Color = Guikit.Draw.Syntax_Keyword_Color,
              "code is in its language's colours");
      Assert (Style_At ("```python" & LF & "def x" & LF & "```", "def").Color = Guikit.Draw.Syntax_Keyword_Color,
              "one that is no extension too");
      Assert (Style_At ("```" & LF & "begin" & LF & "```", "begin").Color = Guikit.Draw.Syntax_Text_Color,
              "and without one plain");
   end Test_Inline_Styles;

   procedure Test_Html (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Check ("<div align=""center"">" & LF & "  <img src=""x"" alt=""Logo"">" & LF & "  A &amp; B" & LF & "</div>" & LF
             & LF & "<!-- hidden -->" & LF & LF & "text <!-- x -->here<br>below",
             "Logo" & LF & "A & B" & LF & LF & "text here" & LF & "below" & LF);
      Check ("<script>" & LF & "x" & LF & "</script>", "");
      Check ("<p" & LF & "a & b &c; <", "");
   end Test_Html;

   procedure Test_Links (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      LH    : constant Positive := 20;
      Cell  : constant Positive := Guikit.Layout.Caret_Advance_Width (LH);
      Text  : constant String :=
        "see [the *big* one](a%20b.md#x) now" & LF & LF & "<a href=""c?d=1&amp;e"">html</a> https://x.org" & LF & LF
        & "# Same: `it`!" & LF & LF & "## Same it" & LF & LF & U ("## Ä_b-c") & LF & LF
        & "<p>" & LF & "<a" & LF & "href='f'>in a block</a>" & LF & "</p>";
      Lines : constant TL.List := Guikit.Markdown.Formatted (Lines_Of (Text));

      function Line (Index : Positive) return String is (To_String (Lines.Element (Index)));

      function Link (Column : Integer; Row : Natural; Scroll : Natural := 0) return String is
        (TP.Link_At
           (Lines.Length, Line'Access, Column * Cell + 1, Row * LH + 1, 40 * Cell, 20 * LH, Scroll,
            Has_Note => False, Line_Height => LH, Kept => Lines.Rows));

      procedure Is_File (Destination, File : String; Place : String := "") is
      begin
         Assert (Guikit.Markdown.File_Of (Destination) = File,
                 Destination & " names " & Guikit.Markdown.File_Of (Destination));
         Assert (Guikit.Markdown.Place_Of (Destination) = Place, Destination & " has another place");
      end Is_File;
   begin
      Assert (To_String (Style_At (Text, "big").Target) = "a%20b.md#x" and then Style_At (Text, "big").Italic,
              "every part of a link leads there");
      Assert (To_String (Style_At (Text, "html").Target) = "c?d=1&e", "a link in HTML");
      Assert (To_String (Style_At (Text, "in a block").Target) = "f", "and in a block of it");
      Assert (Link (3, 0) = "" and then Link (4, 0) = "a%20b.md#x" and then Link (14, 0) = "a%20b.md#x"
              and then Link (15, 0) = "", "a link is where its text is");
      Assert (Link (39, 2) = "" and then Link (5, 2) = "https://x.org" and then Link (18, 2) = ""
              and then Link (5, 0, Scroll => 2) = "a%20b.md#x", "not beside it, and a short text does not scroll");
      Assert (Link (4, 19) = "" and then Link (4, 30) = "" and then Link (-3, 0) = "", "nor outside the text");

      Assert (Lines.Line_Called ("same-it") = 5 and then Lines.Line_Called ("SAME-IT-1") = 7, "two of one name");
      Assert (Lines.Line_Called (U ("ä_b-c")) = 9, "letters of any kind are kept");
      Assert (Lines.Line_Called ("none") = 0 and then Lines.Line_Called ("") = 0, "no other place has a name");

      Is_File ("a/b%20c.md#d%C3%A4", "a/b c.md", U ("dä"));
      Is_File ("../x.png?raw=true", "../x.png");
      Is_File ("#here", "", "here");
      Is_File ("/top.md", "/top.md");
      Is_File ("100%.md", "100%.md");
      for Away of Away_Addresses loop
         Is_File (To_String (Away), "");
      end loop;
   end Test_Links;

   procedure Test_Pictures (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      use type TP.Place;
      use type TP.Picture_Place;
      LH     : constant Positive := Guikit.Layout.Reference_Line_Height;
      Cell   : constant Positive := Guikit.Layout.Caret_Advance_Width (LH);
      Width  : constant Natural := 40 * Cell;
      Room   : constant Natural := TP.Text_Width (Width, LH);
      Before : constant TL.List := Guikit.Markdown.Formatted
        (Lines_Of ("a ![pic](p.png) b ![web](https://x/y.png)" & LF & LF & "- [![two](q.png)](to)" & LF & LF
                   & "|![cell](p.png)|" & LF & "|-|" & LF & LF & "<img src=""p.png"" width=""40"">"));
      Lines  : TL.List := Before;

      function Line (Index : Positive) return String is (To_String (Lines.Element (Index)));

      function Rows (Of_List : TL.List; Line_Height : Positive := LH) return Natural is
        (TP.Row_Count (Of_List.Length, Line'Access, Width, Line_Height, Of_List.Rows));

      function Shown (Height, Scroll : Natural) return TP.Picture_Place_Vectors.Vector is
        (TP.Pictures_Shown
           (Lines.Length, Line'Access, Width, Height, Scroll, Has_Note => False, Line_Height => LH,
            Kept => Lines.Rows));

      Places : TP.Picture_Place_Vectors.Vector;
   begin
      Assert (Line (1) = "a" and then Line (2) = "pic" and then Line (3) = "b web",
              "a file's picture stands alone, one on the web in its words");
      Assert (Lines.Style_Of (2).Picture = "p.png" and then Line (5) = U ("• ") and then Line (6) = "two",
              "an item's mark is above its picture");
      Assert (Lines.Style_Of (8).Picture = "" and then Line (8) = "cell", "a table shows its words");
      Assert (Shown (40 * LH, 0).Is_Empty and then Rows (Lines) = Lines.Length, "none is shown before it is known");

      --  Two rows and a bit, at the text's own size; the other too wide.
      Lines.Set_Picture_Size ("p.png", 80, 2 * LH + 1);
      Lines.Set_Picture_Size ("q.png", 10 * Room, 10 * LH);
      Assert (Before.Style_Of (2).Picture_Width = 0 and then Rows (Before) = Before.Length,
              "a copy shown elsewhere is as it was");
      Places := Shown (40 * LH, 0);
      Assert (Natural (Places.Length) = 3, "pictures:" & Places.Length'Image);
      Assert (Places (1) = (Line => 2, X => 0, Y => LH, Width => 80, Height => 2 * LH + 1, Skip_Top => 0,
                            Bottom => 40 * LH), "one as large as it is, below the line before it");
      Assert (Places (2).X = 2 * Cell and then Places (2).Width = Room - 2 * Cell
              and then Places (2).Height <= LH, "one wider than its room is made smaller");
      Assert (Places (3).Width = 40 and then Places (3).Height = (2 * LH + 1) / 2, "one is as wide as the text asks");
      Assert (Rows (Lines) = Lines.Length + 2 + (Places (3).Height - 1) / LH, "each has the rows it needs");

      --  Scrolled: what is above the box is left out.
      Places := Shown (3 * LH, 2);
      Assert (Places (1).Line = 2 and then Places (1).Y = 0 and then Places (1).Skip_Top = LH
              and then Places (1).Bottom = 3 * LH, "its second row is at the top");

      --  Larger text has a larger picture, and so the same rows or so.
      Assert (TP.Pictures_Shown
                (Lines.Length, Line'Access, Width, 80 * LH, 0, Has_Note => False, Line_Height => 2 * LH,
                 Kept => Lines.Rows) (1).Width = 160, "it grows with the text");

      --  Pointed at: either side of its words, and its link.
      Assert (TP.Place_At (Lines.Length, Line'Access, "a.md", 5, 2 * LH, Width, 40 * LH, 0, False, LH, Lines.Rows)
                = (2, 1)
              and then TP.Place_At
                (Lines.Length, Line'Access, "a.md", 79, 2 * LH, Width, 40 * LH, 0, False, LH, Lines.Rows) = (2, 4),
              "a place in a picture");
      declare
         Below : constant Natural := Shown (40 * LH, 0) (2).Y;

         function Link (X, Y : Natural) return String is
           (TP.Link_At
              (Lines.Length, Line'Access, X, Y, Width, 40 * LH, 0, Has_Note => False, Line_Height => LH,
               Kept => Lines.Rows));
      begin
         Assert (Link (3 * Cell, Below) = "to" and then Link (Cell, Below) = "" and then Link (10, LH + 2) = "",
                 "a picture may be a link");
      end;
      Assert (TP.Row_Of (Lines.Length, Line'Access, Width, (Line => 2, First => 1, Last => 3), LH, Lines.Rows) = 2,
              "its words are found at its first row");

      --  Drawn: its words are not, and a match shows beside it.
      declare
         Rects : Guikit.Draw.Rectangle_Command_Vectors.Vector;
         Words : Guikit.Draw.Text_Command_Vectors.Vector;
         Found : TP.Match_Vectors.Vector;
      begin
         Found.Append (TP.Match'(Line => 2, First => 1, Last => 3));
         TP.Draw
           (Rects, Words, 4000, 4000, 100, 50, Width, 40 * LH, Lines.Length, Line'Access, "a.md", Line_Height => LH,
            Matches => Found, Current => 1, Selected => (From => (1, 1), To => (3, 1)), Kept => Lines.Rows);
         Assert ((for all Command of Words => To_String (Command.Text) not in "pic" | "two"), "no words");
         Assert ((for some R of Rects => R.Y = 50 + LH and then R.X + R.Width > 180), "but its mark");
      end;
   end Test_Pictures;

   procedure Test_Source_Lines (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Text  : constant String :=
        "---" & LF & "a: b" & LF & "---" & LF       --  1 .. 3
        & "# One" & LF & LF                         --  4
        & "two" & LF & "three" & LF & LF            --  6, 7
        & "```" & LF & "x" & LF & "y" & LF & "```" & LF    --  9 .. 12
        & "- a" & LF & "- b";                       --  13, 14
      Lines : constant TL.List := Guikit.Markdown.Formatted (Lines_Of (Text));

      procedure Is_From (Part : String; Line : Positive) is
      begin
         for Index in 1 .. Lines.Length loop
            if Ada.Strings.Unbounded.Index (Lines.Element (Index), Part) > 0 then
               Assert (Lines.Source_Of (Index) = Line,
                       Part & " is from line" & Lines.Source_Of (Index)'Image & ", not" & Line'Image);
               return;
            end if;
         end loop;
         Assert (False, Part & " is not shown");
      end Is_From;
   begin
      Is_From ("a: b", 2);
      Is_From ("One", 4);
      Is_From ("two", 6);
      Is_From ("x", 10);
      Is_From ("y", 11);
      Is_From (U ("• b"), 14);
      Assert (To_String (Lines.Element (Lines.Line_Showing (7))) = "two three",
              "a line in a paragraph is shown by its paragraph");
      Assert (Lines.Line_Showing (4) > 1 and then To_String (Lines.Element (Lines.Line_Showing (4))) = "One",
              "a heading by itself");
   end Test_Source_Lines;

   procedure Test_Drawing (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      use type TP.Place;
      LH    : constant Positive := 20;
      Cell  : constant Positive := Guikit.Layout.Caret_Advance_Width (LH);
      Big   : constant Positive := TP.Large_Line_Height (LH);
      Width : constant Natural := 20 * Cell + 2 * Guikit.Layout.Scaled (4, LH);
      Text  : constant String :=
        "# Head" & LF & "- aaaa bbbb cccc dddd eeee" & LF & LF & "`co` and ~~no~~" & LF & LF & "> q" & LF & LF & "***";
      Lines : constant TL.List := Guikit.Markdown.Formatted (Lines_Of (Text));
      Rects : Guikit.Draw.Rectangle_Command_Vectors.Vector;
      Words : Guikit.Draw.Text_Command_Vectors.Vector;

      function Line (Index : Positive) return String is (To_String (Lines.Element (Index)));

      function Drawn (Piece : String; X, Y : Natural) return Boolean is
        (for some Command of Words =>
           To_String (Command.Text) = Piece and then Command.X = X and then Command.Y = Y);

      function At_Point (X, Y : Integer) return TP.Place is
        (TP.Place_At
           (Lines.Length, Line'Access, "a.md", X, Y, Width, 20 * LH, 0, Has_Note => False, Line_Height => LH,
            Kept => Lines.Rows));
   begin
      --  Head in two rows, a gap, the item in two, a gap, code, a gap, the
      --  quotation, a gap, and the rule.
      Assert (TP.Row_Count (Lines.Length, Line'Access, Width, LH, Lines.Rows) = 11,
              "the rows are" & TP.Row_Count (Lines.Length, Line'Access, Width, LH, Lines.Rows)'Image);
      TP.Draw
        (Rects, Words, 2000, 2000, 100, 50, Width, 20 * LH, Lines.Length, Line'Access, "a.md", Line_Height => LH,
         Kept => Lines.Rows);
      Assert ((for some Command of Words => To_String (Command.Text) = "Head" and then Command.Large
               and then Command.Bold and then Command.Height = Big and then Command.X = 100),
              "a heading is drawn large and bold");
      Assert ((for all Command of Words =>
                 Command.Large = (To_String (Command.Text) = "Head")), "and nothing else");
      Assert ((for some Command of Words =>
                 Command.Y = 50 + 4 * LH and then Command.X = 100 + 2 * Cell),
              "an item's second row is set in below its text");
      Assert (Drawn ("co", 100, 50 + 6 * LH), "code in a line is in its place");
      Assert ((for some R of Rects => R.Color = Guikit.Draw.Syntax_Shade_Color and then R.Y = 50 + 6 * LH),
              "on its ground");
      Assert ((for some R of Rects => R.Y > 50 + 6 * LH and then R.Y < 50 + 7 * LH
               and then R.X = 100 + 7 * Cell and then R.Width = 2 * Cell),
              "what is struck out has a line through it");
      Assert (Drawn ("q", 100 + 2 * Cell, 50 + 8 * LH), "a quotation is set in");

      --  A click: on the large text by its own cells, on the indent at the
      --  text's start, and on either row of a heading.
      declare
         Big_Cell : constant Positive := Guikit.Layout.Caret_Advance_Width (Big);
      begin
         Assert (At_Point (2 * Big_Cell + 1, LH / 2) = (1, 3) and then At_Point (2 * Big_Cell + 1, LH + 2) = (1, 3),
                 "a place in a heading");
      end;
      Assert (At_Point (0, 8 * LH + 2) = (Lines.Length - 2, 1), "before a quotation's text is its start");

      --  Lists are compared, styles and all, and a copy is a list of its own.
      declare
         use type TL.List;
         Other : TL.List := Lines;
      begin
         Assert (Other = Lines and then Guikit.Markdown.Formatted (Lines_Of (Text)) = Lines, "the same again is equal");
         Assert (Guikit.Markdown.Formatted (Lines_Of ("**a**")) /= Guikit.Markdown.Formatted (Lines_Of ("a")),
                 "the same text in another style is not");
         Other.Append (To_Unbounded_String ("more"));
         Assert (Other.Length = Lines.Length + 1 and then Other.Style_Of (1).Large, "a copy keeps its styles");
      end;
   end Test_Drawing;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := new AUnit.Test_Suites.Test_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Markdown_Test_Case));
      return Result;
   end Suite;

end Guikit_Suite.Markdown;
