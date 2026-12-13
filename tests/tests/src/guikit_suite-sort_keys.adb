with AUnit;
with AUnit.Assertions;
with AUnit.Test_Cases;

with Ada.Strings.UTF_Encoding.Wide_Wide_Strings;

with Guikit.Sort_Keys;

package body Guikit_Suite.Sort_Keys is

   use AUnit.Assertions;

   function F (Text : String) return String renames Guikit.Sort_Keys.Fold_For_Sort;

   --  Text as UTF-8: the source's own literals are decoded by -gnatW8.
   function U (Text : Wide_Wide_String) return String is (Ada.Strings.UTF_Encoding.Wide_Wide_Strings.Encode (Text));

   type Sort_Keys_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding function Name (T : Sort_Keys_Test_Case) return AUnit.Message_String;
   overriding procedure Register_Tests (T : in out Sort_Keys_Test_Case);

   procedure Test_Sort_Key (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding function Name (T : Sort_Keys_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("guikit sort keys");
   end Name;

   overriding procedure Register_Tests (T : in out Sort_Keys_Test_Case) is
   begin
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Sort_Key'Access, "case and accents fold, composed or decomposed, in every script");
   end Register_Tests;

   procedure Test_Sort_Key (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Acute : constant String := U ([1 => Wide_Wide_Character'Val (16#301#)]);
   begin
      Assert (F (U ("Äpfel")) = "apfel", "an umlaut folds to its base letter");
      Assert (F (U ("Äpfel")) < F ("Bericht"), "and sorts before B, not after every a .. z name");
      Assert (F (U ("Straße")) = "strasse", "sharp s folds to ss");
      Assert (F ("HELLO.txt") = "hello.txt", "ASCII is lower-cased");
      Assert (F ("e" & Acute & "cole") = F (U ("école")), "a decomposed accent folds like a composed one");
      Assert (F ("e" & Acute & "cole") < F ("ezra"), "and sorts beside its base letter");
      Assert (F (U ("Апельсин")) < F (U ("банан")), "Cyrillic folds case");
      Assert (F (U ("Й")) = F (U ("и")), "Cyrillic short i folds to i");
      Assert (F (U ("Ελλάδα")) = U ("ελλαδα"), "Greek folds case and tonos");
      Assert (F (U ("ガ")) = U ("カ"), "a voiced kana folds to the plain one");
      Assert (F ("a" & Character'Val (16#FF#)) = "a" & Character'Val (16#FF#), "a stray byte is kept");
   end Test_Sort_Key;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := new AUnit.Test_Suites.Test_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Sort_Keys_Test_Case));
      return Result;
   end Suite;

end Guikit_Suite.Sort_Keys;
