with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;

with AUnit;
with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Test_Cases;

with Guikit.Draw;
with Guikit.Regexp_Builder; use Guikit.Regexp_Builder;
with Guikit.Regexp_Builder.Testing; use Guikit.Regexp_Builder.Testing;
with Guikit.Regexp_Forms;
with Guikit.Row_Form;
with Regexp;

--  Exercises the regexp helper: the blocks and the expressions they write,
--  what is said of a wrong one, the form's rows and what a change in them
--  does, and what it draws without a GPU.
package body Guikit_Suite.Regexp_Helper is

   use type Regexp.Compile_Status;
   package RF renames Guikit.Row_Form;

   type Helper_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding function Name (T : Helper_Test_Case) return AUnit.Message_String;
   overriding procedure Register_Tests (T : in out Helper_Test_Case);

   procedure Test_Helper (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  An application's wording: the key and the values it was given.
   function Wording
     (Key          : String;
      First        : String := "";
      First_Value  : String := "";
      Second       : String := "";
      Second_Value : String := "") return String is
     ("<" & Key & (if First = "" then "" else " " & First & "=" & First_Value)
      & (if Second = "" then "" else " " & Second & "=" & Second_Value) & ">");

   package Forms is new Guikit.Regexp_Forms (Wording);
   use type Forms.Outcome;

   procedure Test_Helper (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);

      Umlauts : constant String :=
        Character'Val (16#C3#) & Character'Val (16#9C#) & "bergr" & Character'Val (16#C3#)
        & Character'Val (16#B6#) & Character'Val (16#C3#) & Character'Val (16#9F#) & "e";

      Item : Pattern;

      function Fits (Name : String) return Boolean is
         Built : constant Compilation := Compiled (Expression_Of (Item));
         First, Last : Natural;
      begin
         Assert (Built.Status = Regexp.Compile_Ok, Expression_Of (Item) & " is an expression");
         return Matches (Built.Expression, Name, First, Last);
      end Fits;

      procedure Put_Alone (Part : Block) is
      begin
         Item := (Where => Whole, others => <>);
         Item.Blocks.Append (Part);
      end Put_Alone;

      procedure Assert_Said (Expression, Key : String; Position : Natural) is
         Said : constant Verdict := Verdict_Of (Expression, Compiled (Expression));
      begin
         Assert (To_String (Said.Key) = Key, "what is said of " & Expression & ": " & To_String (Said.Key));
         Assert (Said.Position = Position, "and where, in " & Expression & ":" & Said.Position'Image);
      end Assert_Said;

      --  A change as the form hands it out.
      function Change (Kind : RF.Change_Kind; Key : String; Option : Natural := 0; Text : String := "")
        return RF.Change is
        (Kind => Kind, Key => To_Unbounded_String (Key), Option => Option, Text => To_Unbounded_String (Text));

      Draft : Guikit.Regexp_Builder.Draft;
      Focus : Unbounded_String;
      Answer : Forms.Outcome;

      procedure Follow (What : RF.Change) is
      begin
         Forms.Follow (Draft, What, Focus, Answer);
      end Follow;

      Lines : Samples := (Are_Lines => True, others => <>);
   begin
      --  Every kind, form, repeat and extent writes an expression that is
      --  read back as the same blocks.
      for Kind in Block_Kind loop
         for Form in Date_Form loop
            for Times in Repeat loop
               for Where in Extent loop
                  Item := (Where => Where, others => <>);
                  Item.Blocks.Append
                    (Block'(Kind  => Kind,
                            Text  => To_Unbounded_String (if Kind in Literal | One_Of then "ab" else ""),
                            Form  => (if Kind = Date then Form else Year_First),
                            Times => Times));
                  Item.Blocks.Append (Block'(Text => To_Unbounded_String ("z"), others => <>));
                  declare
                     Expression : constant String := Expression_Of (Item);
                     Again : Pattern;
                  begin
                     Assert (Compiled (Expression).Status = Regexp.Compile_Ok, Expression & " is an expression");
                     Assert (Read (Expression, Again), Expression & " is read as blocks");
                     Assert (Expression_Of (Again) = Expression, "the same ones: " & Expression);
                     Assert (Again.Where = Where, Expression & " keeps where it stands");
                  end;
               end loop;
            end loop;
         end loop;
      end loop;

      Put_Alone ((Text => To_Unbounded_String ("a.b (1)+[x]$^{2}|\*?"), others => <>));
      Assert (Fits ("a.b (1)+[x]$^{2}|\*?") and then not Fits ("axb (1)+[x]$^{2}|\*?"), "a text is taken as it is");
      Put_Alone ((Kind => Letter, Times => Several, others => <>));
      Assert (Fits (Umlauts) and then not Fits ("a1"), "letters are those of any language");
      Put_Alone ((Kind => Digit, Times => Four_Times, others => <>));
      Assert (Fits ("2026") and then not Fits ("202") and then not Fits ("20261"), "four digits are four");
      Put_Alone ((Kind => Date, Form => Day_First, others => <>));
      Assert (Fits ("31.12.2026") and then not Fits ("2026-12-31"), "a date as it is written");
      Put_Alone ((Kind => One_Of, Text => To_Unbounded_String ("jpg, png"), others => <>));
      Assert (Fits ("jpg") and then Fits ("png") and then not Fits ("gif"), "one of the words");
      Item.Where := Ending;
      Assert (Fits ("bild.png") and then not Fits ("png.txt"), "at the end of the line");
      Item.Where := Beginning;
      Assert (Fits ("png.txt") and then not Fits ("bild.png"), "at its beginning");
      Item.Where := Anywhere;
      Assert (Fits ("a png b"), "or anywhere");

      Draft := With_Expression ((others => <>), "(a|b)+c{3,7}(?:d|e)*");
      Assert (not Draft.As_Blocks, "no blocks write that");
      Draft := With_Expression (Draft, "");
      Assert (Draft.As_Blocks and then Draft.Blocks.Blocks.Is_Empty, "an empty one has none");

      Assert_Said ("ab", "regexp.ok", 0);
      Assert_Said ("", "regexp.empty", 0);
      Assert_Said ("ab(c", "regexp.error.group_open", 3);
      Assert_Said ("abc)", "regexp.error.group_close", 4);
      Assert_Said ("a[bc", "regexp.error.class_open", 2);
      Assert_Said (Umlauts & "(", "regexp.error.group_open", 10);

      --  The form: opened on words, a block that writes them; on an expression,
      --  the expression; a change of a block, of where it stands, of the
      --  expression, a block added, moved and removed; Cancel and Apply.
      Draft := Forms.Draft_For ("Kapitel", Is_Expression => False);
      Assert (Draft.As_Blocks and then To_String (Draft.Expression) /= "", "words open as a block");
      Assert (Forms.First_Field (Draft) = "text1", "its text has the keyboard: " & Forms.First_Field (Draft));
      Draft := Forms.Draft_For ("(a|b)+c", Is_Expression => True);
      Assert (not Draft.As_Blocks and then To_String (Draft.Expression) = "(a|b)+c", "an expression as it is");
      Assert (Forms.First_Field (Draft) = "expression", "the expression has the keyboard");
      Lines.Texts.Append (To_Unbounded_String ("Kapitel 1"));
      Lines.Texts.Append (To_Unbounded_String ("Vorwort"));
      Lines.Texts.Append (To_Unbounded_String ("Kapitel 22"));
      Assert (not Forms.Rows_Of (Draft, Lines).Is_Empty, "the rows of an expression");

      Draft := Forms.Draft_For ("Kapitel", Is_Expression => False);
      Follow (Change (RF.Pressed, "add"));
      Assert (Draft.Blocks.Blocks.Last_Index = 2 and then To_String (Focus) = "text2", "a block added");
      Follow (Change (RF.Option_Chosen, "kind2", Option => Block_Kind'Pos (Digit) + 1));
      Follow (Change (RF.Option_Chosen, "times2", Option => Repeat'Pos (Several) + 1));
      Follow (Change (RF.Option_Chosen, "where", Option => Extent'Pos (Beginning) + 1));
      Assert (Draft.Blocks.Blocks (2).Kind = Digit and then Draft.Blocks.Blocks (2).Times = Several
              and then Draft.Blocks.Where = Beginning, "its kind, how often, and where");
      Follow (Change (RF.Text_Changed, "text1", Text => "Kapitel "));
      Follow (Change (RF.Text_Changed, "sample", Text => "Kapitel 12"));
      Assert (Forms.Is_Right (Draft) and then Answer = Forms.Goes_On, "a right expression goes on");
      declare
         Built : constant Compilation := Compiled (To_String (Draft.Expression));
         First, Last : Natural;
      begin
         Assert (Matches (Built.Expression, "Kapitel 12 und mehr", First, Last)
                 and then not Matches (Built.Expression, "Das Kapitel 12", First, Last),
                 "it fits at the line's start: " & To_String (Draft.Expression));
      end;
      Assert (not Forms.Rows_Of (Draft, Lines).Is_Empty, "the rows of blocks, tried on lines");
      Lines.Are_Lines := False;
      Assert (not Forms.Rows_Of (Draft, Lines).Is_Empty, "or on names");
      Follow (Change (RF.Pressed, "up2"));
      Assert (Draft.Blocks.Blocks (1).Kind = Digit and then To_String (Focus) = "up1", "moved up");
      Follow (Change (RF.Pressed, "down1"));
      Assert (Draft.Blocks.Blocks (2).Kind = Digit, "and down");
      Follow (Change (RF.Option_Chosen, "kind1", Option => Block_Kind'Pos (Date) + 1));
      Follow (Change (RF.Option_Chosen, "form1", Option => Date_Form'Pos (Day_First) + 1));
      Assert (Draft.Blocks.Blocks (1).Form = Day_First, "a date's form");
      Follow (Change (RF.Pressed, "drop1"));
      Follow (Change (RF.Pressed, "drop1"));
      Assert (Draft.Blocks.Blocks.Is_Empty and then To_String (Focus) = "add", "every block removed");
      Follow (Change (RF.Pressed, "apply"));
      Assert (Answer = Forms.Goes_On, "nothing to apply");
      Follow (Change (RF.Text_Changed, "expression", Text => "ab("));
      Assert (not Forms.Is_Right (Draft) and then not Forms.Rows_Of (Draft, Lines).Is_Empty, "a wrong one is shown");
      Follow (Change (RF.Pressed, "apply"));
      Assert (Answer = Forms.Goes_On, "and is not applied");
      Follow (Change (RF.Text_Changed, "expression", Text => "[0-9]+"));
      Follow (Change (RF.Pressed, "apply"));
      Assert (Answer = Forms.Accepted and then To_String (Draft.Expression) = "[0-9]+", "a right one is");
      Follow (Change (RF.Nothing, ""));
      Assert (Answer = Forms.Goes_On, "nothing changed");
      Follow (Change (RF.Pressed, "cancel"));
      Assert (Answer = Forms.Cancelled, "cancelled");

      --  The form drawn in its panel, the helper's title in the wording.
      declare
         Form : RF.Form;
         Rects : Guikit.Draw.Rectangle_Command_Vectors.Vector;
         Texts : Guikit.Draw.Text_Command_Vectors.Vector;
         Nodes : Guikit.Draw.Accessibility_Node_Vectors.Vector;
         Titled : Boolean := False;
      begin
         Draft := Forms.Draft_For ("Kapitel", Is_Expression => False);
         RF.Set_Rows (Form, Forms.Rows_Of (Draft, Lines));
         Forms.Draw (Form, 10, 10, 900, 700, 1000, 800, 20, True, -1, -1, Rects, Texts, Nodes);
         for T of Texts loop
            Titled := Titled or else To_String (T.Text) = "<regexp.title>";
         end loop;
         Assert (not Rects.Is_Empty and then not Nodes.Is_Empty and then Titled, "drawn, titled in the wording");
      end;
   end Test_Helper;

   overriding function Name (T : Helper_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Guikit.Regexp_Forms");
   end Name;

   overriding procedure Register_Tests (T : in out Helper_Test_Case) is
      use AUnit.Test_Cases.Registration;
   begin
      Register_Routine (T, Test_Helper'Access, "blocks write expressions, and the form follows its changes");
   end Register_Tests;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
   begin
      return Result : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite do
         Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Helper_Test_Case));
      end return;
   end Suite;

end Guikit_Suite.Regexp_Helper;
